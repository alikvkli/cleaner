import SwiftUI

// MARK: - Sidebar

struct SidebarView: View {
    @Binding var selected: SidebarItem
    var viewModel: DashboardViewModel

    private var isBusy: Bool {
        viewModel.appState == .scanning || viewModel.appState == .cleaning
    }

    var body: some View {
        List(selection: $selected) {
            Section {
                Label(Strings.overview, systemImage: "chart.pie")
                    .tag(SidebarItem.overview)
                Label("Büyük Dosyalar", systemImage: "doc.text.magnifyingglass")
                    .tag(SidebarItem.largeFiles)
                Label("Uygulama Temizliği", systemImage: "app.badge")
                    .tag(SidebarItem.uninstaller)
                Label("Sistem Artıkları", systemImage: "archivebox")
                    .tag(SidebarItem.systemJunk)
                Label("Geçmiş", systemImage: "clock.arrow.circlepath")
                    .tag(SidebarItem.history)
            }

            Section(Strings.categories) {
                ForEach(CategoryType.allCases) { type in
                    Label {
                        Text(type.displayName).lineLimit(1)
                    } icon: {
                        SidebarCategoryIcon(type: type)
                    }
                    .badge(sizeBadge(for: type))
                    .tag(SidebarItem.category(type))
                }
            }
        }
        .listStyle(.sidebar)
        .floatingBar { actions }
    }

    private func sizeBadge(for type: CategoryType) -> Text? {
        guard let size = viewModel.result(for: type)?.totalSize, size > 0 else { return nil }
        return Text(ByteFormatter.formatShort(size)).monospacedDigit()
    }

    // MARK: Alt düğmeler (kenar çubuğu zaten cam olduğundan düz kapsül)

    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                withAnimation(.spring(duration: 0.4)) { viewModel.startScan() }
            } label: {
                Label(Strings.scanButton, systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .panelButton(prominent: !viewModel.hasResults)
            .disabled(isBusy)

            if viewModel.hasResults {
                Button {
                    viewModel.categoryToClean = nil
                    viewModel.showCleanConfirm = true
                } label: {
                    Label("Temizle (\(ByteFormatter.format(viewModel.totalSelectedSize)))", systemImage: "trash")
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                }
                .panelButton(prominent: true)
                .disabled(isBusy || viewModel.totalSelectedSize == 0)
            }
        }
        .controlSize(.large)
        .padding(12)
    }
}

/// Seçili satırda sistem vurgusunun üstünde okunabilmesi için marka rengini bırakır
private struct SidebarCategoryIcon: View {
    let type: CategoryType
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        CategoryIcon(type: type, size: 15, color: prominence == .increased ? .white : nil)
    }
}
