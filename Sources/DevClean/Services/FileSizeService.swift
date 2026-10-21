import Foundation

// MARK: - Dosya Boyutu Servisi

actor FileSizeService {

    /// Tek bir dizinin toplam boyutunu hesapla (byte)
    static func directorySize(at url: URL) async -> Int64 {
        computeSize(at: url)
    }

    /// Senkron enumerator döngüsü (async bağlamda makeIterator kullanılamadığı için ayrıldı)
    private static func computeSize(at url: URL) -> Int64 {
        guard FileManager.default.fileExists(atPath: url.path) else { return 0 }

        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]

        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles],
            errorHandler: nil
        ) else { return 0 }

        var totalSize: Int64 = 0

        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { continue }
            totalSize += Int64(values.totalFileAllocatedSize ?? 0)
        }

        return totalSize
    }

    /// Dizinin var olup olmadığını kontrol et
    static func exists(at url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    /// Dizindeki alt öğe sayısını döndür
    static func itemCount(at url: URL) -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: url.path))?.count ?? 0
    }
}
