import Foundation

// MARK: - Unutulmuş Proje
// Altı aydır dokunulmamış bir projenin yeniden üretilebilir klasörleri. Gözden geçirilmesi gerekenler dahil edilmez.

struct StaleProject: Identifiable {
    let root: URL
    let targets: [ScannedTarget]

    var id: String { root.path }
    var name: String { root.lastPathComponent }
    var size: Int64 { targets.reduce(0) { $0 + $1.size } }
    var isSelected: Bool { targets.allSatisfy(\.isSelected) }

    /// "8 ay önce kullanıldı · node_modules, .next"
    var detail: String {
        let folders = Set(targets.map(\.patternName)).sorted().joined(separator: ", ")
        return [targets.first?.lastUsedDescription, folders].compactMap { $0 }.joined(separator: " · ")
    }

    static func all(in results: [ScanResult]) -> [StaleProject] {
        Dictionary(grouping: results.flatMap(\.scannedTargets).filter(\.isStaleLeftover), by: \.projectRoot)
            .map { StaleProject(root: $0.key, targets: $0.value) }
            .sorted { $0.size > $1.size }
    }
}

// MARK: - Temizlik Kapsamı

/// Onay ekranı ve temizlik aynı kapsamı kullanır; ekranda görünmeyen bir şey silinmez
enum CleanScope: Equatable {
    case everything
    case category(CategoryType)
    case staleProjects

    func apply(to results: [ScanResult]) -> [ScanResult] {
        switch self {
        case .everything: return results
        case .category(let type): return results.filter { $0.categoryType == type }
        case .staleProjects:
            return results.compactMap { result in
                var result = result
                result.targets = []
                result.scannedTargets.removeAll { !$0.isStaleLeftover }
                return result.scannedTargets.isEmpty ? nil : result
            }
        }
    }
}
