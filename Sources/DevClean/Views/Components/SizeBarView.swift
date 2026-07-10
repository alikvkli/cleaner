import SwiftUI

// MARK: - Boyut Bar Bileşeni

struct SizeBarView: View {
    let ratio: Double
    var color: Color = .blue
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Arka plan
                Capsule()
                    .fill(color.opacity(0.15))

                // Dolum
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color, color.opacity(0.6)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(geo.size.width * ratio, 2))
            }
        }
        .frame(height: height)
    }
}
