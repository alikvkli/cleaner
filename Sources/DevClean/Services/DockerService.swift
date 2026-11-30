import AppKit

// MARK: - Docker Servisi

enum DockerStatus: Equatable {
    case notInstalled
    case stopped(diskImageSize: Int64)
    case running
}

enum DockerService {

    private static var diskImage: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw")
    }

    private static func isRunning() async -> Bool {
        (try? await ShellService.run("docker", arguments: ["info", "--format", "{{.ServerVersion}}"], timeout: 15))?.exitCode == 0
    }

    static func status() async -> DockerStatus {
        if await isRunning() { return .running }
        let size = FileSizeService.size(at: diskImage)
        let hasApp = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.docker.docker") != nil
        return hasApp || size > 0 ? .stopped(diskImageSize: size) : .notInstalled
    }

    /// Docker Desktop'ı arka planda açar ve hazır olmasını bekler (en fazla 2 dakika).
    static func start() async -> Bool {
        guard (try? await ShellService.runChecked("open", ["-g", "-b", "com.docker.docker"])) != nil else { return false }
        for _ in 0..<60 {
            try? await Task.sleep(for: .seconds(2))
            if await isRunning() { return true }
        }
        return false
    }

    /// Kullanılmayan her image / volume / container ayrı satır olarak döner.
    static func targets() async -> [CleanTarget] {
        guard let df = await ShellService.json("docker", ["system", "df", "-v", "--format", "{{json .}}"]) else { return [] }
        var targets: [CleanTarget] = []

        func rows(_ key: String) -> [[String: Any]] { df[key] as? [[String: Any]] ?? [] }
        func str(_ row: [String: Any], _ key: String) -> String {
            row[key].map { "\($0)" } ?? ""
        }
        func add(_ name: String, _ detail: String, _ risk: RiskLevel, _ size: Int64, _ action: CleanAction, preselect: Bool = true) {
            guard size > 0 else { return }
            targets.append(CleanTarget(
                path: URL(fileURLWithPath: "/docker").appendingPathComponent(name),
                name: name, description: detail, riskLevel: risk, categoryType: .docker,
                size: size, isSelected: preselect && risk != .high, exists: true, action: action
            ))
        }

        // Durmuş container'lar: içlerindeki yazılabilir katman geri getirilemez → yüksek risk
        for c in rows("Containers") where ["exited", "created", "dead"].contains(str(c, "State").lowercased()) {
            add("Container: \(str(c, "Names"))", "Durmuş container • \(str(c, "Image")) • \(str(c, "Status"))", .high,
                max(parseSize(str(c, "Size")), 1), .dockerContainer(str(c, "ID")))
        }

        // Aynı ID birden çok etiketle listelenir; tek satırda birleştirilir
        let unused = Dictionary(grouping: rows("Images").filter { str($0, "Containers") == "0" }) { str($0, "ID") }
        for (id, group) in unused {
            let tags = group.filter { str($0, "Repository") != "<none>" && str($0, "Tag") != "<none>" }
                .map { "\(str($0, "Repository")):\(str($0, "Tag"))" }
            let unique = parseSize(str(group[0], "UniqueSize"))
            let full = parseSize(str(group[0], "Size"))
            add("Image: \(tags.first ?? String(id.replacingOccurrences(of: "sha256:", with: "").prefix(12)))",
                (tags.isEmpty ? "Etiketsiz (dangling) image" : "Hiçbir container kullanmıyor")
                    + " • toplam \(ByteFormatter.format(full)), paylaşılmayan kısmı silinince boşalır. Yerelde derlendiyse yeniden build gerekir",
                .medium, max(unique, 1), .dockerImage(refs: tags.isEmpty ? [id] : tags), preselect: tags.isEmpty)
        }

        for v in rows("Volumes") where str(v, "Links") == "0" {
            add("Volume: \(str(v, "Name"))", "Hiçbir container'a bağlı değil — veritabanı verisi içerebilir!", .high,
                max(parseSize(str(v, "Size")), 1), .dockerVolume(str(v, "Name")))
        }

        let cache = rows("BuildCache").filter { str($0, "InUse") != "true" && str($0, "Shared") != "true" }
            .reduce(Int64(0)) { $0 + parseSize(str($1, "Size")) }
        add("Build cache", "docker build katmanları — bir sonraki derlemede yeniden oluşur", .low, cache, .dockerBuildCache)

        return targets.sorted { $0.size > $1.size }
    }

    /// Docker birimleri ondalıktır: 1 kB = 1000 B. "12B (virtual 80MB)" → 12
    static func parseSize(_ text: String) -> Int64 {
        let first = text.trimmingCharacters(in: .whitespaces).components(separatedBy: .whitespaces).first ?? ""
        let units: [(String, Double)] = [("TB", 1e12), ("GB", 1e9), ("MB", 1e6), ("KB", 1e3), ("B", 1)]
        for (unit, factor) in units where first.uppercased().hasSuffix(unit) {
            return Int64((Double(first.dropLast(unit.count)) ?? 0) * factor)
        }
        return 0
    }
}
