import SwiftUI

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
