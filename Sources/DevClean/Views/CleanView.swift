import SwiftUI

// MARK: - Temizle
// Küreye dokun → baloncuklar tarama sürerken belirir → sıvı seçimi gösterir → temizle.

struct CleanView: View {
    var viewModel: DashboardViewModel
    @State private var focus: CategoryType?
    @State private var showsStale = false
    @State private var showsGrowth = false
    @State private var showsProtected = false

    var body: some View {
        Group {
            if viewModel.isScanning {
                CanvasLayout { scanningCanvas } panel: { scanningPanel }
            } else if viewModel.hasResults {
                CanvasLayout {
                    BubbleMap(bubbles: bubbles, focus: $focus) { viewModel.toggleAll(in: $0) }
                        .padding(16)
                } panel: {
                    if let focus, let result = viewModel.result(for: focus), result.hasContent {
                        categoryPanel(result)
                    } else if showsStale, !viewModel.staleProjects.isEmpty {
                        stalePanel
                    } else if showsGrowth, let growth = viewModel.growth, !growth.categories.isEmpty {
                        growthPanel(growth)
                    } else {
                        summaryPanel
                    }
                }
            } else {
                idle
            }
        }
        .animation(.snappy(duration: 0.35), value: viewModel.appState)
        .onChange(of: viewModel.isScanning) { _, _ in focus = nil; showsStale = false; showsGrowth = false }
        .onChange(of: focus) { _, new in if new != nil { showsStale = false; showsGrowth = false } }
        .sheet(isPresented: $showsProtected) { ProtectedItemsSheet(viewModel: viewModel) }
    }

    // MARK: - Başlangıç: kürenin kendisi düğmedir

    private var idle: some View {
        let isClean = !viewModel.scanResults.isEmpty
        return GeometryReader { geo in ScrollView {
            VStack(spacing: 34) {
                Button { viewModel.startScan() } label: {
                    Orb(
                        color: isClean ? ColorPalette.clean : ColorPalette.idle,
                        level: viewModel.diskStats?.usagePercentage ?? 0.6
                    ) {
                        VStack(spacing: 4) {
                            Text(isClean ? "Temiz" : "Tara").font(.system(size: 46, weight: .bold))
                            if let disk = viewModel.diskStats {
                                Text("\(ByteFormatter.format(disk.free)) boş").font(.title3.monospacedDigit())
                            }
                        }
                    }
                    .frame(width: 300, height: 300)
                }
                .buttonStyle(OrbButtonStyle())
                .keyboardShortcut(.defaultAction)
                .accessibilityLabel(isClean ? "Yeniden tara" : "Tara")

                VStack(spacing: 8) {
                    Text(isClean ? "Temizlenecek bir şey yok" : "Mac'inde yer aç")
                        .font(.largeTitle.weight(.bold))
                    Text(isClean
                         ? "Yeniden taramak için küreye dokun."
                         : "Taramak için küreye dokun. Sen onaylamadan hiçbir şey silinmez.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 12) {
                    DiskAccessNotice(viewModel: viewModel)
                    DockerNotice(viewModel: viewModel)
                }
                .frame(width: 440)
                protectedLink
            }
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity, minHeight: geo.size.height)
        } }
    }

    // MARK: - Tarama: bulunan her kategori anında baloncuk olur

    @ViewBuilder
    private var scanningCanvas: some View {
        let found = CategoryType.allCases.compactMap { type -> Bubble<CategoryType>? in
            guard let size = viewModel.scanFound[type], size > 0 else { return nil }
            return bubble(type, size: size, level: 0.12)
        }
        if found.isEmpty {
            OrbStage(
                color: ColorPalette.idle, level: 0.5, icon: "magnifyingglass",
                title: "Bakılıyor…", message: "Bulunanlar burada belirecek.", isFlowing: true
            )
        } else {
            BubbleMap(bubbles: found, focus: .constant(nil), isFlowing: true)
                .padding(16)
        }
    }

