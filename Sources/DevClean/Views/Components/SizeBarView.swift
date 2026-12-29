import SwiftUI

// MARK: - Doluluk Çubuğu

struct SizeBarView: View {
    let ratio: Double
    var color: Color = .accentColor
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(color.gradient)
                    .frame(width: min(max(geo.size.width * ratio, height), geo.size.width))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
