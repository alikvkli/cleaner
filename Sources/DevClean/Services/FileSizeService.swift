import Foundation

// MARK: - Dosya Boyutu Servisi
// fts ile ölçer: gizli dosyalar dahil, gerçek disk blokları, hard link'ler tek sefer,
// sembolik linkler ve başka diskler izlenmez.

enum FileSizeService {

    static func directorySize(at url: URL) async -> Int64 { size(at: url) }

    static func size(at url: URL) -> Int64 {
        guard let cPath = strdup(url.path) else { return 0 }
        defer { free(cPath) }
        var argv: [UnsafeMutablePointer<CChar>?] = [cPath, nil]
        guard let stream = fts_open(&argv, FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR, nil) else { return 0 }
        defer { fts_close(stream) }

        var total: Int64 = 0
        var seen: Set<UInt64> = []
        while let entry = fts_read(stream) {
            switch Int32(entry.pointee.fts_info) {
            case FTS_F, FTS_D, FTS_SL, FTS_DEFAULT:
                guard let st = entry.pointee.fts_statp else { continue }
                if Int32(entry.pointee.fts_info) == FTS_F, st.pointee.st_nlink > 1,
                   !seen.insert(UInt64(st.pointee.st_ino)).inserted { continue }
                total += Int64(st.pointee.st_blocks) * 512
            default:
                continue
            }
        }
        return total
    }

    /// Dizinin var olup olmadığını kontrol et
    static func exists(at url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    static func isSymlink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
    }

    /// Diskteki gerçek boş alan (df ile aynı değer)
    static func freeDiskSpace() -> Int64 {
        var st = statfs()
        guard statfs(NSHomeDirectory(), &st) == 0 else { return 0 }
        return Int64(st.f_bavail) * Int64(st.f_bsize)
    }

    /// Tam Disk Erişimi verilmiş mi? (Çöp Kutusu, Safari, Mail vb. bu izin olmadan okunamaz)
    static func hasFullDiskAccess() -> Bool {
        let fd = open(NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        guard fd >= 0 else { return false }
        close(fd)
        return true
    }
}
