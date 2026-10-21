import Foundation

// MARK: - DotNet Kategorisi

struct DotNetCategory: CleanCategory {
    let type: CategoryType = .dotnet

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".nuget/packages"),
                name: "NuGet paketleri",
                description: "Global NuGet paket cache'i — restore ile yeniden indirilir",
                riskLevel: .medium,
                categoryType: .dotnet
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "bin",
                markerFile: "*.csproj",
                description: ".NET proje çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "obj",
                markerFile: "*.csproj",
                description: ".NET ara derleme dosyaları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "bin",
                markerFile: "*.fsproj",
                description: "F# proje çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "obj",
                markerFile: "*.fsproj",
                description: "F# ara derleme dosyaları",
                riskLevel: .low
            )
        ]
    }
}
