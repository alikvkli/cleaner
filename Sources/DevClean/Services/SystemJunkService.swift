import AppKit

// MARK: - Sistem Artıkları Servisi
// Güvenlik ilkeleri:
//  - Yalnızca kullanıcının ev dizinindeki bilinen klasörlerin ilk seviye çocukları listelenir/silinir.
//  - Bir uygulamanın verisi, LaunchServices'e kayıtlı bir uygulamaya (herhangi bir konumda) ait ise artık sayılmaz.
//  - Son 30 gün içinde değişmiş öğeler "artık" sayılmaz.
//  - Apple'a ait (com.apple.*) öğelere dokunulmaz.

final class SystemJunkService: @unchecked Sendable {

    private let fm = FileManager.default
    private var home: URL { fm.homeDirectoryForCurrentUser }
    private var library: URL { home.appendingPathComponent("Library") }
    private var downloads: URL { home.appendingPathComponent("Downloads") }
    private var logsDir: URL { library.appendingPathComponent("Logs") }
    private var backupDir: URL { library.appendingPathComponent("Application Support/MobileSync/Backup") }

    private static let minAge: TimeInterval = 30 * 24 * 3600
    private static let installerExtensions: Set<String> = ["dmg", "pkg", "iso", "xip", "mpkg"]
    private static let knownTLDs: Set<String> = [
        "com", "org", "net", "io", "app", "dev", "co", "me", "ai", "so", "xyz", "info",
        "de", "fr", "uk", "jp", "ru", "cn", "tr", "us", "eu", "nl", "se", "ch"
    ]

    private struct LeftoverLocation {
        let folder: String
        let label: String
        let ext: String          // Dosya adındaki sonek (ör. ".plist"); boşsa dizin adı doğrudan bundle id
        let defaultSelected: Bool
    }

    // Veri içerebilecek konumlar varsayılan olarak seçili gelmez.
    private let leftoverLocations: [LeftoverLocation] = [
        .init(folder: "Caches", label: "Önbellek", ext: "", defaultSelected: true),
        .init(folder: "HTTPStorages", label: "Ağ verisi", ext: "", defaultSelected: true),
        .init(folder: "WebKit", label: "Web verisi", ext: "", defaultSelected: true),
        .init(folder: "Saved Application State", label: "Pencere durumu", ext: ".savedState", defaultSelected: true),
        .init(folder: "Cookies", label: "Çerezler", ext: ".binarycookies", defaultSelected: true),
        .init(folder: "Application Support", label: "Uygulama verisi", ext: "", defaultSelected: false),
        .init(folder: "Containers", label: "Uygulama kapsayıcısı", ext: "", defaultSelected: false),
        .init(folder: "Preferences", label: "Tercihler", ext: ".plist", defaultSelected: false)
    ]

    // MARK: - Tarama

    func scan() async -> [JunkItem] {
        var items: [JunkItem] = []
        items += await scanLeftovers()
        items += await scanLogs()
        items += await scanInstallers()
        items += await scanBrowsers()
        items += await scanMailDownloads()
        items += await scanTimeMachine()
        items += await scanBackups()
        return items
    }

    private func scanLeftovers() async -> [JunkItem] {
        var items: [JunkItem] = []

        for location in leftoverLocations {
            let folder = library.appendingPathComponent(location.folder)
            for url in children(of: folder) {
                if Task.isCancelled { return items }

                var bundleID = url.lastPathComponent
                if !location.ext.isEmpty {
                    guard bundleID.hasSuffix(location.ext) else { continue }
                    bundleID = String(bundleID.dropLast(location.ext.count))
                }

                guard looksLikeBundleID(bundleID),
                      !bundleID.lowercased().hasPrefix("com.apple."),
                      !isInstalled(bundleID),
                      isOlderThanMinAge(url) else { continue }

                let size = await size(of: url)
                guard size > 0 else { continue }

                items.append(JunkItem(
                    group: .leftovers,
                    name: bundleID,
                    detail: "\(location.label) • uygulama yüklü değil",
                    path: url,
                    size: size,
                    isSelected: location.defaultSelected
                ))
            }
        }
        return items
    }

    private func scanLogs() async -> [JunkItem] {
        var items: [JunkItem] = []
        for url in children(of: logsDir) {
            let size = await size(of: url)
            guard size > 0 else { continue }
            let name = url.lastPathComponent == "DiagnosticReports" ? "Çökme raporları" : url.lastPathComponent
            items.append(JunkItem(
                group: .logs, name: name,
                detail: "~/Library/Logs/\(url.lastPathComponent)",
                path: url, size: size, isSelected: true
            ))
        }
        return items
    }

