import AppKit
import SwiftUI

// MARK: - Dashboard ViewModel

@Observable
@MainActor
final class DashboardViewModel {

    // MARK: - State
    var tab: AppTab = .clean
    var filesMode: FilesMode = .large
    var appState: AppState = .idle
    var scanResults: [ScanResult] = []
    var selectedCategory: CategoryType? = nil
    var showCleanConfirm = false
    var showCleaningProgress = false
    var cleanScope: CleanScope = .everything
    private(set) var protection = ProtectionList.load()
    var historyRecords: [CleanHistoryItem] = []

    // MARK: - Sistem Performans State
    var cpuUsage: Double = 0.0
    var ramStats: RAMStats? = nil
    var diskStats: DiskStats? = nil
    private var performanceTimer: Timer? = nil

    // MARK: - Büyük Dosya Tarama State
    var largeFiles: [LargeFileItem] = []
    var isScanningLargeFiles = false
    var largeFilesScanComplete = false

    // MARK: - Uygulama Kaldırıcı State
    var installedApps: [InstalledApp] = []
    var isScanningApps = false
    var appJunkItems: [AppJunkItem] = []
    var selectedAppForUninstall: InstalledApp? = nil
    var isScanningAppJunk = false

    // MARK: - Sistem Artıkları State
    var junkItems: [JunkItem] = []
    var isScanningJunk = false
    var junkScanComplete = false

    // MARK: - Servisler
    private let junkService = SystemJunkService()
    private let performanceService = PerformanceService()
    private let largeFilesService = LargeFilesService()
    private let uninstallerService = UninstallerService()

    init() {
        loadHistory()
    }

    func loadHistory() {
        historyRecords = HistoryService.loadHistory()
    }

    func clearHistory() {
        HistoryService.clearAll()
        historyRecords = []
    }

    // Tarama ilerleme
    var scanProgressMessage = ""
    var scanProgressCategory: CategoryType? = nil
    var scannedCategories: Set<CategoryType> = []
    var projectScanDone = false
    var scanStatusText = ""
    /// Adımlar: her kategori için sabit hedef taraması + 1 proje taraması
    var scanStepsTotal: Int { CategoryType.allCases.count + 1 }
    var scanStepsDone: Int { scannedCategories.count + (projectScanDone ? 1 : 0) }
    var scanFoundSize: Int64 = 0
    /// Tarama sürerken kategori bazında bulunanlar (baloncuklar canlı belirir)
    var scanFound: [CategoryType: Int64] = [:]

    // Temizleme ilerleme
    var cleanProgressMessage = ""
    var cleanProgressCurrent = 0
    var cleanProgressTotal = 0
    var cleanedSize: Int64 = 0
    var cleanFailures: [CleanFailure] = []
    /// Son temizlikte en az bir öğe gerçekten silindi mi
    var cleanSucceeded = false

    // Ortam durumu
    var dockerStatus: DockerStatus = .notInstalled
    var hasFullDiskAccess = true
    var isStartingDocker = false
    var dockerStartFailed = false

    func startDockerAndScan() {
        isStartingDocker = true
        dockerStartFailed = false
        Task {
            let ok = await DockerService.start()
            isStartingDocker = false
            dockerStartFailed = !ok
            if ok { startScan() }
        }
    }

    /// Temizlik özeti gösterilirken kullanıcı "Bitti"ye bastığında.
    /// Sonuçlar temizlik sırasında zaten güncellendi; yeniden tarama gerekmez.
    func dismissCleanReport() {
        cleanFailures = []
        showCleaningProgress = false
        restoreAppStateAfterSideTask()
    }

    // MARK: - Computed
    var totalCleanableSize: Int64 {
        scanResults.reduce(0) { $0 + $1.totalSize }
    }

    var totalSelectedSize: Int64 {
        scanResults.reduce(0) { $0 + $1.selectedSize }
    }

    var hasResults: Bool {
        !scanResults.isEmpty && totalCleanableSize > 0
    }

    var formattedTotalSize: String {
        ByteFormatter.format(totalCleanableSize)
    }

    var categoriesWithContent: [ScanResult] {
        scanResults.filter { $0.hasContent }
    }

    func result(for type: CategoryType) -> ScanResult? {
        scanResults.first { $0.categoryType == type }
    }

