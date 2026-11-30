import SwiftUI

@main
enum Main {
    static func main() async {
        // `DevClean --scan`: arayüz açmadan, hiçbir şey silmeden tarama sonucunu yazdırır
        guard CommandLine.arguments.contains("--scan") else { await MainActor.run { DevCleanApp.main() }; return }
        let results = await ScannerService().scanAll(categories: CategoryRegistry.allCategories) { _ in }
        for r in results where r.hasContent {
            print("\n\(r.categoryType.displayName): \(r.formattedSize) (seçili \(ByteFormatter.format(r.selectedSize)))")
            let rows = r.targets.filter { $0.size > 0 }.map { ($0.size, $0.isSelected, $0.name, $0.path.path, CleanPolicy.allows($0)) }
                + r.scannedTargets.map { ($0.size, $0.isSelected, "\($0.parentProject)/\($0.patternName)", $0.path.path, CleanPolicy.allowsProject($0.path)) }
            for row in rows.sorted(by: { $0.0 > $1.0 }) {
                print("  [\(row.1 ? "x" : " ")] \(ByteFormatter.format(row.0))\t\(row.2)\t\(row.3)\(row.4 ? "" : "  !! silme politikası engelliyor")")
            }
        }
        print("\nToplam: \(ByteFormatter.format(results.reduce(0) { $0 + $1.totalSize })), seçili: \(ByteFormatter.format(results.reduce(0) { $0 + $1.selectedSize }))")
        print("Docker: \(await DockerService.status()), Tam Disk Erişimi: \(FileSizeService.hasFullDiskAccess())")
    }
}

struct DevCleanApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 720)
    }
}
