import SwiftUI

@main
enum Main {
    /// Senkron giriş noktası: arayüz ana iş parçacığında doğrudan çalışır.
    /// (Async main içinde `MainActor.run { App.main() }` ana aktörü sonsuza dek meşgul tutar;
    /// o zaman `Task { @MainActor … }` işleri hiç çalışmaz ve tarama 0'da takılır.)
    static func main() {
        // Terminal komutu arayüz açmaz. `DevClean --scan` eski adıdır.
        let arguments = Array(CommandLine.arguments.dropFirst())
        let command: [String]
        if arguments.first == CommandLineTool.flag {
            command = Array(arguments.dropFirst())
        } else if arguments.contains("--scan") {
            command = ["scan"]
        } else {
            DevCleanApp.main()
            return
        }
        Task.detached { exit(await CommandLineTool.run(command)) }
        // Ana kuyruk açık kalır: ana aktöre dönen işler kilitlenmez
        dispatchMain()
    }
}

struct DevCleanApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var installMessage: String?

    var body: some Scene {
        // Bindable: menü çubuğundan ve menülerden değişen durum sahnelere yansır
        @Bindable var menuBar = delegate.menuBar

        WindowGroup(id: "main") {
            MainView(viewModel: delegate.viewModel)
                .frame(minWidth: 960, minHeight: 640)
                .alert("Terminal Komutu", isPresented: Binding(get: { installMessage != nil }, set: { if !$0 { installMessage = nil } })) {
                    Button("Tamam") {}
                } message: {
                    Text(installMessage ?? "")
                }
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
            CommandGroup(after: .appSettings) {
                Button("Terminal Komutunu Kur…") {
                    installMessage = CommandLineTool.install(executable: Bundle.main.executablePath ?? CommandLine.arguments[0])
                }
            }
            // ⌘1–⌘8 ile sekmeler arasında geçiş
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
