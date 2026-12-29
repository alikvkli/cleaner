import SwiftUI

// MARK: - Sidebar
// Yalnızca gezinme. Kategoriler tarama sonrası, içerik bulunduysa ve boyuta göre sıralı görünür.

struct SidebarView: View {
    @Binding var selected: SidebarItem
    var viewModel: DashboardViewModel

    /// Açık olan kategori, temizlenip boşalsa da kullanıcı ayrılana kadar listede kalır
    private var categories: [CategoryType] {
        var types = viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize }.map(\.categoryType)
        if case .category(let open) = selected, !types.contains(open) { types.append(open) }
        return types
    }

    var body: some View {
        List(selection: $selected) {
            Section {
                Label(Strings.overview, systemImage: "internaldrive")
                    .tag(SidebarItem.overview)
            }

            Section("Araçlar") {
                Label("Uygulamalar", systemImage: "square.grid.2x2")
                    .tag(SidebarItem.uninstaller)
                Label("Büyük Dosyalar", systemImage: "doc")
                    .tag(SidebarItem.largeFiles)
                Label("Sistem Artıkları", systemImage: "archivebox")
                    .tag(SidebarItem.systemJunk)
                Label("Geçmiş", systemImage: "clock")
                    .tag(SidebarItem.history)
            }

            if !categories.isEmpty {
                Section("Bulunanlar") {
                    ForEach(categories) { type in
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
        }
        .listStyle(.sidebar)
    }

    private func sizeBadge(for type: CategoryType) -> Text? {
        guard let size = viewModel.result(for: type)?.totalSize, size > 0 else { return nil }
        return Text(ByteFormatter.formatShort(size)).monospacedDigit()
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
