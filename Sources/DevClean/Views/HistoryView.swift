import SwiftUI
import AppKit

// MARK: - Geçmiş
// Üstte cam özet widget'ları, altta aya göre gruplanmış paneller;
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
                PlaceholderView(
                    icon: "clock.arrow.circlepath", title: "Henüz temizlik yapılmadı",
                    message: "Yaptığın temizlikler burada listelenir."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        summary
                        ForEach(sections, id: \.title) { section in
                            monthSection(section.title, section.records)
                        }
                    }
                    .padding(GlassMetrics.pagePadding)
                }
            }
        }
        .navigationTitle("Geçmiş")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { confirmClear = true } label: {
                    Label("Geçmişi Sil…", systemImage: "trash")
                }
                .help("Geçmişi Sil…")
                .disabled(viewModel.historyRecords.isEmpty || viewModel.showCleaningProgress || viewModel.appState == .scanning)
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

    // MARK: - Özet

    private var summary: some View {
        GlassGroup {
            HStack(spacing: GlassMetrics.spacing) {
                StatWidget(title: "Toplam kazanılan", icon: "externaldrive", value: ByteFormatter.format(totalFreed))
                StatWidget(title: "Temizlik sayısı", icon: "sparkles", value: "\(viewModel.historyRecords.count)")
                StatWidget(title: "Son temizlik", icon: "clock", value: lastCleanText)
            }
        }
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
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title.capitalized(with: Self.locale)) {
                Text(ByteFormatter.format(total))
            }

            VStack(spacing: 0) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    if index > 0 { Divider().padding(.leading, 86).padding(.trailing, 16) }
                    recordBlock(record)
                }
            }
            .contentPanel()
        }
    }

    // MARK: - Kayıt satırı

    private func recordBlock(_ record: CleanHistoryItem) -> some View {
        let isOpen = expanded.contains(record.id)
        let hasDetails = !record.details.isEmpty

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                DisclosureChevron(isOpen: isOpen)
                    .opacity(hasDetails ? 1 : 0)

                if let first = record.categoryTypes.first {
                    CategoryBadge(type: first, size: 34)
                } else {
                    Image(systemName: "trash")
                        .frame(width: 34, height: 34)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
            .onTapGesture {
                guard hasDetails else { return }
                withAnimation(.snappy(duration: 0.25)) {
                    if isOpen { expanded.remove(record.id) } else { expanded.insert(record.id) }
                }
            }

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(Array(record.details.enumerated()), id: \.offset) { _, detail in
                        detailRow(HistoryDetail(detail))
                    }
                }
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.leading, 74)
                .padding(.trailing, 10)
                .padding(.bottom, 10)
            }
        }
    }

    private func detailRow(_ detail: HistoryDetail) -> some View {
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
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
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
