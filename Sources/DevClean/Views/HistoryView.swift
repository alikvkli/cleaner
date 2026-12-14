import SwiftUI
import AppKit

// MARK: - Geçmiş
// macOS yönergelerine göre: özet satırı, aya göre gruplanmış (Sistem Ayarları tarzı) listeler,
// açılınca ayrıntılar ad / yol / boyut olarak ayrı satırlarda; sağ tık ile Finder'da gösterilir.

struct HistoryView: View {
    @Bindable var viewModel: DashboardViewModel
    @State private var confirmClear = false
    @State private var expanded: Set<UUID> = []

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
        f.setLocalizedDateFormatFromTemplate("d MMMM EEEE HH:mm")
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
        Group {
            if viewModel.historyRecords.isEmpty {
                ContentUnavailableView(
                    "Henüz Temizlik Yapılmadı",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Yaptığın temizlikler burada listelenir.")
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        ForEach(sections, id: \.title) { section in
                            monthSection(section.title, section.records)
                        }
                    }
                    .padding(24)
                }
            }
        }
        .confirmationDialog("Geçmiş silinsin mi?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Geçmişi Sil", role: .destructive) {
                withAnimation { viewModel.clearHistory() }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Temizleme kayıtları kalıcı olarak silinir. Bu işlem dosyalarını etkilemez.")
        }
    }

    // MARK: - Başlık ve özet

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Geçmiş")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button("Geçmişi Sil…") { confirmClear = true }
            }

            HStack(spacing: 0) {
                stat("Toplam kazanılan", ByteFormatter.format(totalFreed))
                Divider().frame(height: 32)
                stat("Temizlik sayısı", "\(viewModel.historyRecords.count)")
                Divider().frame(height: 32)
                stat("Son temizlik", lastCleanText)
            }
            .padding(.vertical, 12)
            .background(card)
            .overlay(cardBorder)
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var lastCleanText: String {
        guard let last = viewModel.historyRecords.map(\.date).max() else { return "—" }
        let f = RelativeDateTimeFormatter()
        f.locale = Self.locale
        f.unitsStyle = .full
        return f.localizedString(for: last, relativeTo: Date())
    }

    // MARK: - Ay grubu

    private func monthSection(_ title: String, _ records: [CleanHistoryItem]) -> some View {
        let total = records.reduce(Int64(0)) { $0 + $1.freedSize }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.capitalized(with: Self.locale))
                    .font(.headline)
                Spacer()
                Text(ByteFormatter.format(total))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    if index > 0 { Divider().padding(.leading, 74) }
                    recordBlock(record)
                }
            }
            .background(card)
            .overlay(cardBorder)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - Kayıt satırı

    private func recordBlock(_ record: CleanHistoryItem) -> some View {
        let isOpen = expanded.contains(record.id)
        let hasDetails = !record.details.isEmpty

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .frame(width: 12)
                    .opacity(hasDetails ? 1 : 0)

                if let first = record.categoryTypes.first {
                    CategoryBadge(type: first, size: 28)
                } else {
                    Image(systemName: "trash")
                        .frame(width: 28, height: 28)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.rowFormatter.string(from: record.date))
                    Text(categorySummary(record))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Text(record.formattedSize)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                guard hasDetails else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isOpen { expanded.remove(record.id) } else { expanded.insert(record.id) }
                }
            }

            if isOpen {
                Divider()
                VStack(spacing: 0) {
                    ForEach(Array(record.details.enumerated()), id: \.offset) { index, detail in
                        detailRow(HistoryDetail(detail), striped: index % 2 == 1)
                    }
                }
                .padding(.vertical, 4)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.5))
            }
        }
    }

    private func detailRow(_ detail: HistoryDetail, striped: Bool) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(detail.name)
                    .font(.callout)
                    .lineLimit(1)
                if let path = detail.path {
                    Text((path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 12)
            if let size = detail.size {
                Text(size)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 74)
        .padding(.trailing, 14)
        .padding(.vertical, 5)
        .background(striped ? Color(nsColor: .alternatingContentBackgroundColors[1]) : Color.clear)
        .contextMenu {
            if let path = detail.path {
                Button("Finder'da Göster") {
                    let url = URL(fileURLWithPath: path)
                    let target = FileManager.default.fileExists(atPath: path) ? url : url.deletingLastPathComponent()
                    NSWorkspace.shared.activateFileViewerSelecting([target])
                }
                Button("Yolu Kopyala") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(path, forType: .string)
                }
            }
        }
    }

    // MARK: - Yardımcılar

    private var card: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ColorPalette.cardBackground)
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5)
    }

    /// "Node.js, Flutter · 16 öğe"
    private func categorySummary(_ record: CleanHistoryItem) -> String {
        let names = record.categoryTypes.map {
            $0.displayName.components(separatedBy: " / ").first ?? $0.displayName
        }
        var parts = [names.joined(separator: ", ")].filter { !$0.isEmpty }
        if !record.details.isEmpty { parts.append("\(record.details.count) öğe") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Kayıt ayrıntısı
// Kayıtlar "Ad (boyut): /yol" biçiminde saklanır; ekranda ayrı sütunlara bölünür.

private struct HistoryDetail {
    let name: String
    let size: String?
    let path: String?

    init(_ raw: String) {
        if let match = raw.firstMatch(of: /^(.*) \(([^()]*)\): (\/.*)$/) {
            name = String(match.1)
            size = String(match.2).replacingOccurrences(of: "kısmen, ", with: "kısmen · ")
            path = String(match.3)
        } else {
            name = raw
            size = nil
            path = nil
        }
    }
}
