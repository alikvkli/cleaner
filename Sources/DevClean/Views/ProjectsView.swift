import SwiftUI
import AppKit

// MARK: - Projeler
// Baloncuk = projenin yeniden üretilebilen klasörleri. Turuncu: kodu yalnızca bu Mac'te olan proje.

struct ProjectsView: View {
    var viewModel: DashboardViewModel
    @State private var focus: String?
    /// Onay bekleyen projeler
    @State private var pending: [DevProject] = []
    @State private var confirmSleep = false
    @State private var didCopy = false
    @State private var terminalFailed = false

    private static let maxBubbles = 14
    private var model: ProjectsModel { viewModel.projects }

    var body: some View {
        Group {
            if model.isScanning {
                scanning
            } else if !model.hasScanned {
                idle
            } else if model.projects.isEmpty {
                OrbStage(
                    color: ColorPalette.idle, level: 0.3, icon: "folder", title: "Proje bulunamadı",
                    message: "Ev klasöründe Git deposu veya proje dosyası içeren bir klasör yok."
                )
            } else {
                CanvasLayout { canvas } panel: {
                    if let project = model.projects.first(where: { $0.id == focus }) { projectPanel(project) } else { summaryPanel }
                }
            }
        }
        .onChange(of: focus) { _, _ in didCopy = false; terminalFailed = false }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refreshSleep() }
        .confirmationDialog(
            pending.count == 1 ? "\(pending[0].name) uyutulsun mu?" : "\(pending.count) proje uyutulsun mu?",
            isPresented: $confirmSleep, titleVisibility: .visible
        ) {
            Button("Uyut (\(ByteFormatter.format(pending.reduce(0) { $0 + $1.size })))") { viewModel.sleepProjects(pending) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kodun yerinde kalır. Yeniden kurulabilen klasörler Çöp Kutusu'na taşınır; yer, çöpü boşaltınca açılır. Uyandırmak için paketlerin yeniden inmesi gerekir. Proje açıksa önce kapat.")
        }
    }

    // MARK: - Başlangıç

