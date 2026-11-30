import Foundation

// MARK: - Tarama Sonucu

struct ScanResult: Identifiable {
    let id = UUID()
    let categoryType: CategoryType
    var targets: [CleanTarget]
    var scannedTargets: [ScannedTarget]   // Proje taramasında bulunanlar
    var totalSize: Int64
    var scanDate: Date

    var formattedSize: String {
        ByteFormatter.format(totalSize)
    }

    var selectedSize: Int64 {
        let fixedSize = targets.filter { $0.isSelected && !$0.isManual }.reduce(0) { $0 + $1.size }
        let scannedSize = scannedTargets.filter(\.isSelected).reduce(0) { $0 + $1.size }
        return fixedSize + scannedSize
    }

    var hasContent: Bool {
        totalSize > 0
    }
}

// MARK: - Tarama İlerleme Durumu

enum ScanProgress {
    case started
    case scanningCategory(CategoryType)
    case scanningProjects            // Ev dizininde proje bazlı tarama
    case projectsDone
    case foundTarget(CleanTarget)
    case foundScannedTarget(ScannedTarget, CategoryType)
    case categoryDone(CategoryType, Int64)
    case completed([ScanResult])
    case error(String)
}

// MARK: - Temizleme İlerleme Durumu

enum CleanProgress {
    case started(totalItems: Int)
    case cleaning(path: String, current: Int, total: Int)
    case cleaned(path: String, freedSize: Int64)
    case error(path: String, message: String)
    case completed(totalFreed: Int64)
}

// MARK: - Uygulama Durumu

enum AppState: Equatable {
    case idle                    // Henüz tarama yapılmadı
    case scanning                // Tarama devam ediyor
    case scanned                 // Tarama tamamlandı
    case cleaning                // Temizleme devam ediyor
    case cleaned(Int64)          // Temizleme tamamlandı (kazanılan alan)
}
