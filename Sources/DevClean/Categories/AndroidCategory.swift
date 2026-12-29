import Foundation

// MARK: - Android Kategorisi
// SDK, emülatör imajları ve sanal cihazlar derin taramayla tek tek bulunur (DeepScanService.android).

struct AndroidCategory: CleanCategory {
    let type: CategoryType = .android
    var fixedTargets: [CleanTarget] { [] }
    var scanPatterns: [ScanPattern] { [] }
}
