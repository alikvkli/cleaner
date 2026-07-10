import SwiftUI

// MARK: - Risk Badge Bileşeni

struct RiskBadgeView: View {
    let level: RiskLevel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: level.icon)
                .font(.caption2)

            Text(level.label)
                .font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(level.color.opacity(0.15))
        )
        .foregroundStyle(level.color)
    }
}