    private func scanInstallers() async -> [JunkItem] {
        var items: [JunkItem] = []
        for url in children(of: downloads) {
            guard Self.installerExtensions.contains(url.pathExtension.lowercased()) else { continue }
            let size = await size(of: url)
            guard size > 0 else { continue }
            let old = isOlderThanMinAge(url)
            items.append(JunkItem(
                group: .installers, name: url.lastPathComponent,
                detail: "İndirilenler • \(ageDescription(of: url))",
                path: url, size: size, isSelected: old
            ))
        }
        return items
    }

    private struct BrowserTarget {
        let name: String
        let relativeSubpath: String
    }

    private let browserTargets: [BrowserTarget] = [
        .init(name: "Google Chrome", relativeSubpath: "Google/Chrome"),
        .init(name: "Apple Safari", relativeSubpath: "com.apple.Safari"),
        .init(name: "Arc", relativeSubpath: "company.thebrowser.Browser"),
        .init(name: "Brave", relativeSubpath: "BraveSoftware/Brave-Browser"),
        .init(name: "Brave", relativeSubpath: "com.brave.Browser"),
        .init(name: "Microsoft Edge", relativeSubpath: "Microsoft Edge"),
        .init(name: "Microsoft Edge", relativeSubpath: "com.microsoft.edgemac"),
        .init(name: "Mozilla Firefox", relativeSubpath: "Firefox"),
        .init(name: "Mozilla Firefox", relativeSubpath: "org.mozilla.firefox"),
        .init(name: "Opera", relativeSubpath: "com.operasoftware.Opera"),
        .init(name: "Vivaldi", relativeSubpath: "Vivaldi")
    ]

    private func scanBrowsers() async -> [JunkItem] {
        var items: [JunkItem] = []
        var seenPaths: Set<String> = []
        let cachesDir = library.appendingPathComponent("Caches")

        for target in browserTargets {
            let targetURL = cachesDir.appendingPathComponent(target.relativeSubpath)
            guard fm.fileExists(atPath: targetURL.path), !seenPaths.contains(targetURL.path) else { continue }
            seenPaths.insert(targetURL.path)

            let size = await size(of: targetURL)
            // 1 MB'dan büyük önbellekleri listele
            guard size > 1_000_000 else { continue }

            items.append(JunkItem(
                group: .browsers,
                name: "\(target.name) Önbelleği",
                detail: "~/Library/Caches/\(target.relativeSubpath) (oturumlar korunur)",
                path: targetURL,
                size: size,
                isSelected: true
            ))
        }
        return items
    }

    private func scanMailDownloads() async -> [JunkItem] {
        var items: [JunkItem] = []
        let mailFolders = [
            library.appendingPathComponent("Containers/com.apple.mail/Data/Library/Mail Downloads"),
            library.appendingPathComponent("Mail Downloads")
        ]

        for folder in mailFolders {
            guard fm.fileExists(atPath: folder.path) else { continue }
            for url in children(of: folder) {
                let size = await size(of: url)
                guard size > 0 else { continue }
                items.append(JunkItem(
                    group: .mailDownloads,
                    name: url.lastPathComponent,
                    detail: "Mail indirmesi • \(ageDescription(of: url))",
                    path: url,
                    size: size,
                    isSelected: true
                ))
            }
        }
        return items
    }

