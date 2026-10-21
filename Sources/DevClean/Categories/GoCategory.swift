import Foundation

// MARK: - Go Kategorisi

struct GoCategory: CleanCategory {
    let type: CategoryType = .go

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("go/pkg/mod"),
                name: "Go modül cache",
                description: "İndirilen Go modülleri — yeniden indirilir",
                riskLevel: .medium,
                categoryType: .go
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/go-build"),
                name: "Go build cache",
                description: "Go derleme önbelleği",
                riskLevel: .low,
                categoryType: .go
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [

        ]
    }
}
