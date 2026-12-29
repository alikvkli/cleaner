import CryptoKit
import Foundation

// MARK: - Kopya Dosya Bulucu
// Boyut → baş ve son parça → dosyanın tamamı. Yalnızca içeriği bire bir aynı olanlar kopya sayılır.

enum DuplicateFinder {
    static let minSize: Int64 = 1_000_000
    static let folders = ["Desktop", "Documents", "Downloads", "Movies", "Music"]

    // MARK: Adaylar

    /// Neye bakıldığı da tutulur: "kopya yok" ile "bakılamadı" karışmamalı
    struct Candidates: Sendable {
        var files: [DuplicateFile] = []
        /// macOS'un okumaya izin vermediği klasörler
        var unreadable: [String] = []
        var skippedProjects = 0
        var cloudOnly = 0
    }

    /// Projelerin ve paketlerin içindeki kopyalar gereklidir; oralara girilmez
    static func candidates(in roots: [URL], protection: ProtectionList, minSize: Int64 = minSize, extensions: Set<String>? = nil) -> Candidates {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .creationDateKey, .contentModificationDateKey
        ]
        var result = Candidates()
        var inodes: Set<String> = []
        for root in roots {
            guard fm.fileExists(atPath: root.path) else { continue }
            // Gezgin, izin verilmeyen klasörü boş gösterir; bu yüzden önce açıkça okunur
            guard (try? fm.contentsOfDirectory(atPath: root.path)) != nil,
                  let files = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles, .skipsPackageDescendants]) else {
                result.unreadable.append(root.path)
                continue
            }
            for case let url as URL in files {
                if Task.isCancelled { return Candidates() }
                guard let v = try? url.resourceValues(forKeys: keys) else { continue }
                if v.isDirectory == true {
                    if isProject(url) {
                        result.skippedProjects += 1
                        files.skipDescendants()
                    } else if DiskTreeBuilder.packages.contains(url.pathExtension.lowercased()) || isProtected(url.path, by: protection) {
                        files.skipDescendants()
                    }
                    continue
                }
                guard v.isRegularFile == true, let size = v.fileSize, Int64(size) >= minSize,
                      extensions?.contains(url.pathExtension.lowercased()) ?? true, !isProtected(url.path, by: protection) else { continue }
                let traits = StorageTraits(url)
                // Yalnızca iCloud'da duran dosyayı okumak onu indirirdi
                if traits.isOnlyInCloud || v.totalFileAllocatedSize ?? size == 0 {
                    result.cloudOnly += 1
                    continue
                }
                // Aynı dosyanın ikinci adı (hard link) kopya değildir
                if let inode = inode(url), !inodes.insert(inode).inserted { continue }
                result.files.append(DuplicateFile(
                    path: url.path, size: Int64(size), created: v.creationDate ?? .distantFuture,
                    modified: v.contentModificationDate ?? .distantPast, sharesStorage: traits.sharesStorage
                ))
            }
        }
        return result
    }

    private static func isProject(_ url: URL) -> Bool {
        ["node_modules", "Pods", "vendor", "DerivedData"].contains(url.lastPathComponent)
            || [".git", "pyvenv.cfg", "package.json", "ProjectSettings", "pubspec.yaml", "Cargo.toml"].contains {
                FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path)
            }
    }

    /// Korunan bir öğenin üst klasörüne girilebilir; yalnızca kendisi ve içi atlanır
    private static func isProtected(_ path: String, by protection: ProtectionList) -> Bool {
        protection.items.contains { path == $0.path || path.hasPrefix($0.path + "/") }
    }

    private static func inode(_ url: URL) -> String? {
        guard let a = try? FileManager.default.attributesOfItem(atPath: url.path),
              let links = (a[.referenceCount] as? NSNumber)?.intValue, links > 1,
              let number = (a[.systemFileNumber] as? NSNumber)?.uint64Value else { return nil }
        return "\((a[.systemNumber] as? NSNumber)?.intValue ?? 0):\(number)"
    }

    // MARK: Karşılaştırma

    /// - Parameters:
    ///   - digest: Dosya özeti; `whole` false ise yalnızca baş ve son parça. Okunamazsa nil.
    ///   - progress: (karşılaştırılan, toplam) dosya sayısı
    static func groups(
        _ files: [DuplicateFile], digest: (DuplicateFile, _ whole: Bool) -> String? = { digest($0, whole: $1) },
        progress: (Int, Int) -> Void = { _, _ in }
    ) -> [DuplicateGroup] {
        let sameSize = Dictionary(grouping: files, by: \.size).values.filter { $0.count > 1 }
        let total = sameSize.reduce(0) { $0 + $1.count }
        var done = 0
        var result: [DuplicateGroup] = []
        for bucket in sameSize {
            let similar = Dictionary(grouping: bucket) { digest($0, false) }
            for (key, group) in similar where key != nil && group.count > 1 {
                if Task.isCancelled { return [] }
                for (hash, same) in Dictionary(grouping: group, by: { digest($0, true) }) {
                    if let hash, same.count > 1 { result.append(DuplicateGroup(id: "\(hash)-\(same[0].size)", files: same)) }
                }
            }
            done += bucket.count
            progress(done, total)
        }
        if Task.isCancelled { return [] }
        return result.sorted { $0.extraSize == $1.extraSize ? $0.original.path < $1.original.path : $0.extraSize > $1.extraSize }
    }

    private static let sample = 64 * 1024
    private static let chunk = 4 * 1024 * 1024

    static func digest(_ file: DuplicateFile, whole: Bool) -> String? {
        guard let handle = FileHandle(forReadingAtPath: file.path) else { return nil }
        defer { try? handle.close() }
        var hash = SHA256()
        do {
            if whole {
                var read: Int64 = 0
                while true {
                    if Task.isCancelled { return nil }
                    // Okunan parçalar hemen bırakılır; büyük dosya belleği doldurmaz
                    let count = try autoreleasepool { () -> Int in
                        guard let data = try handle.read(upToCount: chunk), !data.isEmpty else { return 0 }
                        hash.update(data: data)
                        return data.count
                    }
                    if count == 0 { break }
                    read += Int64(count)
                }
                // Tarama sırasında değişen dosya karşılaştırılmaz
                guard read == file.size else { return nil }
            } else {
                hash.update(data: try handle.read(upToCount: sample) ?? Data())
                try handle.seek(toOffset: UInt64(max(file.size - Int64(sample), 0)))
                hash.update(data: try handle.read(upToCount: sample) ?? Data())
            }
        } catch { return nil }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: Taşımadan önce

    /// Taramadan sonra değişmiş veya kaybolmuş dosyaya güvenilmez
    static func isUnchanged(_ file: DuplicateFile) -> Bool {
        let url = URL(fileURLWithPath: file.path)
        guard let v = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else { return false }
        return v.fileSize.map(Int64.init) == file.size && v.contentModificationDate == file.modified
    }

    /// - Returns: Taşınmaması gerekiyorsa nedeni
    static func blockReason(_ file: DuplicateFile, in group: DuplicateGroup) -> String? {
        guard isUnchanged(file) else { return "Taramadan sonra değişmiş; yeniden tara" }
        let hasCopy = group.files.contains { !group.selected.contains($0.path) && isUnchanged($0) }
        return hasCopy ? nil : "Kalacak kopya bulunamadı veya değişmiş; yeniden tara"
    }
}

/// Dosyanın diskte nasıl durduğu (yalnızca macOS bilir)
private struct StorageTraits {
    var sharesStorage = false
    var isOnlyInCloud = false

    init(_ url: URL) {
        #if canImport(Darwin)
        let v = try? url.resourceValues(forKeys: [.mayShareFileContentKey, .ubiquitousItemDownloadingStatusKey])
        sharesStorage = v?.mayShareFileContent == true
        isOnlyInCloud = v?.ubiquitousItemDownloadingStatus == .notDownloaded
        #endif
    }
}
