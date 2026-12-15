import Foundation

// MARK: - Unity Kategorisi
// Unity projesi kökünde ProjectSettings/ProjectVersion.txt bulunur; proje taraması bunu işaret olarak kullanır.
// Kullanıcı log'ları (~/Library/Logs/Unity) macOS Sistem kategorisindeki "Kullanıcı log'ları" altında sayılır.

struct UnityCategory: CleanCategory {
    let type: CategoryType = .unity

    private static let projectMarker = "ProjectSettings/ProjectVersion.txt"

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/Unity"),
                name: "Unity paket önbelleği (UPM)",
                description: "Package Manager'ın global paket önbelleği — gerektiğinde yeniden indirilir",
                riskLevel: .medium,
                categoryType: .unity
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/com.unity3d.UnityEditor"),
                name: "Unity Editor önbelleği",
                description: "Bee derleme ve GI (ışık) önbelleği — yeniden oluşur",
                riskLevel: .low,
                categoryType: .unity
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/com.unity3d.unityhub"),
                name: "Unity Hub önbelleği",
                description: "Unity Hub uygulama önbelleği",
                riskLevel: .low,
                categoryType: .unity
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Application Support/UnityHub/downloads"),
                name: "Unity Hub indirmeleri",
                description: "Editor ve modül kurulum paketleri (.pkg) — kurulumdan sonra gerekmez",
                riskLevel: .low,
                categoryType: .unity
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Unity/Asset Store-5.x"),
                name: "Asset Store indirmeleri",
                description: "İndirilmiş Asset Store paketleri — Package Manager'dan yeniden indirilir",
                riskLevel: .medium,
                categoryType: .unity
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "Library",
                markerFile: Self.projectMarker,
                description: "Unity proje Library dizini — açılışta yeniden içe aktarılır (uzun sürebilir)",
                riskLevel: .medium
            ),
            ScanPattern(
                directoryName: "Temp",
                markerFile: Self.projectMarker,
                description: "Unity geçici dosyaları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "Logs",
                markerFile: Self.projectMarker,
                description: "Unity proje log'ları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "obj",
                markerFile: Self.projectMarker,
                description: "Unity/IDE ara derleme dosyaları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "Builds",
                markerFile: Self.projectMarker,
                description: "Unity build çıktıları",
                riskLevel: .high
            ),
            ScanPattern(
                directoryName: "Build",
                markerFile: Self.projectMarker,
                description: "Unity build çıktıları",
                riskLevel: .high
            )
        ]
    }
}
