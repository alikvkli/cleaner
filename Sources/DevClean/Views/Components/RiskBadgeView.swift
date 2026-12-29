import SwiftUI
import AppKit

// MARK: - Risk Göstergesi
// macOS yönergelerine uygun: renkli zemin/etiket yok. İkincil metin ve
// yalnızca sembolde sistem rengi kullanılır; ayrıntı araç ipucunda.

struct RiskBadgeView: View {
    let level: RiskLevel
    var showLow = false

    var body: some View {
        if level != .low || showLow {
            Label {
                Text(level.shortLabel)
            } icon: {
                Image(systemName: level.symbol)
                    .foregroundStyle(level.tint)
            }
            .labelStyle(.titleAndIcon)
            .font(.caption)
            .foregroundStyle(.secondary)
            .imageScale(.small)
            .help(level.explanation)
            .fixedSize()
        }
    }
}

extension RiskLevel {
    var shortLabel: String {
        switch self {
        case .low: return "Yeniden oluşur"
        case .medium: return "Yeniden indirilir"
        case .high: return "Geri alınamaz"
        }
    }

    var symbol: String {
        switch self {
        case .low: return "checkmark.circle.fill"
        case .medium: return "arrow.down.circle.fill"
        case .high: return "exclamationmark.triangle.fill"
        }
    }

    /// Sistem renkleri: yalnızca sembolde kullanılır
    var tint: Color {
        switch self {
        case .low: return .green
        case .medium: return .orange
        case .high: return .yellow
        }
    }
}

// MARK: - Yerel Onay Kutusu (NSButton, karışık durum destekli)

enum CheckState { case on, off, mixed }

struct NativeCheckbox: NSViewRepresentable {
    let state: CheckState
    var isEnabled = true
    var label = ""
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(checkboxWithTitle: "", target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        button.allowsMixedState = true
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        context.coordinator.state = state.nsState
        button.state = state.nsState
        button.isEnabled = isEnabled
        button.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        var action: () -> Void = {}
        var state: NSControl.StateValue = .off

        @objc func tap(_ sender: NSButton) {
            // Durumu model belirler; NSButton'ın kendi döngüsü geri alınır
            sender.state = state
            action()
        }
    }
}

private extension CheckState {
    var nsState: NSControl.StateValue {
        switch self {
        case .on: return .on
        case .off: return .off
        case .mixed: return .mixed
        }
    }
}

// MARK: - Kategori Simgesi
// Kategori renginde yarı saydam kare; simge de aynı renktedir, böylece açık ve koyu modda okunur.

struct CategoryBadge: View {
    let type: CategoryType
    var size: CGFloat = 28

    var body: some View {
        let color = ColorPalette.color(for: type)
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        CategoryIcon(type: type, size: size * 0.56)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: shape)
            .overlay(shape.strokeBorder(color.opacity(0.22), lineWidth: 0.5))
    }
}
