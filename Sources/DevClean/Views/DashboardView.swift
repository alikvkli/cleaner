import SwiftUI

// MARK: - Dashboard Görünümü

struct DashboardView: View {
    var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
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
        // Ayarlardan dönünce izin durumu yeniden okunur
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
        }
    }

    // MARK: - Üst Bölüm

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 20) {
                if viewModel.hasResults {
                    SelectionRing(
                        ratio: viewModel.totalCleanableSize > 0
                            ? Double(viewModel.totalSelectedSize) / Double(viewModel.totalCleanableSize) : 0
                    )
                    .frame(width: 78, height: 78)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Temizlenecek")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(ByteFormatter.format(viewModel.totalSelectedSize))
                            .font(.system(size: 34, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("Toplam \(viewModel.formattedTotalSize) bulundu • \(viewModel.categoriesWithContent.count) kategori")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Strings.dashboardTitle)
                            .font(.system(size: 24, weight: .bold))
                        if viewModel.appState == .idle {
                            Text(Strings.appTagline)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                if viewModel.hasResults {
                    VStack(alignment: .trailing, spacing: 8) {
                        Button {
                            viewModel.categoryToClean = nil
                            viewModel.showCleanConfirm = true
                        } label: {
                            Text("Temizle…")
                                .frame(minWidth: 90)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(viewModel.totalSelectedSize == 0)

                        Button {
                            viewModel.startScan()
                        } label: {
                            Text("Yeniden Tara")
                        }
                        .buttonStyle(.link)
                        .font(.callout)
                    }
                } else if viewModel.appState == .idle {
                    Button {
                        viewModel.startScan()
                    } label: {
                        Text("Taramayı Başlat")
                            .frame(minWidth: 110)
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
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
        .animation(.snappy(duration: 0.25), value: viewModel.totalSelectedSize)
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
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ColorPalette.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(ColorPalette.separator, lineWidth: 0.5)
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
        let tint: Color = value > 0.9 ? .red : (value > 0.75 ? .orange : .accentColor)
        return HStack(spacing: 12) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: min(max(value, 0), 1))
                    .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 38, height: 38)
            .animation(.easeOut(duration: 0.4), value: value)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                    Text("\(Int(value * 100))%")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
    }
}

// MARK: - Seçim Halkası

struct SelectionRing: View {
    let ratio: Double

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: 8)
            Circle()
                .trim(from: 0, to: min(max(ratio, 0), 1))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int((ratio * 100).rounded()))%")
                    .font(.system(size: 16, weight: .bold).monospacedDigit())
                Text("seçili")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
        }
        .animation(.easeOut(duration: 0.35), value: ratio)
    }
}
