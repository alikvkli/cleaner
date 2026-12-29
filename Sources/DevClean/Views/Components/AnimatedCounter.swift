import SwiftUI

// MARK: - Animasyonlu Sayaç Bileşeni

struct AnimatedCounter: View {
    let value: Int64
    var font: Font = .system(size: 38, weight: .bold, design: .rounded).monospacedDigit()
    var color: Color = .primary

    @State private var displayedValue: Int64 = 0

    var body: some View {
        Text(ByteFormatter.format(displayedValue))
            .font(font)
            .foregroundStyle(color)
            .contentTransition(.numericText(value: Double(displayedValue)))
            .onChange(of: value) { _, newValue in
                withAnimation(.spring(duration: 0.6)) {
                    displayedValue = newValue
                }
            }
            .onAppear {
                withAnimation(.spring(duration: 0.8)) {
                    displayedValue = value
                }
            }
    }
}
