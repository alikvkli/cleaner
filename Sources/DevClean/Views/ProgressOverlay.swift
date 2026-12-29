import SwiftUI

// MARK: - Temizleme Ekranı
// Pencereyi tamamen kaplar: arkada renk karışmaz, tek odak küredir. İlerleme yalnızca sıvıyla anlatılır.

struct ProgressOverlay: View {
    var viewModel: DashboardViewModel

    private var isCleaning: Bool { viewModel.appState == .cleaning }
    private var isComplete: Bool { viewModel.cleanSucceeded && viewModel.cleanFailures.isEmpty }

    /// Yalnızca biten öğeler sayılır; üzerinde çalışılan öğe tamamlanmış görünmez
    private var progress: Double {
        let done = max(viewModel.cleanProgressCurrent - 1, 0)
        return min(Double(done) / Double(max(viewModel.cleanProgressTotal, 1)), 1)
    }

    var body: some View {
        ZStack {
            // Altındaki arayüze tıklamayı da engeller
            CanvasBackground()
                .contentShape(Rectangle())
                .onTapGesture { }

            VStack(spacing: 32) {
                orb.frame(width: 260, height: 260)

                VStack(spacing: 8) {
                    Text(title)
                        .font(.largeTitle.weight(.bold).monospacedDigit())
                    if !viewModel.cleanProgressMessage.isEmpty {
                        Text(viewModel.cleanProgressMessage)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(isCleaning ? 1 : 6)
                            .truncationMode(.middle)
                    }
                }
                .frame(maxWidth: 520)

                if !isCleaning {
                    if !viewModel.cleanFailures.isEmpty { failureReport }
                    PanelButton(title: "Bitti") { viewModel.dismissCleanReport() }
                        .keyboardShortcut(.defaultAction)
                        .frame(width: 220)
                }
            }
            .padding(32)
        }
        .animation(.snappy(duration: 0.35), value: isCleaning)
        .transition(.opacity)
    }

    private var orb: some View {
        Orb(
            color: isCleaning ? ColorPalette.idle : (isComplete ? ColorPalette.clean : Color.orange),
            level: isCleaning ? 1 - progress : 1, isFlowing: isCleaning
        ) {
            if isCleaning {
                VStack(spacing: 2) {
                    Text("%\(Int((progress * 100).rounded()))")
                        .font(.system(size: 54, weight: .bold).monospacedDigit())
                        .contentTransition(.numericText())
                    if viewModel.cleanedSize > 0 {
                        Text(ByteFormatter.format(viewModel.cleanedSize)).font(.title3.monospacedDigit())
                    }
                }
            } else {
                Image(systemName: isComplete ? "checkmark" : "exclamationmark")
                    .font(.system(size: 84, weight: .bold))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if isCleaning { return "Temizleniyor" }
        guard viewModel.cleanSucceeded else { return "Temizlenemedi" }
        guard viewModel.cleanFailures.isEmpty else { return "Bazı öğeler temizlenemedi" }
        return viewModel.cleanedSize > 0
            ? "\(ByteFormatter.format(viewModel.cleanedSize)) temizlendi" : "Temizlik tamamlandı"
    }

    private var failureReport: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(viewModel.cleanFailures) { failure in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(failure.name).font(.callout.weight(.medium))
                        Text(failure.message).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 440)
        .frame(maxHeight: 170)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
