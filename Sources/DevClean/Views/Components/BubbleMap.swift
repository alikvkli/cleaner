import SwiftUI

// MARK: - Baloncuk Haritası
// Büyüklük = kaplanan alan, sıvı seviyesi = temizlenmek üzere seçilen kısım.

struct Bubble<ID: Hashable>: Identifiable {
    enum Icon {
        case category(CategoryType)
        case symbol(String)
    }

    let id: ID
    let title: String
    let size: Int64
    /// Seçili oran (0–1)
    let level: Double
    let color: Color
    let icon: Icon
    /// Seçim oranı yerine söylenecek bilgi
    var note: String? = nil
}

struct BubbleMap<ID: Hashable>: View {
    let bubbles: [Bubble<ID>]
    @Binding var focus: ID?
    var isFlowing = false
    /// Sağ tıkla toplu seçim; verilmezse menü çıkmaz
    var toggle: ((ID) -> Void)? = nil
    var toggleTitle = "Toplu Seçimi Değiştir"
    /// Simgeler birbirinin aynıysa küçük baloncukta simge ve boyut yerine ad yazılır
    var namesSmallBubbles = false

    var body: some View {
        GeometryReader { geo in
            let circles = BubblePacking.layout(
                weights: bubbles.map { Double($0.size) }, width: geo.size.width, height: geo.size.height
            )
            ZStack {
                // Boşluğa tıklamak odağı bırakır
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { focus = nil }

                ForEach(Array(zip(bubbles, circles)), id: \.0.id) { bubble, circle in
                    BubbleView(
                        bubble: bubble, radius: circle.r, isFocused: focus == bubble.id,
                        isDimmed: focus != nil && focus != bubble.id, isFlowing: isFlowing, toggle: toggle, toggleTitle: toggleTitle,
                        namesWhenSmall: namesSmallBubbles
                    ) {
                        focus = focus == bubble.id ? nil : bubble.id
                    }
                    .position(x: circle.x, y: circle.y)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.6), value: circles)
            .animation(.snappy(duration: 0.25), value: focus)
        }
    }
}

private struct BubbleView<ID: Hashable>: View {
    let bubble: Bubble<ID>
    let radius: Double
    let isFocused: Bool
    let isDimmed: Bool
    let isFlowing: Bool
    let toggle: ((ID) -> Void)?
    let toggleTitle: String
    let namesWhenSmall: Bool
    let action: () -> Void

    @State private var isHovering = false

    private var percent: Int { Int((bubble.level * 100).rounded()) }

    var body: some View {
        Button(action: action) {
            Orb(color: bubble.color, level: bubble.level, isFlowing: isFlowing) { label }
                .frame(width: radius * 2, height: radius * 2)
                .overlay {
                    if isFocused {
                        Circle().strokeBorder(Color.primary.opacity(0.85), lineWidth: 3).padding(-6)
                    }
                }
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovering ? 1.03 : 1)
        .opacity(isDimmed ? 0.75 : 1)
        .animation(.snappy(duration: 0.2), value: isHovering)
        .onHover { isHovering = $0 }
        .help("\(bubble.title): \(ByteFormatter.format(bubble.size)), \(bubble.note ?? "%\(percent) seçili")")
        .accessibilityLabel("\(bubble.title), \(ByteFormatter.format(bubble.size)), \(bubble.note ?? "yüzde \(percent) seçili")")
        .contextMenu {
            if let toggle {
                Button(toggleTitle) { toggle(bubble.id) }
            }
        }
    }

    @ViewBuilder
    private var label: some View {
        if namesWhenSmall, radius <= 46 {
            Text(bubble.title)
                .font(.system(size: min(12, radius * 0.2 + 5), weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: radius * 1.65)
        } else {
            fullLabel
        }
    }

    private var fullLabel: some View {
        VStack(spacing: radius * 0.05) {
            icon
            if radius > 46 {
                Text(bubble.title)
                    .font(.system(size: min(18, radius * 0.17 + 4), weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if radius > 28 {
                Text(ByteFormatter.format(bubble.size))
                    .font(.system(size: min(24, radius * 0.18 + 4), weight: .semibold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: radius * 1.7)
    }

    @ViewBuilder
    private var icon: some View {
        let size = min(max(radius * 0.34, 13), 46)
        switch bubble.icon {
        case .category(let type): CategoryIcon(type: type, size: size, color: .white)
        case .symbol(let name): Image(systemName: name).font(.system(size: size * 0.9, weight: .medium))
        }
    }
}
