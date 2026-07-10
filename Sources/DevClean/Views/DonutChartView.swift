import SwiftUI
import Charts

// MARK: - Donut Chart

struct DonutChartView: View {
    let results: [ScanResult]

    var body: some View {
        Chart(results) { result in
            SectorMark(
                angle: .value("Boyut", result.totalSize),
                innerRadius: .ratio(0.6),
                angularInset: 2.0
            )
            .foregroundStyle(ColorPalette.color(for: result.categoryType))
            .cornerRadius(4)
        }
        .chartBackground { proxy in
            GeometryReader { geo in
                if let plotFrame = proxy.plotFrame {
                    let frame = geo[plotFrame]
                    VStack(spacing: 2) {
                        Text("Toplam")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        Text(ByteFormatter.format(totalSize))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                    }
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .chartLegend(.hidden)
    }

    private var totalSize: Int64 {
        results.reduce(0) { $0 + $1.totalSize }
    }
}
