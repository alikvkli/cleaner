import SwiftUI

// MARK: - Temizleme İlerleme Overlay
// Sade tutuldu: sistem spinner'ı / onay işareti, tek satır durum ve ilerleme çubuğu.

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    private var isCleaning: Bool { viewModel.appState == .cleaning }

    var body: some View {
        ZStack {
            // Hafif karartma; tıklamaları yutar
            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { }

            VStack(spacing: 16) {
                if isCleaning {
                    ProgressView()
                        .controlSize(.large)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                }

                VStack(spacing: 4) {
                    Text(isCleaning ? "Temizleniyor" : "Temizlik tamamlandı")
                        .font(.headline)

                    Text(viewModel.cleanProgressMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }

                if viewModel.cleanProgressTotal > 0 {
                    VStack(spacing: 6) {
                        ProgressView(
                            value: Double(viewModel.cleanProgressCurrent),
                            total: Double(max(viewModel.cleanProgressTotal, 1))
                        )

                        HStack {
                            Text("\(viewModel.cleanProgressCurrent) / \(viewModel.cleanProgressTotal)")
                                .monospacedDigit()
                            Spacer()
                            if viewModel.cleanedSize > 0 {
                                Text(ByteFormatter.format(viewModel.cleanedSize))
                                    .monospacedDigit()
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(24)
            .frame(width: 300)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.1), lineWidth: 1))
            .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
            .animation(.easeOut(duration: 0.2), value: isCleaning)
        }
        .transition(.opacity)
    }
}
