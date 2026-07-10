import SwiftUI

// MARK: - Sidebar

struct SidebarView: View {
    @Binding var selected: SidebarItem
    var viewModel: DashboardViewModel

    var body: some View {
        List(selection: $selected) {
            // Genel Bakış
            Section {
                Label(Strings.overview, systemImage: "chart.pie.fill")
                    .tag(SidebarItem.overview)
            }

            // Kategoriler
            Section(Strings.categories) {
                ForEach(CategoryType.allCases) { type in
                    HStack {
                        Label {
                            Text(type.displayName)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: type.icon)
                                .foregroundStyle(ColorPalette.color(for: type))
                        }

                        Spacer()

                        // Boyut badge'i
                        if let result = viewModel.result(for: type), result.totalSize > 0 {
                            Text(ByteFormatter.formatShort(result.totalSize))
                                .font(.caption2)
                                .fontWeight(.medium)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(ColorPalette.color(for: type).opacity(0.2))
                                )
                                .foregroundStyle(ColorPalette.color(for: type))
                        }
                    }
                    .tag(SidebarItem.category(type))
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle(Strings.appName)
    }
}
