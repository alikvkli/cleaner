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
        "Applications",
        "Pictures",      // Albüm ve fotoğrafların taranmaması için ek güvenlik
        "Photos"
    ]

    struct PatternMatchRule {
        let categoryType: CategoryType
        let directoryName: String
        let markerFile: String?
    }

    /// Tüm kategorileri tara
    func scanAll(categories: [CleanCategory], progress: @escaping (ScanProgress) -> Void) async -> [ScanResult] {
        progress(.started)
        var resultsMap: [CategoryType: ScanResult] = [:]

        // 1. Sabit yolları tara
        for category in categories {
            progress(.scanningCategory(category.type))

            var targets: [CleanTarget] = []
            var totalSize: Int64 = 0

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

            resultsMap[category.type] = ScanResult(
                categoryType: category.type,
                targets: targets,
                scannedTargets: [],
                totalSize: totalSize,
                scanDate: Date()
            )
        }

        // 2. Proje bazlı tek geçişli recursive tarama
        var rules: [PatternMatchRule] = []
        for category in categories {
            for pattern in category.scanPatterns {
                rules.append(PatternMatchRule(
                    categoryType: category.type,
                    directoryName: pattern.directoryName,
                    markerFile: pattern.markerFile
                ))
            }
        }

        if !rules.isEmpty {
            progress(.scanningCategory(.node)) // Genel tarama durumu
            let home = fileManager.homeDirectoryForCurrentUser
            var scannedMap: [CategoryType: [ScannedTarget]] = [:]

            await scanDirectoryRecursively(
                home,
                depth: 0,
                rules: rules,
                scannedMap: &scannedMap,
                progress: progress
            )

            // Taranan hedefleri ana sonuç haritasıyla birleştir
            for (categoryType, scannedTargets) in scannedMap {
                if var result = resultsMap[categoryType] {
                    result.scannedTargets = scannedTargets
                    let scannedSize = scannedTargets.reduce(0) { $0 + $1.size }
                    result.totalSize += scannedSize
                    resultsMap[categoryType] = result
                }
            }
        }

        // Kategorileri sıralı şekilde listeye çevir ve bitir
        var finalResults: [ScanResult] = []
        for category in categories {
            if let result = resultsMap[category.type] {
                finalResults.append(result)
                progress(.categoryDone(category.type, result.totalSize))
            }
        }

        progress(.completed(finalResults))
        return finalResults
    }

    // MARK: - Tek Geçişli Recursive Tarama

    private func scanDirectoryRecursively(
        _ url: URL,
        depth: Int,
        rules: [PatternMatchRule],
        scannedMap: inout [CategoryType: [ScannedTarget]],
        progress: (ScanProgress) -> Void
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

            // Eşleşen bir kural var mı kontrol et
            var matchedRule: PatternMatchRule? = nil
            for rule in rules {
                if name == rule.directoryName {
                    if let marker = rule.markerFile {
                        let markerPath = item.deletingLastPathComponent().appendingPathComponent(marker)
                        if fileManager.fileExists(atPath: markerPath.path) {
                            matchedRule = rule
                            break
                        }
                    } else {
                        matchedRule = rule
                        break
                    }
                }
            }

            // Eşleşme bulunduysa boyutu hesapla ve listeye ekle
            if let rule = matchedRule {
                let size = await FileSizeService.directorySize(at: item)
                if size > 0 {
                    let parentName = item.deletingLastPathComponent().lastPathComponent
                    let scanned = ScannedTarget(
                        path: item,
                        size: size,
                        parentProject: parentName,
                        patternName: rule.directoryName
                    )

                    var list = scannedMap[rule.categoryType] ?? []
                    list.append(scanned)
                    scannedMap[rule.categoryType] = list

                    progress(.foundScannedTarget(scanned, rule.categoryType))
                }
                // Bulunan hedef klasörün altına inmiyoruz (hız optimizasyonu)
                continue
            }

            // Atlanacak dizinleri kontrol et
            if skipDirectories.contains(name) {
                continue
            }

            // Alt dizinlere devam et
            await scanDirectoryRecursively(
                item,
                depth: depth + 1,
                rules: rules,
                scannedMap: &scannedMap,
                progress: progress
            )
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
