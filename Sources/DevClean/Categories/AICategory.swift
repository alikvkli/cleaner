import Foundation

// MARK: - Yapay Zekâ Kategorisi
// İndirilmiş modeller ve ajan geçmişleri; hiçbiri seçili gelmez (DeepScanService.ai).

struct AICategory: CleanCategory {
    let type: CategoryType = .ai
    var fixedTargets: [CleanTarget] { [] }
    var scanPatterns: [ScanPattern] { [] }
}
