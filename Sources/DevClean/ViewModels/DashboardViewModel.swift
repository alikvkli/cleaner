import SwiftUI

// MARK: - Dashboard ViewModel

@Observable
@MainActor
final class DashboardViewModel {

    // MARK: - State
    var appState: AppState = .idle
    var scanResults: [ScanResult] = []
    var selectedCategory: CategoryType? = nil
    var showCleanConfirm = false
    var showCleaningProgress = false
    var categoryToClean: CategoryType? = nil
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

    // MARK: - Servisler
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

    // Temizleme ilerleme
    var cleanProgressMessage = ""
    var cleanProgressCurrent = 0
    var cleanProgressTotal = 0
    var cleanedSize: Int64 = 0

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

    func startScan() {
        appState = .scanning
        scanResults = []
        scanProgressMessage = ""

        Task {
            let startTime = Date()
            let categories = CategoryRegistry.allCategories
            let results = await scanner.scanAll(categories: categories) { [weak self] progress in
                Task { @MainActor in
                    self?.handleScanProgress(progress)
                }
            }

            // Yapay gecikme (min 0.8 saniye)
            let elapsedTime = Date().timeIntervalSince(startTime)
            if elapsedTime < 0.8 {
                try? await Task.sleep(for: .milliseconds(Int((0.8 - elapsedTime) * 1000)))
            }

            self.scanResults = results
            self.appState = .scanned
        }
    }

    private func handleScanProgress(_ progress: ScanProgress) {
        switch progress {
        case .started:
            scanProgressMessage = "Tarama başlatılıyor..."

        case .scanningCategory(let type):
            scanProgressCategory = type
            scanProgressMessage = Strings.scanningProgress(type.displayName)

        case .foundTarget(let target):
            if target.size > 0 {
                scanProgressMessage = "\(target.name): \(ByteFormatter.format(target.size))"
            }

        case .foundScannedTarget(let scanned, _):
            scanProgressMessage = "\(scanned.parentProject)/\(scanned.patternName): \(ByteFormatter.format(scanned.size))"

        case .categoryDone(let type, let size):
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

    func startClean() {
        showCleanConfirm = false
        showCleaningProgress = true
        appState = .cleaning
        cleanProgressCurrent = 0
        cleanedSize = 0

        // Hangi hedeflerin temizleneceğini filtrele
        let targetsToClean: [ScanResult]
        if let categoryToClean {
            targetsToClean = scanResults.filter { $0.categoryType == categoryToClean }
        } else {
            targetsToClean = scanResults
        }

        Task {
            let freed = await cleaner.clean(results: targetsToClean) { [weak self] progress in
                Task { @MainActor in
                    self?.handleCleanProgress(progress)
                }
            }

            self.appState = .cleaned(freed)

            // Temizlik kaydını geçmişe ekle
            if freed > 0 {
                let cleanedCategories = targetsToClean.filter { $0.selectedSize > 0 }.map(\.categoryType)
                
                var details: [String] = []
                for result in targetsToClean {
                    for target in result.targets where target.isSelected && target.exists && target.size > 0 {
                        details.append("\(target.name) (\(ByteFormatter.format(target.size))): \(target.path.path)")
                    }
                    for scanned in result.scannedTargets where scanned.isSelected {
                        details.append("\(scanned.parentProject)/\(scanned.patternName) (\(ByteFormatter.format(scanned.size))): \(scanned.path.path)")
                    }
                }
                
                HistoryService.addRecord(freedSize: freed, categoryTypes: cleanedCategories, details: details)
                self.loadHistory()
            }

            // 2 saniye sonra progressi kapat ve yeniden tara
            try? await Task.sleep(for: .seconds(2))
            self.showCleaningProgress = false
            self.startScan()
        }
    }

    private func handleCleanProgress(_ progress: CleanProgress) {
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
            cleanProgressMessage = "\(shortPath) temizlendi — \(ByteFormatter.format(freed))"

        case .error(_, let message):
            cleanProgressMessage = message

        case .completed(let total):
            cleanProgressMessage = Strings.cleanComplete(ByteFormatter.format(total))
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
        
        let fixedTargets = scanResults[index].targets.filter { $0.exists && $0.size > 0 }
        let scannedTargets = scanResults[index].scannedTargets
        
        let allFixedSelected = fixedTargets.allSatisfy { $0.isSelected }
        let allScannedSelected = scannedTargets.allSatisfy { $0.isSelected }
        
        let allSelected = allFixedSelected && (scannedTargets.isEmpty || allScannedSelected)
        
        for i in scanResults[index].targets.indices {
            if scanResults[index].targets[i].exists && scanResults[index].targets[i].size > 0 {
                scanResults[index].targets[i].isSelected = !allSelected
            }
        }
        
        for i in scanResults[index].scannedTargets.indices {
            scanResults[index].scannedTargets[i].isSelected = !allSelected
        }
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

    private func refreshPerformanceStats() {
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
        cleanProgressTotal = selected.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning
        cleanProgressMessage = "Büyük dosyalar temizleniyor..."
        
        Task {
            var freed: Int64 = 0
            for item in selected {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) siliniyor..."
                
                let success = largeFilesService.deleteFile(at: item.path)
                if success {
                     freed += item.size
                     cleanedSize += item.size
                }
            }
            
            if freed > 0 {
                HistoryService.addRecord(
                    freedSize: freed,
                    categoryTypes: [.macos],
                    details: selected.map { "Büyük Dosya (\(ByteFormatter.format($0.size))): \($0.path.path)" }
                )
                loadHistory()
            }
            
            largeFiles.removeAll { $0.isSelected }
            
            appState = .cleaned(freed)
            cleanProgressMessage = "Temizlik Tamamlandı! \(ByteFormatter.format(freed)) yer kazanıldı."
            
            try? await Task.sleep(for: .seconds(2))
            showCleaningProgress = false
            appState = .idle
        }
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
        cleanProgressTotal = selectedJunks.count
        cleanProgressCurrent = 0
        cleanedSize = 0
        appState = .cleaning
        cleanProgressMessage = "\(app.name) kaldırılıyor..."
        
        Task {
            var freed: Int64 = 0
            for item in selectedJunks {
                cleanProgressCurrent += 1
                cleanProgressMessage = "\(item.name) temizleniyor..."
                
                let success = await uninstallerService.deleteJunk(item)
                if success {
                    freed += item.size
                    cleanedSize += item.size
                }
            }
            
            if freed > 0 {
                HistoryService.addRecord(
                    freedSize: freed,
                    categoryTypes: [.macos],
                    details: selectedJunks.map { "Uygulama Artığı (\(ByteFormatter.format($0.size))): \($0.path.path)" }
                )
                loadHistory()
            }
            
            installedApps.removeAll { $0.id == app.id }
            selectedAppForUninstall = nil
            appJunkItems = []
            
            appState = .cleaned(freed)
            cleanProgressMessage = "Uygulama başarıyla kaldırıldı! \(ByteFormatter.format(freed)) yer kazanıldı."
            
            try? await Task.sleep(for: .seconds(2))
            showCleaningProgress = false
            appState = .idle
        }
    }
}
