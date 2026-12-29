import SwiftUI

// MARK: - Tarama Overlay

struct ScanOverlay: View {
    var viewModel: DashboardViewModel

    var body: some View {
        OverlayPanel {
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

            StepProgress(
                done: viewModel.scanStepsDone,
                total: viewModel.scanStepsTotal,
                size: viewModel.scanFoundSize
            )
        }
    }
}
