import AppKit

// MARK: - Kullanıcı Kararına Bırakılanlar
// Hiçbiri seçili gelmez ve "Tümünü Seç"e girmez. Kişisel veri içerebilecekler Çöp Kutusu'na taşınır.

/// Yönetici parolası isteyen sabit komutlar (parolayı macOS'un kendi penceresi alır).
enum AdminTask: String, CaseIterable, Hashable {
    case sleepImage, unifiedLogs, rotatedLogs, sharedLogs, sharedCaches

    /// Komutlar sabittir; içlerine dışarıdan metin eklenmez.
    var command: String {
        switch self {
        case .sleepImage: return "/bin/rm -f /private/var/vm/sleepimage"
        case .unifiedLogs: return "/usr/bin/log erase --all"
        case .rotatedLogs: return "/usr/bin/find -x /private/var/log -type f '(' -name '*.gz' -o -name '*.bz2' ')' -delete"
        case .sharedLogs: return "/usr/bin/find -x /Library/Logs -type f -delete"
        case .sharedCaches: return "/usr/bin/find -x /Library/Caches -type f -delete"
        }
    }

    var paths: [String] {
        switch self {
        case .sleepImage: return ["/private/var/vm/sleepimage"]
        case .unifiedLogs: return ["/private/var/db/diagnostics"]
        case .rotatedLogs: return ["/private/var/log"]
        case .sharedLogs: return ["/Library/Logs"]
        case .sharedCaches: return ["/Library/Caches"]
        }
    }

    var title: String {
        switch self {
        case .sleepImage: return "Uyku dosyası (sleepimage)"
        case .unifiedLogs: return "Sistem birleşik günlükleri"
        case .rotatedLogs: return "Arşivlenmiş sistem günlükleri"
        case .sharedLogs: return "Ortak günlükler (/Library/Logs)"
        case .sharedCaches: return "Ortak önbellekler (/Library/Caches)"
        }
    }

    var detail: String {
        switch self {
        case .sleepImage: return "Yönetici parolası ister • macOS bir sonraki uykuda yeniden oluşturabilir"
        case .unifiedLogs, .rotatedLogs, .sharedLogs: return "Yönetici parolası ister • geçmiş hata kayıtları kaybolur"
        case .sharedCaches: return "Yönetici parolası ister • kendiliğinden yeniden oluşur"
        }
    }

    func size() -> Int64 {
        guard self == .rotatedLogs else { return paths.reduce(0) { $0 + FileSizeService.size(at: URL(fileURLWithPath: $1)) } }
        guard let e = FileManager.default.enumerator(atPath: "/private/var/log") else { return 0 }
        return e.compactMap { $0 as? String }.filter { $0.hasSuffix(".gz") || $0.hasSuffix(".bz2") }
            .reduce(0) { $0 + FileSizeService.size(at: URL(fileURLWithPath: "/private/var/log/" + $1)) }
    }

    /// Tek parola sorusuyla hepsini çalıştırır; başarılı olanları döner.
    static func run(_ tasks: [AdminTask]) async throws -> Set<AdminTask> {
        let script = tasks.map { "\($0.command) >/dev/null 2>&1 && echo OK:\($0.rawValue)" }.joined(separator: "; ") + "; true"
        let source = "do shell script \"\(script)\" with administrator privileges"
        let output = try await ShellService.runChecked("osascript", ["-e", source])
        return Set(tasks.filter { output.contains("OK:\($0.rawValue)") })
    }
}

enum UserChoiceScan {

    private static let fm = FileManager.default
    private static var home: URL { fm.homeDirectoryForCurrentUser }
    private static let large: Int64 = 50_000_000

    static func targets(covered: [CleanTarget], dockerRunning: Bool) async -> [CleanTarget] {
        await applications() + admin() + protectedAssets() + otherFolders(covered: covered, dockerRunning: dockerRunning)
    }

    private static func target(_ url: URL, _ name: String, _ detail: String, _ size: Int64, _ action: CleanAction) -> CleanTarget {
        CleanTarget(path: url, name: name, description: detail, riskLevel: .high, categoryType: .macos,
                    size: size, isSelected: false, exists: true, action: action)
    }

