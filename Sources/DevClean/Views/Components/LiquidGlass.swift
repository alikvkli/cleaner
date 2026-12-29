import SwiftUI

// MARK: - Liquid Glass Temeli
// Tüm cam yüzeyler buradan geçer. macOS 26+ üzerinde sistemin Liquid Glass'ı,
// macOS 14–15 üzerinde yarı saydam materyal kullanılır.
//
// Cam üstüne cam konmaz: panellerin içindeki düğmeler düz kapsüldür (panelButton).

extension View {
    /// Cam yüzey. Renk yalnızca anlam taşıyorsa verilir.
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat = 22, tint: Color? = nil) -> some View {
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

    /// Cam yüzeylerin (panel, sheet) içindeki düğmeler
    @ViewBuilder
    func panelButton(prominent: Bool = false) -> some View {
        if prominent {
            buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }
}

/// Yan yana duran cam parçalarını tek örnekleme bölgesinde toplar (tutarlı kırılma, daha az çizim)
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 14
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
