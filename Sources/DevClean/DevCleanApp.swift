import SwiftUI

@main
enum Main {
    /// Senkron giriş noktası: arayüz ana iş parçacığında doğrudan çalışır.
    /// (Async main içinde `MainActor.run { App.main() }` ana aktörü sonsuza dek meşgul tutar;
    /// o zaman `Task { @MainActor … }` işleri hiç çalışmaz ve tarama 0'da takılır.)
    static func main() {
        // `DevClean --scan`: arayüz açmadan, hiçbir şey silmeden tarama sonucunu yazdırır
        guard CommandLine.arguments.contains("--scan") else { DevCleanApp.main(); return }
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            await printScan()
            done.signal()
        }
        done.wait()
    }

    private static func printScan() async {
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
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // Bindable: menü çubuğundan ve menülerden değişen durum sahnelere yansır
        @Bindable var menuBar = delegate.menuBar

        WindowGroup(id: "main") {
            MainView(viewModel: delegate.viewModel)
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1220, height: 780)
        .commands {
            // Tek pencere: iki pencere aynı seçimi paylaşırdı
            CommandGroup(replacing: .newItem) {
                Button("DevClean Penceresi") { menuBar.showMainWindow() }
                    .keyboardShortcut("n")
            }
            CommandGroup(after: .toolbar) {
                Toggle("Menü Çubuğunda Göster", isOn: $menuBar.isShown)
            }
            // ⌘1–⌘5 ile sekmeler arasında geçiş
            CommandMenu("Git") {
                ForEach(Array(AppTab.allCases.enumerated()), id: \.element) { index, item in
                    Button(item.rawValue) { delegate.viewModel.tab = item }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
                }
            }
        }

        MenuBarExtra(isInserted: $menuBar.isShown) {
            MenuBarView(menuBar: menuBar)
        } label: {
            MenuBarLabel(menuBar: menuBar)
        }
        .menuBarExtraStyle(.window)
    }
}
