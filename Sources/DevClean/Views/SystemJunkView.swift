import SwiftUI

// MARK: - Sistem Artıkları Ekranı

struct SystemJunkView: View {
    var viewModel: DashboardViewModel
    @State private var confirmClean = false

    private var selected: [JunkItem] { viewModel.selectedJunkItems }
    private var selectedSize: Int64 { selected.reduce(0) { $0 + $1.size } }
    private var deletesPermanently: Bool { selected.contains { !$0.group.movesToTrash } }

    var body: some View {
        content
            .navigationTitle("Sistem Artıkları")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.startJunkScan() } label: {
                        Label(viewModel.junkScanComplete ? "Yeniden Tara" : "Tara", systemImage: "arrow.clockwise")
                    }
                    .help(viewModel.junkScanComplete ? "Yeniden Tara" : "Tara")
                    .disabled(viewModel.isScanningJunk || viewModel.showCleaningProgress)
                }
            }
        .confirmationDialog(
            "\(selected.count) öğe temizlensin mi?",
            isPresented: $confirmClean
        ) {
            Button("Temizle (\(ByteFormatter.format(selectedSize)))", role: .destructive) {
                viewModel.cleanSelectedJunk()
            }
        } message: {
            Text(deletesPermanently
                 ? "Kayıt dosyaları, tarayıcı önbellekleri ve anlık görüntüler kalıcı olarak temizlenir. Kurulum dosyaları ve diğer öğeler Çöp Kutusu'na taşınır."
                 : "Öğeler Çöp Kutusu'na taşınır; alan, Çöp Kutusu'nu boşalttığında açılır.")
        }
    }

    // MARK: İçerik

    @ViewBuilder
    private var content: some View {
        if viewModel.isScanningJunk {
            LoadingView(message: "Taranıyor…")
        } else if !viewModel.junkScanComplete {
            PlaceholderView(
                icon: "archivebox", title: "Henüz taranmadı",
                message: "Silinmiş uygulamalardan kalanları, eski kayıtları ve kurulum dosyalarını bul. Hiçbir şey sen onaylamadan silinmez."
            ) {
                Button("Tara") { viewModel.startJunkScan() }
            }
        } else if viewModel.junkItems.isEmpty {
            PlaceholderView(
                icon: "sparkles", title: "Artık dosya bulunamadı",
                message: "Sisteminde temizlenecek bir şey yok."
            )
        } else {
            list
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                ForEach(JunkGroup.allCases) { group in
                    let items = viewModel.junkItems.filter { $0.group == group }.sorted { $0.size > $1.size }
                    if !items.isEmpty { groupSection(group, items: items) }
                }
            }
            .padding(GlassMetrics.pagePadding)
        }
        .floatingBar {
            if !selected.isEmpty {
                SelectionBar(count: selected.count, size: selectedSize) {
                    Button("Temizle…") { confirmClean = true }
                }
            }
        }
        .animation(.snappy(duration: 0.25), value: selected.count)
    }

    private func groupSection(_ group: JunkGroup, items: [JunkItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: group.title, subtitle: group.subtitle) {
                Text(ByteFormatter.format(items.reduce(0) { $0 + $1.size }))
                Button(items.allSatisfy(\.isSelected) ? "Seçimi Kaldır" : "Tümünü Seç") {
                    viewModel.toggleJunkGroup(group)
                }
                .glassButton()
                .controlSize(.small)
            }

            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    let reveal = group == .timeMachine ? nil : item.path
                    ItemRow(
                        title: item.name, detail: item.detail, size: item.size, isSelected: item.isSelected,
                        revealURL: reveal, toggle: { viewModel.toggleJunk(item.id) }
                    ) {
                        if let reveal {
                            AppIconView(path: reveal, size: 26)
                        } else {
                            Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            .contentPanel()
        }
    }
}
