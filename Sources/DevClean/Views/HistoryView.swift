import SwiftUI

struct HistoryView: View {
    @Bindable var viewModel: DashboardViewModel
    @State private var confirmClear = false

    private static let locale = Locale(identifier: "tr_TR")

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate("LLLL yyyy")
        return f
    }()

    private static let rowFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate("d MMMM HH:mm")
        return f
    }()

    /// Kayıtlar aya göre gruplanır (en yeni ay üstte)
    private var sections: [(title: String, records: [CleanHistoryItem])] {
        let grouped = Dictionary(grouping: viewModel.historyRecords) {
            Self.monthFormatter.string(from: $0.date)
        }
        return grouped
            .map { (title: $0.key, records: $0.value.sorted { $0.date > $1.date }) }
            .sorted { ($0.records.first?.date ?? .distantPast) > ($1.records.first?.date ?? .distantPast) }
    }

    private var totalFreed: Int64 {
        viewModel.historyRecords.reduce(0) { $0 + $1.freedSize }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if viewModel.historyRecords.isEmpty {
                emptyState
            } else {
                historyList
            }
        }
        .confirmationDialog("Geçmiş silinsin mi?", isPresented: $confirmClear) {
            Button("Geçmişi Sil", role: .destructive) {
                withAnimation { viewModel.clearHistory() }
            }
        } message: {
            Text("Temizleme kayıtları kalıcı olarak silinir. Bu işlem dosyalarını etkilemez.")
        }
    }

    // MARK: - Başlık

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Geçmiş")
                    .font(.title2.weight(.semibold))

                if !viewModel.historyRecords.isEmpty {
                    Text("\(viewModel.historyRecords.count) temizlik • toplam \(ByteFormatter.format(totalFreed)) kazanıldı")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if !viewModel.historyRecords.isEmpty {
                Button("Geçmişi Sil…") { confirmClear = true }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    // MARK: - Boş Durum

    private var emptyState: some View {
        VStack(spacing: 6) {
            Text("Henüz temizlik yapılmadı")
                .font(.headline)
            Text("Yaptığın temizlikler burada listelenir.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Liste

    private var historyList: some View {
        List {
            ForEach(sections, id: \.title) { section in
                Section(section.title.capitalized(with: Self.locale)) {
                    ForEach(section.records) { record in
                        row(record)
                    }
                }
            }
        }
        .listStyle(.inset)
    }

    @ViewBuilder
    private func row(_ record: CleanHistoryItem) -> some View {
        if record.details.isEmpty {
            rowSummary(record)
        } else {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(record.details, id: \.self) { detail in
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                }
                .padding(.vertical, 6)
            } label: {
                rowSummary(record)
            }
        }
    }

    private func rowSummary(_ record: CleanHistoryItem) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.rowFormatter.string(from: record.date))
                    .font(.body)

                Text(categorySummary(record))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(record.formattedSize)
                .font(.body.monospacedDigit())
        }
        .padding(.vertical, 2)
    }

    /// "Node.js, Flutter, Gradle • 16 öğe"
    private func categorySummary(_ record: CleanHistoryItem) -> String {
        let names = record.categoryTypes.map {
            $0.displayName.components(separatedBy: " / ").first ?? $0.displayName
        }
        var text = names.joined(separator: ", ")
        if !record.details.isEmpty {
            text += " • \(record.details.count) öğe"
        }
        return text
    }
}
