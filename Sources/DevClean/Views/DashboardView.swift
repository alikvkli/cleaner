import SwiftUI

// MARK: - Dashboard Görünümü

struct DashboardView: View {
    var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                GlassGroup {
                    VStack(spacing: GlassMetrics.spacing) {
                        if viewModel.hasResults { summaryWidget } else { welcomeWidget }
                        DiskAccessNotice(viewModel: viewModel)
                        DockerNotice(viewModel: viewModel)
                        systemWidgets
                    }
                }

                // Tüm sonuçlar tek ekranda (kategori bazlı açılır liste)
                if viewModel.hasResults {
                    AllResultsView(viewModel: viewModel)
                }
            }
            .padding(GlassMetrics.pagePadding)
        }
        .navigationTitle(Strings.dashboardTitle)
        .onAppear { viewModel.startPerformanceMonitoring() }
        .onDisappear { viewModel.stopPerformanceMonitoring() }
        // Ayarlardan dönünce izin durumu yeniden okunur
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
        }
    }

    // MARK: - Tarama özeti

    private var summaryWidget: some View {
        GlassCard(padding: 22) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 22) {
                    SelectionRing(
                        ratio: viewModel.totalCleanableSize > 0
                            ? Double(viewModel.totalSelectedSize) / Double(viewModel.totalCleanableSize) : 0
                    )
                    .frame(width: 96, height: 96)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Temizlenecek")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        AnimatedCounter(value: viewModel.totalSelectedSize)
                        Text("Toplam \(viewModel.formattedTotalSize) bulundu · \(viewModel.categoriesWithContent.count) kategori")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 12)

                    VStack(spacing: 8) {
                        Button {
                            viewModel.categoryToClean = nil
                            viewModel.showCleanConfirm = true
                        } label: {
                            Text("Temizle…").frame(minWidth: 110)
                        }
                        .panelButton(prominent: true)
                        .disabled(viewModel.totalSelectedSize == 0)

                        Button { viewModel.startScan() } label: {
                            Text("Yeniden Tara").frame(minWidth: 110)
                        }
                        .panelButton()
                    }
                    .controlSize(.large)
                }

                StorageBarView(results: viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize })
            }
        }
    }

    // MARK: - Sonuç yokken karşılama

    private var welcomeWidget: some View {
        let isClean = viewModel.appState == .scanned
        return GlassCard(padding: 32) {
            VStack(spacing: 14) {
                if isClean {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.green)
                } else {
                    Image("AppLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 96, height: 96)
                }

                Text(isClean ? Strings.nothingFound : Strings.appTagline)
                    .font(.title2.weight(.semibold))

                Text(isClean ? "Geliştirici önbellekleri ve proje artıkları zaten temiz." : Strings.noDataDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)

                Button { viewModel.startScan() } label: {
                    Text(isClean ? "Yeniden Tara" : Strings.scanButton).frame(minWidth: 130)
                }
                .panelButton(prominent: true)
                .controlSize(.extraLarge)
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Sistem widget'ları

    private var systemWidgets: some View {
        HStack(spacing: GlassMetrics.spacing) {
            GaugeWidget(
                title: "İşlemci", icon: "cpu",
                value: viewModel.cpuUsage, detail: "Anlık kullanım"
            )
            GaugeWidget(
                title: "Bellek", icon: "memorychip",
                value: viewModel.ramStats?.usagePercentage,
                detail: viewModel.ramStats.map {
                    "\(ByteFormatter.format(Int64($0.used))) / \(ByteFormatter.format(Int64($0.total)))"
                } ?? "Ölçülüyor…"
            )
            GaugeWidget(
                title: "Depolama", icon: "internaldrive",
                value: viewModel.diskStats?.usagePercentage,
                detail: viewModel.diskStats.map { "\(ByteFormatter.format($0.free)) boş" } ?? "Ölçülüyor…"
            )
        }
    }
}
