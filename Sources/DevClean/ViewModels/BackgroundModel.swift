import Foundation
import Observation

// MARK: - Arka Plan Durumu

enum BackgroundMode: String, CaseIterable {
    case ports = "Portlar"
    case startup = "Açılışta Çalışanlar"
}

@Observable
@MainActor
final class BackgroundModel {
    var mode: BackgroundMode = .ports
    private(set) var processes: [PortProcess] = []
    private(set) var startupItems: [StartupItem] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var portsFailed = false
    /// Üzerinde işlem süren öğe
    private(set) var busyID: String?
    var message: String?
    /// Kibarca kapanmayan süreç; zorla kapatma ancak o zaman önerilir
    private(set) var stubborn: Int32?

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        message = nil
        stubborn = nil
        Task {
            await load()
            isLoading = false
            hasLoaded = true
        }
    }

    private func load() async {
        async let ports = PortService.list()
        async let startup = StartupService.list()
        let found = await ports
        portsFailed = found == nil
        processes = found ?? []
        startupItems = await startup
    }

    func stop(_ process: PortProcess, force: Bool = false) {
        guard busyID == nil else { return }
        busyID = "\(process.pid)"
        message = nil
        Task {
            let error = await PortService.stop(process, force: force)
            await load()
            message = error
            stubborn = error != nil && processes.contains { $0.pid == process.pid } ? process.pid : nil
            busyID = nil
        }
    }

    func setEnabled(_ enabled: Bool, _ item: StartupItem) {
        guard busyID == nil else { return }
        busyID = item.id
        message = nil
        Task {
            message = await StartupService.setEnabled(enabled, item)
            await load()
            busyID = nil
        }
    }
}
