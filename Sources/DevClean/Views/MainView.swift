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
            Group {
                switch selectedSidebar {
                case .overview:
                    DashboardView(viewModel: viewModel, selection: $selectedSidebar)
                case .largeFiles:
                    LargeFilesView(viewModel: viewModel)
                case .systemJunk:
                    SystemJunkView(viewModel: viewModel)
                case .uninstaller:
                    UninstallerView(viewModel: viewModel)
                case .category(let type):
                    CategoryDetailView(viewModel: viewModel, categoryType: type)
                case .history:
                    HistoryView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .sheet(isPresented: $viewModel.showCleanConfirm) {
                CleanConfirmSheet(viewModel: viewModel)
            }
        }
        // Yalnızca silme işlemi arayüzü kilitler; tarama sürerken gezinilebilir
        .disabled(viewModel.showCleaningProgress)
        .overlay {
            if viewModel.showCleaningProgress {
                ProgressOverlay(viewModel: viewModel)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: viewModel.showCleaningProgress)
        // Tarama hangi ekrandan başlatılırsa başlatılsın ilerlemesi Genel Bakış'ta izlenir
        .onChange(of: viewModel.isScanning) { _, scanning in
            if scanning { selectedSidebar = .overview }
        }
        .frame(minWidth: 960, minHeight: 640)
    }
}

// MARK: - Sidebar Öğeleri

enum SidebarItem: Hashable {
    case overview
    case largeFiles
    case uninstaller
    case systemJunk
    case category(CategoryType)
    case history
}
