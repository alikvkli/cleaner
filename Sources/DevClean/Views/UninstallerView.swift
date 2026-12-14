import SwiftUI
import AppKit

// MARK: - Uygulama Temizliği
// macOS yönergelerine göre: yerel kaynak listesi (seçim vurgusu sistemden), arama alanı,
// gruplanmış öğe listesi, yerel onay kutuları ve onay penceresi isteyen "Kaldır…" düğmesi.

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
                .frame(width: 280)
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            if viewModel.installedApps.isEmpty { viewModel.startAppsScan() }
        }
    }

    // MARK: - Sol: Uygulama listesi

    private var appList: some View {
        VStack(spacing: 0) {
            NativeSearchField(text: $searchText, placeholder: "Ara")
                .padding(.horizontal, 10)
                .padding(.vertical, 8)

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
            VStack(spacing: 0) {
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
                    .padding(24)
                }
                if !viewModel.isScanningAppJunk { bottomBar(app) }
            }
        } else {
            ContentUnavailableView(
                "Uygulama Seçin",
                systemImage: "app.badge.checkmark",
                description: Text("Kaldırmak istediğiniz uygulamayı listeden seçin. Uygulamayla birlikte destek dosyaları, önbellekleri ve tercihleri de bulunur.")
            )
        }
    }

    private func header(_ app: InstalledApp) -> some View {
        HStack(spacing: 14) {
            AppIconView(path: app.appPath, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.name)
                    .font(.title2.weight(.semibold))
                Text("Sürüm \(app.version) · \(app.bundleId)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Button("Finder'da Göster") {
                    NSWorkspace.shared.activateFileViewerSelecting([app.appPath])
                }
                .buttonStyle(.link)
                .font(.callout)
            }
            Spacer()
        }
    }

    private var itemsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Kaldırılacak Öğeler")
                .font(.headline)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(viewModel.appJunkItems.enumerated()), id: \.element.id) { index, junk in
                    if index > 0 { Divider().padding(.leading, 66) }
                    junkRow(junk)
                }
            }
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ColorPalette.cardBackground))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text("Uygulama paketi Çöp Kutusu'na taşınır. Diğer öğeler kalıcı olarak silinir; uygulama yeniden yüklenirse ayarları sıfırdan oluşturulur.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func junkRow(_ junk: AppJunkItem) -> some View {
        HStack(spacing: 12) {
            NativeCheckbox(state: junk.isSelected ? .on : .off) {
                viewModel.toggleAppJunkSelection(junk.id)
            }
            .frame(width: 16)

            Image(nsImage: NSWorkspace.shared.icon(forFile: junk.path.path))
                .resizable()
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(junk.name)
                Text(abbreviated(junk.path.path))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            Text(junk.formattedSize)
                .monospacedDigit()
                .foregroundStyle(junk.isSelected ? .primary : .secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { viewModel.toggleAppJunkSelection(junk.id) }
        .contextMenu {
            Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([junk.path]) }
        }
        .help(junk.path.path)
    }

    private func bottomBar(_ app: InstalledApp) -> some View {
        let selected = viewModel.appJunkItems.filter(\.isSelected)
        let total = selected.reduce(Int64(0)) { $0 + $1.size }
        return VStack(spacing: 0) {
            Divider()
            HStack {
                Text(selected.isEmpty ? "Hiçbir öğe seçilmedi"
                     : "\(selected.count) öğe seçildi · \(ByteFormatter.format(total))")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                Button("Kaldır…") { confirmRemoval = true }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selected.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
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