    private static func applications() async -> [CleanTarget] {
        var result: [CleanTarget] = []
        for dir in [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")] {
            for app in children(dir) where app.pathExtension == "app" && CleanPolicy.allowsTrash(app) {
                let size = FileSizeService.size(at: app)
                guard size >= large else { continue }
                // Sistem son kullanım tarihini bilmiyorsa "kullanılmıyor" denmez
                var used = "son kullanım bilinmiyor"
                if let item = NSMetadataItem(url: app), let date = item.value(forAttribute: "kMDItemLastUsedDate") as? Date {
                    let f = RelativeDateTimeFormatter()
                    f.locale = Locale(identifier: "tr_TR")
                    used = "son kullanım: " + f.localizedString(for: date, relativeTo: Date())
                }
                result.append(target(app, "Uygulama: \(app.deletingPathExtension().lastPathComponent)", "Çöp Kutusu'na taşınır • \(used)", size, .trashItem))
            }
        }
        return result
    }

    private static func admin() -> [CleanTarget] {
        AdminTask.allCases.compactMap { task in
            let size = task.size()
            return size < 5_000_000 ? nil : target(URL(fileURLWithPath: task.paths[0]), task.title, task.detail, size, .admin(task))
        }
    }

    /// SIP koruması altında: hiçbir uygulama silemez, yalnızca ilgili ayardan kaldırılabilir.
    private static func protectedAssets() -> [CleanTarget] {
        children(URL(fileURLWithPath: "/System/Library/AssetsV2")).compactMap { url in
            let name = url.lastPathComponent.replacingOccurrences(of: "com_apple_MobileAsset_", with: "")
            guard name != "iOSSimulatorRuntime", !name.hasSuffix("SimulatorRuntime") else { return nil } // kendi satırı var
            let size = FileSizeService.size(at: url)
            guard size >= large else { return nil }
            let (label, where_, link): (String, String, String)
            if name.contains("DeveloperDocumentation") {
                (label, where_, link) = ("Xcode geliştirici belgeleri", "Xcode → Settings → Components", "xcode")
            } else if name.contains("Siri") {
                (label, where_, link) = ("Siri verisi: \(name)", "Siri ayarları; kapatınca macOS silmeyebilir", "x-apple.systempreferences:com.apple.Siri-Settings.extension")
            } else {
                (label, where_, link) = ("macOS verisi: \(name)", "macOS yönetir; Depolama ayarları", "x-apple.systempreferences:com.apple.settings.Storage")
            }
            return target(url, label, "macOS koruması (SIP) nedeniyle uygulamalar silemez • \(where_)", size, .manual(link))
        }
    }

    /// Başka hiçbir satırın kapsamadığı büyük klasörler
    private static func otherFolders(covered: [CleanTarget], dockerRunning: Bool) -> [CleanTarget] {
        let roots = ["Library/Application Support", "Library/Containers", "Library/Group Containers", "Library/Caches"].map { home.appendingPathComponent($0) }
        let hidden = children(home).filter { $0.lastPathComponent.hasPrefix(".") }
        return (roots.flatMap { children($0) } + hidden).compactMap { url in
            guard CleanPolicy.allowsTrash(url) else { return nil }
            let docker = url.lastPathComponent == "com.docker.docker"
            if docker && dockerRunning { return nil } // Docker satırlarıyla iki kez sayılmasın
            let inside = covered.filter { $0.path.path == url.path || $0.path.path.hasPrefix(url.path + "/") }.reduce(Int64(0)) { $0 + $1.size }
            let rest = FileSizeService.size(at: url) - inside
            guard rest >= large else { return nil }
            return target(url, docker ? "Docker'ın TÜM verisi" : "Klasör: \(url.lastPathComponent)",
                          docker ? "Bütün image, container ve veritabanı volume'ları • Çöp Kutusu'na taşınır"
                                 : "Ayrı listelenen alt öğeler DAHİL tamamı (\(ByteFormatter.format(rest + inside))) Çöp Kutusu'na taşınır • veri ve ayar içerebilir", rest, .trashItem)
        }
    }

    private static func children(_ url: URL) -> [URL] {
        ((try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [])
            .filter { FileSizeService.exists(at: $0) && !FileSizeService.isSymlink($0) }
    }
}
