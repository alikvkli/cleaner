import Foundation

// MARK: - Terminal Komutu
// `devclean scan`, `devclean projects`, `devclean ports`. Yalnızca okur; terminalden hiçbir şey silinmez.

enum CommandLineTool {
    static let flag = "--cli"

    enum Command: Equatable {
        case scan, projects, ports, help
        case unknown(String)
    }

    static func parse(_ arguments: [String]) -> (command: Command, json: Bool) {
        let words = arguments.filter { !$0.hasPrefix("-") }, options = arguments.filter { $0.hasPrefix("-") }
        if options.contains(where: { ["-h", "--help"].contains($0) }) || arguments.isEmpty { return (.help, false) }
        if let bad = options.first(where: { $0 != "--json" }) { return (.unknown(bad), false) }
        let json = options.contains("--json")
        guard words.count <= 1 else { return (.unknown(words[1]), json) }
        switch words.first {
        case "scan": return (.scan, json)
        case "projects": return (.projects, json)
        case "ports": return (.ports, json)
        case "help": return (.help, json)
        case nil: return (.help, json)
        case let other?: return (.unknown(other), json)
        }
    }

    static let help = """
    Kullanım: devclean <komut> [--json]

      scan       Temizlenebilecekleri listeler
      projects   Projeleri ve gönderilmemiş kodu gösterir
      ports      Dinleyen süreçleri gösterir

    Hiçbir komut dosya silmez veya süreç kapatmaz.
    Bazı klasörler için Terminal'e Tam Disk Erişimi vermen gerekebilir.
    """

    /// - Returns: Çıkış kodu
    static func run(_ arguments: [String]) async -> Int32 {
        let (command, json) = parse(arguments)
        switch command {
        case .help:
            print(help)
        case .unknown(let word):
            printError("Bilinmeyen seçenek: \(word)\n\n\(help)")
            return 64
        case .scan:
            await scan(json: json)
        case .projects:
            let projects = await ProjectsModel.scan(protection: .load()) { _, _, _ in } ?? []
            if json {
                printJSON(projects.map {
                    ProjectOutput(path: $0.root.path, isPushed: $0.git.isPushed, warnings: $0.git.warnings, reclaimableBytes: $0.size, lastUsed: $0.lastUsed, isAsleep: $0.isAsleep)
                })
            } else {
                for p in projects.sorted(by: { !$0.git.isPushed && $1.git.isPushed }) {
                    print("\(p.git.isPushed ? "✓" : "!") \(p.root.path)  \(ByteFormatter.format(p.size))\(p.isAsleep ? "  uykuda" : "")")
                    p.git.warnings.forEach { print("    \($0)") }
                }
            }
        case .ports:
            guard let processes = await PortService.list() else { printError("Portlar okunamadı"); return 1 }
            if json {
                printJSON(processes.map {
                    PortOutput(pid: $0.pid, ports: $0.ports, name: $0.name, folder: $0.folder, memoryBytes: $0.memory, isDevServer: $0.isDevServer, isOpenToNetwork: $0.isOpenToNetwork)
                })
            } else {
                for p in processes { print("\(p.title)\t\(p.name)\t\(p.pid)\t\(p.uptimeDescription)\t\(p.folder ?? "")") }
            }
        }
        return 0
    }

    // MARK: Çıktı

    private struct ScanOutput: Encodable {
        struct Item: Encodable { let name: String; let path: String; let bytes: Int64; let isSelected: Bool }
        struct Category: Encodable { let name: String; let bytes: Int64; let items: [Item] }
        let totalBytes: Int64
        let selectedBytes: Int64
        let categories: [Category]
    }
    private struct ProjectOutput: Encodable {
        let path: String; let isPushed: Bool; let warnings: [String]; let reclaimableBytes: Int64; let lastUsed: Date?; let isAsleep: Bool
    }
    private struct PortOutput: Encodable {
        let pid: Int32; let ports: [Int]; let name: String; let folder: String?; let memoryBytes: Int64; let isDevServer: Bool; let isOpenToNetwork: Bool
    }

    private static func printJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(value) { print(String(decoding: data, as: UTF8.self)) }
    }

    private static func printError(_ text: String) { FileHandle.standardError.write(Data((text + "\n").utf8)) }

    static func scan(json: Bool) async {
        let results = await ScannerService().scanAll(categories: CategoryRegistry.allCategories) { _ in }
        if json {
            printJSON(ScanOutput(
                totalBytes: results.reduce(0) { $0 + $1.totalSize }, selectedBytes: results.reduce(0) { $0 + $1.selectedSize },
                categories: results.filter(\.hasContent).map { r in
                    .init(name: r.categoryType.displayName, bytes: r.totalSize, items:
                        r.targets.filter { $0.size > 0 }.map { .init(name: $0.name, path: $0.path.path, bytes: $0.size, isSelected: $0.isSelected) }
                        + r.scannedTargets.map { .init(name: $0.displayName, path: $0.path.path, bytes: $0.size, isSelected: $0.isSelected) })
                }
            ))
            return
        }
        for r in results where r.hasContent {
            print("\n\(r.categoryType.displayName): \(r.formattedSize) (seçili \(ByteFormatter.format(r.selectedSize)))")
            let rows = r.targets.filter { $0.size > 0 }.map { ($0.size, $0.isSelected, $0.name, $0.path.path, CleanPolicy.allows($0)) }
                + r.scannedTargets.map { ($0.size, $0.isSelected, $0.displayName, $0.path.path, CleanPolicy.allowsProject($0.path)) }
            for row in rows.sorted(by: { $0.0 > $1.0 }) {
                print("  [\(row.1 ? "x" : " ")] \(ByteFormatter.format(row.0))\t\(row.2)\t\(row.3)\(row.4 ? "" : "  !! silme politikası engelliyor")")
            }
        }
        print("\nToplam: \(ByteFormatter.format(results.reduce(0) { $0 + $1.totalSize })), seçili: \(ByteFormatter.format(results.reduce(0) { $0 + $1.selectedSize }))")
        print("Docker: \(await DockerService.status()), Tam Disk Erişimi: \(FileSizeService.hasFullDiskAccess())")
    }

    // MARK: Kurulum

    private static let marker = "# DevClean tarafından oluşturuldu"

    static func wrapper(executable: String) -> String {
        "#!/bin/sh\n\(marker)\nexec \(WakePlan.quote(executable)) \(flag) \"$@\"\n"
    }

    /// Yönetici parolası istemeden yazılabilen ve PATH'te olan ilk klasöre kurar
    /// - Returns: Kullanıcıya gösterilecek sonuç
    static func install(executable: String, folders: [String] = ["/opt/homebrew/bin", "/usr/local/bin"]) -> String {
        let fm = FileManager.default
        guard let folder = folders.first(where: { fm.isWritableFile(atPath: $0) }) else {
            return "Yazılabilir bir komut klasörü bulunamadı. Homebrew kuruluysa klasörü kendiliğinden oluşturur."
        }
        let path = folder + "/devclean"
        // Başka bir aracın aynı adlı komutunun üzerine yazılmaz
        if fm.fileExists(atPath: path), (try? String(contentsOfFile: path, encoding: .utf8))?.contains(marker) != true {
            return "\(path) zaten var ve DevClean'e ait değil; dokunulmadı."
        }
        do {
            try wrapper(executable: executable).write(toFile: path, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
        } catch { return "Kurulamadı: \(error.localizedDescription)" }
        return "Kuruldu. Yeni bir Terminal penceresinde \"devclean help\" yaz."
    }
}
