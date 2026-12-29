import AppIntents
import Foundation

// MARK: - Kısayollar
// Hiçbiri silme yapmaz; temizlik her zaman uygulamadaki onaydan geçer.

struct StartScanIntent: AppIntent {
    static var title: LocalizedStringResource = "Taramayı Başlat"
    static var description = IntentDescription("DevClean'i açar ve temizlenebilecek alanı arar. Hiçbir şey silmez.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let app = AppDelegate.current else { return .result() }
        app.menuBar.showMainWindow()
        app.viewModel.tab = .clean
        app.viewModel.startScan()
        return .result()
    }
}

struct FreeSpaceIntent: AppIntent {
    static var title: LocalizedStringResource = "Boş Disk Alanını Getir"
    static var description = IntentDescription("Diskteki boş alanı GB olarak verir. Örneğin az kaldığında bildirim göstermek için kullanılabilir.")

    func perform() async throws -> some IntentResult & ReturnsValue<Double> {
        let gigabytes = Double(FileSizeService.freeDiskSpace()) / 1_000_000_000
        return .result(value: (gigabytes * 10).rounded() / 10)
    }
}

struct PortsIntent: AppIntent {
    static var title: LocalizedStringResource = "Açık Portları Getir"
    static var description = IntentDescription("Senin başlattığın sunucuları ve portlarını listeler.")

    func perform() async throws -> some IntentResult & ReturnsValue<[String]> {
        guard let processes = await PortService.list() else { throw ShellService.ShellError(message: "Portlar okunamadı") }
        return .result(value: processes.filter(\.isDevServer).map { "\($0.title) \($0.name)" })
    }
}

struct DevCleanShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartScanIntent(), phrases: ["\(.applicationName) ile tara"],
            shortTitle: "Taramayı Başlat", systemImageName: "magnifyingglass"
        )
        AppShortcut(
            intent: FreeSpaceIntent(), phrases: ["\(.applicationName) boş alan"],
            shortTitle: "Boş Alan", systemImageName: "internaldrive"
        )
    }
}
