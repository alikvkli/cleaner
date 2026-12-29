import SwiftUI

// MARK: - Disk Çubuğu
// Diskin tamamını gösterir; seçimin ne kadar yer açacağı aynı çubukta görülür.

struct DiskBar: View {
    let disk: DiskStats
    /// Temizlik için seçili alan
    var reclaimable: Int64 = 0

    private var reclaim: Int64 { min(max(reclaimable, 0), disk.used) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.55))
                        .frame(width: width(disk.used - reclaim, in: geo.size.width))
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: width(reclaim, in: geo.size.width))
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 18)
            .background(Color.primary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            HStack(spacing: 18) {
                legend(Color.secondary.opacity(0.55), "Dolu", disk.used - reclaim)
                if reclaim > 0 { legend(Color.accentColor, "Seçili", reclaim) }
                legend(Color.primary.opacity(0.12), "Boş", disk.free)
            }
        }
        .animation(.snappy(duration: 0.3), value: reclaim)
        .accessibilityElement(children: .combine)
    }

    private func width(_ bytes: Int64, in total: CGFloat) -> CGFloat {
        disk.total > 0 ? total * CGFloat(Double(bytes) / Double(disk.total)) : 0
    }

    private func legend(_ color: Color, _ title: String, _ size: Int64) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text("\(title) \(ByteFormatter.format(size))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}
