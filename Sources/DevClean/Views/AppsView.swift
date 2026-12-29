import SwiftUI

// MARK: - Uygulamalar
// Launchpad gibi simge ızgarası; seçilen uygulamanın bütün dosyaları panelde toplanır.

struct AppsView: View {
    var viewModel: DashboardViewModel
    @State private var searchText = ""
    @State private var confirmRemoval = false

    private var apps: [InstalledApp] {
        searchText.isEmpty ? viewModel.installedApps
            : viewModel.installedApps.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    private var selected: [AppJunkItem] { viewModel.appJunkItems.filter(\.isSelected) }
    private var selectedSize: Int64 { selected.reduce(0) { $0 + $1.size } }

    var body: some View {
        CanvasLayout { canvas } panel: { panel }
            .onAppear {
                if viewModel.installedApps.isEmpty, !viewModel.isScanningApps { viewModel.startAppsScan() }
            }
            .confirmationDialog(
                "\(viewModel.selectedAppForUninstall?.name ?? "Uygulama") kaldırılsın mı?",
                isPresented: $confirmRemoval, titleVisibility: .visible
            ) {
                Button("Kaldır", role: .destructive) { viewModel.uninstallSelectedApp() }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Seçilen \(selected.count) öğe (\(ByteFormatter.format(selectedSize))) kaldırılacak. Uygulama paketi Çöp Kutusu'na taşınır; diğer dosyalar kalıcı olarak silinir.")
            }
    }

    @ViewBuilder
    private var canvas: some View {
        if viewModel.isScanningApps {
            OrbStage(
                color: ColorPalette.idle, level: 0.5, icon: "square.grid.2x2",
                title: "Uygulamalar taranıyor…", message: "Boyutları hesaplanıyor.", isFlowing: true
            )
        } else {
            VStack(spacing: 12) {
                NativeSearchField(text: $searchText, placeholder: "Uygulama ara")
                    .frame(width: 280)
                    .padding(.top, 8)
                if apps.isEmpty {
                    PanelHint(icon: "app.dashed", title: "Uygulama bulunamadı", message: "Başka bir ad dene.")
                } else {
                    TileGrid {
                        ForEach(apps) { app in
                            IconTile(
                                path: app.appPath, title: app.name,
                                // Sistem uygulamalarında (Safari gibi) boyut ölçülemez
                                detail: app.size > 0 ? app.formattedSize : "Sistem uygulaması",
                                isSelected: viewModel.selectedAppForUninstall?.id == app.id
                            ) { viewModel.selectAppForUninstall(app) }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var panel: some View {
        if let app = viewModel.selectedAppForUninstall {
            PanelScaffold {
                HStack(spacing: 14) {
                    AppIconView(path: app.appPath, size: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).font(.title2.weight(.bold)).lineLimit(2)
                        Text("Sürüm \(app.version)").font(.callout).foregroundStyle(.secondary)
                    }
                }
                PanelTotal(caption: "Kaldırılacak", value: ByteFormatter.format(selectedSize))
            } content: {
                if viewModel.isScanningAppJunk {
                    ProgressView("İlişkili dosyalar aranıyor…")
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 30)
                } else {
                    ForEach(viewModel.appJunkItems) { item in
                        PanelRow(
                            title: item.name, detail: (item.path.path as NSString).abbreviatingWithTildeInPath,
                            size: item.size, isSelected: item.isSelected, truncation: .middle,
                            tooltip: item.path.path, revealURL: item.path
                        ) { viewModel.toggleAppJunkSelection(item.id) }
                    }
                }
            } footer: {
                PanelButton(title: "Kaldır…") { confirmRemoval = true }
                    .disabled(selected.isEmpty || viewModel.isScanningAppJunk || viewModel.isBusy)
            }
        } else {
            PanelHint(
                icon: "cursorarrow.click.2", title: "Uygulama seç",
                message: "Uygulamayla birlikte destek dosyaları, önbellekleri ve tercihleri de burada listelenir."
            )
        }
    }
}
