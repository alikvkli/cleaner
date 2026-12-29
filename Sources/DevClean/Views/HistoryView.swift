import SwiftUI
import AppKit

// MARK: - Geçmiş
// Solda toplam ve aylık grafik, altında temizlikler; sağda seçilen temizliğin dökümü.

struct HistoryView: View {
    @Bindable var viewModel: DashboardViewModel
    @State private var confirmClear = false
    @State private var selection: UUID?

    private static let locale = Locale(identifier: "tr_TR")

    private static func formatter(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }

    private static let monthFormatter = formatter("LLL")
    private static let rowFormatter = formatter("d MMMM yyyy HH:mm")

    private var records: [CleanHistoryItem] { viewModel.historyRecords.sorted { $0.date > $1.date } }
    private var totalFreed: Int64 { records.reduce(0) { $0 + $1.freedSize } }

    var body: some View {
        Group {
            if records.isEmpty {
                OrbStage(
                    color: ColorPalette.idle, level: 0, icon: "clock",
                    title: "Henüz temizlik yok", message: "Yaptığın temizlikler burada birikecek."
                )
            } else {
                CanvasLayout { canvas } panel: { panel }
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

    // MARK: - Tuval

    private var canvas: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Bugüne kadar açılan yer")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text(ByteFormatter.format(totalFreed))
                        .font(.system(size: 72, weight: .bold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                chart
                LazyVStack(spacing: 4) {
                    ForEach(records) { recordRow($0) }
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 20)
        }
    }

    private struct Month: Identifiable {
        let id: Int
        let label: String
        let size: Int64
    }

    /// Son 12 ay; temizlik yapılmayan aylar boş görünür
    private var months: [Month] {
        let calendar = Calendar.current
        return (0..<12).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .month, value: -back, to: Date()) else { return nil }
            let size = records
                .filter { calendar.isDate($0.date, equalTo: date, toGranularity: .month) }
                .reduce(Int64(0)) { $0 + $1.freedSize }
            return Month(id: back, label: Self.monthFormatter.string(from: date), size: size)
        }
    }

    private var chart: some View {
        let data = months
        let peak = max(data.map(\.size).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 12) {
            ForEach(data) { month in
                VStack(spacing: 8) {
                    Capsule()
                        .fill(month.size > 0 ? ColorPalette.idle.gradient : Color.primary.opacity(0.1).gradient)
                        .frame(maxWidth: 34)
                        .frame(height: month.size > 0 ? max(170 * Double(month.size) / Double(peak), 34) : 8)
                    Text(month.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .help("\(month.label): \(ByteFormatter.format(month.size))")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(month.label), \(ByteFormatter.format(month.size))")
            }
        }
        .frame(height: 200, alignment: .bottom)
    }

    private func recordRow(_ record: CleanHistoryItem) -> some View {
        Button { selection = selection == record.id ? nil : record.id } label: {
            HStack(spacing: 14) {
                HStack(spacing: -10) {
                    ForEach(Array(record.categoryTypes.prefix(4)), id: \.self) { CategoryBadge(type: $0, size: 34) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.rowFormatter.string(from: record.date)).font(.body.weight(.medium))
                    Text(categorySummary(record))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                Text(record.formattedSize).font(.title3.weight(.semibold).monospacedDigit())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                selection == record.id ? Color.accentColor.opacity(0.18) : Color.clear,
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -14)
    }

    // MARK: - Panel

    @ViewBuilder
    private var panel: some View {
        if let record = records.first(where: { $0.id == selection }) {
            PanelScaffold {
                PanelTotal(
                    caption: Self.rowFormatter.string(from: record.date), value: record.formattedSize,
                    note: categorySummary(record)
                )
            } content: {
                ForEach(Array(record.details.enumerated()), id: \.offset) { _, detail in
                    detailRow(HistoryDetail(detail))
                }
            } footer: { clearButton }
        } else {
            PanelScaffold {
                PanelTotal(caption: "Temizlik sayısı", value: "\(records.count)", note: "Son temizlik \(lastCleanText)")
            } content: {
                Text("Nelerin silindiğini görmek için bir temizlik seç.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
            } footer: { clearButton }
        }
    }

    private var clearButton: some View {
        PanelButton(title: "Geçmişi Sil…", prominent: false) { confirmClear = true }
            .disabled(viewModel.isBusy)
    }

    private func detailRow(_ detail: HistoryDetail) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(detail.name).lineLimit(1)
                if let path = detail.path {
                    Text((path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            if let size = detail.size {
                Text(size).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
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

    private var lastCleanText: String {
        guard let last = records.first?.date else { return "—" }
        let f = RelativeDateTimeFormatter()
        f.locale = Self.locale
        f.unitsStyle = .full
        return f.localizedString(for: last, relativeTo: Date())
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
