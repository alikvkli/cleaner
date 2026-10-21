import SwiftUI

// MARK: - Tarama Overlay
// Tarama sürerken arayüzü kilitler. Bilinçli olarak sade tutuldu: sistem spinner'ı,
// tek satır durum ve ilerleme çubuğu.

struct ScanOverlay: View {
    var viewModel: DashboardViewModel

    private var total: Int { viewModel.scanStepsTotal }
    private var done: Int { viewModel.scanStepsDone }

    var body: some View {
        ZStack {
            // Hafif karartma; tıklamaları yutar
            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { }

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)

                VStack(spacing: 4) {
                    Text("Taranıyor")
                        .font(.headline)
                    Text(viewModel.scanStatusText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                VStack(spacing: 6) {
                    ProgressView(value: Double(done), total: Double(total))
                        .animation(.easeOut(duration: 0.3), value: done)

                    HStack {
                        Text("\(done) / \(total)")
                            .monospacedDigit()
                        Spacer()
                        if viewModel.scanFoundSize > 0 {
                            Text(ByteFormatter.format(viewModel.scanFoundSize))
                                .monospacedDigit()
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(width: 300)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.1), lineWidth: 1))
            .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
        }
        .transition(.opacity)
    }
}
