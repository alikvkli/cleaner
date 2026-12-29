import Foundation

// MARK: - Açılışta Çalışanlar
// launchd görevleri. Uygulamaların "Giriş Öğeleri" yönetici yetkisi olmadan listelenemez; onlar için Sistem Ayarları açılır.

struct StartupItem: Identifiable, Equatable, Sendable {
    enum Scope: Equatable, Sendable {
        case user       // ~/Library/LaunchAgents
        case allUsers   // /Library/LaunchAgents
        case system     // /Library/LaunchDaemons: yönetici olarak çalışır

        var title: String {
            switch self {
            case .user: return "Yalnızca senin hesabında"
            case .allUsers: return "Bütün hesaplarda"
            case .system: return "Sistem hizmeti"
            }
        }
    }

    let label: String
    let plist: String
    let program: String
    let scope: Scope
    let schedule: String
    let isMissingProgram: Bool
    var isEnabled: Bool

    var id: String { plist }
    var canToggle: Bool { scope != .system }

    /// Simge ve ad için: program bir uygulamanın içindeyse uygulamanın kendisi
    var appPath: String? { program.range(of: ".app/").map { String(program[..<$0.lowerBound]) + ".app" } }

    /// "com.google.keystone.agent" yerine tanınabilir ad
    var name: String {
        if let appPath { return ((appPath as NSString).lastPathComponent as NSString).deletingPathExtension }
        if label.hasPrefix("homebrew.mxcl.") { return String(label.dropFirst(14)) }
        return label
    }
}

enum StartupService {
    static func list() async -> [StartupItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let states = parseDisabled((try? await ShellService.run("launchctl", arguments: ["print-disabled", domain], timeout: 15))?.output ?? "")
        let places: [(String, StartupItem.Scope)] = [
            (home + "/Library/LaunchAgents", .user), ("/Library/LaunchAgents", .allUsers), ("/Library/LaunchDaemons", .system)
        ]
        return places.flatMap { folder, scope in
            ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".plist") }.compactMap { file in
                let path = folder + "/" + file
                return FileManager.default.contents(atPath: path).flatMap { item($0, plist: path, scope: scope, states: states) }
            }
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func item(_ data: Data, plist: String, scope: StartupItem.Scope, states: [String: Bool],
                     exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> StartupItem? {
        guard let info = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              let label = info["Label"] as? String, !label.hasPrefix("com.apple.") else { return nil }
        let program = info["Program"] as? String ?? (info["ProgramArguments"] as? [String])?.first ?? (info["BundleProgram"] as? String) ?? ""
        return StartupItem(
            label: label, plist: plist, program: program, scope: scope, schedule: schedule(info),
            // Yalnızca tam yol denetlenebilir; "node" gibi adlar PATH'ten bulunur
            isMissingProgram: program.hasPrefix("/") && !exists(program),
            isEnabled: states[label] ?? !(info["Disabled"] as? Bool ?? false)
        )
    }

    private static func schedule(_ info: [String: Any]) -> String {
        if info["KeepAlive"] as? Bool == true || info["KeepAlive"] is [String: Any] { return "Sürekli açık tutulur" }
        if info["RunAtLoad"] as? Bool == true { return "Oturum açılınca başlar" }
        if let seconds = info["StartInterval"] as? Int {
            return seconds >= 3600 ? "\(seconds / 3600) saatte bir çalışır" : "\(max(seconds / 60, 1)) dakikada bir çalışır"
        }
        if info["StartCalendarInterval"] != nil { return "Belirli saatlerde çalışır" }
        return "Gerektiğinde başlar"
    }

    /// `"com.ornek" => disabled` (yeni) veya `=> true` (eski). Değer: etkin mi?
    static func parseDisabled(_ text: String) -> [String: Bool] {
        var result: [String: Bool] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.components(separatedBy: "=>")
            guard parts.count == 2 else { continue }
            let label = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: "\" \t"))
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            result[label] = !(value == "disabled" || value == "true")
        }
        return result
    }

    private static var domain: String { "gui/\(getuid())" }

    /// Kapatınca hem şimdi durur hem sonraki oturumda başlamaz. Dosyaya dokunulmaz; yeniden açılabilir.
    /// - Returns: Başarısızsa nedeni
    static func setEnabled(_ enabled: Bool, _ item: StartupItem) async -> String? {
        guard item.canToggle else { return "Sistem hizmetleri buradan değiştirilemez" }
        let service = "\(domain)/\(item.label)"
        do {
            try await ShellService.runChecked("launchctl", [enabled ? "enable" : "disable", service], timeout: 20)
        } catch { return error.localizedDescription }
        // Zaten yüklü veya zaten durmuşsa bu adım hata verir; kalıcı ayar yukarıda değişti
        _ = try? await ShellService.run("launchctl", arguments: enabled ? ["bootstrap", domain, item.plist] : ["bootout", service], timeout: 20)
        return nil
    }
}