    // MARK: - Services
    private let scanner = ScannerService()
    private let cleaner = CleanerService()

    // MARK: - Tarama

    /// Tarama veya temizlik sürerken yeni bir tarama / silme başlatılamaz
    var isScanning: Bool { appState == .scanning }
    var isBusy: Bool { isScanning || showCleaningProgress }

    private var scanTask: Task<Void, Never>? = nil
    /// İptal edilmiş taramadan geç gelen ilerleme olaylarını ayıklar
    private var scanID = 0

    /// Önceki sonuçlar tarama bitene kadar korunur; iptal edilirse aynen kalır.
    func startScan() {
        guard !isBusy else { return }
        appState = .scanning
        scanID += 1
        let id = scanID
        scanProgressMessage = ""
        scanProgressCategory = nil
        scannedCategories = []
        projectScanDone = false
        scanStatusText = "Hazırlanıyor"
        scanFoundSize = 0
        scanFound = [:]

        scanTask = Task {
            let startTime = Date()
            let categories = CategoryRegistry.allCategories
            let results = await scanner.scanAll(categories: categories) { progress in
                Task { @MainActor in
                    guard id == self.scanID, self.isScanning else { return }
                    self.handleScanProgress(progress)
                }
            }

            // Yapay gecikme (min 0.8 saniye)
            let elapsedTime = Date().timeIntervalSince(startTime)
            if elapsedTime < 0.8 {
                try? await Task.sleep(for: .milliseconds(Int((0.8 - elapsedTime) * 1000)))
            }

            let docker = await DockerService.status()
            guard !Task.isCancelled, id == self.scanID else { return }
            self.dockerStatus = docker
            self.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
            self.adopt(results)
            self.scanTask = nil
            // Tarama sürerken başka sekmede silme başladıysa onun ekranı bozulmasın
            if self.isScanning { self.appState = .scanned }
        }
    }

    /// Disk uyarısı için güvenle açılabilecek alan. Sonuç yoksa arayüzü değiştirmeden tarar.
    /// Tam Disk Erişimi yoksa taramaz: arka planda beklenmedik izin pencereleri açılmasın.
    func reclaimableInBackground() async -> Int64 {
        guard scanResults.isEmpty else { return CleanPlan(results: scanResults).safeSize }
        guard FileSizeService.hasFullDiskAccess() else { return 0 }
        let results = await ScannerService().scanAll(categories: CategoryRegistry.allCategories) { _ in }
        let docker = await DockerService.status()
        // Bu arada kullanıcı kendisi tarama başlattıysa onunki geçerlidir
        if appState == .idle, scanResults.isEmpty, !results.isEmpty {
            dockerStatus = docker
            hasFullDiskAccess = true
            adopt(results)
            appState = .scanned
        }
        return CleanPlan(results: results).safeSize
    }

    private func adopt(_ results: [ScanResult]) {
        scanResults = results
        // Tarama sırasında korunan öğeler eski listeyle gelmiş olabilir
        applyProtection()

        // Araç yanıt vermediyse boyut 0 değil bilinmiyordur
        unmeasured = []
        if dockerStatus != .running || (result(for: .docker)?.totalSize ?? 0) == 0 { unmeasured.insert(.docker) }
        let hasSimulator = result(for: .macos)?.targets.contains { if case .simctlDevice = $0.action { return true } else { return false } } ?? false
        let devices = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Developer/CoreSimulator/Devices")
        if !hasSimulator, FileSizeService.exists(at: devices) { unmeasured.insert(.macos) }

        sizeHistory = GrowthStore.load()
        recordSizes()
    }

    // MARK: - Ne Büyüdü?

    private(set) var growth: GrowthReport?
    private var sizeHistory: [SizeSnapshot] = []
    private var unmeasured: Set<CategoryType> = []

    /// Taramadan ve temizlikten sonra boyutları kaydeder. Tarih taramanındır: temizlik günler sonra yapılmış olabilir.
    private func recordSizes() {
        guard let snapshot = currentSnapshot else { return }
        sizeHistory = GrowthStore.adding(snapshot, to: sizeHistory)
        GrowthStore.save(sizeHistory)
        refreshGrowth()
    }

    private func refreshGrowth() {
        growth = currentSnapshot.flatMap {
            GrowthReport(current: $0, history: sizeHistory, dockerRunning: dockerStatus == .running)
        }
    }

