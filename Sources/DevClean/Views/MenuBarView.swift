import SwiftUI
import AppKit

// MARK: - Menü Çubuğu Simgesi

struct MenuBarLabel: View {
    var menuBar: MenuBarController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: menuBar.isLow ? "externaldrive.badge.exclamationmark" : "internaldrive")
            if let disk = menuBar.viewModel.diskStats { Text(DiskAlertPolicy.shortFree(disk.free)) }
        }
        .accessibilityLabel("DevClean, boş alan")
        .onAppear { menuBar.rememberOpenAction { openWindow(id: "main") } }
    }
}

// MARK: - Menü Çubuğu Paneli

struct MenuBarView: View {
    @Bindable var menuBar: MenuBarController
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    private var viewModel: DashboardViewModel { menuBar.viewModel }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let disk = viewModel.diskStats {
                PanelTotal(caption: "Boş alan", value: ByteFormatter.format(disk.free), note: status)
                DiskBar(disk: disk)
            }
            action
            Divider()
            settings
            Divider()
            HStack {
                Button("DevClean'i Aç", action: open)
                Spacer()
                Button("Çık") { NSApplication.shared.terminate(nil) }
                    .disabled(viewModel.showCleaningProgress)
            }
            .buttonStyle(.borderless)
        }
        .padding(18)
        .frame(width: 320)
        .onAppear {
            viewModel.refreshDiskStats()
            menuBar.refreshLoginState()
            menuBar.rememberOpenAction { openWindow(id: "main") }
        }
    }

    private var safeSize: Int64 { CleanPlan(results: viewModel.scanResults).safeSize }

    private var status: String {
        if viewModel.showCleaningProgress { return "Temizleniyor…" }
        if viewModel.isScanning { return "Taranıyor · \(ByteFormatter.format(viewModel.scanFoundSize)) bulundu" }
        if viewModel.scanResults.isEmpty { return "Ne kadar yer açılabileceğini görmek için tara." }
        return safeSize > 0 ? "\(ByteFormatter.format(safeSize)) güvenle açılabilir" : "Seçili temizlenecek bir şey yok"
    }

    @ViewBuilder
    private var action: some View {
        if viewModel.isScanning {
            PanelButton(title: "Durdur", prominent: false) { viewModel.cancelScan() }
        } else if viewModel.hasResults {
            PanelButton(title: "Gözden Geçir…", action: open)
        } else {
            PanelButton(title: "Tara") { viewModel.startScan() }
                .disabled(viewModel.isBusy)
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            setting("Disk azalınca haber ver", isOn: Binding(get: { menuBar.alertsEnabled }, set: { menuBar.setAlerts($0) }))
            if menuBar.alertsEnabled {
                Picker("Sınır", selection: $menuBar.thresholdGB) {
                    ForEach(DiskAlertPolicy.thresholds, id: \.self) { Text("\($0) GB altı").tag($0) }
                }
            }
            setting("Mac açılınca başlat", isOn: Binding(get: { menuBar.opensAtLogin }, set: { menuBar.setOpensAtLogin($0) }))
            if !menuBar.note.isEmpty {
                Text(menuBar.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func setting(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }

    private func open() {
        viewModel.tab = .clean
        dismiss()
        menuBar.showMainWindow()
    }
}
