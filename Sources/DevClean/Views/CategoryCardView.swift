import SwiftUI

// MARK: - Kategori Kartı

struct CategoryCardView: View {
    let result: ScanResult
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Üst: İkon + İsim
            HStack(spacing: 10) {
                Image(systemName: result.categoryType.icon)
                    .font(.system(size: 22))
                    .foregroundStyle(ColorPalette.color(for: result.categoryType))
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ColorPalette.color(for: result.categoryType).opacity(0.15))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.categoryType.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(itemSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()
            }

            // Boyut
            Text(result.formattedSize)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)

            // Progress bar
            SizeBarView(
                ratio: sizeRatio,
                color: ColorPalette.color(for: result.categoryType)
            )

            // Risk badge
            if let maxRisk = highestRisk {
                RiskBadgeView(level: maxRisk)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(ColorPalette.cardBackground)
                .shadow(
                    color: isHovered
                        ? ColorPalette.color(for: result.categoryType).opacity(0.15)
                        : .black.opacity(0.04),
                    radius: isHovered ? 8 : 4,
                    y: isHovered ? 3 : 1
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    isHovered
                        ? ColorPalette.color(for: result.categoryType).opacity(0.3)
                        : Color.primary.opacity(0.08),
                    lineWidth: 1
                )
        )
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .animation(.spring(duration: 0.2), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    // MARK: - Computed

    private var itemSummary: String {
        let fixedCount = result.targets.filter { $0.exists && $0.size > 0 }.count
        let scannedCount = result.scannedTargets.count
        let total = fixedCount + scannedCount
        return "\(total) öğe"
    }

    private var sizeRatio: Double {
        // Normalizasyon: max 20GB'ı %100 olarak kabul et
        let maxSize: Double = 20_000_000_000
        return min(Double(result.totalSize) / maxSize, 1.0)
    }

    private var highestRisk: RiskLevel? {
        let risks = result.targets.filter { $0.exists && $0.size > 0 }.map(\.riskLevel)
        if risks.contains(.high) { return .high }
        if risks.contains(.medium) { return .medium }
        return nil
    }
}
