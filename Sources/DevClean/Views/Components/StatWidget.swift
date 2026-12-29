import SwiftUI

// MARK: - Ölçüm Widget'ı (işlemci / bellek / depolama)

struct GaugeWidget: View {
    let title: String
    let icon: String
    /// 0–1 arası doluluk; henüz ölçülmediyse nil
    let value: Double?
    let detail: String

    private var ratio: Double { min(max(value ?? 0, 0), 1) }

    private var tint: Color {
        if ratio > 0.9 { return .red }
        return ratio > 0.75 ? .orange : .accentColor
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Text(value == nil ? "—" : "%\(Int((ratio * 100).rounded()))")
                    .font(.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText(value: ratio))

                SizeBarView(ratio: ratio, color: tint)

                Text(detail)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .animation(.easeOut(duration: 0.4), value: ratio)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Sayı Widget'ı (geçmiş özeti)

struct StatWidget: View {
    let title: String
    let icon: String
    let value: String

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Seçim Halkası

struct SelectionRing: View {
    let ratio: Double
    var lineWidth: CGFloat = 10

    private var clamped: Double { min(max(ratio, 0), 1) }

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(Color.accentColor.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("%\(Int((clamped * 100).rounded()))")
                    .font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
                Text("seçili")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(lineWidth / 2)
        .animation(.easeOut(duration: 0.35), value: ratio)
        .accessibilityElement(children: .combine)
    }
}
