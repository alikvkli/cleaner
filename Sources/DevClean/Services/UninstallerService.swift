import Foundation
import Cocoa

struct InstalledApp: Identifiable, Hashable {
    let id: UUID
    let name: String
    let bundleId: String
    let version: String
    let appPath: URL
    let iconPath: URL? // .icns dosyasının yolu
    var size: Int64 // taranan boyut
    
    var formattedSize: String {
        ByteFormatter.format(size)
    }
    
    init(id: UUID = UUID(), name: String, bundleId: String, version: String, appPath: URL, iconPath: URL?, size: Int64 = 0) {
        self.id = id
        self.name = name
        self.bundleId = bundleId
        self.version = version
        self.appPath = appPath
        self.iconPath = iconPath
        self.size = size
    }
}

struct AppJunkItem: Identifiable, Hashable {
    let id: UUID
    let name: String
    let path: URL
    let size: Int64
    var isSelected: Bool
    
    var formattedSize: String {
        ByteFormatter.format(size)
    }
    
    init(id: UUID = UUID(), name: String, path: URL, size: Int64, isSelected: Bool = true) {
        self.id = id
        self.name = name
        self.path = path
        self.size = size
        self.isSelected = isSelected
    }
}

final class UninstallerService {
    
    func scanInstalledApps() async -> [InstalledApp] {
        let fileManager = FileManager.default
        let appsDir = URL(fileURLWithPath: "/Applications")
        
        guard let contents = try? fileManager.contentsOfDirectory(
            at: appsDir,
            includingPropertiesForKeys: nil,
            options: [.skipsSubdirectoryDescendants]
        ) else { return [] }
        
        var apps: [InstalledApp] = []
        
        for url in contents {
            if url.pathExtension == "app" {
                // Info.plist oku
                let plistURL = url.appendingPathComponent("Contents/Info.plist")
                guard fileManager.fileExists(atPath: plistURL.path) else { continue }
                
                guard let plistData = try? Data(contentsOf: plistURL),
                      let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
                    continue
                }
                
                let bundleId = plist["CFBundleIdentifier"] as? String ?? ""
                let name = plist["CFBundleDisplayName"] as? String ?? plist["CFBundleName"] as? String ?? url.deletingPathExtension().lastPathComponent
                let version = plist["CFBundleShortVersionString"] as? String ?? "1.0"
                
                // İkon dosyasını bul
                var iconURL: URL? = nil
                if let iconFile = plist["CFBundleIconFile"] as? String {
                    let iconName = iconFile.hasSuffix(".icns") ? iconFile : "\(iconFile).icns"
                    let testIconURL = url.appendingPathComponent("Contents/Resources").appendingPathComponent(iconName)
                    if fileManager.fileExists(atPath: testIconURL.path) {
                        iconURL = testIconURL
                    }
                }
                
                // Eğer bulunamazsa Resources altındaki ilk .icns dosyasını ara
                if iconURL == nil {
                    let resourcesURL = url.appendingPathComponent("Contents/Resources")
                    if let resourcesContents = try? fileManager.contentsOfDirectory(at: resourcesURL, includingPropertiesForKeys: nil) {
                        iconURL = resourcesContents.first(where: { $0.pathExtension == "icns" })
                    }
                }
                
                // Uygulamanın boyutunu ölç (arka planda)
                let size = await FileSizeService.directorySize(at: url)
                
                let app = InstalledApp(
                    name: name,
                    bundleId: bundleId,
                    version: version,
                    appPath: url,
                    iconPath: iconURL,
                    size: size
                )
                apps.append(app)
            }
        }
        
        return apps.sorted(by: { $0.name.lowercased() < $1.name.lowercased() })
    }
    
    func scanJunk(for app: InstalledApp) async -> [AppJunkItem] {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        let bundleId = app.bundleId
        let name = app.name
        
        var junks: [AppJunkItem] = []
        
        // 1. Ana Uygulama Bundle'ı (kendisi)
        let appSize = await FileSizeService.directorySize(at: app.appPath)
        junks.append(AppJunkItem(name: "Uygulama Paketi", path: app.appPath, size: appSize))
        
        // Arayacağımız temel kütüphane yolları
        let libraryPaths: [(String, String)] = [
            ("Library/Application Support", ""),
            ("Library/Caches", ""),
            ("Library/Preferences", ".plist"),
            ("Library/Logs", ""),
            ("Library/Saved Application State", ".savedState")
        ]
        
        for (parent, suffix) in libraryPaths {
            let parentURL = home.appendingPathComponent(parent)
            var searchTargets: [URL] = []
            
            if !bundleId.isEmpty {
                let targetURL = parentURL.appendingPathComponent(bundleId + suffix)
                searchTargets.append(targetURL)
            }
            // Çok kısa/genel isimlerle (ör. "Mail") başka uygulamaların verisi eşleşmesin
            if name.count >= 4 {
                let targetURL = parentURL.appendingPathComponent(name + suffix)
                searchTargets.append(targetURL)
            }
            
            for url in searchTargets {
                guard fileManager.fileExists(atPath: url.path) else { continue }
                if junks.contains(where: { $0.path == url }) { continue }
                
                let size = await FileSizeService.directorySize(at: url)
                junks.append(AppJunkItem(name: Self.displayName(for: parent), path: url, size: size))
            }
        }
        
        return junks.filter { $0.size > 0 }
    }
    
    /// Finder'daki Türkçe klasör adlarıyla uyumlu başlıklar
    private static func displayName(for parent: String) -> String {
        switch parent {
        case "Library/Application Support": return "Uygulama Verileri"
        case "Library/Caches": return "Önbellekler"
        case "Library/Preferences": return "Tercihler"
        case "Library/Logs": return "Günlükler"
        case "Library/Saved Application State": return "Kayıtlı Pencere Durumu"
        default: return (parent as NSString).lastPathComponent
        }
    }

    func deleteJunk(_ item: AppJunkItem) async -> Bool {
        do {
            if item.path.pathExtension == "app" {
                // Uygulama paketi geri alınabilsin diye Çöp Kutusu'na taşınır
                try FileManager.default.trashItem(at: item.path, resultingItemURL: nil)
            } else {
                try FileManager.default.removeItem(at: item.path)
            }
            return true
        } catch {
            print("Failed to delete junk \(item.path.path): \(error)")
            return false
        }
    }
}
