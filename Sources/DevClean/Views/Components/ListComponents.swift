import SwiftUI
import AppKit

// MARK: - Öğe Satırı
// Bütün temizlik listelerinin ortak satırı: onay kutusu, simge, ad, açıklama, boyut.

struct ItemRow<Icon: View, Notes: View>: View {
    let title: String
    let detail: String
    let size: Int64
    let isSelected: Bool
    /// true: uygulama içinden silinemez; onay kutusu yerine ayarı açan düğme gösterilir
    var isManual = false
    var detailTruncation: Text.TruncationMode = .tail
    var tooltip = ""
    /// Verilirse satırda ve sağ tık menüsünde "Finder'da Göster" çıkar
    var revealURL: URL? = nil
    let toggle: () -> Void
    @ViewBuilder let icon: Icon
    @ViewBuilder let notes: Notes

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if isManual {
                    Button(action: toggle) { Image(systemName: "arrow.up.forward.app") }
                        .buttonStyle(.borderless)
                        .help("İlgili ayarı aç")
                } else {
                    NativeCheckbox(state: isSelected ? .on : .off, label: title, action: toggle)
                }
            }
            .frame(width: 16)

            icon.frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    notes
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(detailTruncation)
            }

            Spacer(minLength: 12)

            Text(ByteFormatter.format(size))
                .monospacedDigit()
                .foregroundStyle(isSelected ? .primary : .secondary)

            if let revealURL {
                Button { reveal(revealURL) } label: { Image(systemName: "magnifyingglass") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Finder'da Göster")
                    .accessibilityLabel("Finder'da Göster")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            Color.primary.opacity(isHovering ? 0.06 : 0),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .onHover { isHovering = $0 }
        .contextMenu {
            if let revealURL {
                Button("Finder'da Göster") { reveal(revealURL) }
            }
        }
        .help(tooltip)
    }

    private func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

extension ItemRow where Notes == EmptyView {
    init(
        title: String, detail: String, size: Int64, isSelected: Bool,
        detailTruncation: Text.TruncationMode = .tail, tooltip: String = "", revealURL: URL? = nil,
        toggle: @escaping () -> Void, @ViewBuilder icon: () -> Icon
    ) {
        self.init(
            title: title, detail: detail, size: size, isSelected: isSelected,
            detailTruncation: detailTruncation, tooltip: tooltip, revealURL: revealURL,
            toggle: toggle, icon: icon, notes: { EmptyView() }
        )
    }
}

// MARK: - Bölüm Başlığı (liste panelinin üstünde)

struct SectionHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            trailing
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - Gezinme Satırı (tıklanınca ilgili ekrana götürür)

struct NavigationRow<Icon: View>: View {
    let title: String
    let detail: String
    let value: String?
    let action: () -> Void
    @ViewBuilder let icon: Icon

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).lineLimit(1)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                if let value {
                    Text(value)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Color.primary.opacity(isHovering ? 0.06 : 0),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .onHover { isHovering = $0 }
    }
}

// MARK: - Açılır Grup Oku

struct DisclosureChevron: View {
    let isOpen: Bool

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(isOpen ? 90 : 0))
            .frame(width: 12)
    }
}

// MARK: - Yüzen Seçim Çubuğu
// Liste ekranlarının tek eylem noktası: solda seçim özeti, sağda düğme.

struct SelectionBar<Action: View>: View {
    let count: Int
    let size: Int64
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 1) {
                Text(ByteFormatter.format(size))
                    .font(.headline.monospacedDigit())
                    .contentTransition(.numericText())
                Text(count == 0 ? "Hiçbir öğe seçilmedi" : "\(count) öğe seçili")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 24)
            action
                .panelButton(prominent: true)
                .controlSize(.large)
        }
        .padding(.leading, 20)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: 460)
        .glassPanel(cornerRadius: GlassMetrics.barRadius)
        .padding(.horizontal, GlassMetrics.pagePadding)
        .padding(.bottom, 16)
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - Boş / Bekleme Durumu

struct PlaceholderView<Action: View>: View {
    let icon: String
    let title: String
    let message: String
    @ViewBuilder let action: Action

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.tint)
                .frame(width: 84, height: 84)
                .glassPanel(cornerRadius: 42)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            action
                .glassButton(prominent: true)
                .controlSize(.large)
                .padding(.top, 4)
        }
        .padding(GlassMetrics.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension PlaceholderView where Action == EmptyView {
    init(icon: String, title: String, message: String) {
        self.init(icon: icon, title: title, message: message) { EmptyView() }
    }
}

// MARK: - Tam Ekran Bekleme

struct LoadingView: View {
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text(message).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
