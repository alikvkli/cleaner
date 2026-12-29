import SwiftUI

// MARK: - Kategori Detay Görünümü

struct CategoryDetailView: View {
    var viewModel: DashboardViewModel
    let categoryType: CategoryType

    private var result: ScanResult? { viewModel.result(for: categoryType) }

    private var isBusy: Bool {
        viewModel.appState == .scanning || viewModel.appState == .cleaning
    }

    var body: some View {
        content
            .navigationTitle(categoryType.displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.startScan() } label: {
                        Label(Strings.scanButton, systemImage: "arrow.clockwise")
                    }
                    .help(Strings.scanButton)
                    .disabled(isBusy || viewModel.showCleaningProgress)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let result, result.hasContent {
            ScrollView {
                VStack(spacing: 20) {
                    header(result)
                    if categoryType == .docker { DockerNotice(viewModel: viewModel) }
                    itemsCard(result)
                }
                .padding(GlassMetrics.pagePadding)
            }
            .floatingBar {
                if result.selectedSize > 0 {
                    SelectionBar(count: selectedCount(result), size: result.selectedSize) {
                        Button("Temizle…") {
                            viewModel.categoryToClean = categoryType
                            viewModel.showCleanConfirm = true
                        }
                        .disabled(isBusy)
                    }
                }
            }
            .animation(.snappy(duration: 0.25), value: result.selectedSize)
        } else {
            VStack(spacing: 0) {
                if categoryType == .docker {
                    DockerNotice(viewModel: viewModel)
                        .padding([.horizontal, .top], GlassMetrics.pagePadding)
                }
                if result != nil {
                    PlaceholderView(
                        icon: "sparkles", title: Strings.emptyCategory,
                        message: Strings.categoryDescription(for: categoryType)
                    )
                } else {
                    PlaceholderView(
                        icon: "magnifyingglass", title: "Önce tarama yapman gerekiyor",
                        message: Strings.categoryDescription(for: categoryType)
                    ) {
                        Button("Tara") { viewModel.startScan() }
                            .disabled(isBusy)
                    }
                }
            }
        }
    }

    // MARK: - Başlık

    private func header(_ result: ScanResult) -> some View {
        GlassCard(padding: 20) {
            HStack(spacing: 16) {
                CategoryBadge(type: categoryType, size: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text(categoryType.displayName)
                        .font(.title2.weight(.semibold))
                    Text(Strings.categoryDescription(for: categoryType))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 16)

                VStack(alignment: .trailing, spacing: 0) {
                    Text(result.formattedSize)
                        .font(.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit())
                    Text("toplam")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            }
        }
    }

    // MARK: - Öğeler

    private func itemsCard(_ result: ScanResult) -> some View {
        let items = ResultItem.items(for: result, viewModel: viewModel)
        let safe = result.targets.filter { $0.exists && $0.size > 0 && $0.riskLevel != .high && !$0.isManual }
        let allSelected = safe.allSatisfy(\.isSelected)
            && result.scannedTargets.filter { !$0.isTrackedByGit }.allSatisfy(\.isSelected)

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                NativeCheckbox(
                    state: allSelected ? .on : (result.selectedSize > 0 ? .mixed : .off),
                    label: "Güvenle temizlenebilenlerin tümü"
                ) {
                    viewModel.toggleAll(in: categoryType)
                }
                .frame(width: 16)
                Text("Güvenle temizlenebilenlerin tümü")
                Spacer()
                Text("\(items.count) öğe")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider().padding(.horizontal, 16)

            ResultTable(items: items)
        }
        .contentPanel()
    }

    private func selectedCount(_ result: ScanResult) -> Int {
        result.targets.filter { $0.isSelected && !$0.isManual && $0.size > 0 }.count
            + result.scannedTargets.filter(\.isSelected).count
    }
}
