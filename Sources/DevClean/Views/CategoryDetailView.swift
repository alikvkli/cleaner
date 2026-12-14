import SwiftUI

// MARK: - Kategori Detay Görünümü

struct CategoryDetailView: View {
    var viewModel: DashboardViewModel
    let categoryType: CategoryType

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Başlık
                header

                if categoryType == .docker { DockerNotice(viewModel: viewModel) }

                if let result = viewModel.result(for: categoryType) {
                    if result.hasContent {
                        itemsCard(result: result)
                    } else {
                        emptyState
                    }
                } else {
                    needsScanState
                }
            }
            .padding(24)
        }
    }

    // MARK: - Başlık

    private var header: some View {
        HStack(spacing: 16) {
            CategoryBadge(type: categoryType, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(categoryType.displayName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.primary)

                Text(Strings.categoryDescription(for: categoryType))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let result = viewModel.result(for: categoryType), result.hasContent {
                VStack(alignment: .trailing, spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(result.formattedSize)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("toplam")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    cleanButton(result: result)
                }
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 10).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
    }

    // MARK: - Öğeler

    private func itemsCard(result: ScanResult) -> some View {
        let items = ResultItem.items(for: result, viewModel: viewModel)
        let safe = result.targets.filter { $0.exists && $0.size > 0 && $0.riskLevel != .high && !$0.isManual }
        let allSelected = safe.allSatisfy(\.isSelected)
            && result.scannedTargets.filter { !$0.isTrackedByGit }.allSatisfy(\.isSelected)

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                NativeCheckbox(state: allSelected ? .on : (result.selectedSize > 0 ? .mixed : .off)) {
                    viewModel.toggleAll(in: categoryType)
                }
                .frame(width: 16)
                Text("Güvenle temizlenebilenlerin tümü")
                Spacer()
                Text("\(items.count) öğe")
                Text("Boyut").frame(width: 90, alignment: .trailing)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { Divider() }

            ResultTable(items: items)
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Temizle Butonu

    private func cleanButton(result: ScanResult) -> some View {
        Button(action: {
            viewModel.categoryToClean = categoryType
            viewModel.showCleanConfirm = true
        }) {
            let catSelectedSize = result.selectedSize
            Text("Temizle (\(ByteFormatter.format(catSelectedSize)))…")
        }
        .buttonStyle(.borderedProminent)
        .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning || result.selectedSize == 0)
    }

    // MARK: - Boş Durumlar

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(ColorPalette.color(for: categoryType))

            Text(Strings.emptyCategory)
                .font(.title3.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var needsScanState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Önce tarama yapmanız gerekiyor")
                .font(.title3.weight(.medium))
                .foregroundStyle(.primary)

            Button("Tara") {
                viewModel.startScan()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}
