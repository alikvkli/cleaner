import SwiftUI

// MARK: - Cam Kart
// Özet bilgisi taşıyan widget yüzeyi. Uzun listeler için `contentPanel` kullanılır.

struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = GlassMetrics.cardRadius
    var padding: CGFloat = 16
    var tint: Color? = nil
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel(cornerRadius: cornerRadius, tint: tint)
    }
}
