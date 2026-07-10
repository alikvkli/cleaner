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
                // Üst Bölüm: Özet + Donut Chart
                headerSection

                // Tarama Durum Mesajı
                if viewModel.appState == .scanning {
                    scanningIndicator
                }

                // Kategori Kartları Grid
                if viewModel.hasResults {
                    categoryGrid
                }

                // Boş Durum
                if viewModel.appState == .idle {
                    emptyState
                }

                // Alt Butonlar
                actionButtons
            }
            .padding(24)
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
            Image(systemName: "magnifyingglass.circle")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
                .symbolEffect(.pulse, options: .repeating)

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

    // MARK: - Butonlar

    private var actionButtons: some View {
        HStack(spacing: 16) {
            // Tara Butonu
            Button(action: {
                withAnimation(.spring(duration: 0.4)) {
                    viewModel.startScan()
                }
            }) {
                Label(Strings.scanButton, systemImage: "magnifyingglass")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning)

            // Temizle Butonu
            if viewModel.hasResults {
                Button(action: {
                    viewModel.showCleanConfirm = true
                }) {
                    Label(Strings.cleanButton, systemImage: "trash.fill")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(ColorPalette.successGreen)
                .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning)
            }
        }
        .padding(.top, 8)
    }
}