    private var currentSnapshot: SizeSnapshot? {
        guard let date = scanResults.map(\.scanDate).max() else { return nil }
        return SizeSnapshot(results: scanResults, date: date, hasFullDiskAccess: hasFullDiskAccess,
                            dockerRunning: dockerStatus == .running, unmeasured: unmeasured, protection: protection)
    }

    func cancelScan() {
        guard isScanning else { return }
        scanTask?.cancel()
        scanTask = nil
        restoreAppStateAfterSideTask()
    }

    private func handleScanProgress(_ progress: ScanProgress) {
        switch progress {
        case .started:
            scanProgressMessage = "Tarama başlatılıyor..."

        case .scanningCategory(let type):
            scanProgressCategory = type
            scanStatusText = type.displayName
            scanProgressMessage = Strings.scanningProgress(type.displayName)

        case .foundTarget(let target):
            if target.size > 0 {
                scanProgressMessage = "\(target.name): \(ByteFormatter.format(target.size))"
            }

        case .scanningProjects:
            scanStatusText = "Proje dizinleri"

        case .projectsDone:
            projectScanDone = true

        case .foundScannedTarget(let scanned, let type):
            scanFoundSize += scanned.size
            scanFound[type, default: 0] += scanned.size
            scanProgressMessage = "\(scanned.displayName): \(ByteFormatter.format(scanned.size))"

        case .categoryDone(let type, let size):
            scannedCategories.insert(type)
            scanFoundSize += size
            scanFound[type, default: 0] += size
            if size > 0 {
                scanProgressMessage = "\(type.displayName): \(ByteFormatter.format(size)) bulundu"
            }

        case .completed:
            scanProgressMessage = Strings.scanComplete

        case .error(let message):
            scanProgressMessage = "Hata: \(message)"
        }
    }

    // MARK: - Temizleme

    /// - Parameter skipping: Seçili olduğu halde onay ekranında dışarıda bırakılan öğeler; seçimleri korunur
    func startClean(skipping: Set<UUID> = []) {
        showCleanConfirm = false
        showCleaningProgress = true
        cleanFailures = []
        appState = .cleaning
        cleanProgressCurrent = 0
        cleanedSize = 0

        // Hangi hedeflerin temizleneceğini filtrele
        var targetsToClean = cleanScope.apply(to: scanResults)
        for r in targetsToClean.indices {
            for i in targetsToClean[r].targets.indices where skipping.contains(targetsToClean[r].targets[i].id) {
                targetsToClean[r].targets[i].isSelected = false
            }
            for i in targetsToClean[r].scannedTargets.indices where skipping.contains(targetsToClean[r].scannedTargets[i].id) {
                targetsToClean[r].scannedTargets[i].isSelected = false
            }
        }
        let plan = targetsToClean
        let attempted = Set(plan.flatMap { r in
            r.targets.filter(\.isSelected).map(\.id) + r.scannedTargets.filter(\.isSelected).map(\.id)
        })

        Task {
            let report = await cleaner.clean(results: plan) { progress in
                Task { @MainActor in
                    self.handleCleanProgress(progress)
                }
            }

            self.cleanedSize = report.freed
            self.cleanFailures = report.failures
            self.cleanSucceeded = report.freed > 0 || report.trashed > 0
            self.appState = .cleaned(report.freed)
            // Boş alan, uygulamanın her yerindeki aynı ölçümden okunur
            self.refreshDiskStats()
            let free = self.diskStats.map { "Şimdi \(ByteFormatter.format($0.free)) boş alanın var." } ?? ""
            self.cleanProgressMessage = (report.trashed > 0
                ? "\(ByteFormatter.format(report.trashed)) Çöp Kutusu'na taşındı; çöpü boşaltınca yer açar.\n" : "") + free

            // Yalnızca gerçekten silinenler geçmişe yazılır
            if report.freed > 0 || report.trashed > 0 {
                let cleaned = plan.filter { $0.selectedSize > 0 }.map(\.categoryType)
                HistoryService.addRecord(freedSize: report.freed, categoryTypes: cleaned, details: report.details)
                self.loadHistory()
            }

            // Silinenler listeden çıkarılır; tüm diski baştan taramaya gerek yok
            self.applyCleanReport(report, attempted: attempted)
            self.recordSizes()
            self.refreshPerformanceStats()

            // Sonraki "Tümünü temizle" yalnızca bu kategoriyle sınırlı kalmasın
            self.cleanScope = .everything

            // Özet, kullanıcı "Bitti"ye basana kadar açık kalır (dismissCleanReport)
        }
    }

