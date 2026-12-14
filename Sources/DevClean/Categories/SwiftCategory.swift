import Foundation

// MARK: - Swift Kategorisi

struct SwiftCategory: CleanCategory {
    let type: CategoryType = .swift

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/org.swift.swiftpm"),
                name: "SwiftPM cache",
                description: "Swift Package Manager paket cache'i",
                riskLevel: .low,
                categoryType: .swift
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/CocoaPods"),
                name: "CocoaPods cache",
                description: "CocoaPods pod indirme cache'i",
                riskLevel: .low,
                categoryType: .swift
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: ".build",
                markerFile: "Package.swift",
                description: "Swift paket derleme çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "Pods",
                markerFile: "Podfile",
                description: "CocoaPods bağımlılıkları — pod install ile geri yüklenir",
                riskLevel: .medium
            ),
            ScanPattern(
                directoryName: "DerivedData",
                markerFile: "*.xcodeproj|*.xcworkspace",
                description: "Proje içi Xcode derleme çıktıları",
                riskLevel: .low
            )
        ]
    }
}
