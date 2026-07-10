import Foundation

// MARK: - Docker Kategorisi
// Docker, dosya sistemi yerine shell komutları ile temizlenir.

struct DockerCategory: CleanCategory {
    let type: CategoryType = .docker

    // Docker boyut bilgisi `docker system df` ile alınır
    var fixedTargets: [CleanTarget] {
        [
            CleanTarget(
                path: URL(fileURLWithPath: "/var/run/docker.sock"),
                name: "Docker images",
                description: "Kullanılmayan Docker image'lar",
                riskLevel: .medium,
                categoryType: .docker
            ),
            CleanTarget(
                path: URL(fileURLWithPath: "/var/run/docker.sock"),
                name: "Docker build cache",
                description: "Docker build katman cache'i",
                riskLevel: .medium,
                categoryType: .docker
            ),
            CleanTarget(
                path: URL(fileURLWithPath: "/var/run/docker.sock"),
                name: "Docker containers",
                description: "Durmuş Docker container'lar",
                riskLevel: .medium,
                categoryType: .docker
            ),
            CleanTarget(
                path: URL(fileURLWithPath: "/var/run/docker.sock"),
                name: "Docker volumes",
                description: "Kullanılmayan Docker volume'lar — veri kaybı riski!",
                riskLevel: .high,
                categoryType: .docker
            )
        ]
    }

    // Docker proje taraması yok, komut bazlı
    var scanPatterns: [ScanPattern] { [] }

    /// Docker'ın kurulu ve çalışır durumda olup olmadığını kontrol et
    static func isDockerAvailable() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["docker", "info"]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}