    /// Temizlik sonucunu mevcut tarama sonuçlarına uygular:
    /// silinenler (ve silinen klasörlerin altında kalan satırlar) çıkarılır,
    /// kısmen silinenlerin boyutu düşülür, başarısız olanların seçimi kaldırılır.
    private func applyCleanReport(_ report: CleanReport, attempted: Set<UUID>) {
        let removedPaths: [String] = scanResults.flatMap { result in
            result.targets.filter { report.cleanedIDs.contains($0.id) }.map(\.path.path)
                + result.scannedTargets.filter { report.cleanedIDs.contains($0.id) }.map(\.path.path)
        }
        // Klasörün içi boşaltılmış olabilir; haritadaki boyutu bilinmediği için yalnızca silinen proje klasörleri düşülür
        let projectFolders = Set(scanResults.flatMap(\.scannedTargets).filter { report.cleanedIDs.contains($0.id) }.map(\.path.path))
        projects.forget(projectFolders)
        diskMap.remove(projectFolders)
        func isUnderRemoved(_ url: URL) -> Bool {
            removedPaths.contains { $0.count > 1 && url.path.hasPrefix($0 + "/") }
        }

        for i in scanResults.indices {
            var result = scanResults[i]
            result.targets.removeAll { report.cleanedIDs.contains($0.id) || isUnderRemoved($0.path) }
            result.scannedTargets.removeAll { report.cleanedIDs.contains($0.id) || isUnderRemoved($0.path) }

            for j in result.targets.indices {
                if let freed = report.partialFreed[result.targets[j].id] {
                    result.targets[j].size = max(0, result.targets[j].size - freed)
                }
                // Silinemeyenler tekrar denenmesin diye seçimden çıkar
                if attempted.contains(result.targets[j].id) { result.targets[j].isSelected = false }
            }
            for j in result.scannedTargets.indices {
                if let freed = report.partialFreed[result.scannedTargets[j].id] {
                    result.scannedTargets[j].size = max(0, result.scannedTargets[j].size - freed)
                }
                if attempted.contains(result.scannedTargets[j].id) { result.scannedTargets[j].isSelected = false }
            }

            result.totalSize = result.targets.reduce(0) { $0 + $1.size }
                + result.scannedTargets.reduce(0) { $0 + $1.size }
            scanResults[i] = result
        }
    }

    private func handleCleanProgress(_ progress: CleanProgress) {
        // Geciken olaylar özet mesajının üzerine yazmasın
        guard appState == .cleaning else { return }
        switch progress {
        case .started(let total):
            cleanProgressTotal = total
            cleanProgressMessage = "Temizleme başlatılıyor..."

        case .cleaning(let path, let current, _):
            cleanProgressCurrent = current
            let shortPath = (path as NSString).lastPathComponent
            cleanProgressMessage = Strings.cleaningFile(shortPath)

        case .cleaned(let path, let freed):
            cleanedSize += freed
            let shortPath = (path as NSString).lastPathComponent
            // Son öğeden sonra servis disk alanını ölçer; ekran bitmiş gibi görünmesin
            cleanProgressMessage = cleanProgressCurrent >= cleanProgressTotal
                ? "Disk alanı ölçülüyor…" : "\(shortPath) temizlendi"

        case .error(_, let message):
            cleanProgressMessage = message

        case .completed:
            break // Özet mesajı startClean() yazar
        }
    }

    // MARK: - Koruma Listesi

    func protect(_ item: ProtectedItem) {
        protection.add(item)
        protection.save()
        applyProtection()
        refreshGrowth()
    }

    private func applyProtection() {
        for i in scanResults.indices {
            scanResults[i].targets.removeAll { protection.blocks($0) }
            scanResults[i].scannedTargets.removeAll { protection.blocks($0) }
            scanResults[i].totalSize = scanResults[i].targets.reduce(0) { $0 + $1.size }
                + scanResults[i].scannedTargets.reduce(0) { $0 + $1.size }
        }
    }

