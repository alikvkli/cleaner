import SwiftUI

// MARK: - Sidebar

struct SidebarView: View {
    @Binding var selected: SidebarItem
    var viewModel: DashboardViewModel

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selected) {
                // Genel Bakış ve Araçlar
                Section {
                    Label(Strings.overview, systemImage: "chart.pie.fill")
                        .tag(SidebarItem.overview)

                    Label("Büyük Dosya Yönetimi", systemImage: "doc.text.magnifyingglass")
                        .tag(SidebarItem.largeFiles)

                    Label("Uygulama Temizliği", systemImage: "app.badge")
                        .tag(SidebarItem.uninstaller)

                    Label("Geçmiş", systemImage: "clock.arrow.circlepath")
                        .tag(SidebarItem.history)
                }

                // Kategoriler
                Section(Strings.categories) {
                    ForEach(CategoryType.allCases) { type in
                        let isSelected = selected == .category(type)
                        HStack {
                            Label {
                                Text(type.displayName)
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .white : .primary)
                            } icon: {
                                Image(systemName: type.icon)
                                    .foregroundStyle(isSelected ? .white : ColorPalette.color(for: type))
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
                                            .fill(isSelected ? Color.white.opacity(0.3) : ColorPalette.color(for: type).opacity(0.15))
                                    )
                                    .foregroundStyle(isSelected ? .white : ColorPalette.color(for: type))
                            }
                        }
                        .tag(SidebarItem.category(type))
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            // Sidebar Alt Butonları
            VStack(spacing: 8) {
                // Tara Butonu
                Button(action: {
                    withAnimation(.spring(duration: 0.4)) {
                        viewModel.startScan()
                    }
                }) {
                    Label(Strings.scanButton, systemImage: "magnifyingglass")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning)

                // Temizle Butonu
                if viewModel.hasResults {
                    Button(action: {
                        viewModel.categoryToClean = nil
                        viewModel.showCleanConfirm = true
                    }) {
                        let totalSizeStr = ByteFormatter.format(viewModel.totalSelectedSize)
                        Label("Temizle (\(totalSizeStr))", systemImage: "trash.fill")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ColorPalette.successGreen)
                    .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning || viewModel.totalSelectedSize == 0)
                }
            }
            .padding(12)
        }
        .navigationTitle(Strings.appName)
    }
}
