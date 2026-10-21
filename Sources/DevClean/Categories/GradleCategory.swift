import Foundation

// MARK: - Gradle / Java / Kotlin Kategorisi

struct GradleCategory: CleanCategory {
    let type: CategoryType = .gradle

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".gradle/caches"),
                name: "Gradle caches",
                description: "Gradle bağımlılık ve build cache'i — yeniden indirilebilir",
                riskLevel: .medium,
                categoryType: .gradle
            ),
            CleanTarget(
                path: home.appendingPathComponent(".gradle/wrapper/dists"),
                name: "Gradle wrapper dağıtımları",
                description: "İndirilen Gradle wrapper sürümleri",
                riskLevel: .low,
                categoryType: .gradle
            ),
            CleanTarget(
                path: home.appendingPathComponent(".m2/repository"),
                name: "Maven repository",
                description: "Maven yerel bağımlılık deposu",
                riskLevel: .medium,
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
                markerFile: "build.gradle",
                description: "Proje düzeyinde Gradle cache",
                riskLevel: .low
            )
        ]
    }
}
