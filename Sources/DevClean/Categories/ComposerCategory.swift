import Foundation

// MARK: - Composer / PHP Kategorisi

struct ComposerCategory: CleanCategory {
    let type: CategoryType = .composer

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".composer/cache"),
                name: "Composer cache",
                description: "Composer paket indirme cache'i",
                riskLevel: .low,
                categoryType: .composer
            ),
            CleanTarget(
                path: home.appendingPathComponent(".cache/composer"),
                name: "Composer XDG cache",
                description: "Composer alternatif cache dizini",
                riskLevel: .low,
                categoryType: .composer
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "vendor",
                markerFile: "composer.json",
                description: "Composer bağımlılık dizinleri",
                riskLevel: .low
            )
        ]
    }
}
