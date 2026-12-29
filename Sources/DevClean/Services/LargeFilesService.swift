import Foundation

struct LargeFileItem: Identifiable, Hashable {
    let id: UUID
    let name: String
    let path: URL
    let size: Int64
    var isSelected: Bool
    
    var formattedSize: String {
        ByteFormatter.format(size)
    }
    
    init(id: UUID = UUID(), name: String, path: URL, size: Int64, isSelected: Bool = false) {
        self.id = id
        self.name = name
        self.path = path
        self.size = size
        self.isSelected = isSelected
    }
}

final class LargeFilesService {
    
    // Güvenli klasör kontrolü: Fotoğraf kütüphaneleri ve sistem kütüphaneleri taranmaz
    private func isPathSafeToScan(_ url: URL) -> Bool {
        return !isProtected(url)
    }

    /// Ev dizinindeki Library/Pictures klasörleri ve fotoğraf kütüphaneleri korunur.
    /// (Eski kontrol "/library" geçen her yolu engelliyordu; ör. ~/Documents/library-books yanlışlıkla atlanıyordu.)
    private func isProtected(_ url: URL) -> Bool {
        let path = url.standardized.path.lowercased()
        let home = FileManager.default.homeDirectoryForCurrentUser.standardized.path.lowercased()
        for protected in [home + "/library", home + "/pictures"] {
            if path == protected || path.hasPrefix(protected + "/") { return true }
        }
        return path.contains(".photoslibrary") || path.contains(".photolibrary")
    }
    
    func scanForLargeFiles(minSize: Int64 = 100 * 1024 * 1024) async -> [LargeFileItem] {
        scanSync(minSize: minSize)
    }
    
    /// Senkron tarama (async bağlamda enumerator makeIterator kullanılamadığı için ayrıldı)
    private func scanSync(minSize: Int64) -> [LargeFileItem] {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        
        // Ev dizinindeki taranacak alt klasörler
        let foldersToScan = [
            "Downloads",
            "Documents",
            "Desktop",
            "Movies",
            "Music"
        ]
        
        var foundFiles: [LargeFileItem] = []
        
        for folderName in foldersToScan {
            let folderURL = home.appendingPathComponent(folderName)
            guard fileManager.fileExists(atPath: folderURL.path), isPathSafeToScan(folderURL) else { continue }
            
            let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .isDirectoryKey]
            guard let enumerator = fileManager.enumerator(
                at: folderURL,
                includingPropertiesForKeys: keys,
                options: [.skipsPackageDescendants, .skipsHiddenFiles]
            ) else { continue }
            
            for case let fileURL as URL in enumerator {
                if Task.isCancelled { break }
                
                guard isPathSafeToScan(fileURL) else {
                    enumerator.skipDescendants()
                    continue
                }
                
                guard let resourceValues = try? fileURL.resourceValues(forKeys: Set(keys)) else { continue }
                
                if let isDir = resourceValues.isDirectory, isDir {
                    // Paketleri ve bundle'ları atla
                    if fileURL.pathExtension == "app" || fileURL.pathExtension == "photoslibrary" {
                        enumerator.skipDescendants()
                    }
                    continue
                }
                
                // Diskte kapladığı yer: yalnızca iCloud'da duran dosya burada yer tutmaz, silinirse iCloud'dan da gider
                if let size = resourceValues.totalFileAllocatedSize {
                    if Int64(size) >= minSize {
                        let item = LargeFileItem(
                            name: fileURL.lastPathComponent,
                            path: fileURL,
                            size: Int64(size)
                        )
                        foundFiles.append(item)
                    }
                }
            }
        }
        
        return foundFiles.sorted(by: { $0.size > $1.size })
    }
    
    func deleteFile(at url: URL) -> Bool {
        if isProtected(url) { return false }
        
        do {
            // Geri alınabilirlik için kalıcı silmek yerine Çöp Kutusu'na taşı
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            return true
        } catch {
            print("Failed to delete file \(url.path): \(error)")
            return false
        }
    }
}
