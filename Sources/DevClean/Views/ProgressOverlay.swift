import SwiftUI

// MARK: - Temizleme İlerleme Overlay

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    private var isCleaning: Bool { viewModel.appState == .cleaning }

    var body: some View {
        OverlayPanel(width: viewModel.cleanFailures.isEmpty ? 340 : 440) {
            if isCleaning {
                ProgressView()
                    .controlSize(.large)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))
            }

            VStack(spacing: 4) {
                Text(isCleaning ? "Temizleniyor" : "Temizlik tamamlandı")
                    .font(.headline)
                Text(viewModel.cleanProgressMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(6)
                    .multilineTextAlignment(.center)
            }

            if !isCleaning, !viewModel.cleanFailures.isEmpty {
                failureReport
            } else if viewModel.cleanProgressTotal > 0 {
                StepProgress(
                    done: viewModel.cleanProgressCurrent,
                    total: viewModel.cleanProgressTotal,
                    size: viewModel.cleanedSize
                )
            }
        }
        .animation(.easeOut(duration: 0.2), value: isCleaning)
    }

    private var failureReport: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(viewModel.cleanFailures.count) öğe tamamen temizlenemedi")
                .font(.subheadline.weight(.semibold))
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(viewModel.cleanFailures) { failure in
                        Text(failure.name).font(.caption.weight(.medium))
                        Text(failure.message).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            Button { viewModel.dismissCleanReport() } label: {
                Text("Tamam").frame(maxWidth: .infinity)
            }
            .panelButton(prominent: true)
            .controlSize(.large)
        }
    }
}