    /// Öğe sonraki taramada yeniden listelenir
    func unprotect(_ item: ProtectedItem) {
        protection.remove(item)
        protection.save()
    }

    // MARK: - Unutulmuş Projeler

    var staleProjects: [StaleProject] { StaleProject.all(in: scanResults) }

    func setSelected(_ selected: Bool, for projects: [StaleProject]) {
        let ids = Set(projects.flatMap { $0.targets.map(\.id) })
        for i in scanResults.indices {
            for j in scanResults[i].scannedTargets.indices where ids.contains(scanResults[i].scannedTargets[j].id) {
                scanResults[i].scannedTargets[j].isSelected = selected
            }
        }
    }

    // MARK: - Hedef Seçimi

    func toggleTarget(_ targetId: UUID, in categoryType: CategoryType) {
        guard let resultIndex = scanResults.firstIndex(where: { $0.categoryType == categoryType }),
              let targetIndex = scanResults[resultIndex].targets.firstIndex(where: { $0.id == targetId }) else {
            return
        }
        scanResults[resultIndex].targets[targetIndex].isSelected.toggle()
    }

    func toggleScannedTarget(_ targetId: UUID, in categoryType: CategoryType) {
        guard let resultIndex = scanResults.firstIndex(where: { $0.categoryType == categoryType }),
              let targetIndex = scanResults[resultIndex].scannedTargets.firstIndex(where: { $0.id == targetId }) else {
            return
        }
        scanResults[resultIndex].scannedTargets[targetIndex].isSelected.toggle()
    }

    func toggleAll(in categoryType: CategoryType) {
        guard let index = scanResults.firstIndex(where: { $0.categoryType == categoryType }) else { return }
        
        // Geri getirilemeyecek veriler toplu seçime girmez; elle yapılmış seçimlerine de dokunulmaz
        let fixed = scanResults[index].targets.indices.filter {
            let t = scanResults[index].targets[$0]
            return t.exists && t.size > 0 && t.riskLevel != .high
        }
        let scanned = scanResults[index].scannedTargets.indices.filter {
            !scanResults[index].scannedTargets[$0].needsReview
        }
        let allSelected = fixed.allSatisfy { scanResults[index].targets[$0].isSelected }
            && scanned.allSatisfy { scanResults[index].scannedTargets[$0].isSelected }

        for i in fixed { scanResults[index].targets[i].isSelected = !allSelected }
        for i in scanned { scanResults[index].scannedTargets[i].isSelected = !allSelected }
    }

    // MARK: - Sistem Performansı Metotları

