import SwiftUI
import AppKit
import ServiceManagement

// MARK: - Arka Plan
// Portlar: baloncuk = süreç, büyüklük = kullandığı bellek. Açılışta çalışanlar: aç/kapat listesi.

struct BackgroundView: View {
    var viewModel: DashboardViewModel
    @State private var focusPID: Int32?
    @State private var confirmStop = false

    private var model: BackgroundModel { viewModel.background }

    var body: some View {
        @Bindable var model = viewModel.background
        VStack(spacing: 8) {
            ModePicker(selection: $model.mode)
            if !model.hasLoaded {
                OrbStage(color: ColorPalette.idle, level: 0.5, icon: "bolt.horizontal", title: "Bakılıyor…",
                         message: "Dinleyen süreçler ve açılışta çalışanlar okunuyor.", isFlowing: true)
            } else {
                switch model.mode {
                case .ports: ports
                case .startup: startup
                }
            }
        }
        .onAppear { model.refresh() }
        .onChange(of: model.mode) { _, _ in focusPID = nil; model.message = nil }
        .confirmationDialog(
            "\(focused.map { "\($0.name) (\($0.title))" } ?? "Süreç") kapatılsın mı?", isPresented: $confirmStop, titleVisibility: .visible
        ) {
            if let process = focused {
                Button(model.stubborn == process.pid ? "Zorla Kapat" : "Kapat", role: .destructive) {
                    model.stop(process, force: model.stubborn == process.pid)
                }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(focused?.pid == model.stubborn && model.stubborn != nil
                 ? "Süreç kapanma isteğine uymadı. Zorla kapatınca kaydedilmemiş verisi kaybolabilir."
                 : "Sunucu durur ve portu boşalır. Bir araç onu ayakta tutuyorsa yeniden başlayabilir.")
        }
    }

    // MARK: - Portlar

    private var focused: PortProcess? { model.processes.first { $0.pid == focusPID } }

    @ViewBuilder
    private var ports: some View {
        if model.portsFailed {
            OrbStage(color: ColorPalette.warning, level: 0.5, icon: "exclamationmark.triangle", title: "Portlar okunamadı",
                     message: "Yenilemek için ⌘R'ye bas.")
        } else if model.processes.isEmpty {
            OrbStage(color: ColorPalette.clean, level: 1, icon: "checkmark", title: "Dinleyen süreç yok",
                     message: "Hesabında hiçbir port açık değil.")
        } else {
            CanvasLayout {
                BubbleMap(
                    bubbles: model.processes.sorted { $0.memory > $1.memory }.prefix(14).map { process in
                        Bubble(
                            id: process.pid, title: process.title, size: max(process.memory, 1), level: 0.6, color: color(process),
                            icon: .symbol(process.isDevServer ? "terminal.fill" : "app.fill"), note: process.name
                        )
                    },
                    focus: $focusPID, namesSmallBubbles: true
                )
                .padding(16)
            } panel: {
                if let focused { processPanel(focused) } else { portsPanel }
            }
        }
    }

    private func color(_ process: PortProcess) -> Color {
        process.isDevServer ? ColorPalette.idle : ColorPalette.color(for: .system)
    }

    private var portsPanel: some View {
        let servers = model.processes.filter(\.isDevServer), others = model.processes.filter { !$0.isDevServer }
        return PanelScaffold {
            PanelTotal(
                caption: "Geliştirme sunucuları", value: "\(servers.count)",
                note: "\(ByteFormatter.format(servers.reduce(0) { $0 + $1.memory })) bellek kullanıyor"
            )
        } content: {
            if !servers.isEmpty {
                PanelSection(title: "Senin başlattıkların", note: "Kapatmak için bir süreç seç.") { EmptyView() }
                ForEach(servers) { row($0) }
            }
            if !others.isEmpty {
                PanelSection(title: "Uygulamalar ve sistem", note: "Kendi pencerelerinden veya ayarlarından kapatılır.") { EmptyView() }
                ForEach(others) { row($0) }
            }
        } footer: { EmptyView() }
    }

    private func row(_ process: PortProcess) -> some View {
        PanelLinkRow(
            title: "\(process.title) · \(process.name)",
            detail: [process.folder.map { ($0 as NSString).lastPathComponent }, process.uptimeDescription].compactMap { $0 }.joined(separator: " · "),
            value: ByteFormatter.format(process.memory), color: color(process)
        ) { focusPID = process.pid }
    }

    private func processPanel(_ process: PortProcess) -> some View {
        let isBusy = model.busyID == "\(process.pid)"
        return PanelScaffold {
            PanelTitle(title: process.title, subtitle: "\(process.name) · \(process.uptimeDescription)", back: { focusPID = nil }) {
                Image(systemName: process.isDevServer ? "terminal.fill" : "app.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(color(process))
                    .accessibilityHidden(true)
            }
        } content: {
            info("Bellek", ByteFormatter.format(process.memory))
            info("Süreç numarası", "\(process.pid)")
            info("Kimler bağlanabilir", process.isOpenToNetwork ? "Ağındaki cihazlar" : "Yalnızca bu Mac")
            if let folder = process.folder { info("Klasör", (folder as NSString).abbreviatingWithTildeInPath) }
            info("Program", process.executable.isEmpty ? process.command : process.executable)
            if let message = model.message { note(message) }
        } footer: {
            if process.isDevServer {
                PanelButton(title: isBusy ? "Kapatılıyor…" : model.stubborn == process.pid ? "Zorla Kapat…" : "Süreci Kapat…") { confirmStop = true }
                    .disabled(model.busyID != nil)
            }
        }
    }

    private func info(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).lineLimit(2).truncationMode(.middle).textSelection(.enabled)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .help(value)
    }

    private func note(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(ColorPalette.warning)
            .padding(10)
    }

    // MARK: - Açılışta çalışanlar

    private var startup: some View {
        let items = model.startupItems
        return CanvasLayout {
            if items.isEmpty {
                OrbStage(color: ColorPalette.clean, level: 1, icon: "checkmark", title: "Arka plan görevi yok",
                         message: "Apple dışında kendiliğinden başlayan bir launchd görevi bulunamadı.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(items) { item in
                            StartupRow(item: item, isBusy: model.busyID != nil) { model.setEnabled($0, item) }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                }
            }
        } panel: {
            PanelScaffold {
                PanelTotal(caption: "Açık", value: "\(items.filter(\.isEnabled).count)", note: "\(items.count) arka plan görevi bulundu")
            } content: {
                if let message = model.message { note(message) }
                Text("Kapattığın görev hemen durur ve sonraki açılışta başlamaz. Dosyası silinmez; istediğinde yeniden açarsın.")
                    .foregroundStyle(.secondary)
                    .padding(10)
                if items.contains(where: \.isMissingProgram) {
                    note("Programı bulunamayan görevler, silinmiş bir uygulamadan kalmış olabilir.")
                }
                Text("Uygulamaların Giriş Öğeleri burada görünmez; macOS onları yalnızca Sistem Ayarları'nda gösterir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
            } footer: {
                PanelButton(title: "Giriş Öğeleri Ayarını Aç", prominent: false) { SMAppService.openSystemSettingsLoginItems() }
            }
        }
    }
}

private struct StartupRow: View {
    let item: StartupItem
    let isBusy: Bool
    let setEnabled: (Bool) -> Void

    var body: some View {
        HStack(spacing: 14) {
            AppIconView(path: URL(fileURLWithPath: item.appPath ?? item.program), size: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Text(item.isMissingProgram ? "Programı bulunamadı · \(item.scope.title)" : "\(item.schedule) · \(item.scope.title)")
                    .font(.caption)
                    .foregroundStyle(item.isMissingProgram ? ColorPalette.warning : .secondary)
            }
            Spacer(minLength: 12)
            if item.canToggle {
                Toggle(item.name, isOn: Binding(get: { item.isEnabled }, set: setEnabled))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .disabled(isBusy)
            } else {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.tertiary)
                    .help("Yönetici olarak çalışır; kendi uygulamasından yönetilir")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contextMenu {
            Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.plist)]) }
        }
        .help("\(item.label)\n\(item.program)")
    }
}
