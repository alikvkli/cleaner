import SwiftUI

// MARK: - Temizleme Onay Sheet

struct CleanConfirmSheet: View {
    var viewModel: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    // Yüksek riskli öğeler için ayrı onay
    @State private var confirmHighRisk = false

    var body: some View {
        VStack(spacing: 18) {
            header
            breakdown
            if hasHighRiskTargets { highRiskWarning }
            buttons
        }
        .padding(24)
        .frame(width: 460)
    }

    // MARK: - Başlık

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "trash.fill")
                .font(.system(size: 24))
                .foregroundStyle(.red)
                .frame(width: 60, height: 60)
                .background(Color.red.opacity(0.14), in: Circle())
                .padding(.bottom, 4)
                .accessibilityHidden(true)

            Text(Strings.cleanConfirmTitle)
                .font(.title2.weight(.semibold))

            Text(Strings.cleanConfirmMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Döküm

    private var breakdown: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(categoriesToDisplay.filter { $0.selectedSize > 0 }) { result in
                        HStack(spacing: 12) {
                            CategoryBadge(type: result.categoryType, size: 26)
                            Text(result.categoryType.displayName)
                            Spacer()
                            Text(ByteFormatter.format(result.selectedSize))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 200)

            Divider().padding(.horizontal, 16)

            HStack {
                Text("Toplam silinecek")
                Spacer()
                Text(ByteFormatter.format(totalSelectedSize)).monospacedDigit()
            }
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color.primary.opacity(0.05), in: panelShape)
    }

    // MARK: - Yüksek risk uyarısı

    private var highRiskWarning: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(Strings.cleanHighRiskWarning, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.red)

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(reviewScannedTargets) { item in
                        Text("\(item.isTrackedByGit ? "Git'te kayıtlı: " : "")\(item.parentProject)/\(item.patternName) (\(ByteFormatter.format(item.size)))")
                    }
                    ForEach(highRiskTargets) { target in
                        Text("\(target.name) (\(ByteFormatter.format(target.size)))")
                    }
                }
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 140)

            Toggle("Bu verilerin kaybolabileceğini biliyorum", isOn: $confirmHighRisk)
                .toggleStyle(.checkbox)
                .font(.callout.weight(.medium))
        }
        .padding(16)
        .background(Color.red.opacity(0.10), in: panelShape)
    }

    // MARK: - Düğmeler

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Text(Strings.cancel).frame(maxWidth: .infinity)
            }
            .panelButton()
            .keyboardShortcut(.escape)

            Button {
                viewModel.startClean()
                dismiss()
            } label: {
                Text(Strings.confirmClean).frame(maxWidth: .infinity)
            }
            .panelButton(prominent: true)
            .tint(.red)
            .disabled(hasHighRiskTargets && !confirmHighRisk)
            .keyboardShortcut(.return)
        }
        .controlSize(.extraLarge)
    }

    private var panelShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
    }

    // MARK: - Computed

    private var categoriesToDisplay: [ScanResult] {
        if let categoryType = viewModel.categoryToClean {
            return viewModel.categoriesWithContent.filter { $0.categoryType == categoryType }
        } else {
            return viewModel.categoriesWithContent
        }
    }

    private var totalSelectedSize: Int64 {
        if let categoryType = viewModel.categoryToClean {
            return viewModel.result(for: categoryType)?.selectedSize ?? 0
        } else {
            return viewModel.totalSelectedSize
        }
    }

    private var reviewScannedTargets: [ScannedTarget] {
        categoriesToDisplay.flatMap(\.scannedTargets).filter { $0.isSelected && $0.needsReview }
    }

    private var hasHighRiskTargets: Bool {
        !highRiskTargets.isEmpty || !reviewScannedTargets.isEmpty
    }

    private var highRiskTargets: [CleanTarget] {
        let results: [ScanResult]
        if let categoryType = viewModel.categoryToClean {
            results = viewModel.scanResults.filter { $0.categoryType == categoryType }
        } else {
            results = viewModel.scanResults
        }
        return results
            .flatMap(\.targets)
            .filter { $0.isSelected && $0.riskLevel == .high && !$0.isManual && $0.exists && $0.size > 0 }
    }
}
