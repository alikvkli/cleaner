import SwiftUI
import AppKit

// MARK: - Harita
// Her baloncuk bir klasör: dokununca içine girilir. Sıvı, taşınmak üzere seçilen kısmı gösterir.

struct MapView: View {
    var viewModel: DashboardViewModel
    @State private var confirmTrash = false
    @State private var isCheckingCode = false
    @State private var risks: [GitSafety.Risk] = []

    private static let maxBubbles = 14
    private static let otherID = "devclean.other"
    private let home = FileManager.default.homeDirectoryForCurrentUser.path

    private var map: DiskMapModel { viewModel.diskMap }

    var body: some View {
        Group {
            if map.isScanning {
                scanning
            } else if let folder = map.current {
                CanvasLayout { canvas(folder) } panel: { panel(folder) }
            } else {
                idle
            }
        }
        .animation(.snappy(duration: 0.3), value: map.isScanning)
        .confirmationDialog(
            "\(map.selection.items.count) öğe Çöp Kutusu'na taşınsın mı?",
            isPresented: $confirmTrash, titleVisibility: .visible
        ) {
            Button("Çöp Kutusu'na Taşı", role: .destructive) { viewModel.trashMapSelection() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(confirmMessage)
        }
    }

    /// Başka klasörlerde seçilenler ekranda görünmeyebilir; onaydan önce adları yazılır
    private var confirmMessage: String {
        let items = map.selection.items.sorted { $0.size > $1.size }
        let names = items.prefix(5).map { "\($0.name) (\(ByteFormatter.format($0.size)))" }.joined(separator: "\n")
        let rest = items.count > 5 ? "\nve \(items.count - 5) öğe daha" : ""
        let code = risks.isEmpty ? "" : "\n\nDikkat, yalnızca bu Mac'te olan kod var:\n"
            + risks.prefix(4).map { "\($0.root.lastPathComponent): \($0.state.warnings.joined(separator: ", "))" }.joined(separator: "\n")
            + (risks.count > 4 ? "\nve \(risks.count - 4) proje daha" : "")
        return names + rest + code + "\n\nYer, Çöp Kutusu'nu boşalttığında açılır. O zamana kadar geri alabilirsin."
    }

    // MARK: - Başlangıç ve tarama

    private var idle: some View {
        VStack(spacing: 34) {
            Button(action: start) {
                Orb(color: ColorPalette.idle, level: viewModel.diskStats?.usagePercentage ?? 0.6) {
                    VStack(spacing: 4) {
                        Text("Haritala").font(.system(size: 42, weight: .bold))
                        if let disk = viewModel.diskStats {
                            Text("\(ByteFormatter.format(disk.used)) dolu").font(.title3.monospacedDigit())
                        }
                    }
                }
                .frame(width: 300, height: 300)
            }
            .buttonStyle(OrbButtonStyle())
            .keyboardShortcut(.defaultAction)
            VStack(spacing: 8) {
                Text("Diskini ne dolduruyor?").font(.largeTitle.weight(.bold))
                Text("Bütün klasörler ölçülür; diskin büyükse birkaç dakika sürebilir.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            DiskAccessNotice(viewModel: viewModel).frame(width: 440)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scanning: some View {
        VStack(spacing: 24) {
            OrbStage(
                color: ColorPalette.idle,
                level: min(Double(map.measured) / Double(max(viewModel.diskStats?.used ?? 1, 1)), 1),
                icon: "magnifyingglass", title: "\(ByteFormatter.format(map.measured)) ölçüldü",
                message: (map.scanningPath as NSString).abbreviatingWithTildeInPath, isFlowing: true
            )
            PanelButton(title: "Durdur", prominent: false) { map.cancel() }
                .keyboardShortcut(.cancelAction)
                .frame(width: 220)
                .padding(.bottom, 40)
        }
    }

    private func start() { viewModel.startMapScan() }

    // MARK: - Tuval

    private func canvas(_ folder: DiskNode) -> some View {
        BubbleMap(
            bubbles: bubbles(folder),
            focus: Binding(get: { nil }, set: { tapped in
                guard let node = folder.children.first(where: { $0.path == tapped }) else { return }
                if node.canEnter { withAnimation(.snappy(duration: 0.35)) { map.open(node) } } else { toggle(node) }
            }),
            toggle: { id in folder.children.first { $0.path == id }.map(toggle) },
            toggleTitle: "Seç veya Bırak",
            namesSmallBubbles: true
        )
        .id(folder.path)
        .transition(.scale.combined(with: .opacity))
        .padding(16)
    }

    private func bubbles(_ folder: DiskNode) -> [Bubble<String>] {
        let shown = folder.children.prefix(Self.maxBubbles)
        var result = shown.enumerated().map { index, node in
            Bubble(
                id: node.path, title: node.name, size: node.size, level: map.selection.level(of: node),
                color: node.kind == .remainder || node.kind == .file ? ColorPalette.color(for: .system) : ColorPalette.tone(index),
                icon: .symbol(icon(node))
            )
        }
        let rest = folder.size - shown.reduce(0) { $0 + $1.size }
        if rest > 1_000_000, !result.isEmpty {
            result.append(Bubble(
                id: Self.otherID, title: "Diğerleri", size: rest, level: 0,
                color: ColorPalette.color(for: .system), icon: .symbol("ellipsis")
            ))
        }
        return result
    }

    private func icon(_ node: DiskNode) -> String {
        if node.path == home { return "house.fill" }
        switch node.kind {
        case .remainder: return "apple.logo"
        case .file: return "doc.fill"
        case .package: return "shippingbox.fill"
        case .folder: return node.path == "/Applications" ? "square.grid.2x2.fill" : "folder.fill"
        }
    }

    // MARK: - Panel

    private func panel(_ folder: DiskNode) -> some View {
        let selection = map.selection
        let selected = selection.items.isEmpty ? nil
            : "\(selection.items.count) öğe seçili · \(ByteFormatter.format(selection.size))"
        return PanelScaffold {
            if let parent = map.trail.dropLast().last {
                PanelTitle(
                    title: folder.name, subtitle: ByteFormatter.format(folder.size) + (selected.map { "\n" + $0 } ?? ""),
                    backTitle: parent.name, back: { withAnimation(.snappy(duration: 0.35)) { map.goUp() } }
                ) {
                    Image(systemName: icon(folder))
                        .font(.system(size: 34))
                        .foregroundStyle(ColorPalette.idle)
                        .accessibilityHidden(true)
                }
            } else {
                PanelTotal(
                    caption: folder.name, value: ByteFormatter.format(folder.size),
                    note: selected ?? "İçine girmek için bir baloncuğa dokun."
                )
            }
        } content: {
            DiskAccessNotice(viewModel: viewModel)
            ForEach(folder.children) { row($0) }
            if folder.smallCount > 0 {
                Text("\(folder.smallCount) küçük öğe · \(ByteFormatter.format(folder.smallSize))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
            }
        } footer: {
            if !selection.items.isEmpty {
                Button("Seçimi Bırak") { map.selection = DiskSelection() }
                    .buttonStyle(.borderless)
            }
            PanelButton(title: isCheckingCode ? "Kodun Kontrol Ediliyor…" : "Çöp Kutusu'na Taşı…", action: checkThenConfirm)
                .disabled(selection.items.isEmpty || viewModel.isBusy || isCheckingCode)
        }
    }

    /// Onaydan önce, taşınacak klasörlerde gönderilmemiş kod aranır
    private func checkThenConfirm() {
        isCheckingCode = true
        let checked = map.selection
        Task {
            risks = await viewModel.unsavedCodeInMapSelection()
            isCheckingCode = false
            // Kontrol sürerken seçim değiştiyse sonuç eskidir
            if map.selection == checked { confirmTrash = true }
        }
    }

    private func blockReason(_ node: DiskNode) -> String? {
        node.kind == .remainder ? "macOS'un kendisi, anlık görüntüler ve okunamayan klasörler"
            : DiskMapPolicy.reason(node.path, home: home, protection: viewModel.protection)
    }

    private func toggle(_ node: DiskNode) {
        guard blockReason(node) == nil else { return }
        withAnimation(.snappy(duration: 0.25)) { map.selection.toggle(node) }
    }

    private func row(_ node: DiskNode) -> some View {
        let reason = blockReason(node)
        return MapRow(
            node: node, icon: icon(node), isSelected: map.selection.level(of: node) >= 1,
            isInherited: map.selection.isInsideSelected(node.path), blockReason: reason,
            toggle: { toggle(node) },
            open: { withAnimation(.snappy(duration: 0.35)) { map.open(node) } }
        )
    }
}

/// Kutucuk seçer, satırın kendisi klasörün içine girer
private struct MapRow: View {
    let node: DiskNode
    let icon: String
    let isSelected: Bool
    /// Üst klasör seçili: tek başına bırakılamaz
    let isInherited: Bool
    let blockReason: String?
    let toggle: () -> Void
    let open: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
            if blockReason == nil {
                NativeCheckbox(state: isSelected ? .on : .off, label: node.name, action: toggle)
                    .frame(width: 16)
                    .disabled(isInherited)
            } else {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(width: 16)
                    .accessibilityHidden(true)
            }
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            Text(ByteFormatter.format(node.size))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .opacity(node.canEnter ? 1 : 0)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(isHovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { if node.canEnter { open() } else if !isInherited { toggle() } }
        .onHover { isHovering = $0 }
        .contextMenu {
            if node.kind != .remainder {
                Button("Finder'da Göster") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: node.path)])
                }
            }
        }
        .help(blockReason.map { "\(node.name): \($0)" } ?? node.path)
    }
}
