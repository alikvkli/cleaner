import SwiftUI

// MARK: - Liquid Glass Temeli
// Tüm cam yüzeyler buradan geçer. macOS 26+ üzerinde sistemin Liquid Glass'ı,
// macOS 14–15 üzerinde yarı saydam materyal kullanılır.
//
// Katman kuralı:
//  • Cam: özet widget'ları, yüzen çubuklar, overlay panelleri (glassPanel / GlassCard)
//  • İçerik: uzun listeler camsız, sakin yüzeyde durur (contentPanel)
//  • Cam üstüne cam konmaz: cam yüzeydeki düğmeler panelButton, zemindekiler glassButton kullanır

enum GlassMetrics {
    static let cardRadius: CGFloat = 22
    static let listRadius: CGFloat = 18
    static let barRadius: CGFloat = 26
    static let overlayRadius: CGFloat = 30
    static let spacing: CGFloat = 14
    static let pagePadding: CGFloat = 24
}

extension View {
    /// Cam yüzey. Renk yalnızca anlam taşıyorsa verilir.
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat = GlassMetrics.cardRadius, tint: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            glassEffect(.regular.tint(tint?.opacity(0.18)), in: shape)
        } else {
            background(tint?.opacity(0.10) ?? .clear, in: shape)
                .background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
    }

    /// Liste ve tabloların durduğu sakin içerik yüzeyi (cam değil)
    func contentPanel(cornerRadius: CGFloat = GlassMetrics.listRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Color.primary.opacity(0.045), in: shape)
            .clipShape(shape)
    }

    /// Doğrudan pencere zemininde duran düğmeler
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent).buttonBorderShape(.capsule)
            } else {
                buttonStyle(.glass).buttonBorderShape(.capsule)
            }
        } else {
            panelButton(prominent: prominent)
        }
    }

    /// Cam yüzeylerin (kart, yüzen çubuk, kenar çubuğu, sheet) içindeki düğmeler
    @ViewBuilder
    func panelButton(prominent: Bool = false) -> some View {
        if prominent {
            buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }

    /// Kaydırılan içeriğin üstünde yüzen alt çubuk; içerik çubuğun altından geçer
    @ViewBuilder
    func floatingBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(macOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0, content: bar)
        } else {
            safeAreaInset(edge: .bottom, spacing: 0, content: bar)
        }
    }
}

/// Yan yana duran cam parçalarını tek örnekleme bölgesinde toplar (tutarlı kırılma, daha az çizim)
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = GlassMetrics.spacing
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
