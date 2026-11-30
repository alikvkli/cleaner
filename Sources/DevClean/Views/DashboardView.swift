import SwiftUI

// MARK: - Dashboard Görünümü

struct DashboardView: View {
    var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Üst Bölüm (Grafik ve Genel Bilgi)
                headerSection

                DiskAccessNotice(viewModel: viewModel)
                DockerNotice(viewModel: viewModel)

                // Sistem Durumu Canlı Takip Paneli
                systemStatusWidgets

                // Tarama Durum Mesajı
                if viewModel.appState == .scanning {
                    scanningIndicator
                }

                // Tüm sonuçlar tek ekranda (kategori bazlı açılır liste)
                if viewModel.hasResults {
                    AllResultsView(viewModel: viewModel)
                }

                // Boş Durum
                if viewModel.appState == .idle {
                    emptyState
                } else if viewModel.appState == .scanned && !viewModel.hasResults {
                    nothingFoundState
                }
            }
            .padding(24)
        }
        .onAppear {
            viewModel.startPerformanceMonitoring()
        }
        .onDisappear {
            viewModel.stopPerformanceMonitoring()
        }
    }

    // MARK: - Üst Bölüm

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    if viewModel.hasResults {
                        Text(Strings.totalCleanable)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(viewModel.formattedTotalSize)
                            .font(.system(size: 36, weight: .semibold))
                            .monospacedDigit()

                        Text("\(viewModel.categoriesWithContent.count) kategoride bulundu • seçili: \(ByteFormatter.format(viewModel.totalSelectedSize))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(Strings.dashboardTitle)
                            .font(.title.weight(.semibold))

                        if viewModel.appState == .idle {
                            Text(Strings.appTagline)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                if viewModel.hasResults {
                    Button {
                        viewModel.categoryToClean = nil
                        viewModel.showCleanConfirm = true
                    } label: {
                        Text("Seçilenleri Temizle")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(viewModel.totalSelectedSize == 0)
                } else if viewModel.appState == .idle {
                    Button {
                        viewModel.startScan()
                    } label: {
                        Text("Taramayı Başlat")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }

            if viewModel.hasResults {
                StorageBarView(results: viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize })
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 12).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }

    // MARK: - Tarama Göstergesi

    private var scanningIndicator: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)

            VStack(alignment: .leading, spacing: 2) {
                Text(Strings.scanning)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)

                Text(viewModel.scanProgressMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(ColorPalette.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .transition(.asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .opacity
        ))
    }

    // MARK: - Boş Durum

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image("AppLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 96, height: 96)
                .shadow(color: .black.opacity(0.08), radius: 5, y: 3)
                .padding(.bottom, 8)

            Text(Strings.noDataYet)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)

            Text(Strings.noDataDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
        }
        .padding(.vertical, 48)
    }

    private var nothingFoundState: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.green)

            Text("Temizlenecek bir şey bulunamadı")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            Text("Geliştirici önbellekleri ve proje artıkları zaten temiz.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
    }

    // MARK: - Sistem Durumu

    private var systemStatusWidgets: some View {
        HStack(spacing: 12) {
            statTile(
                title: "İşlemci", icon: "cpu",
                value: viewModel.cpuUsage,
                detail: "\(Int(viewModel.cpuUsage * 100))% kullanımda"
            )

            if let ram = viewModel.ramStats {
                statTile(
                    title: "Bellek", icon: "memorychip",
                    value: ram.usagePercentage,
                    detail: "\(ByteFormatter.format(Int64(ram.used))) / \(ByteFormatter.format(Int64(ram.total)))"
                )
            } else {
                statTile(title: "Bellek", icon: "memorychip", value: 0, detail: "Ölçülüyor…")
            }

            if let disk = viewModel.diskStats {
                statTile(
                    title: "Depolama", icon: "internaldrive",
                    value: disk.usagePercentage,
                    detail: "\(ByteFormatter.format(disk.free)) boş"
                )
            } else {
                statTile(title: "Depolama", icon: "internaldrive", value: 0, detail: "Ölçülüyor…")
            }
        }
    }

    private func statTile(title: String, icon: String, value: Double, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int(value * 100))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: min(max(value, 0), 1))
                .tint(value > 0.85 ? .orange : .accentColor)

            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}
