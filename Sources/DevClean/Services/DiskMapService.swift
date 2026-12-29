import Foundation

// MARK: - Disk Haritası Taraması
// Tek geçişte bütün ağacı ölçer; gezinirken yeniden tarama gerekmez.

enum DiskMapService {
    struct Progress: Sendable {
        let measured: Int64
        let path: String
    }

    static let rootPath = "/"

    /// - Returns: İptal edilirse nil
    static func scan(used: Int64, progress: @escaping @Sendable (Progress) -> Void) -> DiskNode? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let places = [(home, "Ev klasörün"), ("/Applications", "Uygulamalar"), ("/Library", "Ortak kitaplık"),
                      ("/opt", "Homebrew ve araçlar"), ("/Users/Shared", "Paylaşılan")]
            .filter { FileManager.default.fileExists(atPath: $0.0) }

        var argv: [UnsafeMutablePointer<CChar>?] = places.map { strdup($0.0) } + [nil]
        defer { argv.forEach { free($0) } }
        guard let stream = fts_open(&argv, FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR, nil) else { return nil }
        defer { fts_close(stream) }

        var builder = DiskTreeBuilder()
        var links: Set<UInt64> = []
        var count = 0
        while let entry = fts_read(stream) {
            count += 1
            let info = Int32(entry.pointee.fts_info), level = Int(entry.pointee.fts_level)
            if count % 5_000 == 0 {
                if Task.isCancelled { return nil }
                progress(Progress(measured: builder.measured, path: String(cString: entry.pointee.fts_path)))
            }
            switch info {
            case FTS_D:
                let blocks = entry.pointee.fts_statp.map { Int64($0.pointee.st_blocks) } ?? 0
                builder.enter(String(cString: entry.pointee.fts_path), level: level, size: blocks * 512)
            case FTS_DP, FTS_DNR, FTS_ERR:
                builder.leave(level: level)
            case FTS_F, FTS_SL, FTS_DEFAULT:
                guard let st = entry.pointee.fts_statp else { continue }
                // Aynı dosyanın birden çok adı varsa bir kez sayılır
                if info == FTS_F, st.pointee.st_nlink > 1, !links.insert(UInt64(st.pointee.st_ino)).inserted { continue }
                builder.file(size: Int64(st.pointee.st_blocks) * 512, level: level) { String(cString: entry.pointee.fts_path) }
            default:
                continue
            }
        }
        builder.leave(level: 0)
        return root(builder.roots, names: Dictionary(uniqueKeysWithValues: places), used: used)
    }

    /// Diskin tamamı: ölçülenler ve geriye kalan (macOS, gizli alan)
    static func root(_ places: [DiskNode], names: [String: String], used: Int64) -> DiskNode {
        var children = places.filter { $0.size > 0 }
        for i in children.indices { children[i].name = names[children[i].path] ?? children[i].name }
        let measured = children.reduce(Int64(0)) { $0 + $1.size }
        if used > measured {
            children.append(DiskNode(path: "/.remainder", name: "macOS ve ölçülemeyen", size: used - measured, kind: .remainder))
        }
        children.sort { $0.size > $1.size }
        return DiskNode(path: rootPath, name: "Mac'in", size: max(used, measured), kind: .folder, children: children)
    }
}
