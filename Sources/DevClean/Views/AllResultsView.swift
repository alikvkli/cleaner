import SwiftUI

// MARK: - Tüm Sonuçlar
// Her kategori ayrı bir paneldir; satırına tıklanınca öğeleri aynı panelin içinde açılır.

struct AllResultsView: View {
    var viewModel: DashboardViewModel
    @State private var expanded: Set<CategoryType> = []

    private var results: [ScanResult] {
        viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize }
    }

    private var allExpanded: Bool {
        !results.isEmpty && results.allSatisfy { expanded.contains($0.categoryType) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Tarama Sonuçları") {
                Button(allExpanded ? "Tümünü Daralt" : "Tümünü Genişlet") {
                    withAnimation(.snappy(duration: 0.25)) {
                        expanded = allExpanded ? [] : Set(results.map(\.categoryType))
                    }
                }
                .glassButton()
            }

            // Her kategori kendi panelinde durur
            ForEach(results) { categoryBlock($0) }
        }
    }

    // MARK: Kategori bloğu

    private func categoryBlock(_ result: ScanResult) -> some View {
        let type = result.categoryType
        let isOpen = expanded.contains(type)
        let items = ResultItem.items(for: result, viewModel: viewModel)
        let reviewCount = items.filter(\.needsReview).count
        let selectedCount = items.filter(\.isSelected).count

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                DisclosureChevron(isOpen: isOpen)

                NativeCheckbox(
                    state: selectionState(result), isEnabled: reviewCount < items.count, label: type.displayName
                ) { viewModel.toggleAll(in: type) }
                    .frame(width: 16)
                    .help("Güvenle temizlenebilen öğelerin tümünü seç")

                CategoryBadge(type: type, size: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(type.displayName)
                        .font(.body.weight(.medium))
                    Text(summary(total: items.count, selected: selectedCount, review: reviewCount))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(result.formattedSize)
                        .font(.body.weight(.semibold).monospacedDigit())
                    Text(result.selectedSize > 0 ? "\(ByteFormatter.format(result.selectedSize)) seçili" : "Seçili değil")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 90, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy(duration: 0.25)) {
                    if isOpen { expanded.remove(type) } else { expanded.insert(type) }
                }
            }

            if isOpen {
                Divider().padding(.horizontal, 16)
                ResultTable(items: items)
            }
        }
        .contentPanel()
    }

    // MARK: Yardımcılar

    /// Kategori seçim durumu: hepsi / bir kısmı / hiçbiri
    private func selectionState(_ result: ScanResult) -> CheckState {
        let flags = result.targets.filter { $0.exists && $0.size > 0 && !$0.isManual && ($0.riskLevel != .high || $0.isSelected) }.map(\.isSelected)
            + result.scannedTargets.filter { !$0.isTrackedByGit || $0.isSelected }.map(\.isSelected)
        if !flags.contains(true) { return .off }
        return flags.allSatisfy { $0 } ? .on : .mixed
    }

    private func summary(total: Int, selected: Int, review: Int) -> String {
        var parts = ["\(total) öğe", "\(selected) seçili"]
        if review > 0 { parts.append("\(review) öğe elle gözden geçirilmeli") }
        return parts.joined(separator: " · ")
    }
}
