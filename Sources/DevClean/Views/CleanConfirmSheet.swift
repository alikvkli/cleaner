import SwiftUI

// MARK: - Temizleme Onay Sheet

struct CleanConfirmSheet: View {
    var viewModel: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    // Yüksek riskli öğeler için ayrı onay
    @State private var confirmHighRisk = false

    var body: some View {
        VStack(spacing: 0) {
            // Başlık
            VStack(spacing: 8) {
                Image(systemName: "trash")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(.secondary)

                Text(Strings.cleanConfirmTitle)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)

                Text(Strings.cleanConfirmMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)
            .padding(.bottom, 16)

            Divider()

            // Breakdown Listesi
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(categoriesToDisplay) { result in
                        let selectedSize = result.selectedSize
                        if selectedSize > 0 {
                            HStack {
                                CategoryIcon(type: result.categoryType, size: 16)
                                    .frame(width: 24)

                                Text(result.categoryType.displayName)
                                    .font(.body)

                                Spacer()

                                Text(ByteFormatter.format(selectedSize))
                                    .font(.body.weight(.semibold).monospacedDigit())
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        }
                    }
                }
                .padding(.vertical, 12)
            }
            .frame(maxHeight: 200)

            // Toplam
            HStack {
                Text("Toplam silinecek")
                    .font(.headline)
                Spacer()
                Text(ByteFormatter.format(totalSelectedSize))
                    .font(.title3.weight(.semibold).monospacedDigit())
            }
            .padding(16)
            .background(Color.primary.opacity(0.04))

            // Yüksek Riskli Uyarı
            if hasHighRiskTargets {
                VStack(alignment: .leading, spacing: 8) {
                    Label(Strings.cleanHighRiskWarning, systemImage: "xmark.shield.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.red)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(trackedTargets) { item in
                                Text("Git'te kayıtlı: \(item.parentProject)/\(item.patternName)").font(.caption)
                            }
                            ForEach(highRiskTargets) { target in
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .foregroundStyle(.red)
                                        .font(.caption)
                                    Text("\(target.name) (\(ByteFormatter.format(target.size)))")
                                        .font(.caption)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 140)

                    Toggle(isOn: $confirmHighRisk) {
                        Text("Bu verilerin kaybolabileceğini biliyorum")
                            .font(.caption.weight(.medium))
                    }
                    .toggleStyle(.checkbox)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.red.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.red.opacity(0.2), lineWidth: 1)
                        )
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }

            Divider()

            // Butonlar
            HStack(spacing: 12) {
                Button(Strings.cancel) {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.escape)

                Spacer()

                Button(action: {
                    viewModel.startClean()
                    dismiss()
                }) {
                    Label(Strings.confirmClean, systemImage: "trash.fill")
                        .font(.body.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(hasHighRiskTargets && !confirmHighRisk)
                .keyboardShortcut(.return)
            }
            .padding(16)
        }
        .frame(width: 480)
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

    private var trackedTargets: [ScannedTarget] {
        categoriesToDisplay.flatMap(\.scannedTargets).filter { $0.isSelected && $0.isTrackedByGit }
    }

    private var hasHighRiskTargets: Bool {
        !highRiskTargets.isEmpty || !trackedTargets.isEmpty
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
