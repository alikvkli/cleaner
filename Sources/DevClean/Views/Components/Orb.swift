import SwiftUI

// MARK: - Cam Küre
// Uygulamanın imzası: cam bir küre ve içindeki sıvı. Sıvı seviyesi her zaman bir oranı anlatır.

struct Orb<Content: View>: View {
    let color: Color
    /// 0–1 arası sıvı seviyesi
    let level: Double
    /// Dalga hareket eder. Yalnızca bir iş sürerken açılır; boşta işlemci harcamaz.
    var isFlowing = false
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                liquid.clipShape(Circle())
                // Üstten vuran ışık
                Circle().fill(
                    RadialGradient(
                        colors: [.white.opacity(0.45), .white.opacity(0)],
                        center: UnitPoint(x: 0.5, y: 0.04), startRadius: 0, endRadius: size * 0.36
                    )
                )
                Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                content
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            }
            .frame(width: size, height: size)
            .background { vessel }
            .shadow(color: color.opacity(0.35), radius: size * 0.08, y: size * 0.05)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(Circle())
    }

    /// Kürenin boş kısmı; üstündeki beyaz yazı okunacak kadar koyudur
    @ViewBuilder
    private var vessel: some View {
        if #available(macOS 26.0, *) {
            Circle().fill(color.opacity(0.45))
                .glassEffect(.regular.tint(color.opacity(0.55)), in: Circle())
        } else {
            Circle().fill(color)
                .overlay(Circle().fill(colorScheme == .dark ? Color.black.opacity(0.5) : Color.white.opacity(0.22)))
        }
    }

    @ViewBuilder
    private var liquid: some View {
        if isFlowing && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                wave(phase: context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000) * 2)
            }
        } else {
            wave(phase: 0.8)
        }
    }

    private func wave(phase: Double) -> some View {
        Wave(level: min(max(level, 0), 1), phase: phase)
            .fill(color.gradient)
            .animation(.spring(duration: 0.7), value: level)
    }
}

private struct Wave: Shape {
    var level: Double
    let phase: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard level > 0 else { return path }
        // Tam dolu ve boşa yaklaşırken dalga söner
        let amplitude = rect.height * 0.028 * min(1, min(level, 1 - level) * 10)
        let surface = rect.maxY - rect.height * level
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for step in 0...48 {
            let t = Double(step) / 48
            path.addLine(to: CGPoint(
                x: rect.minX + rect.width * t,
                y: surface + sin(t * .pi * 2.4 + phase) * amplitude
            ))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
