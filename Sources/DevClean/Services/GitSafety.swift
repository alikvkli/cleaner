import Foundation

// MARK: - Yalnızca Bu Mac'te Olan Kod
// Ağa çıkılmaz: uzak depo, en son bilinen haliyle karşılaştırılır.

struct GitWork: Equatable, Sendable {
    var changedFiles = 0
    /// Hiçbir uzak dalda görünmeyen commit sayısı
    var unpushedCommits = 0
    var stashes = 0
    var hasRemote = true
    var hasCommits = true

    var isPushed: Bool { hasRemote && hasCommits && changedFiles == 0 && unpushedCommits == 0 && stashes == 0 }

    /// "3 değişiklik commit'lenmemiş"
    var warnings: [String] {
        var result: [String] = []
        if !hasRemote { result.append("Uzak deposu yok; kod yalnızca bu Mac'te") }
        if hasRemote, unpushedCommits > 0 { result.append("\(unpushedCommits) commit gönderilmemiş") }
        if !hasCommits { result.append("Hiç commit yok") }
        if changedFiles > 0 { result.append("\(changedFiles) değişiklik commit'lenmemiş") }
        if stashes > 0 { result.append("\(stashes) stash duruyor") }
        return result
    }
}

enum GitState: Equatable, Sendable {
    case notRepository
    /// git yanıt vermedi; güvenli sayılmaz
    case unknown
    case repository(GitWork)

    var isPushed: Bool { if case .repository(let work) = self { return work.isPushed } else { return false } }

    var warnings: [String] {
        switch self {
        case .notRepository: return ["Git deposu değil; kod yalnızca bu Mac'te olabilir"]
        case .unknown: return ["Git durumu okunamadı"]
        case .repository(let work): return work.warnings
        }
    }
}

enum GitSafety {
    static func check(_ root: URL) async -> GitState {
        guard FileManager.default.fileExists(atPath: root.appendingPathComponent(".git").path) else { return .notRepository }
        async let status = git(root, "status", "--porcelain")
        async let remotes = git(root, "remote")
        async let stashes = git(root, "stash", "list")
        async let head = git(root, "rev-parse", "--verify", "--quiet", "HEAD")
        async let branches = git(root, "for-each-ref", "--count=1", "refs/heads")
        guard let status = await status, let remotes = await remotes, let stashes = await stashes, let branches = await branches else { return .unknown }

        var work = GitWork()
        work.changedFiles = lineCount(status)
        work.stashes = lineCount(stashes)
        work.hasRemote = !remotes.isEmpty
        // HEAD boş bir dalı gösterse bile başka dallarda commit olabilir
        let hasHead = await head != nil
        work.hasCommits = hasHead || !branches.isEmpty
        if work.hasCommits {
            guard let count = await git(root, ["rev-list", "--count"] + (hasHead ? ["HEAD"] : []) + ["--branches", "--not", "--remotes"]),
                  let number = Int(count) else { return .unknown }
            work.unpushedCommits = number
        }
        return .repository(work)
    }

    private static func lineCount(_ text: String) -> Int { text.split(separator: "\n").count }

    private static func git(_ root: URL, _ arguments: String...) async -> String? { await git(root, arguments) }

    /// Yalnızca okur: kilit dosyası oluşturulmaz, deponun kendi izleyicisi çalıştırılmaz
    private static func git(_ root: URL, _ arguments: [String]) async -> String? {
        let options = ["--no-optional-locks", "-c", "core.fsmonitor=false", "-C", root.path]
        guard let result = try? await ShellService.run("git", arguments: options + arguments, timeout: 30), result.exitCode == 0 else { return nil }
        return result.output
    }

    // MARK: Silmeden önce

    static func isToolFolder(_ path: String, home: String) -> Bool {
        // Aynı klasör iki yazımla gelebilir (/var ve /private/var, bağlantı olan ev klasörü)
        let path = URL(fileURLWithPath: path).resolvingSymlinksInPath().path, home = URL(fileURLWithPath: home).resolvingSymlinksInPath().path
        guard path.hasPrefix(home + "/"), let first = path.dropFirst(home.count + 1).split(separator: "/").first else { return false }
        return first == "Library" || first.hasPrefix(".")
    }

    struct Risk: Identifiable, Equatable, Sendable {
        let root: URL
        let state: GitState
        var id: String { root.path }
    }

    /// Verilen klasörlerin içinde, silinirse kaybolacak kod var mı?
    static func risks(in folders: [URL], home: String = FileManager.default.homeDirectoryForCurrentUser.path) async -> [Risk] {
        var result: [Risk] = []
        for root in folders.flatMap({ ProjectFinder.roots(in: $0, includingSelf: true) }) {
            if Task.isCancelled { return result }
            let state = await check(root)
            // Araçların klasörlerinde (ör. ~/.vscode eklentileri) proje dosyası olması kullanıcının kodu demek değildir
            if state == .notRepository, isToolFolder(root.path, home: home) { continue }
            if !state.isPushed { result.append(Risk(root: root, state: state)) }
        }
        return result
    }
}