    private var scanningPanel: some View {
        PanelScaffold {
            PanelTotal(
                caption: "Şu ana kadar bulunan", value: ByteFormatter.format(viewModel.scanFoundSize),
                note: viewModel.scanStatusText
            )
            StepProgress(done: viewModel.scanStepsDone, total: viewModel.scanStepsTotal, size: 0)
        } content: {
            Text("Tarama sürerken diğer sekmelere geçebilirsin.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
        } footer: {
            PanelButton(title: "Durdur", prominent: false) { viewModel.cancelScan() }
                .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: - Sonuç özeti

    private var results: [ScanResult] {
        viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize }
    }

    private var bubbles: [Bubble<CategoryType>] {
        results.map {
            bubble($0.categoryType, size: $0.totalSize, level: Double($0.selectedSize) / Double(max($0.totalSize, 1)))
        }
    }

    private func bubble(_ type: CategoryType, size: Int64, level: Double) -> Bubble<CategoryType> {
        Bubble(
            id: type, title: shortName(type), size: size, level: level,
            color: ColorPalette.color(for: type), icon: .category(type)
        )
    }

    private func shortName(_ type: CategoryType) -> String {
        switch type {
        case .appCache: return "Önbellekler"
        case .userData: return "Veriler"
        case .system: return "macOS"
        default: return type.displayName.components(separatedBy: " / ").first ?? type.displayName
        }
    }

    @ViewBuilder
    private var summaryPanel: some View {
        let selected = viewModel.totalSelectedSize
        PanelScaffold {
            PanelTotal(
                caption: "Seçili", value: ByteFormatter.format(selected),
                note: viewModel.diskStats.map {
                    "Boş alan \(ByteFormatter.format($0.free)) → yaklaşık \(ByteFormatter.format($0.free + selected))"
                } ?? ""
            )
            if let disk = viewModel.diskStats { DiskBar(disk: disk, reclaimable: selected) }
        } content: {
            DiskAccessNotice(viewModel: viewModel)
            DockerNotice(viewModel: viewModel)
            growthSuggestion
            staleSuggestion
            ForEach(results) { result in
                PanelLinkRow(
                    title: result.categoryType.displayName,
                    detail: result.selectedSize > 0
                        ? "\(ByteFormatter.format(result.selectedSize)) seçili" : "Seçili değil",
                    value: ByteFormatter.format(result.totalSize),
                    color: ColorPalette.color(for: result.categoryType)
                ) { focus = result.categoryType }
            }
            protectedLink.padding(10)
        } footer: {
            cleanButton(size: selected, scope: .everything)
        }
    }

    @ViewBuilder
    private var protectedLink: some View {
        let count = viewModel.protection.items.count
        if count > 0 {
            Button { showsProtected = true } label: { Label("\(count) korunan öğe", systemImage: "lock.fill") }
                .buttonStyle(.borderless)
        }
    }

    // MARK: - Unutulmuş projeler

    @ViewBuilder
    private var staleSuggestion: some View {
        let projects = viewModel.staleProjects
        if !projects.isEmpty {
            suggestion(
                title: "Unutulmuş projeler", detail: "\(projects.count) projeye 6 aydır dokunmadın",
                value: ByteFormatter.format(projects.reduce(0) { $0 + $1.size }), color: ColorPalette.idle
            ) { showsStale = true }
        }
    }

    /// Kategori listesinin üstündeki vurgulu öneri satırı
    private func suggestion(title: String, detail: String, value: String, color: Color, action: @escaping () -> Void) -> some View {
        PanelLinkRow(title: title, detail: detail, value: value, color: color, action: action)
            .padding(.vertical, 4)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.bottom, 8)
    }

    // MARK: - Ne büyüdü?

    @ViewBuilder
    private var growthSuggestion: some View {
        if let growth = viewModel.growth, let first = growth.categories.first {
            suggestion(
                title: "Ne büyüdü?",
                detail: "\(growth.period) en çok \(shortName(first.type))",
                value: "+\(ByteFormatter.format(growth.total))", color: .orange
            ) { showsGrowth = true }
        }
    }

    private func growthPanel(_ growth: GrowthReport) -> some View {
        PanelScaffold {
            PanelTitle(
                title: "Ne büyüdü?",
                subtitle: "\(growth.period) +\(ByteFormatter.format(growth.total))",
                back: { showsGrowth = false }
            ) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.orange)
            }
        } content: {
            ForEach(growth.categories) { row in
                PanelLinkRow(
                    title: row.type.displayName, detail: topItem(in: row.type, growth),
                    value: "+\(ByteFormatter.format(row.growth))", color: ColorPalette.color(for: row.type)
                ) { focus = row.type }
            }
            Text("Bu dönemdeki en düşük boyuta göre. Büyüyen öğeleri görmek için bir kategori seç.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(10)
        } footer: {
            PanelButton(title: "Özete Dön", prominent: false) { showsGrowth = false }
        }
    }

