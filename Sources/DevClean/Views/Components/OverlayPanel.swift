import SwiftUI

// MARK: - Overlay Paneli
// Tarama ve temizleme sırasında arayüzü kilitleyen ortak cam panel.

struct OverlayPanel<Content: View>: View {
    var width: CGFloat = 320
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            // Hafif karartma; tıklamaları yutar
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { }

            VStack(spacing: 18) { content }
                .padding(28)
                .frame(width: width)
                .glassPanel(cornerRadius: GlassMetrics.overlayRadius)
        }
        .transition(.opacity)
    }
}

/// "3 / 17 … 1,2 GB" satırıyla birlikte ilerleme çubuğu
struct StepProgress: View {
    let done: Int
    let total: Int
    let size: Int64

    var body: some View {
        VStack(spacing: 8) {
            SizeBarView(ratio: total > 0 ? min(Double(done) / Double(total), 1) : 0, height: 8)
                .animation(.easeOut(duration: 0.3), value: done)
            HStack {
                Text("\(done) / \(total)")
                Spacer()
                if size > 0 { Text(ByteFormatter.format(size)) }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
