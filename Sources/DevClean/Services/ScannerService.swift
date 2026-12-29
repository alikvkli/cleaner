import Foundation

// MARK: - Tarama Servisi

actor ScannerService {
    private let fileManager = FileManager.default
    private let maxDepth = 10  // Maksimum tarama derinliği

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
        let riskLevel: RiskLevel
    }

    /// Tüm kategorileri tara
    func scanAll(categories: [CleanCategory], progress: @escaping (ScanProgress) -> Void) async -> [ScanResult] {
        progress(.started)
        var resultsMap: [CategoryType: ScanResult] = [:]

        // 1. Sabit yolları tara
        for category in categories {
            // İptal edilen taramanın sonucu kullanılmaz; kalan kategoriler atlanır
            if Task.isCancelled { return [] }
            progress(.scanningCategory(category.type))

            var targets: [CleanTarget] = []
            var totalSize: Int64 = 0

            for var target in category.fixedTargets {
                target.exists = FileSizeService.exists(at: target.path) && !FileSizeService.isSymlink(target.path)
                if target.exists {
                    target.size = await FileSizeService.directorySize(at: target.path)
                }
                target.isSelected = target.defaultSelected
                totalSize += target.size
                targets.append(target)
                if target.exists && target.size > 0 {
                    progress(.foundTarget(target))
                }
            }

            for target in await DeepScanService.targets(for: category.type) {
                totalSize += target.size
                targets.append(target)
                progress(.foundTarget(target))
            }

            // Son kategori: önceki tüm satırların kapsamadığı alanı bulur; her öğe kendi kategorisine yazılır
            if category.type == .userData {
                let all = resultsMap.values.flatMap(\.targets) + targets
                let running = await DockerService.status() == .running
                for target in await UserChoiceScan.targets(covered: all, dockerRunning: running) {
                    let counted = target.isManual ? 0 : target.size // silinemeyen alan "temizlenebilir" sayılmaz
                    if target.categoryType == category.type || resultsMap[target.categoryType] == nil {
                        totalSize += counted
                        targets.append(target)
                    } else {
                        resultsMap[target.categoryType]?.targets.append(target)
                        resultsMap[target.categoryType]?.totalSize += counted
                    }
                }
            }

            resultsMap[category.type] = ScanResult(
                categoryType: category.type,
                targets: targets,
                scannedTargets: [],
                totalSize: totalSize,
                scanDate: Date()
            )
            // Sabit hedeflerin taraması bitti → ilerleme çubuğu kategori kategori dolsun
            progress(.categoryDone(category.type, totalSize))
        }

        // 2. Proje bazlı tek geçişli recursive tarama
        var rules: [PatternMatchRule] = []
        for category in categories {
            for pattern in category.scanPatterns {
                rules.append(PatternMatchRule(
                    categoryType: category.type,
                    directoryName: pattern.directoryName,
                    markerFile: pattern.markerFile,
                    riskLevel: pattern.riskLevel
                ))
            }
        }

        if !rules.isEmpty {
            progress(.scanningProjects)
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
            progress(.projectsDone)
        }

        // Kategorileri sıralı şekilde listeye çevir ve bitir
        var finalResults: [ScanResult] = []
        for category in categories {
            if let result = resultsMap[category.type] {
                finalResults.append(result)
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
        guard depth < maxDepth, !Task.isCancelled else { return }

        let contents: [URL]
        do {
            contents = try fileManager.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: []
            )
        } catch {
            return
        }

        for item in contents {
            if Task.isCancelled { return }
            guard let values = try? item.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }

            let name = item.lastPathComponent

            if name == "Library", depth == 0 { continue }

            // Eşleşen bir kural var mı kontrol et ("vendor/bundle" gibi iki parçalı adlar dahil)
            var parentURL = item.deletingLastPathComponent()
            var matchedRule: PatternMatchRule? = nil
            for rule in rules {
                let parts = rule.directoryName.split(separator: "/")
                guard let last = parts.last, name == last else { continue }
                var base = item
                for _ in parts { base.deleteLastPathComponent() }
                guard base.appendingPathComponent(rule.directoryName).path == item.path,
                      hasMarker(rule.markerFile, parent: base, item: item) else { continue }
                matchedRule = rule
                parentURL = base
                break
            }

            // Eşleşme bulunduysa boyutu hesapla ve listeye ekle
            if let rule = matchedRule {
                let size = await FileSizeService.directorySize(at: item)
                if size > 0 {
                    let parentName = parentURL.lastPathComponent
                    let lastUsed = detectProjectLastUsedDate(at: parentURL)
                    // Git'teki bir dizin kaynak kod olabilir: listelenir ama seçili gelmez
                    let tracked = name == "__pycache__" ? false : await isTrackedByGit(item)
                    let scanned = ScannedTarget(
                        path: item,
                        size: size,
                        parentProject: parentName,
                        patternName: rule.directoryName,
                        isSelected: !tracked && rule.riskLevel != .high, // yüksek riskli çıktılar elle seçilir
                        isTrackedByGit: tracked,
                        riskLevel: rule.riskLevel,
                        lastUsed: lastUsed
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
            if skipDirectories.contains(name) || packageExtensions.contains(item.pathExtension.lowercased()) {
                continue
            }
            // Ev dizinindeki gizli klasörler araçlara aittir; proje içindekilere girilir
            if depth == 0 && (name.hasPrefix(".") || name == "go") { continue }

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

    private let packageExtensions: Set<String> = ["app", "photoslibrary", "photolibrary", "framework", "xcarchive", "bundle"]

    /// Marker: "a|b|*.ext" → üst dizinde herhangi biri; "./x" → dizinin kendi içinde
    private func hasMarker(_ marker: String?, parent: URL, item: URL) -> Bool {
        guard let marker else { return true }
        return marker.split(separator: "|").contains { m in
            if m.hasPrefix("./") { return fileManager.fileExists(atPath: item.appendingPathComponent(String(m.dropFirst(2))).path) }
            if m.hasPrefix("*.") {
                let siblings = (try? fileManager.contentsOfDirectory(atPath: parent.path)) ?? []
                return siblings.contains { $0.lowercased().hasSuffix(m.dropFirst().lowercased()) }
            }
            return fileManager.fileExists(atPath: parent.appendingPathComponent(String(m)).path)
        }
    }

    private func isTrackedByGit(_ url: URL) async -> Bool {
        // Depo yoksa git çalıştırmaya gerek yok
        var dir = url.deletingLastPathComponent()
        while !fileManager.fileExists(atPath: dir.appendingPathComponent(".git").path) {
            if dir.path == "/" || dir.path == NSHomeDirectory() { return false }
            dir.deleteLastPathComponent()
        }
        let result = try? await ShellService.run("git", arguments: [
            "-c", "core.fsmonitor=false", "-C", url.deletingLastPathComponent().path, "ls-files", "--", url.lastPathComponent
        ], timeout: 20)
        // git yanıt veremezse güvenli tarafta kal
        guard let result, result.exitCode == 0 else { return true }
        return !result.output.isEmpty
    }

    /// Projedeki son geliştirici etkinliğini tespit et (Git, lock dosyaları, manifest dosyaları)
    private func detectProjectLastUsedDate(at projectURL: URL) -> Date? {
        let gitLog = projectURL.appendingPathComponent(".git/logs/HEAD")
        if let gitDate = (try? gitLog.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate {
            return gitDate
        }
        let gitIndex = projectURL.appendingPathComponent(".git/index")
        if let indexDate = (try? gitIndex.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate {
            return indexDate
        }

        let keyFiles = [
            "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb",
            "Cargo.lock", "pubspec.lock", "Podfile.lock", "Gemfile.lock",
            "composer.lock", "go.sum", "build.gradle", "Package.swift",
            "Packages/packages-lock.json", "ProjectSettings/ProjectVersion.txt"
        ]
        for file in keyFiles {
            let fileURL = projectURL.appendingPathComponent(file)
            if let date = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate {
                return date
            }
        }

        return (try? projectURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }
}