    private var idle: some View {
        VStack(spacing: 34) {
            Button { viewModel.startProjectScan() } label: {
                Orb(color: ColorPalette.idle, level: 0.5) {
                    Text("Projelere Bak").font(.system(size: 34, weight: .bold))
                }
                .frame(width: 300, height: 300)
            }
            .buttonStyle(OrbButtonStyle())
            .keyboardShortcut(.defaultAction)
            VStack(spacing: 8) {
                Text("Kodun güvende mi?").font(.largeTitle.weight(.bold))
                Text("Göndermediğin değişiklikleri bulur, ara verdiğin projeleri uyutur.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scanning: some View {
        VStack(spacing: 24) {
            OrbStage(
                color: ColorPalette.idle, level: model.total > 0 ? Double(model.done) / Double(model.total) : 0.05,
                icon: "folder", title: model.total > 0 ? "\(model.done) / \(model.total) proje" : "Projeler aranıyor…",
                message: model.currentName, isFlowing: true
            )
            PanelButton(title: "Durdur", prominent: false) { model.cancel() }
                .keyboardShortcut(.cancelAction)
                .frame(width: 220)
                .padding(.bottom, 40)
        }
    }

    // MARK: - Tuval

    @ViewBuilder
    private var canvas: some View {
        let shown = model.projects.filter { $0.size > 0 }.prefix(Self.maxBubbles)
        if shown.isEmpty {
            OrbStage(
                color: ColorPalette.clean, level: 1, icon: "moon.zzz.fill", title: "Uyutulacak bir şey yok",
                message: "Projelerinde yeniden üretilebilen klasör bulunmuyor."
            )
        } else {
            BubbleMap(
                bubbles: shown.map { project in
                    Bubble(
                        id: project.id, title: project.name, size: project.size, level: 0.6, color: color(project),
                        icon: .symbol(project.git.isPushed ? "folder.fill" : "exclamationmark.triangle.fill"),
                        note: project.git.isPushed ? "kodun gönderilmiş" : project.git.warnings.joined(separator: ", ")
                    )
                },
                focus: $focus, namesSmallBubbles: true
            )
            .padding(16)
        }
    }

    private func color(_ project: DevProject) -> Color {
        if project.isAsleep { return ColorPalette.color(for: .system) }
        return project.git.isPushed ? ColorPalette.idle : ColorPalette.warning
    }

    // MARK: - Özet

    private var summaryPanel: some View {
        let atRisk = model.atRisk, forgotten = model.forgotten
        let rest = model.projects.filter { $0.git.isPushed && !$0.isAsleep }
        let asleep = model.asleep.filter(\.git.isPushed)
        return PanelScaffold {
            PanelTotal(
                caption: "Uyutunca kazanılır", value: ByteFormatter.format(model.totalSize),
                note: atRisk.isEmpty ? "Bütün projelerinin kodu gönderilmiş" : "\(atRisk.count) projede yalnızca bu Mac'te olan kod var"
            )
        } content: {
            if !atRisk.isEmpty {
                PanelSection(title: "Yalnızca bu Mac'te", note: "Göndermeden silersen kaybolur. Uyutmak koda dokunmaz.") { EmptyView() }
                ForEach(atRisk) { row($0, detail: $0.git.warnings.joined(separator: " · ")) }
            }
            if !rest.isEmpty {
                PanelSection(title: "Gönderilmiş", note: "Uzak deponun son bilinen haline göre.") { EmptyView() }
                ForEach(rest) { row($0, detail: lastUsed($0)) }
            }
            if !asleep.isEmpty {
                PanelSection(title: "Uykuda", note: "Devam etmek için aç ve uyandır.") { EmptyView() }
                ForEach(asleep) { row($0, detail: "Uykuda · \(lastUsed($0))") }
            }
        } footer: {
            PanelButton(title: forgotten.isEmpty ? "Uyutmak İçin Proje Seç" : "Unutulmuş \(forgotten.count) Projeyi Uyut…") { ask(forgotten) }
                .disabled(forgotten.isEmpty || viewModel.isBusy)
                .help("Altı aydır dokunulmamış projeler")
        }
    }

    private func row(_ project: DevProject, detail: String) -> some View {
        PanelLinkRow(
            title: project.name, detail: detail, value: project.size > 0 ? ByteFormatter.format(project.size) : "", color: color(project)
        ) { focus = project.id }
            .help(project.root.path)
    }

    private func lastUsed(_ project: DevProject) -> String {
        guard let date = project.lastUsed else { return "Son kullanım bilinmiyor" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "tr_TR")
        return "\(f.localizedString(for: date, relativeTo: Date())) kullanıldı"
    }

    // MARK: - Tek proje

    private func projectPanel(_ project: DevProject) -> some View {
        let steps = project.sleep.map { WakePlan.steps(for: $0.folders, root: project.root.path) } ?? []
        return PanelScaffold {
            PanelTitle(title: project.name, subtitle: lastUsed(project), back: { focus = nil }) {
                Image(systemName: project.isAsleep ? "moon.zzz.fill" : "folder.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(color(project))
                    .accessibilityHidden(true)
            }
        } content: {
            PanelSection(title: "Kod") {
                Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([project.root]) }
            }
            if project.git.isPushed {
                line("Bütün commit'ler gönderilmiş", "checkmark.circle.fill", ColorPalette.clean)
            } else {
                ForEach(project.git.warnings, id: \.self) { line($0, "exclamationmark.triangle.fill", ColorPalette.warning) }
            }
            if !project.folders.isEmpty {
                PanelSection(title: "Uyutunca taşınır", note: "Yeniden kurulabilen klasörler.") {
                    Text(ByteFormatter.format(project.size)).foregroundStyle(.secondary)
                }
                ForEach(project.folders) { folder in
                    HStack {
                        Text(folder.name).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text(ByteFormatter.format(folder.size)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .help(folder.path)
                }
            }
            if project.isAsleep {
                PanelSection(title: "Uyandırma", note: steps.isEmpty
                             ? "Kurulum gerekmiyor; eksik klasörler ilk derlemede oluşur."
                             : "Bu komutlar Terminal'de çalışır ve paketleri yeniden indirir.") {
                    if !steps.isEmpty {
                        Button(didCopy ? "Kopyalandı" : "Kopyala") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(WakePlan.oneLine(steps), forType: .string)
                            didCopy = true
                        }
                    }
                }
                ForEach(steps) { step in
                    Text(step.command)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .help(step.directory)
                }
                if terminalFailed { line("Terminal açılamadı; komutu kopyalayıp çalıştır", "exclamationmark.triangle.fill", ColorPalette.warning) }
            }
        } footer: {
            if project.isAsleep, !steps.isEmpty {
                PanelButton(title: "Terminalde Uyandır") { terminalFailed = !viewModel.wake(steps) }
            } else {
                PanelButton(title: project.size > 0 ? "Uyut (\(ByteFormatter.format(project.size)))…" : "Uyutulacak Klasör Yok") { ask([project]) }
                    .disabled(project.size == 0 || viewModel.isBusy)
            }
        }
    }

    private func line(_ text: String, _ icon: String, _ color: Color) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: icon).foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
    }

    private func ask(_ projects: [DevProject]) {
        pending = projects
        confirmSleep = !projects.isEmpty
    }
}
