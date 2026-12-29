import Foundation

// MARK: - Xcode / Simülatör Kategorisi
// Yalnızca Xcode ve iOS geliştirmeye ait hedefler. Genel uygulama önbellekleri,
// sistem dosyaları ve büyük uygulama klasörleri kendi kategorilerindedir.

struct MacOSCategory: CleanCategory {
    let type: CategoryType = .macos

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/Xcode/DerivedData"),
                name: "Xcode DerivedData",
                description: "Xcode derleme çıktıları ve index verileri",
                riskLevel: .low,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/CoreSimulator/Caches"),
                name: "Xcode Simülatör Önbellekleri",
                description: "Simülatörlerin geçici indirme ve runtime önbellekleri",
                riskLevel: .low,
                categoryType: .macos
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "DerivedData",
                markerFile: "*.xcodeproj|*.xcworkspace",
                description: "Proje içi Xcode derleme çıktıları",
                riskLevel: .low
            )
        ]
    }
}

// MARK: - Uygulama Önbellekleri
// Tarayıcı, Electron ve sandbox uygulamalarının yeniden oluşan önbellekleri (derin taramayla bulunur).

struct AppCacheCategory: CleanCategory {
    let type: CategoryType = .appCache
    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/Homebrew"),
                name: "Homebrew cache ve eski sürümler",
                description: "Homebrew paket indirme ve eski sürüm dosyaları",
                riskLevel: .low,
                categoryType: .appCache,
                action: .brewCleanup
            )
        ]
    }
    var scanPatterns: [ScanPattern] { [] }
}

// MARK: - macOS Sistem

struct SystemCategory: CleanCategory {
    let type: CategoryType = .system

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Logs"),
                name: "Kullanıcı log'ları",
                description: "macOS uygulama ve sistem log dosyaları",
                riskLevel: .low,
                categoryType: .system
            ),
            CleanTarget(
                path: home.appendingPathComponent(".Trash"),
                name: "Çöp kutusu",
                description: "macOS çöp kutusundaki dosyalar — kalıcı silinir",
                riskLevel: .high,
                categoryType: .system
            )
        ]
    }

    var scanPatterns: [ScanPattern] { [] }
}

// MARK: - Uygulamalar ve Büyük Klasörler
// Hiçbiri otomatik seçilmez: uygulama veri klasörleri ve eski sürüm ayarları.

struct UserDataCategory: CleanCategory {
    let type: CategoryType = .userData
    var fixedTargets: [CleanTarget] { [] }
    var scanPatterns: [ScanPattern] { [] }
}
