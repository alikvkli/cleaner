import SwiftUI

struct HistoryView: View {
    @Bindable var viewModel: DashboardViewModel

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Temizleme Geçmişi")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text("Daha önce yapılan temizleme işlemleri ve kazanılan alan")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if !viewModel.historyRecords.isEmpty {
                    Button(role: .destructive, action: {
                        withAnimation {
                            viewModel.clearHistory()
                        }
                    }) {
                        Label("Geçmişi Sil", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(24)

            Divider()

            if viewModel.historyRecords.isEmpty {
                emptyState
            } else {
                historyList
            }
        }
    }

    // MARK: - Boş Durum

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)

            Text("Henüz Geçmiş Yok")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            Text("Temizleme işlemi yaptıktan sonra detaylı geçmiş kayıtları burada listelenecektir.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxHeight: .infinity)
        .padding(.vertical, 48)
    }

    // MARK: - Geçmiş Listesi

    private var historyList: some View {
        List {
            ForEach(viewModel.historyRecords) { record in
                VStack(alignment: .leading, spacing: 12) {
                    // Üst Satır: Boyut + Tarih
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.formattedSize)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(ColorPalette.successGreen)

                            Text(record.formattedDate)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        // Temizlenen Kategoriler (Badge'ler)
                        HStack(spacing: 6) {
                            ForEach(record.categoryTypes, id: \.self) { cat in
                                Text(cat.displayName)
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule()
                                            .fill(ColorPalette.color(for: cat).opacity(0.15))
                                    )
                                    .foregroundStyle(ColorPalette.color(for: cat))
                            }
                        }
                    }

                    // Detaylar (Açılır liste)
                    if !record.details.isEmpty {
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(record.details, id: \.self) { detail in
                                    Text(detail)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .padding(.vertical, 2)
                                }
                            }
                            .padding(.top, 4)
                        } label: {
                            Text("Silinen Dosya Detayları (\(record.details.count) öğe)")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }
                    }
                }
                .padding(.vertical, 8)
                .listRowSeparator(.visible)
            }
        }
        .listStyle(.inset)
    }
}
