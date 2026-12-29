import SwiftUI

// MARK: - Dosyalar
// 100 MB üzeri dosyalar simgeleriyle; dokunmak seçer, panel seçimi toplar.

enum FilesMode: String, CaseIterable, Identifiable {
    case large = "Büyük Dosyalar"
    case duplicates = "Kopyalar"

    var id: String { rawValue }
}

struct FilesView: View {
    @Bindable var viewModel: DashboardViewModel

    var body: some View {
        VStack(spacing: 8) {
            Picker("Görünüm", selection: $viewModel.filesMode) {
                ForEach(FilesMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 280)
            switch viewModel.filesMode {
            case .large: LargeFilesView(viewModel: viewModel)
            case .duplicates: DuplicatesView(viewModel: viewModel)
            }
        }
    }
}

// MARK: - Büyük Dosyalar

private struct LargeFilesView: View {
    var viewModel: DashboardViewModel
    @State private var confirmTrash = false

    private var selected: [LargeFileItem] { viewModel.largeFiles.filter(\.isSelected) }
    private var selectedSize: Int64 { selected.reduce(0) { $0 + $1.size } }

    var body: some View {
        Group {
            if viewModel.isScanningLargeFiles || !viewModel.largeFilesScanComplete {
                OrbStage(
                    color: ColorPalette.idle, level: 0.5, icon: "doc", title: "Büyük dosyalar aranıyor…",
                    message: "Masaüstü, İndirilenler ve Belgeler klasörlerine bakılıyor.", isFlowing: true
                )
            } else if viewModel.largeFiles.isEmpty {
                OrbStage(
                    color: ColorPalette.clean, level: 1, icon: "checkmark", title: "Büyük dosya yok",
                    message: "Masaüstü, İndirilenler ve Belgeler klasörlerinde 100 MB üzeri dosya bulunamadı."
                )
            } else {
                CanvasLayout { grid } panel: { panel }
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

    private var grid: some View {
        TileGrid {
            ForEach(viewModel.largeFiles) { file in
                IconTile(
                    path: file.path, title: file.name, detail: file.formattedSize,
                    isSelected: file.isSelected, showsCheck: true
                ) { viewModel.toggleLargeFileSelection(file.id) }
            }
        }
    }

    private var panel: some View {
        let total = viewModel.largeFiles.reduce(Int64(0)) { $0 + $1.size }
        return PanelScaffold {
            PanelTotal(
                caption: "Seçili", value: ByteFormatter.format(selectedSize),
                note: "\(viewModel.largeFiles.count) dosya, toplam \(ByteFormatter.format(total))"
            )
        } content: {
            if selected.isEmpty {
                Text("Artık gerekmeyen dosyalara dokunarak seç. Dosyalar Çöp Kutusu'na taşınır, oradan geri alabilirsin.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
            }
            ForEach(selected) { file in
                PanelRow(
                    title: file.name, detail: (file.path.path as NSString).abbreviatingWithTildeInPath,
                    size: file.size, isSelected: true, truncation: .middle,
                    tooltip: file.path.path, revealURL: file.path
                ) { viewModel.toggleLargeFileSelection(file.id) }
            }
        } footer: {
            PanelButton(title: "Çöp Kutusu'na Taşı…") { confirmTrash = true }
                .disabled(selected.isEmpty || viewModel.isBusy)
        }
    }
}
