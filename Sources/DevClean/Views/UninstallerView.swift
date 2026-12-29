import SwiftUI
import AppKit

// MARK: - Uygulama Temizliği
// Solda yüzen cam uygulama listesi (seçim vurgusu sistemden), sağda kaldırılacak öğeler
// ve onay penceresi isteyen "Kaldır…" düğmesini taşıyan yüzen çubuk.

struct UninstallerView: View {
    var viewModel: DashboardViewModel
    @State private var searchText = ""
    @State private var confirmRemoval = false

    private var filteredApps: [InstalledApp] {
        searchText.isEmpty ? viewModel.installedApps
            : viewModel.installedApps.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        HStack(spacing: 0) {
            appList
                .frame(width: 270)
                .clipShape(RoundedRectangle(cornerRadius: GlassMetrics.cardRadius, style: .continuous))
                .glassPanel()
                .padding([.leading, .vertical], 14)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Uygulama Temizliği")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { viewModel.startAppsScan() } label: {
                    Label("Yeniden Tara", systemImage: "arrow.clockwise")
                }
                .help("Uygulama listesini yenile (⌘R)")
                .keyboardShortcut("r")
                .disabled(viewModel.isScanningApps || viewModel.showCleaningProgress)
            }
        }
        .onAppear {
            if viewModel.installedApps.isEmpty { viewModel.startAppsScan() }
        }
    }

    // MARK: - Sol: Uygulama listesi

    private var appList: some View {
        VStack(spacing: 0) {
            NativeSearchField(text: $searchText, placeholder: "Ara")
                .padding(12)

            if viewModel.isScanningApps {
                ProgressView("Uygulamalar taranıyor…")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.installedApps.isEmpty {
                ContentUnavailableView {
                    Label("Uygulama Bulunamadı", systemImage: "app.dashed")
                } actions: {
                    Button("Yeniden Tara") { viewModel.startAppsScan() }
                }
            } else {
                List(filteredApps, selection: Binding(
                    get: { viewModel.selectedAppForUninstall },
                    set: { if let app = $0 { viewModel.selectAppForUninstall(app) } }
                )) { app in
                    HStack(spacing: 8) {
                        AppIconView(path: app.appPath, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(app.name)
                                .lineLimit(1)
                            // Sistem uygulamalarında (Safari gibi) boyut ölçülemez; "0 bytes" gösterilmez
                            Text(app.size > 0 ? app.formattedSize : "Sistem uygulaması")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    .tag(app)
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .alternatingRowBackgrounds(.disabled)
                .overlay {
                    if filteredApps.isEmpty { ContentUnavailableView.search(text: searchText) }
                }
            }
        }
    }

    // MARK: - Sağ: Ayrıntı

    @ViewBuilder
    private var detail: some View {
        if let app = viewModel.selectedAppForUninstall {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header(app)

                    if viewModel.isScanningAppJunk {
                        ProgressView("İlişkili dosyalar aranıyor…")
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else {
                        itemsSection
                    }
                }
                .padding(14)
            }
            .floatingBar {
                if !viewModel.isScanningAppJunk { bottomBar(app) }
            }
        } else {
            PlaceholderView(
                icon: "app.badge.checkmark", title: "Uygulama seç",
                message: "Kaldırmak istediğin uygulamayı listeden seç. Destek dosyaları, önbellekleri ve tercihleri de bulunur."
            )
        }
    }

    private func header(_ app: InstalledApp) -> some View {
        GlassCard {
            HStack(spacing: 14) {
                AppIconView(path: app.appPath, size: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text(app.name)
                        .font(.title2.weight(.semibold))
                    Text("Sürüm \(app.version) · \(app.bundleId)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 12)
                Button("Finder'da Göster") {
                    NSWorkspace.shared.activateFileViewerSelecting([app.appPath])
                }
                .panelButton()
            }
        }
    }

    private var itemsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Kaldırılacak Öğeler") {
                Text("\(viewModel.appJunkItems.count) öğe")
            }

            VStack(spacing: 0) {
                ForEach(viewModel.appJunkItems) { junk in
                    ItemRow(
                        title: junk.name, detail: abbreviated(junk.path.path),
                        size: junk.size, isSelected: junk.isSelected,
                        detailTruncation: .middle, tooltip: junk.path.path, revealURL: junk.path,
                        toggle: { viewModel.toggleAppJunkSelection(junk.id) }
                    ) {
                        AppIconView(path: junk.path, size: 26)
                    }
                }
            }
            .padding(.vertical, 6)
            .contentPanel()

            Text("Uygulama paketi Çöp Kutusu'na taşınır. Diğer öğeler kalıcı olarak silinir; uygulama yeniden yüklenirse ayarları sıfırdan oluşturulur.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
        }
    }

    private func bottomBar(_ app: InstalledApp) -> some View {
        let selected = viewModel.appJunkItems.filter(\.isSelected)
        let total = selected.reduce(Int64(0)) { $0 + $1.size }
        return SelectionBar(count: selected.count, size: total) {
            Button("Kaldır…") { confirmRemoval = true }
                .keyboardShortcut(.defaultAction)
                .disabled(selected.isEmpty || viewModel.isBusy)
        }
        .confirmationDialog(
            "\(app.name) kaldırılsın mı?",
            isPresented: $confirmRemoval,
            titleVisibility: .visible
        ) {
            Button("Kaldır", role: .destructive) { viewModel.uninstallSelectedApp() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Seçilen \(selected.count) öğe (\(ByteFormatter.format(total))) kaldırılacak. Uygulama paketi Çöp Kutusu'na taşınır; diğer dosyalar kalıcı olarak silinir.")
        }
    }

    private func abbreviated(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}

// MARK: - Uygulama simgesi (Finder ile aynı kaynak)

struct AppIconView: View {
    let path: URL
    var size: CGFloat = 32

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: path.path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

// MARK: - Yerel arama alanı (NSSearchField)

struct NativeSearchField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = placeholder
        field.controlSize = .large
        field.delegate = context.coordinator
        field.sendsSearchStringImmediately = true
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        if field.stringValue != text { field.stringValue = text }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ note: Notification) {
            if let field = note.object as? NSSearchField { text.wrappedValue = field.stringValue }
        }
    }
}
