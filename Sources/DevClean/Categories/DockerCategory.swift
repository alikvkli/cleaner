import Foundation

// MARK: - Docker Kategorisi
// Hedefler dosya sisteminden değil, DockerService üzerinden (docker system df -v) gelir.

struct DockerCategory: CleanCategory {
    let type: CategoryType = .docker
    var fixedTargets: [CleanTarget] { [] }
    var scanPatterns: [ScanPattern] { [] }
}
