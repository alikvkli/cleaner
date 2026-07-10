import SwiftUI

// MARK: - Ana Görünüm

struct MainView: View {
    @State private var viewModel = DashboardViewModel()
    @State private var selectedSidebar: SidebarItem = .overview

    var body: some View {
        NavigationSplitView {
            SidebarView(
                selected: $selectedSidebar,
                viewModel: viewModel
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
        } detail: {
            ZStack {
                // Arka plan
                ColorPalette.backgroundGradient
                    .ignoresSafeArea()

                // Ana içerik
                Group {
                    switch selectedSidebar {
                    case .overview:
                        DashboardView(viewModel: viewModel)
                    case .largeFiles:
                        LargeFilesView(viewModel: viewModel)
                    case .uninstaller:
                        UninstallerView(viewModel: viewModel)
                    case .category(let type):
                        CategoryDetailView(viewModel: viewModel, categoryType: type)
                    case .history:
                        HistoryView(viewModel: viewModel)
                    }
                }
            }
            .sheet(isPresented: $viewModel.showCleanConfirm) {
                CleanConfirmSheet(viewModel: viewModel)
            }
            .overlay {
                if viewModel.showCleaningProgress {
                    ProgressOverlay(viewModel: viewModel)
                }
            }
        }
        .frame(minWidth: 960, minHeight: 640)
    }
}

// MARK: - Sidebar Öğeleri

enum SidebarItem: Hashable {
    case overview
    case largeFiles
    case uninstaller
    case category(CategoryType)
    case history
}
