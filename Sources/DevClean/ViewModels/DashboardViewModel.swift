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
}