    func startPerformanceMonitoring() {
        performanceTimer?.invalidate()
        performanceTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshPerformanceStats()
            }
        }
        refreshPerformanceStats()
    }

    func stopPerformanceMonitoring() {
        performanceTimer?.invalidate()
        performanceTimer = nil
    }

    func refreshDiskStats() {
        diskStats = performanceService.getDiskStats()
    }

    func refreshPerformanceStats() {
        cpuUsage = performanceService.getCPULoad()
        ramStats = performanceService.getRAMStats()
        diskStats = performanceService.getDiskStats()
    }

    // MARK: - Büyük Dosya Metotları

    func startLargeFilesScan() {
        isScanningLargeFiles = true
        largeFilesScanComplete = false
        largeFiles = []
        Task {
            let files = await largeFilesService.scanForLargeFiles()
            self.largeFiles = files
            self.isScanningLargeFiles = false
            self.largeFilesScanComplete = true
        }
    }

    func toggleLargeFileSelection(_ fileId: UUID) {
        if let index = largeFiles.firstIndex(where: { $0.id == fileId }) {
            largeFiles[index].isSelected.toggle()
        }
    }

    func cleanSelectedLargeFiles() {
        let selected = largeFiles.filter { $0.isSelected }
        guard !selected.isEmpty else { return }
        
        showCleaningProgress = true
        cleanFailures = []
        cleanProgressTotal = selected.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning
        cleanProgressMessage = "Büyük dosyalar temizleniyor..."
        
        let service = largeFilesService
        Task {
            var freed: Int64 = 0
            var deleted: [LargeFileItem] = []
            for item in selected {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) siliniyor..."
                
                // Dosya işlemi ana thread'i dondurmasın
                let success = await Task.detached { service.deleteFile(at: item.path) }.value
                if success {
                    freed += item.size
                    cleanedSize += item.size
                    deleted.append(item)
                }
            }
            
            if freed > 0 {
                HistoryService.addRecord(
                    freedSize: freed,
                    categoryTypes: [.userData],
                    details: deleted.map { "Büyük Dosya (\(ByteFormatter.format($0.size))): \($0.path.path)" }
                )
                loadHistory()
            }
            
            // Yalnızca gerçekten silinenleri listeden kaldır (başarısızlar seçili kalır)
            let deletedIds = Set(deleted.map(\.id))
            largeFiles.removeAll { deletedIds.contains($0.id) }
            
            cleanSucceeded = freed > 0
            appState = .cleaned(freed)
            cleanProgressMessage = freed > 0
                ? "\(ByteFormatter.format(freed)) Çöp Kutusu'na taşındı. Alan, çöp boşaltılınca açılır."
                : "Hiçbir dosya silinemedi."

        }
    }

    // MARK: - Disk Haritası

    let diskMap = DiskMapModel()

    func startMapScan() {
        refreshDiskStats()
        diskMap.start(used: diskStats?.used ?? 0)
    }

    func trashMapSelection() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let protection = protection
        // Seçimden sonra korumaya alınmış olabilir; kural taşımadan hemen önce yeniden uygulanır
        moveToTrash(
            diskMap.selection.items.map { TrashItem(path: $0.path, name: $0.name, size: $0.size) }, historyLabel: "Haritadan",
            blockReason: { DiskMapPolicy.reason($0.path, home: home, protection: protection) },
            completion: { self.diskMap.remove($0) }
        )
    }

    /// Taşınacak klasörlerde yalnızca bu Mac'te olan kod varsa döner
    func unsavedCodeInMapSelection() async -> [GitSafety.Risk] {
        let folders = diskMap.selection.items.filter { $0.kind == .folder }.map { URL(fileURLWithPath: $0.path) }
        return await Task.detached { await GitSafety.risks(in: folders) }.value
    }

    // MARK: - Arka Plan

    let background = BackgroundModel()

    // MARK: - Projeler

    let projects = ProjectsModel()

    func startProjectScan() { projects.start(protection: protection) }

    func sleepProjects(_ list: [DevProject]) {
        let protection = protection
        moveToTrash(
            list.flatMap { p in p.folders.map { TrashItem(path: $0.path, name: "\(p.name)/\($0.name)", size: $0.size) } },
            historyLabel: "Uyutulan Proje",
            blockReason: { item in
                if protection.blocks(item.path) { return "Koruma listesinde" }
                return CleanPolicy.allowsProject(URL(fileURLWithPath: item.path)) ? nil : "Güvenlik kuralı engelledi"
            },
            completion: { self.projects.didMove($0) }
        )
    }

    /// Komutları kullanıcının gözü önünde, kendi kabuğunda çalıştırır
    func wake(_ steps: [WakeStep]) -> Bool {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/DevClean")
        let file = folder.appendingPathComponent("Uyandir.command")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try WakePlan.script(steps).write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        } catch { return false }
        return NSWorkspace.shared.open(file)
    }

    // MARK: - Kopya Dosyalar

    let duplicates = DuplicatesModel(kind: .exactCopies)
    let photos = DuplicatesModel(kind: .similarPhotos)

    func startScan(_ model: DuplicatesModel) { model.start(protection: protection) }

    func trashSelection(of model: DuplicatesModel) {
        let groups = model.groups.filter { !$0.selected.isEmpty }
        let owner = Dictionary(uniqueKeysWithValues: groups.flatMap { g in g.selectedFiles.map { ($0.path, (g, $0)) } })
        moveToTrash(
            groups.flatMap(\.selectedFiles).map { TrashItem(path: $0.path, name: $0.name, size: $0.sharesStorage ? 0 : $0.size) },
            historyLabel: model.kind == .similarPhotos ? "Benzer Fotoğraf" : "Kopya Dosya",
            blockReason: { item in owner[item.path].flatMap { DuplicateFinder.blockReason($0.1, in: $0.0) } },
            completion: { model.remove($0) }
        )
    }

    // MARK: - Çöp Kutusu'na Taşıma

    struct TrashItem: Sendable {
        let path: String
        let name: String
        let size: Int64
    }

    /// Harita ve kopyalar için ortak akış. `blockReason` her öğe için taşımadan hemen önce sorulur.
    private func moveToTrash(
        _ items: [TrashItem], historyLabel: String, blockReason: @escaping @Sendable (TrashItem) -> String?,
        completion: @escaping (Set<String>) -> Void
    ) {
        guard !items.isEmpty, !isBusy else { return }
        showCleaningProgress = true
        cleanFailures = []
        cleanProgressTotal = items.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning

        Task {
            var moved: [TrashItem] = []
            for item in items {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) taşınıyor…"
                let error = await Task.detached { () -> String? in
                    if let reason = blockReason(item) { return reason }
                    do {
                        try FileManager.default.trashItem(at: URL(fileURLWithPath: item.path), resultingItemURL: nil)
                        return nil
                    } catch { return error.localizedDescription }
                }.value
                if let error {
                    cleanFailures.append(CleanFailure(name: item.name, message: error))
                } else {
                    cleanedSize += item.size
                    moved.append(item)
                }
            }
            let size = moved.reduce(Int64(0)) { $0 + $1.size }
            if size > 0 {
                HistoryService.addRecord(
                    freedSize: size, categoryTypes: [.userData],
                    details: moved.map { "\(historyLabel) (\(ByteFormatter.format($0.size))): \($0.path)" }
                )
                loadHistory()
            }
            // Önce sekmenin kendisi: uyku kaydı, klasörler listeden düşmeden tutulur
            completion(Set(moved.map(\.path)))
            forget(Set(moved.map(\.path)))
            cleanSucceeded = !moved.isEmpty
            appState = .cleaned(size)
            cleanProgressMessage = moved.isEmpty ? "" : "Çöp Kutusu'na taşındı. Yer, çöpü boşaltınca açılır."
        }
    }

    /// Taşınanlar diğer sekmelerin listesinde kalmasın
    private func forget(_ paths: Set<String>) {
        projects.forget(paths)
        diskMap.remove(paths)
        func isMoved(_ url: URL) -> Bool { paths.contains { url.path == $0 || url.path.hasPrefix($0 + "/") } }
        for i in scanResults.indices {
            scanResults[i].targets.removeAll { isMoved($0.path) }
            scanResults[i].scannedTargets.removeAll { isMoved($0.path) }
            scanResults[i].totalSize = scanResults[i].targets.reduce(0) { $0 + $1.size }
                + scanResults[i].scannedTargets.reduce(0) { $0 + $1.size }
        }
    }

    // MARK: - Sistem Artıkları Metotları

    var selectedJunkItems: [JunkItem] { junkItems.filter(\.isSelected) }

    func startJunkScan() {
        isScanningJunk = true
        junkScanComplete = false
        junkItems = []
        let service = junkService
        Task {
            let items = await Task.detached { await service.scan() }.value
            self.junkItems = items
            self.isScanningJunk = false
            self.junkScanComplete = true
        }
    }

    func toggleJunk(_ id: UUID) {
        if let i = junkItems.firstIndex(where: { $0.id == id }) { junkItems[i].isSelected.toggle() }
    }

    func toggleJunkGroup(_ group: JunkGroup) {
        let indices = junkItems.indices.filter { junkItems[$0].group == group }
        let allSelected = indices.allSatisfy { junkItems[$0].isSelected }
        for i in indices { junkItems[i].isSelected = !allSelected }
    }

    func cleanSelectedJunk() {
        let selected = selectedJunkItems
        guard !selected.isEmpty else { return }

        showCleaningProgress = true
        cleanFailures = []
        cleanProgressTotal = selected.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning
        cleanProgressMessage = "Sistem artıkları temizleniyor..."

        let service = junkService
        Task {
            var freed: Int64 = 0
            var deleted: [JunkItem] = []
            for item in selected {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) temizleniyor..."
                let ok = await Task.detached { service.remove(item) }.value
                if ok {
                    freed += item.size
                    cleanedSize += item.size
                    deleted.append(item)
                }
            }

            if freed > 0 {
                HistoryService.addRecord(
                    freedSize: freed,
                    categoryTypes: [.system],
                    details: deleted.map { "Sistem Artığı (\(ByteFormatter.format($0.size))): \($0.path.path)" }
                )
                loadHistory()
            }

            let deletedIds = Set(deleted.map(\.id))
            junkItems.removeAll { deletedIds.contains($0.id) }

            cleanSucceeded = freed > 0
            appState = .cleaned(freed)
            let failed = selected.count - deleted.count
            let trashed = deleted.contains { $0.group.movesToTrash }
            cleanProgressMessage = failed == 0
                ? (trashed ? "Çöp Kutusu'na taşınanlar, çöpü boşaltınca yer açar."
                           : "")
                : "\(failed) öğe silinemedi (izin gerekebilir). \(ByteFormatter.format(freed)) temizlendi."


        }
    }

    /// Büyük dosya / uygulama kaldırma sonrası; mevcut tarama sonuçları varsa Dashboard'u bozmadan .scanned durumuna dön
    private func restoreAppStateAfterSideTask() {
        appState = scanTask != nil ? .scanning : (scanResults.isEmpty ? .idle : .scanned)
    }

    // MARK: - Uygulama Kaldırıcı Metotları

    func startAppsScan() {
        isScanningApps = true
        installedApps = []
        selectedAppForUninstall = nil
        appJunkItems = []
        Task {
            let apps = await uninstallerService.scanInstalledApps()
            self.installedApps = apps
            self.isScanningApps = false
        }
    }

    func selectAppForUninstall(_ app: InstalledApp) {
        selectedAppForUninstall = app
        appJunkItems = []
        isScanningAppJunk = true
        
        Task {
            let junks = await uninstallerService.scanJunk(for: app)
            // Bu arada başka uygulama seçildiyse bu dosyalar onun altında görünmemeli
            guard self.selectedAppForUninstall?.id == app.id else { return }
            self.appJunkItems = junks
            self.isScanningAppJunk = false
        }
    }

    func toggleAppJunkSelection(_ junkId: UUID) {
        if let index = appJunkItems.firstIndex(where: { $0.id == junkId }) {
            appJunkItems[index].isSelected.toggle()
        }
    }

    func uninstallSelectedApp() {
        guard let app = selectedAppForUninstall else { return }
        let selectedJunks = appJunkItems.filter { $0.isSelected }
        guard !selectedJunks.isEmpty else { return }
        
        showCleaningProgress = true
        cleanFailures = []
        cleanProgressTotal = selectedJunks.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning
        cleanProgressMessage = "\(app.name) kaldırılıyor..."
        
        Task {
            var freed: Int64 = 0
            var deleted: [AppJunkItem] = []
            for item in selectedJunks {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) temizleniyor..."
                
                let success = await uninstallerService.deleteJunk(item)
                if success {
                    freed += item.size
                    cleanedSize += item.size
                    deleted.append(item)
                }
            }
            
            if freed > 0 {
                HistoryService.addRecord(
                    freedSize: freed,
                    categoryTypes: [.userData],
                    details: deleted.map { "Uygulama Artığı (\(ByteFormatter.format($0.size))): \($0.path.path)" }
                )
                loadHistory()
            }
            
            // Uygulama paketi gerçekten silindiyse listeden kaldır; başarısızsa kullanıcı tekrar deneyebilsin
            let bundleRemoved = !FileManager.default.fileExists(atPath: app.appPath.path)
            let failedCount = selectedJunks.count - deleted.count
            if bundleRemoved {
                installedApps.removeAll { $0.id == app.id }
                selectedAppForUninstall = nil
                appJunkItems = []
            } else {
                let deletedIds = Set(deleted.map(\.id))
                appJunkItems.removeAll { deletedIds.contains($0.id) }
            }
            
            cleanSucceeded = freed > 0
            appState = .cleaned(freed)
            if failedCount == 0 && bundleRemoved {
                cleanProgressMessage = "\(app.name) Çöp Kutusu'na taşındı. Yer, çöpü boşaltınca açılır."
            } else {
                cleanProgressMessage = (failedCount > 0 ? "\(failedCount) öğe taşınamadı (izin gerekebilir). " : "")
                    + "\(ByteFormatter.format(freed)) Çöp Kutusu'na taşındı; yer, çöpü boşaltınca açılır."
            }

        }
    }
}
