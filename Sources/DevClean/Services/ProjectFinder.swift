import Foundation

// MARK: - Proje Bulucu
// Git deposu veya proje dosyası bulunan en üst klasör bir projedir. Üretilen klasörlere girilmez.

enum ProjectFinder {
    private static let maxDepth = 8
    private static let skipped: Set<String> = [
        "node_modules", "Pods", "vendor", "DerivedData", "build", "target", "Library", "Applications", "Pictures", "Music", "Movies"
    ]

    /// - Parameter includingSelf: Klasörün kendisi de proje olabilir
    static func roots(in folder: URL, includingSelf: Bool = false) -> [URL] {
        var result: [URL] = []
        visit(folder.standardizedFileURL, depth: 0, canBeProject: includingSelf, insideProject: false, &result)
        return result
    }

    private static func visit(_ url: URL, depth: Int, canBeProject: Bool, insideProject: Bool, _ result: inout [URL]) {
        guard depth <= maxDepth, !Task.isCancelled,
              let items = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return }
        let names = Set(items.map(\.lastPathComponent))
        var insideProject = insideProject
        if canBeProject {
            // Alt modüller deponun parçasıdır; içine girilmez
            if names.contains(".git") { result.append(url); return }
            if !insideProject, !names.isDisjoint(with: ProjectActivity.manifests) {
                result.append(url)
                insideProject = true // yalnızca içindeki ayrı Git depoları aranır
            }
        }
        for item in items.sorted(by: { $0.path < $1.path }) {
            let name = item.lastPathComponent
            guard !name.hasPrefix("."), !skipped.contains(name), !(depth == 0 && !canBeProject && name == "go"),
                  !DiskTreeBuilder.packages.contains(item.pathExtension.lowercased()),
                  let v = try? item.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  v.isDirectory == true, v.isSymbolicLink != true else { continue }
            visit(item, depth: depth + 1, canBeProject: true, insideProject: insideProject, &result)
        }
    }
}
