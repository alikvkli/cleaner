import SwiftUI

// MARK: - Kopya Dosyalar ve Benzer Fotoğraflar
// Her karo bir içerik; panel o içeriğin nerelerde durduğunu gösterir. En az bir kopya hep kalır.

struct DuplicatesView: View {
    var viewModel: DashboardViewModel
    let model: DuplicatesModel
    @State private var focus: String?
    @State private var confirmTrash = false

    private var isPhotos: Bool { model.kind == .similarPhotos }
    private var noun: String { isPhotos ? "fotoğraf" : "kopya" }

    var body: some View {
        Group {
            if model.isScanning {
                scanning
            } else if !model.hasScanned {
                idle
            } else if model.groups.isEmpty {
                empty
            } else {
                CanvasLayout { canvas } panel: {
                    if let group = model.groups.first(where: { $0.id == focus }) { groupPanel(group) } else { summaryPanel }
                }
            }
        }
        .onChange(of: model.isScanning) { _, _ in focus = nil }
        .confirmationDialog(
            "\(model.selectedCount) \(noun) Çöp Kutusu'na taşınsın mı?",
            isPresented: $confirmTrash, titleVisibility: .visible
        ) {
            Button("Çöp Kutusu'na Taşı", role: .destructive) { viewModel.trashSelection(of: model) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text((isPhotos ? "Fotoğraflar birbirinin aynısı değil, benzeri. Her gruptan en az biri kalır." : "Her dosyanın en az bir kopyası yerinde kalır.") + " Yer, Çöp Kutusu'nu boşalttığında açılır; o zamana kadar geri alabilirsin.")
        }
    }

    /// Bakılamayan klasör varken yeşil onay gösterilmez
    private var empty: some View {
        let hasUnreadable = !model.scanned.unreadable.isEmpty
        return VStack(spacing: 0) {
            OrbStage(
                color: hasUnreadable ? ColorPalette.idle : ColorPalette.clean, level: hasUnreadable ? 0.5 : 1,
                icon: hasUnreadable ? "lock.fill" : "checkmark",
                title: hasUnreadable ? "Bazı klasörlere bakılamadı" : isPhotos ? "Benzer fotoğraf yok" : "Kopya dosya yok",
                message: isPhotos
                    ? "\(model.scanned.files.count) fotoğraf incelendi. Fotoğraflar uygulamasının kitaplığına bakılmaz."
                    : "\(model.scanned.files.count) dosya incelendi, içeriği aynı olan bulunamadı."
            )
            VStack(spacing: 14) {
                if !skippedNote.isEmpty {
                    Text(skippedNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                FolderAccessNotice(paths: model.scanned.unreadable)
            }
            .frame(width: 440)
            .padding(.bottom, 40)
        }
    }

    private var skippedNote: String {
        var parts: [String] = []
        if model.scanned.skippedProjects > 0 { parts.append("\(model.scanned.skippedProjects) proje klasörü") }
        if model.scanned.cloudOnly > 0 { parts.append("yalnızca iCloud'da duran \(model.scanned.cloudOnly) dosya") }
        return parts.isEmpty ? "" : "Atlananlar: " + parts.joined(separator: ", ") + "."
    }

    private var idle: some View {
        VStack(spacing: 34) {
            Button { viewModel.startScan(model) } label: {
                Orb(color: ColorPalette.idle, level: 0.5) {
                    Text(isPhotos ? "Benzerleri Bul" : "Kopyaları Bul").font(.system(size: 34, weight: .bold))
                }
                .frame(width: 300, height: 300)
            }
            .buttonStyle(OrbButtonStyle())
            .keyboardShortcut(.defaultAction)
            VStack(spacing: 8) {
                Text(isPhotos ? "Aynı kareden kaç tane var?" : "Aynı dosya kaç yerde?").font(.largeTitle.weight(.bold))
                Text(isPhotos
                     ? "Klasörlerindeki fotoğraflara bakılır; Fotoğraflar uygulamasının kitaplığına girilmez."
                     : "Yalnızca içeriği bire bir aynı olan 1 MB üzeri dosyalar bulunur. Proje klasörlerine girilmez.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scanning: some View {
        VStack(spacing: 24) {
            OrbStage(
                color: ColorPalette.idle, level: model.total > 0 ? Double(model.compared) / Double(model.total) : 0.1,
                icon: isPhotos ? "photo.on.rectangle" : "doc.on.doc", title: model.total > 0 ? "Karşılaştırılıyor…" : "Dosyalara bakılıyor…",
                message: model.total > 0 ? "\(model.compared) / \(model.total) \(isPhotos ? "fotoğraf" : "dosya")" : "Klasörlerin geziliyor.",
                isFlowing: true
            )
            PanelButton(title: "Durdur", prominent: false) { model.cancel() }
                .keyboardShortcut(.cancelAction)
                .frame(width: 220)
                .padding(.bottom, 40)
        }
    }

    @ViewBuilder
    private var canvas: some View {
        if isPhotos, let group = model.groups.first(where: { $0.id == focus }) {
            // Karar vermek için kareler yan yana ve büyük gösterilir
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260, maximum: 420), spacing: 12)], spacing: 12) {
                    ForEach(group.files) { file in
                        PhotoTile(
                            path: file.path, title: file.name,
                            detail: (group.selected.contains(file.path) ? "Taşınacak · " : "Kalacak · ") + ByteFormatter.format(file.size),
                            isSelected: group.selected.contains(file.path), height: 240
                        ) { model.toggle(file.path, in: group.id) }
                    }
                }
                .padding(24)
            }
        } else if isPhotos {
            TileGrid {
                ForEach(model.groups) { group in
                    PhotoTile(
                        path: group.original.path, title: group.original.name,
                        detail: "\(group.files.count) benzer · \(ByteFormatter.format(group.extraSize))", isSelected: false
                    ) { focus = group.id }
                }
            }
        } else {
            grid
        }
    }

    private var grid: some View {
        TileGrid {
            ForEach(model.groups) { group in
                IconTile(
                    path: URL(fileURLWithPath: group.original.path), title: group.original.name,
                    detail: "\(group.files.count) kopya · \(ByteFormatter.format(group.original.size))",
                    isSelected: focus == group.id
                ) { focus = focus == group.id ? nil : group.id }
            }
        }
    }

    // MARK: - Panel

    private var summaryPanel: some View {
        PanelScaffold {
            PanelTotal(
                caption: "Seçili", value: ByteFormatter.format(model.selectedSize),
                note: "\(isPhotos ? "Benzerler" : "Fazla kopyalar") toplam \(ByteFormatter.format(model.extraSize)) kaplıyor"
            )
        } content: {
            FolderAccessNotice(paths: model.scanned.unreadable)
            PanelSection(title: isPhotos ? "\(model.groups.count) grup benzer fotoğraf" : "\(model.groups.count) dosyanın kopyası var",
                         note: isPhotos ? "Kareleri yan yana görmek için bir grup seç." : "Hangilerinin kalacağını görmek için bir dosya seç.") {
                if model.selectedCount > 0 {
                    Button("Hiçbiri") { model.clearSelection() }
                } else if !isPhotos { // benzer fotoğraflar görülmeden toplu seçilmez
                    Button("Fazlalıkları Seç") { model.selectAllExtras() }.disabled(model.extraSize == 0)
                }
            }
            ForEach(model.groups) { group in
                PanelLinkRow(
                    title: group.original.name,
                    detail: group.selected.isEmpty ? "\(group.files.count) \(noun)" : "\(group.selected.count) \(noun) taşınacak",
                    value: group.extraSize > 0 ? "+\(ByteFormatter.format(group.extraSize))" : "Alan paylaşıyor",
                    color: group.selected.isEmpty ? ColorPalette.color(for: .system) : ColorPalette.idle
                ) { focus = group.id }
            }
        } footer: {
            trashButton
        }
    }

    private func groupPanel(_ group: DuplicateGroup) -> some View {
        PanelScaffold {
            PanelTitle(
                title: group.original.name, subtitle: isPhotos
                    ? "\(group.files.count) benzer fotoğraf" : "\(group.files.count) kopya, her biri \(ByteFormatter.format(group.original.size))",
                back: { focus = nil }
            ) { AppIconView(path: URL(fileURLWithPath: group.original.path), size: 52) }
        } content: {
            PanelSection(title: "Taşınacakları seç", note: "En az biri hep kalır. \(isPhotos ? "En yüksek çözünürlüklü" : "Önerilen"), listenin başındadır.") {
                if group.selected.isEmpty {
                    Button("Fazlalıkları Seç") { model.selectExtras(in: group.id) }
                } else {
                    Button("Hiçbiri") { model.clearSelection(in: group.id) }
                }
            }
            ForEach(group.files) { file in
                let folder = ((file.path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath
                PanelRow(
                    title: file.name, detail: (group.selected.contains(file.path) ? "" : "Kalacak · ") + folder,
                    size: file.size, isSelected: group.selected.contains(file.path), truncation: .middle,
                    tooltip: group.canToggle(file.path) ? file.path : "Sonuncusu seçilemez",
                    revealURL: URL(fileURLWithPath: file.path)
                ) { model.toggle(file.path, in: group.id) }
            }
            if group.files.contains(where: \.sharesStorage) {
                Text("Bu kopyaların bazıları diskte aynı alanı paylaşıyor olabilir; silmek az yer açar. Bu yüzden toplama katılmadılar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
            }
        } footer: {
            trashButton
        }
    }

    private var trashButton: some View {
        PanelButton(title: model.selectedCount > 0 ? "\(model.selectedCount) \(isPhotos ? "Fotoğrafı" : "Kopyayı") Taşı…" : "Çöp Kutusu'na Taşı…") { confirmTrash = true }
            .disabled(model.selectedCount == 0 || viewModel.isBusy)
    }
}
