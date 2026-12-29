import Foundation

// MARK: - Proje

struct DevProject: Identifiable, Equatable, Sendable {
    struct Folder: Identifiable, Equatable, Sendable {
        let path: String
        let name: String
        let size: Int64
        var id: String { path }
    }

    let root: URL
    let git: GitState
    let lastUsed: Date?
    /// Yeniden üretilebilen, uyutunca taşınacak klasörler
    var folders: [Folder]
    /// Uyutulduysa kaydı
    var sleep: SleepRecord?
    /// Bir kısmı taşınamadıysa, sonraki denemede kayda eklenecek olanlar
    var moved: [Folder] = []

    var id: String { root.path }
    var name: String { root.lastPathComponent }
    var size: Int64 { folders.reduce(0) { $0 + $1.size } }
    var isAsleep: Bool { sleep != nil }

    /// Altı aydır dokunulmamış mı? Tarihi bilinmeyen proje eski sayılmaz.
    var isForgotten: Bool {
        guard let lastUsed, let limit = Calendar.current.date(byAdding: .month, value: -6, to: Date()) else { return false }
        return lastUsed < limit
    }
}

// MARK: - Uyku Kaydı

struct SleepRecord: Codable, Equatable, Sendable {
    let root: String
    let date: Date
    let size: Int64
    let folders: [String]

    /// Klasörlerden biri geri geldiyse proje uyanmıştır (elle kurulum veya Çöp'ten geri alma)
    func isAsleep(exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> Bool {
        exists(root) && !folders.contains(where: exists)
    }
}

enum SleepStore {
    private static var file: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/DevClean/sleeping-projects.json")
    }

    static func load() -> [SleepRecord] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        return ((try? JSONDecoder().decode([SleepRecord].self, from: data)) ?? []).filter { $0.isAsleep() }
    }

    static func save(_ records: [SleepRecord]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    static func add(_ record: SleepRecord) {
        save(load().filter { $0.root != record.root } + [record])
    }
}

// MARK: - Uyandırma Planı
// Taşınan klasörü geri getirecek komut, projedeki kilit dosyalarından bulunur.

struct WakeStep: Identifiable, Equatable, Sendable {
    let directory: String
    let command: String
    var id: String { directory + "\n" + command }
}

enum WakePlan {
    static func steps(for folders: [String], root: String, read: (String) -> String? = { try? String(contentsOfFile: $0, encoding: .utf8) },
                      exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [WakeStep] {
        var result: [WakeStep] = []
        for folder in folders.sorted(by: { order($0) < order($1) }) {
            if let step = step(for: folder, root: root, read: read, exists: exists), !result.contains(step) { result.append(step) }
        }
        return result
    }

    /// Bağımlılık listesi olmayan Python ortamı aynı haliyle geri kurulamaz; uyutulmaz
    static func canRecreate(_ folder: String, exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> Bool {
        guard (folder as NSString).lastPathComponent == ".venv" else { return true }
        let dir = (folder as NSString).deletingLastPathComponent
        return ["uv.lock", "poetry.lock", "requirements.txt"].contains { exists(dir + "/" + $0) }
    }

    /// Flutter paketleri Pods'tan, Node paketleri ikisinden önce kurulur
    private static func order(_ folder: String) -> String {
        let name = (folder as NSString).lastPathComponent
        return (name == "node_modules" ? "0" : name == "Pods" ? "2" : "1") + folder
    }

    private static func step(for folder: String, root: String, read: (String) -> String?, exists: (String) -> Bool) -> WakeStep? {
        let dir = (folder as NSString).deletingLastPathComponent
        switch (folder as NSString).lastPathComponent {
        case "node_modules":
            let locks = [("pnpm-lock.yaml", "pnpm install --frozen-lockfile"), ("yarn.lock", "yarn install"), ("bun.lock", "bun install"),
                         ("bun.lockb", "bun install"), ("package-lock.json", "npm ci")]
            // Çalışma alanlarında kilit dosyası üst klasördedir
            var at = dir
            while true {
                if let lock = locks.first(where: { exists(at + "/" + $0.0) }) { return WakeStep(directory: at, command: lock.1) }
                guard at != root, at.hasPrefix(root + "/") else { break }
                at = (at as NSString).deletingLastPathComponent
            }
            return WakeStep(directory: dir, command: "npm install")
        case "Pods": return WakeStep(directory: dir, command: "pod install")
        case ".dart_tool":
            let usesFlutter = read(dir + "/pubspec.yaml")?.contains("sdk: flutter") ?? true
            return WakeStep(directory: dir, command: usesFlutter ? "flutter pub get" : "dart pub get")
        case "vendor": return WakeStep(directory: dir, command: "composer install")
        case "bundle": return WakeStep(directory: (dir as NSString).deletingLastPathComponent, command: "bundle install")
        case ".venv":
            if exists(dir + "/uv.lock") { return WakeStep(directory: dir, command: "uv sync") }
            if exists(dir + "/poetry.lock") { return WakeStep(directory: dir, command: "poetry install") }
            return WakeStep(directory: dir, command: "python3 -m venv .venv && .venv/bin/pip install -r requirements.txt")
        default: return nil // build, target, .next… ilk derlemede kendisi oluşur
        }
    }

    /// Terminal'de çalışacak betik. Kabuk ayarları yüklenir; nvm, fvm gibi araçlar bulunabilsin.
    static func script(_ steps: [WakeStep]) -> String {
        (["#!/bin/zsh -li", "set -e"] + steps.flatMap { ["cd \(quote($0.directory))", "echo \(quote("▶ " + $0.command))", $0.command] }
            + ["echo \(quote("✔ Proje uyandı"))"]).joined(separator: "\n") + "\n"
    }

    /// Panoya kopyalanan tek satır
    static func oneLine(_ steps: [WakeStep]) -> String {
        steps.map { "cd \(quote($0.directory)) && \($0.command)" }.joined(separator: " && ")
    }

    static func quote(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }
}
