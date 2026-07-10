import Foundation

// MARK: - Ruby Kategorisi

struct RubyCategory: CleanCategory {
    let type: CategoryType = .ruby

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".gem"),
                name: "Gem cache",
                description: "Ruby gem global cache dizini",
                riskLevel: .medium,
                categoryType: .ruby
            ),
            CleanTarget(
                path: home.appendingPathComponent(".bundle/cache"),
                name: "Bundler cache",
                description: "Bundler paket indirme cache'i",
                riskLevel: .low,
                categoryType: .ruby
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "vendor/bundle",
                markerFile: "Gemfile",
                description: "Proje bazlı Ruby bağımlılık dizinleri",
                riskLevel: .low
            )
        ]
    }
}
