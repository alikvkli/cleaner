import SwiftUI

// MARK: - Büyük Dosyalar

struct LargeFilesView: View {
    var viewModel: DashboardViewModel

    @State private var confirmTrash = false

    private var selected: [LargeFileItem] { viewModel.largeFiles.filter(\.isSelected) }
    private var selectedSize: Int64 { selected.reduce(0) { $0 + $1.size } }

    var body: some View {
        content
            .navigationTitle("Büyük Dosyalar")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { viewModel.startLargeFilesScan() } label: {
                        Label("Yeniden Tara", systemImage: "arrow.clockwise")
                    }
                    .help("Yeniden Tara (⌘R)")
                    .keyboardShortcut("r")
                    .disabled(viewModel.isScanningLargeFiles || viewModel.showCleaningProgress)
                }
            }
            .onAppear {
                if !viewModel.largeFilesScanComplete, !viewModel.isScanningLargeFiles { viewModel.startLargeFilesScan() }
            }
            .confirmationDialog(
                "\(selected.count) dosya Çöp Kutusu'na taşınsın mı?",
                isPresented: $confirmTrash, titleVisibility: .visible
            ) {
                Button("Çöp Kutusu'na Taşı", role: .destructive) { viewModel.cleanSelectedLargeFiles() }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("\(ByteFormatter.format(selectedSize)) yer, Çöp Kutusu'nu boşalttığında açılır. O zamana kadar dosyaları geri alabilirsin.")
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isScanningLargeFiles || !viewModel.largeFilesScanComplete {
            LoadingView(message: "Büyük dosyalar aranıyor…")
        } else if viewModel.largeFiles.isEmpty {
            PlaceholderView(
                icon: "sparkles", title: "Büyük dosya bulunamadı",
                message: "Taranan klasörlerde 100 MB üzeri dosya kalmadı."
            )
        } else {
            list
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "100 MB Üzeri Dosyalar", subtitle: "Masaüstü, İndirilenler ve Belgeler") {
                    Text("\(viewModel.largeFiles.count) dosya · \(ByteFormatter.format(viewModel.largeFiles.reduce(0) { $0 + $1.size }))")
                }

                LazyVStack(spacing: 0) {
                    ForEach(viewModel.largeFiles) { item in
                        ItemRow(
                            title: item.name,
                            detail: (item.path.path as NSString).abbreviatingWithTildeInPath,
                            size: item.size, isSelected: item.isSelected,
                            detailTruncation: .middle, tooltip: item.path.path, revealURL: item.path,
                            toggle: { viewModel.toggleLargeFileSelection(item.id) }
                        ) {
                            AppIconView(path: item.path, size: 26)
                        }
                    }
                }
                .padding(.vertical, 6)
                .contentPanel()
            }
            .padding(GlassMetrics.pagePadding)
        }
        .floatingBar {
            if !selected.isEmpty {
                SelectionBar(count: selected.count, size: selectedSize) {
                    Button("Çöp Kutusu'na Taşı…") { confirmTrash = true }
                        .disabled(viewModel.isBusy)
                }
            }
        }
        .animation(.snappy(duration: 0.25), value: selected.count)
    }
}
