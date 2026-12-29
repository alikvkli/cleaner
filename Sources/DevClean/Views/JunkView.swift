import SwiftUI

// MARK: - Artıklar
// Temizle ekranıyla aynı dil: her grup bir baloncuk, sıvı seçili kısım.

struct JunkView: View {
    var viewModel: DashboardViewModel
    @State private var focus: JunkGroup?
    @State private var confirmClean = false

    private var selected: [JunkItem] { viewModel.selectedJunkItems }
    private var selectedSize: Int64 { size(selected) }
    private var deletesPermanently: Bool { selected.contains { !$0.group.movesToTrash } }

    private func size(_ items: [JunkItem]) -> Int64 { items.reduce(0) { $0 + $1.size } }

    private func items(_ group: JunkGroup) -> [JunkItem] {
        viewModel.junkItems.filter { $0.group == group }.sorted { $0.size > $1.size }
    }

    private var groups: [JunkGroup] {
        JunkGroup.allCases.filter { size(items($0)) > 0 }.sorted { size(items($0)) > size(items($1)) }
    }

    var body: some View {
        Group {
            if viewModel.isScanningJunk || !viewModel.junkScanComplete {
                OrbStage(
                    color: ColorPalette.idle, level: 0.5, icon: "archivebox", title: "Artıklar aranıyor…",
                    message: "Eski kayıtlara, kurulum dosyalarına ve silinmiş uygulamalardan kalanlara bakılıyor.",
                    isFlowing: true
                )
            } else if viewModel.junkItems.isEmpty {
                OrbStage(
                    color: ColorPalette.clean, level: 1, icon: "checkmark",
                    title: "Artık dosya yok", message: "Sisteminde temizlenecek bir şey bulunamadı."
                )
            } else {
                CanvasLayout {
                    BubbleMap(bubbles: groups.map(bubble), focus: $focus) { viewModel.toggleJunkGroup($0) }
                        .padding(16)
                } panel: {
                    if let focus, !items(focus).isEmpty { groupPanel(focus) } else { summaryPanel }
                }
            }
        }
        .onAppear {
            if !viewModel.junkScanComplete, !viewModel.isScanningJunk { viewModel.startJunkScan() }
        }
        .confirmationDialog(
            "\(selected.count) öğe temizlensin mi?", isPresented: $confirmClean, titleVisibility: .visible
        ) {
            Button("Temizle (\(ByteFormatter.format(selectedSize)))", role: .destructive) { viewModel.cleanSelectedJunk() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(deletesPermanently
                 ? "Kayıt dosyaları, tarayıcı önbellekleri ve anlık görüntüler kalıcı olarak temizlenir. Kurulum dosyaları ve diğer öğeler Çöp Kutusu'na taşınır."
                 : "Öğeler Çöp Kutusu'na taşınır; alan, Çöp Kutusu'nu boşalttığında açılır.")
        }
    }

    private func bubble(_ group: JunkGroup) -> Bubble<JunkGroup> {
        let all = items(group)
        return Bubble(
            id: group, title: group.shortTitle, size: size(all),
            level: Double(size(all.filter(\.isSelected))) / Double(max(size(all), 1)),
            color: ColorPalette.color(for: group), icon: .symbol(group.icon)
        )
    }

    private var summaryPanel: some View {
        PanelScaffold {
            PanelTotal(
                caption: "Seçili", value: ByteFormatter.format(selectedSize),
                note: "Toplam \(ByteFormatter.format(size(viewModel.junkItems))) bulundu"
            )
        } content: {
            ForEach(groups) { group in
                let chosen = items(group).filter(\.isSelected).count
                PanelLinkRow(
                    title: group.title, detail: "\(items(group).count) öğe · \(chosen) seçili",
                    value: ByteFormatter.format(size(items(group))), color: ColorPalette.color(for: group)
                ) { focus = group }
            }
        } footer: { cleanButton }
    }

    private func groupPanel(_ group: JunkGroup) -> some View {
        let all = items(group)
        return PanelScaffold {
            PanelTitle(
                title: group.title,
                subtitle: "\(ByteFormatter.format(size(all.filter(\.isSelected)))) / \(ByteFormatter.format(size(all))) seçili",
                back: { focus = nil }
            ) {
                Image(systemName: group.icon)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(ColorPalette.color(for: group).gradient, in: Circle())
            }
        } content: {
            PanelSection(title: "\(all.count) öğe", note: group.subtitle) {
                Button(all.allSatisfy(\.isSelected) ? "Hiçbiri" : "Tümü") { viewModel.toggleJunkGroup(group) }
            }
            ForEach(all) { item in
                PanelRow(
                    title: item.name, detail: item.detail, size: item.size, isSelected: item.isSelected,
                    tooltip: item.path.path, revealURL: group == .timeMachine ? nil : item.path
                ) { viewModel.toggleJunk(item.id) }
            }
        } footer: { cleanButton }
    }

    /// Grup açıkken de tüm seçimi temizler; düğme bu yüzden toplamı yazar
    private var cleanButton: some View {
        PanelButton(title: selected.isEmpty ? "Temizlenecekleri Seç" : "Seçili \(ByteFormatter.format(selectedSize)) Temizle…") {
            confirmClean = true
        }
        .disabled(selected.isEmpty || viewModel.isBusy)
    }
}

private extension JunkGroup {
    var shortTitle: String {
        switch self {
        case .leftovers: return "Kalıntılar"
        case .logs: return "Kayıtlar"
        case .installers: return "Kurulumlar"
        case .browsers: return "Tarayıcılar"
        case .mailDownloads: return "Mail"
        case .timeMachine: return "Time Machine"
        case .backups: return "Yedekler"
        }
    }

    var icon: String {
        switch self {
        case .leftovers: return "app.dashed"
        case .logs: return "doc.text"
        case .installers: return "shippingbox"
        case .browsers: return "globe"
        case .mailDownloads: return "envelope"
        case .timeMachine: return "clock.arrow.circlepath"
        case .backups: return "iphone"
        }
    }
}