    /// "Volume: db +5 GB"
    private func topItem(in type: CategoryType, _ growth: GrowthReport) -> String {
        guard let result = viewModel.result(for: type) else { return "" }
        let named = result.targets.map { ($0.protectionPath, $0.name) } + result.scannedTargets.map { ($0.path.path, $0.displayName) }
        let top = named.compactMap { id, name in growth.items[id].map { (name, $0) } }.max { $0.1 < $1.1 }
        return top.map { "\($0.0) +\(ByteFormatter.format($0.1))" } ?? "Birçok küçük öğe"
    }

    @ViewBuilder
    private var stalePanel: some View {
        let projects = viewModel.staleProjects
        let all = projects.reduce(0) { $0 + $1.size }
        let selected = projects.flatMap(\.targets).filter(\.isSelected).reduce(0) { $0 + $1.size }
        let allSelected = projects.allSatisfy(\.isSelected)
        PanelScaffold {
            PanelTitle(
                title: "Unutulmuş projeler",
                subtitle: "\(ByteFormatter.format(selected)) / \(ByteFormatter.format(all)) seçili",
                back: { showsStale = false }
            ) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(ColorPalette.idle)
            }
        } content: {
            PanelSection(
                title: "\(projects.count) proje",
                note: "Kaynak kodun yerinde kalır; yalnızca yeniden oluşturulabilen klasörler silinir."
            ) {
                Button(allSelected ? "Hiçbiri" : "Tümü") { viewModel.setSelected(!allSelected, for: projects) }
            }
            ForEach(projects) { project in
                PanelRow(
                    title: project.name, detail: project.detail, size: project.size, isSelected: project.isSelected,
                    tooltip: project.root.path, revealURL: project.root,
                    protect: [.project(project.root)], onProtect: { viewModel.protect($0) }
                ) { viewModel.setSelected(!project.isSelected, for: [project]) }
            }
        } footer: {
            cleanButton(size: selected, scope: .staleProjects)
        }
    }

    // MARK: - Odaklanılan kategori

    @ViewBuilder
    private func categoryPanel(_ result: ScanResult) -> some View {
        let items = ResultItem.items(for: result, viewModel: viewModel)
        let safe = items.filter { !$0.needsReview }
        let review = items.filter(\.needsReview)

        PanelScaffold {
            PanelTitle(
                title: result.categoryType.displayName,
                subtitle: "\(ByteFormatter.format(result.selectedSize)) / \(result.formattedSize) seçili",
                back: { focus = nil }
            ) {
                CategoryBadge(type: result.categoryType, size: 52)
            }
        } content: {
            if result.categoryType == .docker { DockerNotice(viewModel: viewModel) }
            if !safe.isEmpty {
                PanelSection(title: "Güvenle temizlenebilir", note: "Gerektiğinde yeniden oluşur veya indirilir.") {
                    Button(safe.allSatisfy(\.isSelected) ? "Hiçbiri" : "Tümü") {
                        viewModel.toggleAll(in: result.categoryType)
                    }
                }
                ForEach(safe) { row($0) }
            }
            if !review.isEmpty {
                PanelSection(
                    title: "Gözden geçir",
                    note: "Kişisel veri içerebilir veya geri getirilemez. Hiçbiri senin yerine seçilmez."
                ) {
                    Text(ByteFormatter.format(review.totalSize)).foregroundStyle(.secondary)
                }
                ForEach(review) { row($0) }
            }
            Text("Bir öğeyi hiç görmek istemiyorsan sağ tıklayıp koru.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(10)
        } footer: {
            cleanButton(size: result.selectedSize, scope: .category(result.categoryType))
        }
    }

    private func row(_ item: ResultItem) -> some View {
        PanelRow(
            title: item.title, detail: item.detail, size: item.size, isSelected: item.isSelected,
            tooltip: item.path,
            revealURL: item.path.hasPrefix("/") ? URL(fileURLWithPath: item.path) : nil,
            protect: item.protect, onProtect: { viewModel.protect($0) }, toggle: item.toggle
        )
    }

    private func cleanButton(size: Int64, scope: CleanScope) -> some View {
        var prefix = ""
        if case .category(let type) = scope { prefix = "\(shortName(type)): " }
        return PanelButton(title: size > 0 ? "\(prefix)\(ByteFormatter.format(size)) Temizle…" : "Temizlenecekleri Seç") {
            viewModel.cleanScope = scope
            viewModel.showCleanConfirm = true
        }
        .disabled(size == 0 || viewModel.isBusy)
    }
}

/// Basınca hafifçe içeri çöken küre
struct OrbButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.3), value: configuration.isPressed)
    }
}
