import Foundation

// MARK: - Tarama Servisi

actor ScannerService {
    private let fileManager = FileManager.default
    private let maxDepth = 6  // Maksimum tarama derinliği

    // İç içe node_modules, .git vb. atlanacak dizinler
    private let skipDirectories: Set<String> = [
        ".git", ".svn", ".hg",
        "node_modules",  // Zaten bulduğumuzda alt node_modules'a bakmayız
        ".Trash",
        "Library",       // Home'dan Library taramıyoruz (sabit hedefler var)
        "Applications"
    ]

    /// Tüm kategorileri tara
    func scanAll(categories: [CleanCategory], progress: @escaping (ScanProgress) -> Void) async -> [ScanResult] {
        progress(.started)
        var results: [ScanResult] = []

        for category in categories {
            progress(.scanningCategory(category.type))

            var targets: [CleanTarget] = []
            var scannedTargets: [ScannedTarget] = []
            var totalSize: Int64 = 0

            // 1. Sabit yolları tara
            for var target in category.fixedTargets {
                // Docker hedefleri özel işlenir
                if category.type == .docker {
                    let dockerSizes = await ShellService.dockerSystemDf()
                    target.exists = !dockerSizes.isEmpty
                    target.size = dockerSizes[dockerKeyForTarget(target.name)] ?? 0
                    target.isSelected = target.defaultSelected
                } else {
                    target.exists = FileSizeService.exists(at: target.path)
                    if target.exists {
                        target.size = await FileSizeService.directorySize(at: target.path)
                    }
                    target.isSelected = target.defaultSelected
                }
                totalSize += target.size
                targets.append(target)
                if target.exists && target.size > 0 {
                    progress(.foundTarget(target))
                }
            }

            // 2. Proje bazlı tarama
            if !category.scanPatterns.isEmpty {
                let home = fileManager.homeDirectoryForCurrentUser
                for pattern in category.scanPatterns {
                    let found = await scanForPattern(pattern, in: home, categoryType: category.type)
                    for item in found {
                        totalSize += item.size
                        scannedTargets.append(item)
                        progress(.foundScannedTarget(item, category.type))
                    }
                }
            }

            let result = ScanResult(
                categoryType: category.type,
                targets: targets,
                scannedTargets: scannedTargets,
                totalSize: totalSize,
                scanDate: Date()
            )
            results.append(result)
            progress(.categoryDone(category.type, totalSize))
        }

        progress(.completed(results))
        return results
    }

    // MARK: - Proje Tarama

    private func scanForPattern(_ pattern: ScanPattern, in rootURL: URL, categoryType: CategoryType) async -> [ScannedTarget] {
        var found: [ScannedTarget] = []

        await scanDirectory(
            rootURL,
            depth: 0,
            pattern: pattern,
            categoryType: categoryType,
            found: &found
        )

        return found
    }

    private func scanDirectory(
        _ url: URL,
        depth: Int,
        pattern: ScanPattern,
        categoryType: CategoryType,
        found: inout [ScannedTarget]
    ) async {
        guard depth < maxDepth else { return }

        let contents: [URL]
        do {
            contents = try fileManager.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        } catch {
            return
        }

        for item in contents {
            guard let values = try? item.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }

            let name = item.lastPathComponent

            // Atlanacak dizinleri kontrol et
            if skipDirectories.contains(name) && name != pattern.directoryName {
                continue
            }

            // Pattern eşleşmesi
            if name == pattern.directoryName {
                // Marker dosya kontrolü
                if let marker = pattern.markerFile {
                    let markerPath = item.deletingLastPathComponent().appendingPathComponent(marker)
                    guard fileManager.fileExists(atPath: markerPath.path) else { continue }
                }

                let size = await FileSizeService.directorySize(at: item)
                if size > 0 {
                    let parentName = item.deletingLastPathComponent().lastPathComponent
                    found.append(ScannedTarget(
                        path: item,
                        size: size,
                        parentProject: parentName,
                        patternName: pattern.directoryName
                    ))
                }
                // Bu dizinin altına inmemize gerek yok
                continue
            }

            // Alt dizinlere devam et
            await scanDirectory(item, depth: depth + 1, pattern: pattern, categoryType: categoryType, found: &found)
        }
    }

    // MARK: - Yardımcılar

    private func dockerKeyForTarget(_ name: String) -> String {
        if name.contains("image") { return "Images" }
        if name.contains("build") { return "Build Cache" }
        if name.contains("container") { return "Containers" }
        if name.contains("volume") { return "Local Volumes" }
        return ""
    }
}
