import Foundation

// MARK: - macOS / Xcode Kategorisi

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
                path: home.appendingPathComponent("Library/Developer/Xcode/Archives"),
                name: "Xcode Archives",
                description: "Eski uygulama arşivleri — App Store gönderimlerini içerebilir",
                riskLevel: .medium,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/Xcode/iOS DeviceSupport"),
                name: "iOS DeviceSupport",
                description: "Bağlanan iOS cihazları için debug sembol dosyaları",
                riskLevel: .medium,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/CoreSimulator/Devices"),
                name: "Xcode Kullanılmayan Simülatörler",
                description: "Desteklenmeyen veya eski simülatör ortamları (xcrun simctl delete unavailable)",
                riskLevel: .low,
                categoryType: .macos,
                action: .simctlUnavailable
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/CoreSimulator/Caches"),
                name: "Xcode Simülatör Önbellekleri",
                description: "Simülatörlerin geçici indirme ve runtime önbellekleri",
                riskLevel: .low,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/CocoaPods"),
                name: "CocoaPods cache",
                description: "CocoaPods pod indirme cache'i",
                riskLevel: .low,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/Homebrew"),
                name: "Homebrew cache ve eski sürümler",
                description: "Homebrew paket indirme ve eski sürüm dosyaları",
                riskLevel: .low,
                categoryType: .macos,
                action: .brewCleanup
            ),
            CleanTarget(
                path: home.appendingPathComponent(".android/avd"),
                name: "Android AVD'ler",
                description: "Android emülatör sanal cihazları — yeniden oluşturulması gerekir!",
                riskLevel: .high,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Logs"),
                name: "Sistem log'ları",
                description: "macOS uygulama ve sistem log dosyaları",
                riskLevel: .low,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent(".Trash"),
                name: "Çöp kutusu",
                description: "macOS çöp kutusundaki dosyalar",
                riskLevel: .low,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches"),
                name: "Uygulama Önbellekleri (Caches)",
                description: "Sistem ve uygulamaların geçici önbellek dosyaları (ilk açılışı yavaşlatabilir)",
                riskLevel: .medium,
                categoryType: .macos
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Developer/CoreSimulator/Devices"),
                name: "Tüm Xcode Simülatör Cihazları",
                description: "Tüm simülatörlerin sanal cihaz verileri ve kurulu test uygulamaları — sıfırlanır!",
                riskLevel: .high,
                categoryType: .macos
            )
        ]
    }

    var scanPatterns: [ScanPattern] { [] }
}
