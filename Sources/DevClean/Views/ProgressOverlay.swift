import SwiftUI

// MARK: - Temizleme İlerleme Overlay

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    private var isCleaning: Bool { viewModel.appState == .cleaning }
    private var isComplete: Bool { viewModel.cleanSucceeded && viewModel.cleanFailures.isEmpty }

    private var title: String {
        if isCleaning { return "Temizleniyor" }
        if isComplete { return "Temizlik tamamlandı" }
        return viewModel.cleanSucceeded ? "Bazı öğeler temizlenemedi" : "Temizlenemedi"
    }

    var body: some View {
        OverlayPanel(width: viewModel.cleanFailures.isEmpty ? 340 : 440) {
            if isCleaning {
                ProgressView()
                    .controlSize(.large)
            } else {
                Image(systemName: isComplete ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(isComplete ? Color.green : Color.orange)
                    .transition(.scale.combined(with: .opacity))
            }

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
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
