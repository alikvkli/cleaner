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
    func scanAll(categories: [CleanCategory], protection: ProtectionList = .load(), progress: @escaping (ScanProgress) -> Void) async -> [ScanResult] {
        progress(.started)
        var resultsMap: [CategoryType: ScanResult] = [:]

        // 1. Sabit yolları tara
        for category in categories {
            // İptal edilen taramanın sonucu kullanılmaz; kalan kategoriler atlanır
            if Task.isCancelled { return [] }
            progress(.scanningCategory(category.type))

            var targets: [CleanTarget] = []
            var totalSize: Int64 = 0

            for var target in category.fixedTargets where !protection.blocks(target) {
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

            for target in await DeepScanService.targets(for: category.type) where !protection.blocks(target) {
                totalSize += target.size
                targets.append(target)
                progress(.foundTarget(target))
            }

            // Son kategori: önceki tüm satırların kapsamadığı alanı bulur; her öğe kendi kategorisine yazılır
            if category.type == .userData {
                let all = resultsMap.values.flatMap(\.targets) + targets
                let running = await DockerService.status() == .running
                for target in await UserChoiceScan.targets(covered: all, dockerRunning: running) where !protection.blocks(target) {
                    if target.categoryType == category.type || resultsMap[target.categoryType] == nil {
                        totalSize += target.size
                        targets.append(target)
                    } else {
                        resultsMap[target.categoryType]?.targets.append(target)
                        resultsMap[target.categoryType]?.totalSize += target.size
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
        let rules = Self.rules(categories)

        if !rules.isEmpty {
            progress(.scanningProjects)
            let home = fileManager.homeDirectoryForCurrentUser
            var scannedMap: [CategoryType: [ScannedTarget]] = [:]
            activities = [:]
            generatedNames = Self.generatedNames(rules)

            await scanDirectoryRecursively(
                home,
                depth: 0,
                rules: rules,
                protection: protection,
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

    // MARK: - Tek Proje

    /// Bir projenin güvenle yeniden üretilebilen klasörleri ve son kullanım tarihi
    func inspect(project root: URL, protection: ProtectionList) async -> (targets: [ScannedTarget], lastUsed: Date?) {
        let rules = Self.rules(CategoryRegistry.allCategories)
        activities = [:]
        generatedNames = Self.generatedNames(rules)
        var found: [CategoryType: [ScannedTarget]] = [:]
        await scanDirectoryRecursively(root, depth: 1, rules: rules, protection: protection, scannedMap: &found) { _ in }
        // İçteki ayrı depolar kendi projelerine aittir; __pycache__ çok sayıda ve küçüktür
        let targets = found.values.flatMap { $0 }.filter { !$0.needsReview && $0.projectRoot.path == root.path && $0.patternName != "__pycache__" }
        let activity = activities[root.path] ?? ProjectActivity.detect(root: root, ignored: generatedNames)
        return (targets, activity.lastUsed)
    }

    private static func rules(_ categories: [CleanCategory]) -> [PatternMatchRule] {
        categories.flatMap { category in
            category.scanPatterns.map {
                PatternMatchRule(categoryType: category.type, directoryName: $0.directoryName, markerFile: $0.markerFile, riskLevel: $0.riskLevel)
            }
        }
    }

    /// Genel adlı klasörlerde kaynak kod da olabilir; onlardaki yeni dosya da etkinlik sayılır
    private static func generatedNames(_ rules: [PatternMatchRule]) -> Set<String> {
        Set(rules.compactMap { $0.directoryName.split(separator: "/").last.map(String.init) }).subtracting(["bin", "build", "Build", "Builds"])
    }

    // MARK: - Tek Geçişli Recursive Tarama

    private func scanDirectoryRecursively(
        _ url: URL,
        depth: Int,
        rules: [PatternMatchRule],
        protection: ProtectionList,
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

        // Python ortamlarının (adı ne olursa olsun) ve conda kurulumlarının içi proje değildir
        if depth > 0, contents.contains(where: { ["pyvenv.cfg", "conda-meta"].contains($0.lastPathComponent) }) { return }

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
                if protection.blocks(item.path) { continue }
                let size = await FileSizeService.directorySize(at: item)
                if size > 0 {
                    let parentName = parentURL.lastPathComponent
                    let activity = activity(for: parentURL)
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
                        projectRoot: activity.root,
                        lastUsed: activity.lastUsed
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
                protection: protection,
                scannedMap: &scannedMap,
                progress: progress
            )
        }
    }

    // MARK: - Yardımcılar

    /// Aynı projenin birden çok klasörü olabilir; etkinlik proje başına bir kez hesaplanır
    private var activities: [String: ProjectActivity] = [:]
    private var generatedNames: Set<String> = []

    private func activity(for folder: URL) -> ProjectActivity {
        let root = ProjectActivity.root(for: folder, home: fileManager.homeDirectoryForCurrentUser)
        if let known = activities[root.path] { return known }
        let found = ProjectActivity.detect(root: root, ignored: generatedNames)
        activities[root.path] = found
        return found
    }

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
}
