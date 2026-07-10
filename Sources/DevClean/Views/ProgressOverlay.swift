import SwiftUI

// MARK: - İlerleme Overlay

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    var body: some View {
        ZStack {
            // Karartma
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            // İlerleme Kartı
            VStack(spacing: 24) {
                // Animasyonlu ikon
                ZStack {
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [.blue, .purple, .pink, .orange, .blue],
                                center: .center
                            )
                        )
                        .frame(width: 80, height: 80)
                        .blur(radius: 20)
                        .rotationEffect(.degrees(rotationDegrees))

                    Image(systemName: viewModel.appState == .cleaning ? "trash.fill" : "checkmark.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.white)
                        .symbolEffect(.bounce, value: viewModel.cleanProgressCurrent)
                }

                // Başlık
                Text(viewModel.appState == .cleaning ? Strings.cleaning : Strings.scanComplete)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)

                // Progress bar
                if viewModel.cleanProgressTotal > 0 {
                    VStack(spacing: 8) {
                        ProgressView(
                            value: Double(viewModel.cleanProgressCurrent),
                            total: Double(max(viewModel.cleanProgressTotal, 1))
                        )
                        .progressViewStyle(.linear)
                        .tint(.blue)

                        HStack {
                            Text("\(viewModel.cleanProgressCurrent)/\(viewModel.cleanProgressTotal)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)

                            Spacer()

                            Text(ByteFormatter.format(viewModel.cleanedSize) + " kazanıldı")
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(ColorPalette.successGreen)
                        }
                    }
                }

                // Durum mesajı
                Text(viewModel.cleanProgressMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 300)
            }
            .padding(32)
            .frame(width: 400)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(ColorPalette.cardBackground)
                    .shadow(color: .black.opacity(0.15), radius: 15, y: 5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .transition(.opacity)
        .onAppear {
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                rotationDegrees = 360
            }
        }
    }

    @State private var rotationDegrees: Double = 0
}
