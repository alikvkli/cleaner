import SwiftUI

// MARK: - Genel Bakış
// Tek akış: tara → gözden geçir → temizle. Her durumda ekranda tek bir ana eylem vardır.

struct DashboardView: View {
    var viewModel: DashboardViewModel
    @Binding var selection: SidebarItem
    @State private var showStatus = false

    var body: some View {
        content
            .navigationTitle(Strings.dashboardTitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showStatus.toggle() } label: {
                        Label("Sistem Durumu", systemImage: "gauge.with.dots.needle.50percent")
                    }
                    .help("Sistem Durumu")
                    .popover(isPresented: $showStatus) { SystemStatusPopover(viewModel: viewModel) }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.startScan() } label: {
                        Label("Tara", systemImage: "arrow.clockwise")
                    }
                    .help("Tara (⌘R)")
                    .keyboardShortcut("r")
                    .disabled(viewModel.isBusy)
                }
            }
            .onAppear {
                viewModel.refreshDiskStats()
                viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
            }
            // Ayarlardan dönünce izin durumu yeniden okunur
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
            }
            .animation(.snappy(duration: 0.3), value: viewModel.appState)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isScanning {
            scanning
        } else if viewModel.hasResults {
            results
        } else {
            welcome
        }
    }

    // MARK: - Karşılama

    private var welcome: some View {
        let isClean = !viewModel.scanResults.isEmpty
        return StageView {
            if isClean {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.green)
            } else {
                Image("AppLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        } text: {
            Text(isClean ? "Mac'in temiz" : "Mac'inde yer aç")
                .font(.largeTitle.weight(.bold))
            Text(isClean
                 ? "Geliştirici önbellekleri ve proje artıkları arasında temizlenecek bir şey yok."
                 : "Önbellekleri, derleme çıktılarını ve eski proje dosyalarını bulur. Sen onaylamadan hiçbir şey silinmez.")
                .font(.title3)
                .foregroundStyle(.secondary)
        } action: {
            Button { viewModel.startScan() } label: {
                Text(isClean ? "Yeniden Tara" : "Tara").frame(minWidth: 140)
            }
            .glassButton(prominent: true)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
        } footer: {
            if let disk = viewModel.diskStats { DiskBar(disk: disk) }
            DiskAccessNotice(viewModel: viewModel)
            DockerNotice(viewModel: viewModel)
        }
    }

    // MARK: - Tarama (karşılamayla aynı düzen; arayüz kilitlenmez)

    private var scanning: some View {
        StageView {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: Double(viewModel.scanStepsDone) / Double(max(viewModel.scanStepsTotal, 1)))
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: viewModel.scanStepsDone)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(viewModel.scanStepsTotal) adımdan \(viewModel.scanStepsDone) tamamlandı")
        } text: {
            Text(viewModel.scanFoundSize > 0 ? "\(ByteFormatter.format(viewModel.scanFoundSize)) bulundu" : "Taranıyor…")
                .font(.largeTitle.weight(.bold).monospacedDigit())
                .contentTransition(.numericText())
            Text(viewModel.scanStatusText)
                .font(.title3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        } action: {
            Button { viewModel.cancelScan() } label: {
                Text("Durdur").frame(minWidth: 140)
            }
            .glassButton()
            .controlSize(.extraLarge)
            .keyboardShortcut(.cancelAction)
        } footer: {
            if let disk = viewModel.diskStats { DiskBar(disk: disk) }
        }
    }

    // MARK: - Sonuçlar

    private struct CategoryGroup: Identifiable {
        let type: CategoryType
        let items: [ResultItem]
        var id: CategoryType { type }
        var safe: [ResultItem] { items.filter { !$0.needsReview } }
        var review: [ResultItem] { items.filter(\.needsReview) }
    }

    private var results: some View {
        let groups = viewModel.categoriesWithContent.map {
            CategoryGroup(type: $0.categoryType, items: ResultItem.items(for: $0, viewModel: viewModel))
        }
        let safe = groups.filter { !$0.safe.isEmpty }.sorted { $0.safe.totalSize > $1.safe.totalSize }
        let review = groups.filter { !$0.review.isEmpty }.sorted { $0.review.totalSize > $1.review.totalSize }
        let selectedCount = groups.reduce(0) { $0 + $1.items.filter { $0.isSelected && !$0.isManual }.count }

        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                summary
                DiskAccessNotice(viewModel: viewModel)
                DockerNotice(viewModel: viewModel)

                if !safe.isEmpty {
                    section(
                        "Güvenle temizlenebilir",
                        "Gerektiğinde kendiliğinden yeniden oluşur veya indirilir.",
                        size: safe.reduce(0) { $0 + $1.safe.totalSize }
                    ) {
                        ForEach(safe) { safeRow($0) }
                    }
                }
                if !review.isEmpty {
                    section(
                        "Gözden geçir",
                        "Kişisel veri içerebilir veya geri getirilemez. Hiçbiri senin yerine seçilmez.",
                        size: review.reduce(0) { $0 + $1.review.totalSize }
                    ) {
                        ForEach(review) { reviewRow($0) }
                    }
                }
                section("Daha fazla yer aç", nil, size: nil) {
                    toolRow("Uygulamalar", "Kullanmadıklarını kalan dosyalarıyla birlikte kaldır", "square.grid.2x2", .uninstaller)
                    toolRow("Büyük Dosyalar", "100 MB üzerindeki unutulmuş dosyaları bul", "doc", .largeFiles)
                    toolRow("Sistem Artıkları", "Eski kayıtlar, kurulum dosyaları ve kalıntılar", "archivebox", .systemJunk)
                }
            }
            .padding(GlassMetrics.pagePadding)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .floatingBar {
            if selectedCount > 0 {
                SelectionBar(count: selectedCount, size: viewModel.totalSelectedSize) {
                    Button("Temizle…") {
                        viewModel.categoryToClean = nil
                        viewModel.showCleanConfirm = true
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(viewModel.isBusy || viewModel.totalSelectedSize == 0)
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(viewModel.formattedTotalSize) bulundu")
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(viewModel.totalSelectedSize > 0
                     ? "Seçili öğeleri temizleyerek yaklaşık \(ByteFormatter.format(viewModel.totalSelectedSize)) yer açabilirsin."
                     : "Temizlemek istediklerini aşağıdan seç.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            if let disk = viewModel.diskStats {
                DiskBar(disk: disk, reclaimable: viewModel.totalSelectedSize)
            }
        }
        .padding(.horizontal, 8)
    }

    private func section<Rows: View>(
        _ title: String, _ subtitle: String?, size: Int64?, @ViewBuilder rows: () -> Rows
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, subtitle: subtitle) {
                if let size { Text(ByteFormatter.format(size)) }
            }
            VStack(spacing: 0) { rows() }
                .padding(.vertical, 6)
                .contentPanel()
        }
    }

    // MARK: Satırlar

    private func safeRow(_ group: CategoryGroup) -> some View {
        let selected = group.safe.filter(\.isSelected)
        let caption = selected.count == group.safe.count ? "\(group.safe.count) öğe"
            : "\(group.safe.count) öğenin \(selected.count) tanesi seçili"
        return HStack(spacing: 0) {
            // Onay kutusu ile satır ayrı hedeflerdir: biri seçer, diğeri ayrıntıya gider
            NativeCheckbox(state: group.safe.checkState, label: group.type.displayName) {
                viewModel.toggleAll(in: group.type)
            }
            .frame(width: 16)
            .padding(.leading, 16)

            NavigationRow(
                title: group.type.displayName, detail: caption,
                value: ByteFormatter.format(group.safe.totalSize)
            ) {
                selection = .category(group.type)
            } icon: {
                CategoryBadge(type: group.type, size: 32)
            }
        }
    }

    private func reviewRow(_ group: CategoryGroup) -> some View {
        let selected = group.review.filter(\.isSelected).count
        return NavigationRow(
            title: group.type.displayName,
            detail: selected > 0 ? "\(group.review.count) öğe · \(selected) seçili" : "\(group.review.count) öğe",
            value: ByteFormatter.format(group.review.totalSize)
        ) {
            selection = .category(group.type)
        } icon: {
            CategoryBadge(type: group.type, size: 32)
        }
    }

    private func toolRow(_ title: String, _ detail: String, _ icon: String, _ target: SidebarItem) -> some View {
        NavigationRow(title: title, detail: detail, value: nil) { selection = target } icon: {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
        }
    }
}

// MARK: - Sahne Düzeni
// Karşılama ve tarama aynı yerleşimi paylaşır; durum değişince öğeler yerinden oynamaz.

private struct StageView<Art: View, Copy: View, Action: View, Footer: View>: View {
    @ViewBuilder let art: Art
    @ViewBuilder let text: Copy
    @ViewBuilder let action: Action
    @ViewBuilder let footer: Footer

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 32) {
                    Spacer(minLength: 0)
                    art.frame(width: 112, height: 112)
                    VStack(spacing: 8) { text }
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                    action
                    Spacer(minLength: 0)
                    VStack(spacing: 16) { footer }
                        .frame(maxWidth: 620)
                }
                .padding(32)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
    }
}
