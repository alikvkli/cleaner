import SwiftUI

// MARK: - Temizleme İlerleme Overlay

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    private var isCleaning: Bool { viewModel.appState == .cleaning }
    private var isComplete: Bool { viewModel.cleanSucceeded && viewModel.cleanFailures.isEmpty }

    private var progress: Double {
        min(Double(viewModel.cleanProgressCurrent) / Double(max(viewModel.cleanProgressTotal, 1)), 1)
    }

    private var title: String {
        if isCleaning { return "Temizleniyor" }
        if isComplete { return "Temizlik tamamlandı" }
        return viewModel.cleanSucceeded ? "Bazı öğeler temizlenemedi" : "Temizlenemedi"
    }

    var body: some View {
        OverlayPanel(width: viewModel.cleanFailures.isEmpty ? 360 : 440) {
            // Temizlik ilerledikçe küredeki sıvı boşalır
            Orb(
                color: isCleaning ? ColorPalette.idle : (isComplete ? ColorPalette.clean : Color.orange),
                level: isCleaning ? 1 - progress : 1, isFlowing: isCleaning
            ) {
                if isCleaning {
                    Text("%\(Int((progress * 100).rounded()))")
                        .font(.system(size: 38, weight: .bold).monospacedDigit())
                } else {
                    Image(systemName: isComplete ? "checkmark" : "exclamationmark")
                        .font(.system(size: 54, weight: .bold))
                }
            }
            .frame(width: 170, height: 170)
            .padding(.bottom, 8)

            VStack(spacing: 4) {
                Text(title)
                    .font(.title2.weight(.bold))
                Text(viewModel.cleanProgressMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(6)
                    .multilineTextAlignment(.center)
            }

            if !isCleaning {
                if !viewModel.cleanFailures.isEmpty { failureReport }
                doneButton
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
        }
    }

    private var doneButton: some View {
        Button { viewModel.dismissCleanReport() } label: {
            Text("Bitti").frame(maxWidth: .infinity)
        }
        .panelButton(prominent: true)
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
    }
}