    private func scanTimeMachine() async -> [JunkItem] {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        process.arguments = ["listlocalsnapshotdates", "/"]
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else { return [] }

        var items: [JunkItem] = []
        let lines = output.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  !trimmed.lowercased().contains("snapshot"),
                  !trimmed.contains(":") else { continue }

            let snapshotURL = URL(fileURLWithPath: "/private/var/snapshots/\(trimmed)")
            items.append(JunkItem(
                group: .timeMachine,
                name: "Time Machine Yerel Snapshot (\(trimmed))",
                detail: "Harici disk takılı değilken tutulan yerel APFS yedeği",
                path: snapshotURL,
                size: 0, // macOS snapshot boyutunu bildirmez; uydurma değer gösterilmez
                isSelected: false // Kullanıcı bilinçli olarak seçmeli
            ))
        }
        return items
    }

    private func scanBackups() async -> [JunkItem] {
        var items: [JunkItem] = []
        for url in children(of: backupDir) {
            let size = await size(of: url)
            guard size > 0 else { continue }
            items.append(JunkItem(
                group: .backups, name: "Cihaz yedeği \(url.lastPathComponent.prefix(8))…",
                detail: "Son değişiklik: \(ageDescription(of: url))",
                path: url, size: size, isSelected: false
            ))
        }
        return items
    }

    // MARK: - Silme

    func remove(_ item: JunkItem) -> Bool {
        guard isAllowed(item) else { return false }
        switch item.group {
        case .timeMachine:
            let date = item.path.lastPathComponent
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
            process.arguments = ["deletelocalsnapshots", date]
            do {
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus == 0
            } catch {
                return false
            }

        case .browsers:
            return cleanDirectoryContents(at: item.path)

        default:
            do {
                if item.group.movesToTrash {
                    try fm.trashItem(at: item.path, resultingItemURL: nil)
                } else {
                    try fm.removeItem(at: item.path)
                }
                return true
            } catch {
                return false
            }
        }
    }

    private func cleanDirectoryContents(at url: URL) -> Bool {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return true }
        if !isDir.boolValue {
            do {
                try fm.removeItem(at: url)
                return true
            } catch {
                return false
            }
        }
        guard let entries = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) else {
            return (try? fm.removeItem(at: url)) != nil
        }
        var failed = 0
        for entry in entries {
            do {
                try fm.removeItem(at: entry)
            } catch {
                failed += 1
            }
        }
        return failed == 0
    }

    /// Yalnızca bilinen ve güvenli klasörlerin doğrudan hedefleri silinebilir.
    private func isAllowed(_ item: JunkItem) -> Bool {
        switch item.group {
        case .leftovers:
            let parent = item.path.standardized.deletingLastPathComponent().path
            let allowed = leftoverLocations.map { library.appendingPathComponent($0.folder).standardized.path }
            return allowed.contains(parent)

        case .logs:
            let parent = item.path.standardized.deletingLastPathComponent().path
            return parent == logsDir.standardized.path

        case .installers:
            guard Self.installerExtensions.contains(item.path.pathExtension.lowercased()) else { return false }
            let parent = item.path.standardized.deletingLastPathComponent().path
            return parent == downloads.standardized.path

        case .browsers:
            let cachesPath = library.appendingPathComponent("Caches").standardized.path
            return item.path.standardized.path.hasPrefix(cachesPath + "/")

        case .mailDownloads:
            let allowedFolders = [
                library.appendingPathComponent("Containers/com.apple.mail/Data/Library/Mail Downloads").standardized.path,
                library.appendingPathComponent("Mail Downloads").standardized.path
            ]
            let parent = item.path.standardized.deletingLastPathComponent().path
            return allowedFolders.contains(parent)

        case .timeMachine:
            return item.path.path.hasPrefix("/private/var/snapshots/")

        case .backups:
            let parent = item.path.standardized.deletingLastPathComponent().path
            return parent == backupDir.standardized.path
        }
    }

    // MARK: - Yardımcılar

    private func children(of url: URL) -> [URL] {
        (try? fm.contentsOfDirectory(
            at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )) ?? []
    }

    private func looksLikeBundleID(_ id: String) -> Bool {
        let parts = id.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 3, !parts.contains(where: \.isEmpty),
              !id.contains(" ") else { return false }
        return Self.knownTLDs.contains(parts[0].lowercased())
    }

    /// LaunchServices ile uygulama sistemde (her hangi bir konumda) kayıtlı mı?
    /// Yardımcı hedefler (com.foo.app.helper) için son bileşenler sırayla atılarak ana uygulama aranır.
    private func isInstalled(_ id: String) -> Bool {
        var parts = id.split(separator: ".").map(String.init)
        while parts.count >= 3 {
            if NSWorkspace.shared.urlForApplication(withBundleIdentifier: parts.joined(separator: ".")) != nil {
                return true
            }
            parts.removeLast()
        }
        return false
    }

    private func modificationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    private func isOlderThanMinAge(_ url: URL) -> Bool {
        guard let date = modificationDate(url) else { return true }
        return Date().timeIntervalSince(date) > Self.minAge
    }

    private func ageDescription(of url: URL) -> String {
        guard let date = modificationDate(url) else { return "tarih bilinmiyor" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: Date())
    }

    private func size(of url: URL) async -> Int64 {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if isDir.boolValue { return await FileSizeService.directorySize(at: url) }
        let values = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey])
        return Int64(values?.totalFileAllocatedSize ?? 0)
    }
}

