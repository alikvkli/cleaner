import Foundation

// MARK: - Gradle / Java / Kotlin Kategorisi

struct GradleCategory: CleanCategory {
    let type: CategoryType = .gradle

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".m2/repository"),
                name: "Maven repository",
                description: "Maven yerel bağımlılık deposu",
                riskLevel: .medium,
                categoryType: .gradle
            ),
            CleanTarget(
                path: home.appendingPathComponent(".android/avd"),
                name: "Android AVD'ler",
                description: "Android emülatör sanal cihazları — yeniden oluşturulması gerekir!",
                riskLevel: .high,
                categoryType: .gradle
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "build",
                markerFile: "build.gradle",
                description: "Gradle proje build çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "build",
                markerFile: "build.gradle.kts",
                description: "Gradle Kotlin DSL proje build çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "target",
                markerFile: "pom.xml",
                description: "Maven proje derleme çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".gradle",
                markerFile: "build.gradle|build.gradle.kts|settings.gradle|settings.gradle.kts",
                description: "Proje düzeyinde Gradle cache",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".cxx",
                markerFile: "build.gradle|build.gradle.kts",
                description: "Android native derleme çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".kotlin",
                markerFile: "build.gradle|build.gradle.kts",
                description: "Kotlin derleyici oturumları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "build",
                markerFile: "settings.gradle|settings.gradle.kts",
                description: "Gradle kök build çıktıları",
                riskLevel: .low
            )
        ]
    }
}
