import Foundation

// MARK: - Proje Etkinliği
// "Bu projeye en son ne zaman dokunuldu?" Yanlışlıkla "unutulmuş" dememek için hep en yeni kanıt kullanılır.

struct ProjectActivity {
    /// Deponun (yoksa projenin) kök klasörü; monorepo alt paketleri tek proje sayılır
    let root: URL
    /// Güvenle belirlenemediyse nil: böyle projeler eski sayılmaz
    let lastUsed: Date?

    private static let fm = FileManager.default
    private static let maxFiles = 50_000
    private static let manifests = [
        "package.json", "pubspec.yaml", "Cargo.toml", "go.mod", "composer.json", "pyproject.toml", "requirements.txt",
        "Package.swift", "settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts",
        "Gemfile", "ProjectSettings"
    ]

    /// - Parameter ignored: Üretilen klasör adları; içleri kullanıcı etkinliği sayılmaz
    static func detect(root: URL, ignored: Set<String>, now: Date = Date()) -> ProjectActivity {
        let git = [".git/logs/HEAD", ".git/index", ".git/HEAD"].compactMap { date(root.appendingPathComponent($0)) }.max()
        // Yakın tarihli commit varsa dosyalara bakmaya gerek yok
        if let git, now.timeIntervalSince(git) < 7 * 86_400 { return ProjectActivity(root: root, lastUsed: git) }
        // Commit edilmemiş değişiklikler Git'te görünmez; kaynak dosyalara da bakılır
        guard let files = newestFile(in: root, ignored: ignored) else { return ProjectActivity(root: root, lastUsed: nil) }
        return ProjectActivity(root: root, lastUsed: [git, files].compactMap { $0 }.max())
    }

    /// Üretilen klasörü içeren projenin kökü: en yakın Git deposu, yoksa manifest bulunan en üst klasör
    static func root(for folder: URL, home: URL) -> URL {
        var ancestors: [URL] = []
        var dir = folder.standardizedFileURL
        let homePath = home.standardizedFileURL.path
        while dir.path != homePath, dir.path != "/", dir.path.hasPrefix(homePath + "/") {
            ancestors.append(dir)
            dir = dir.deletingLastPathComponent()
        }
        func has(_ url: URL, _ name: String) -> Bool { fm.fileExists(atPath: url.appendingPathComponent(name).path) }
        return ancestors.first { has($0, ".git") }
            ?? ancestors.last { a in manifests.contains { has(a, $0) } }
            ?? folder
    }

    /// Klasör tarihleri değil yalnızca dosyalar: Finder klasörlere bakınca bile tarihlerini değiştirebilir
    private static func newestFile(in root: URL, ignored: Set<String>) -> Date? {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .contentModificationDateKey]
        var unreadable = false
        guard let files = fm.enumerator(
            at: root, includingPropertiesForKeys: Array(keys), options: [],
            errorHandler: { _, _ in unreadable = true; return true }
        ) else { return nil }
        var newest: Date?
        var count = 0
        for case let url as URL in files {
            if Task.isCancelled { return nil }
            count += 1
            if count > maxFiles { return nil }
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            if values.isDirectory == true {
                if ignored.contains(url.lastPathComponent) || url.lastPathComponent == ".git" { files.skipDescendants() }
            } else if url.lastPathComponent != ".DS_Store", let d = values.contentModificationDate {
                newest = max(newest ?? d, d)
            }
        }
        return unreadable ? nil : newest
    }

    private static func date(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }
}
