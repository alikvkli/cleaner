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
            let categories = CategoryRegistry.allCategories
            let results = await scanner.scanAll(categories: categories) { [weak self] progress in
                Task { @MainActor in
                    self?.handleScanProgress(progress)
                }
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

        Task {
            let freed = await cleaner.clean(results: scanResults) { [weak self] progress in
                Task { @MainActor in
                    self?.handleCleanProgress(progress)
                }
            }

            self.appState = .cleaned(freed)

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

    func selectAll(in categoryType: CategoryType) {
        guard let index = scanResults.firstIndex(where: { $0.categoryType == categoryType }) else { return }
        for i in scanResults[index].targets.indices {
            if scanResults[index].targets[i].riskLevel != .high {
                scanResults[index].targets[i].isSelected = true
            }
        }
    }

    func deselectAll(in categoryType: CategoryType) {
        guard let index = scanResults.firstIndex(where: { $0.categoryType == categoryType }) else { return }
        for i in scanResults[index].targets.indices {
            scanResults[index].targets[i].isSelected = false
        }
    }
}
