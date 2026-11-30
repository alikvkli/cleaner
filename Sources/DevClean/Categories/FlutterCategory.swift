import Foundation

// MARK: - Flutter / Dart Kategorisi

struct FlutterCategory: CleanCategory {
    let type: CategoryType = .flutter

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".pub-cache/hosted"),
                name: "Pub cache",
                description: "Dart/Flutter pub paket cache'i",
                riskLevel: .low,
                categoryType: .flutter
            ),
            CleanTarget(
                path: home.appendingPathComponent(".pub-cache/git"),
                name: "Pub git cache",
                description: "Dart/Flutter pub paket cache'i",
                riskLevel: .low,
                categoryType: .flutter
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/flutter"),
                name: "Flutter SDK cache",
                description: "Flutter SDK indirme cache'i",
                riskLevel: .low,
                categoryType: .flutter
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "build",
                markerFile: "pubspec.yaml",
                description: "Flutter/Dart proje build dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".dart_tool",
                markerFile: "pubspec.yaml",
                description: "Dart araç cache dizinleri",
                riskLevel: .low
            )
        ]
    }
}
