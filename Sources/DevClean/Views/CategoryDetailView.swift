import SwiftUI

// MARK: - Kategori Detay Görünümü

struct CategoryDetailView: View {
    var viewModel: DashboardViewModel
    let categoryType: CategoryType
    @State private var searchText = ""

    private var result: ScanResult? { viewModel.result(for: categoryType) }

    var body: some View {
        content
            .navigationTitle(categoryType.displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.startScan() } label: {
                        Label("Yeniden Tara", systemImage: "arrow.clockwise")
                    }
                    .help("Yeniden Tara (⌘R)")
                    .keyboardShortcut("r")
                    .disabled(viewModel.isBusy)
                }
            }
            .searchable(text: $searchText, prompt: "Ad veya yol ara")
            // Aynı görünüm başka kategoriye geçince arama taşınmasın
            .onChange(of: categoryType) { _, _ in searchText = "" }
    }

    @ViewBuilder
    private var content: some View {
        if let result, result.hasContent {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header(result)
                    if categoryType == .docker { DockerNotice(viewModel: viewModel) }
                    sections(result)
                }
                .padding(GlassMetrics.pagePadding)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .floatingBar {
                if result.selectedSize > 0 {
                    SelectionBar(count: selectedCount(result), size: result.selectedSize) {
                        Button("Temizle…") {
                            viewModel.categoryToClean = categoryType
                            viewModel.showCleanConfirm = true
                        }
                        .disabled(viewModel.isBusy)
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
                            .disabled(viewModel.isBusy)
                    }
                }
            }
        }
    }

    // MARK: - Başlık

    private func header(_ result: ScanResult) -> some View {
        VStack(spacing: 0) {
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
                        .font(.title.weight(.semibold).monospacedDigit())
                    Text("toplam")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            }
            .padding(.horizontal, 8)
        }
    }

    // MARK: - Öğeler

    @ViewBuilder
    private func sections(_ result: ScanResult) -> some View {
        let all = ResultItem.items(for: result, viewModel: viewModel)
        let items = searchText.isEmpty ? all : all.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) || $0.path.localizedCaseInsensitiveContains(searchText)
        }
        let safe = items.filter { !$0.needsReview }
        let review = items.filter(\.needsReview)

        if items.isEmpty {
            ContentUnavailableView.search(text: searchText)
        }
        if !safe.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "Güvenle temizlenebilir",
                    subtitle: "Gerektiğinde kendiliğinden yeniden oluşur veya indirilir."
                ) {
                    Text(ByteFormatter.format(safe.totalSize))
                    // Aramada gizlenen öğeler farkında olmadan seçilmesin
                    if searchText.isEmpty {
                        Button(safe.allSatisfy(\.isSelected) ? "Seçimi Kaldır" : "Tümünü Seç") {
                            viewModel.toggleAll(in: categoryType)
                        }
                        .glassButton()
                        .controlSize(.small)
                    }
                }
                ResultTable(items: safe)
            }
        }
        if !review.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "Gözden geçir",
                    subtitle: "Kişisel veri içerebilir veya geri getirilemez. Hiçbiri senin yerine seçilmez."
                ) {
                    Text(ByteFormatter.format(review.totalSize))
                }
                ResultTable(items: review)
            }
        }
    }

    private func selectedCount(_ result: ScanResult) -> Int {
        result.targets.filter { $0.isSelected && !$0.isManual && $0.size > 0 }.count
            + result.scannedTargets.filter(\.isSelected).count
    }
}
