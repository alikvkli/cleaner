import SwiftUI
import Charts

// MARK: - Dashboard Görünümü

struct DashboardView: View {
    var viewModel: DashboardViewModel

    // Grid layout
    private let columns = [
        GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Üst Bölüm (Grafik ve Genel Bilgi)
                headerSection

                // Sistem Durumu Canlı Takip Paneli
                systemStatusWidgets

                // Tarama Durum Mesajı
                if viewModel.appState == .scanning {
                    scanningIndicator
                }

                // Kategoriler Grid
                if viewModel.hasResults {
                    categoryGrid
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
        HStack(spacing: 32) {
            // Sol: Metin bilgileri
            VStack(alignment: .leading, spacing: 12) {
                Text(Strings.dashboardTitle)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                if viewModel.hasResults {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Strings.totalCleanable)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(viewModel.formattedTotalSize)
                            .font(.system(size: 42, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                    }

                    Text("\(viewModel.categoriesWithContent.count) kategoride temizlenebilir alan bulundu")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if viewModel.appState == .idle {
                    Text(Strings.appTagline)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Sağ: Donut Chart
            if viewModel.hasResults {
                DonutChartView(results: viewModel.categoriesWithContent)
                    .frame(width: 180, height: 180)
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(ColorPalette.cardBackground)
                .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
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

    // MARK: - Kategori Grid

    private var categoryGrid: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(viewModel.categoriesWithContent) { result in
                CategoryCardView(result: result)
                    .onTapGesture {
                        withAnimation(.spring(duration: 0.3)) {
                            viewModel.selectedCategory = result.categoryType
                        }
                    }
            }
        }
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
            Image(systemName: "sparkles")
                .font(.system(size: 64))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: viewModel.appState)

            Text("Sisteminiz Temiz!")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)

            Text("Herhangi bir geliştirici artığı bulunamadı. Harika!")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 48)
    }

    // MARK: - Sistem Performans Widget'ı

    private var systemStatusWidgets: some View {
        HStack(spacing: 16) {
            // CPU
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "cpu")
                        .foregroundStyle(.blue)
                        .frame(width: 20, height: 20)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(5)
                    
                    Text("İşlemci (CPU)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    Text("\(Int(viewModel.cpuUsage * 100))%")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.blue)
                }
                
                ProgressView(value: viewModel.cpuUsage)
                    .tint(.blue)
                
                Text("İşlemci Çekirdek Yükü")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(ColorPalette.cardBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
            
            // RAM
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "memorychip")
                        .foregroundStyle(.purple)
                        .frame(width: 20, height: 20)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(5)
                    
                    Text("Bellek (RAM)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    if let ram = viewModel.ramStats {
                        Text("\(Int(ram.usagePercentage * 100))%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.purple)
                    }
                }
                
                if let ram = viewModel.ramStats {
                    ProgressView(value: ram.usagePercentage)
                        .tint(.purple)
                    
                    Text("Dolu: \(ByteFormatter.format(Int64(ram.used))) • Boş: \(ByteFormatter.format(Int64(ram.free)))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView(value: 0.0)
                        .tint(.purple)
                    
                    Text("Ölçülüyor...")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(ColorPalette.cardBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
            
            // Disk
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "internaldrive")
                        .foregroundStyle(.orange)
                        .frame(width: 20, height: 20)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(5)
                    
                    Text("Depolama (Disk)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    if let disk = viewModel.diskStats {
                        Text("\(Int(disk.usagePercentage * 100))%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.orange)
                    }
                }
                
                if let disk = viewModel.diskStats {
                    ProgressView(value: disk.usagePercentage)
                        .tint(.orange)
                    
                    Text("Dolu: \(ByteFormatter.format(disk.used)) • Boş: \(ByteFormatter.format(disk.free))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView(value: 0.0)
                        .tint(.orange)
                    
                    Text("Ölçülüyor...")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .background(ColorPalette.cardBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
        }
    }
}
