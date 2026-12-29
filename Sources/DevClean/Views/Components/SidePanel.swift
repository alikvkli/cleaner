import SwiftUI
import AppKit

// MARK: - Tuval + Panel
// Bütün ekranların ortak dili: solda görsel tuval, sağda seçimin ayrıntısı ve tek eylem.

struct CanvasLayout<Canvas: View, Panel: View>: View {
    @ViewBuilder let canvas: Canvas
    @ViewBuilder let panel: Panel

    var body: some View {
        HStack(spacing: 0) {
            canvas.frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 0) { panel }
                .frame(width: 372)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .glassPanel(cornerRadius: 28)
                .padding([.trailing, .bottom], 14)
                .padding(.top, 4)
        }
    }
}

/// Panelin sabit üst kısmı, kayan ortası ve altta duran eylemi
struct PanelScaffold<Header: View, Content: View, Footer: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { header }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding([.horizontal, .top], 24)
            .padding(.bottom, 14)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) { content }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity)
        VStack(spacing: 10) { footer }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .padding(.top, 8)
    }
}

/// "Seçili / 112,6 GB" başlığı
struct PanelTotal: View {
    let caption: String
    let value: String
    var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 46, weight: .bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
            if !note.isEmpty {
                Text(note)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .animation(.snappy(duration: 0.3), value: value)
        .accessibilityElement(children: .combine)
    }
}

/// Odaklanılan öğenin başlığı; geri düğmesi özete döner
struct PanelTitle<Icon: View>: View {
    let title: String
    let subtitle: String
    let back: () -> Void
    @ViewBuilder let icon: Icon

    var body: some View {
        Button(action: back) {
            Label("Özet", systemImage: "chevron.left")
        }
        .buttonStyle(.borderless)
        .keyboardShortcut(.cancelAction)

        HStack(spacing: 14) {
            icon.frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.weight(.bold))
                    .lineLimit(2)
                Text(subtitle)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct PanelSection<Trailing: View>: View {
    let title: String
    var note = ""
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                trailing.buttonStyle(.borderless).font(.callout)
            }
            if !note.isEmpty {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }
}

/// Seçilebilir öğe satırı
struct PanelRow: View {
    let title: String
    let detail: String
    let size: Int64
    let isSelected: Bool
    /// true: uygulama içinden silinemez; onay kutusu yerine ayarı açan düğme gösterilir
    var isManual = false
    var truncation: Text.TruncationMode = .tail
    var tooltip = ""
    var revealURL: URL? = nil
    let toggle: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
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
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(truncation)
            }
            Spacer(minLength: 8)
            Text(ByteFormatter.format(size))
                .monospacedDigit()
                .foregroundStyle(isSelected ? .primary : .secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(isHovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .onHover { isHovering = $0 }
        .contextMenu {
            if let revealURL {
                Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([revealURL]) }
            }
        }
        .help(tooltip)
    }
}

/// Özet panelindeki kategori satırı: tıklanınca o baloncuğa odaklanır
struct PanelLinkRow: View {
    let title: String
    let detail: String
    let value: String
    let color: Color
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle().fill(color.gradient).frame(width: 12, height: 12)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).lineLimit(1)
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(value).monospacedDigit().foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(isHovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}

/// Panelin tek ana düğmesi
struct PanelButton: View {
    let title: String
    var prominent = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .panelButton(prominent: prominent)
        .controlSize(.extraLarge)
    }
}

/// Seçim yokken panelin ortasında duran kısa açıklama
struct PanelHint: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
