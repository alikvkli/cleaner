import AppKit
import ServiceManagement
import SwiftUI
import UserNotifications

// MARK: - Menü Çubuğu
// Boş alanı izler, azalınca haber verir. Buradan hiçbir şey silinmez; temizlik hep ana pencerede onaylanır.

@Observable
@MainActor
final class MenuBarController: NSObject {
    let viewModel: DashboardViewModel

    /// Simge kapalıysa pencere kapanınca Dock simgesi kalır; yoksa uygulamaya ulaşılamaz
    var isShown: Bool {
        didSet {
            UserDefaults.standard.set(isShown, forKey: Key.shown)
            if !isShown { NSApplication.shared.setActivationPolicy(.regular) }
        }
    }
    private(set) var alertsEnabled: Bool { didSet { UserDefaults.standard.set(alertsEnabled, forKey: Key.alerts) } }
    var thresholdGB: Int { didSet { UserDefaults.standard.set(thresholdGB, forKey: Key.threshold) } }
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    /// İzin verilmediğinde gösterilen açıklama
    private(set) var note = ""

    @ObservationIgnored private var openWindow: (() -> Void)?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var isChecking = false

    private enum Key {
        static let shown = "devclean.menuBar", alerts = "devclean.diskAlerts"
        static let threshold = "devclean.diskThreshold", lastAlert = "devclean.lastDiskAlert"
    }

    init(viewModel: DashboardViewModel) {
        self.viewModel = viewModel
        let saved = UserDefaults.standard
        isShown = saved.object(forKey: Key.shown) as? Bool ?? true
        alertsEnabled = saved.bool(forKey: Key.alerts)
        thresholdGB = saved.object(forKey: Key.threshold) as? Int ?? 20
        super.init()
    }

    func start() {
        UNUserNotificationCenter.current().delegate = self
        observeWindows()
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.check() }
        }
        Task { await check() }
    }

    var isLow: Bool {
        guard let disk = viewModel.diskStats, disk.total > 0 else { return false }
        return disk.free < Int64(thresholdGB) * 1_000_000_000
    }

    // MARK: - Uyarı

    private func check() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        viewModel.refreshDiskStats()
        let last = UserDefaults.standard.object(forKey: Key.lastAlert) as? Date
        guard isShown, alertsEnabled, !viewModel.isBusy, let disk = viewModel.diskStats, disk.total > 0,
              DiskAlertPolicy.shouldAlert(free: disk.free, thresholdGB: thresholdGB, last: last) else { return }

        let safe = await viewModel.reclaimableInBackground()
        let content = UNMutableNotificationContent()
        content.title = "Diskte \(DiskAlertPolicy.shortFree(disk.free)) kaldı"
        content.body = safe > 0
            ? "\(ByteFormatter.format(safe)) güvenle açılabilir. Bakmak için tıkla."
            : "Yer açabileceğin yerlere bakmak için tıkla."
        if let growth = viewModel.growth, let top = growth.categories.first {
            content.body += " \(growth.period) en çok büyüyen: \(top.type.displayName) (+\(ByteFormatter.format(top.growth)))."
        }
        do {
            try await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "devclean.lowDisk", content: content, trigger: nil))
            UserDefaults.standard.set(Date(), forKey: Key.lastAlert)
        } catch {
            note = "Bildirim gönderilemedi: \(error.localizedDescription)"
        }
    }

    func setAlerts(_ on: Bool) {
        note = ""
        guard on else { alertsEnabled = false; return }
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            alertsEnabled = granted
            if granted {
                await check()
            } else {
                note = "Sistem Ayarları › Bildirimler'den DevClean'e izin ver."
            }
        }
    }

    func setOpensAtLogin(_ on: Bool) {
        note = ""
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            note = "Ayarlanamadı: \(error.localizedDescription)"
        }
        refreshLoginState()
        if on, SMAppService.mainApp.status == .requiresApproval {
            note = "Sistem Ayarları › Genel › Giriş Öğeleri'nden DevClean'e izin ver."
        }
    }

    /// Sistem Ayarları'ndan da değiştirilebilir; menü her açıldığında yeniden okunur
    func refreshLoginState() { opensAtLogin = SMAppService.mainApp.status == .enabled }

    // MARK: - Pencere

    func rememberOpenAction(_ action: @escaping () -> Void) { openWindow = action }

    func showMainWindow() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        if let window = Self.mainWindows.first {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else if let openWindow {
            openWindow()
        } else {
            NSWorkspace.shared.open(Bundle.main.bundleURL)
        }
        app.activate(ignoringOtherApps: true)
    }

    /// Mac açılırken başlatıldıysa pencere göstermeden menü çubuğunda bekler
    func hideAfterLoginLaunch() {
        guard isShown else { return }
        Self.mainWindows.forEach { $0.close() }
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    private static var mainWindows: [NSWindow] {
        NSApplication.shared.windows.filter {
            $0.styleMask.contains(.titled) && !($0 is NSPanel) && ($0.isVisible || $0.isMiniaturized)
        }
    }

    /// Pencere yokken Dock'ta yer kaplamaz
    private func observeWindows() {
        let center = NotificationCenter.default
        _ = center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(200)) // kapanan pencere listeden düşsün
                guard let self, self.isShown, Self.mainWindows.isEmpty else { return }
                NSApplication.shared.setActivationPolicy(.accessory)
            }
        }
        _ = center.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                if !Self.mainWindows.isEmpty { NSApplication.shared.setActivationPolicy(.regular) }
            }
        }
    }
}

extension MenuBarController: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            self.viewModel.tab = .clean
            self.showMainWindow()
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}

// MARK: - Uygulama Yaşam Döngüsü

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Kısayollar için. SwiftUI kendi temsilcisini kullandığından NSApp.delegate buraya dönüştürülemez.
    private(set) static weak var current: AppDelegate?

    let viewModel = DashboardViewModel()
    private(set) lazy var menuBar = MenuBarController(viewModel: viewModel)

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.current = self
        menuBar.start()
        let event = NSAppleEventManager.shared().currentAppleEvent
        let isLogin = event?.eventID == AEEventID(kAEOpenApplication)
            && event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
        if isLogin { DispatchQueue.main.async { self.menuBar.hideAfterLoginLaunch() } }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
