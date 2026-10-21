import Foundation

// MARK: - Rust Kategorisi

struct RustCategory: CleanCategory {
    let type: CategoryType = .rust

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".cargo/registry"),
                name: "Cargo registry",
                description: "Cargo paket indirmeleri ve kaynakları — gerektiğinde yeniden indirilir",
                riskLevel: .medium,
                categoryType: .rust
            ),
            CleanTarget(
                path: home.appendingPathComponent(".cargo/git"),
                name: "Cargo git cache",
                description: "Git bağımlılıklarının yerel kopyaları — yeniden indirilir",
                riskLevel: .medium,
                categoryType: .rust
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "target",
                markerFile: "Cargo.toml",
                description: "Rust proje derleme çıktıları",
                riskLevel: .low
            )
        ]
    }
}
