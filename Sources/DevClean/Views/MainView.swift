import SwiftUI

// MARK: - Sekmeler

enum AppTab: String, CaseIterable, Identifiable {
    case clean = "Temizle"
    case projects = "Projeler"
    case apps = "Uygulamalar"
    case files = "Dosyalar"
    case map = "Harita"
    case junk = "Artıklar"
    case background = "Arka Plan"
    case history = "Geçmiş"

    var id: String { rawValue }
}

// MARK: - Ana Görünüm
// Kenar çubuğu yok: üstte sekmeler, solda tuval, sağda panel.

struct MainView: View {
    @Bindable var viewModel: DashboardViewModel
    @State private var showStatus = false

    var body: some View {
        Group {
            switch viewModel.tab {
            case .clean: CleanView(viewModel: viewModel)
            case .projects: ProjectsView(viewModel: viewModel)
            case .apps: AppsView(viewModel: viewModel)
            case .files: FilesView(viewModel: viewModel)
            case .map: MapView(viewModel: viewModel)
            case .junk: JunkView(viewModel: viewModel)
            case .background: BackgroundView(viewModel: viewModel)
            case .history: HistoryView(viewModel: viewModel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { CanvasBackground() }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Bölüm", selection: $viewModel.tab) {
                    ForEach(AppTab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.large)
                .disabled(viewModel.showCleaningProgress)
            }
            ToolbarItem(placement: .primaryAction) {
                Button { showStatus.toggle() } label: {
                    Label("Sistem Durumu", systemImage: "gauge.with.dots.needle.50percent")
                }
                .help("Sistem Durumu")
                .popover(isPresented: $showStatus) { SystemStatusPopover(viewModel: viewModel) }
            }
            ToolbarItem(placement: .primaryAction) {
                Button(action: rescan) {
                    Label("Tara", systemImage: "arrow.clockwise")
                }
                .help("Tara (⌘R)")
                .keyboardShortcut("r")
                .disabled(!canRescan)
            }
        }
        .toolbarBackground(.hidden, for: .windowToolbar)
        .sheet(isPresented: $viewModel.showCleanConfirm) {
            CleanConfirmSheet(viewModel: viewModel)
        }
        // Yalnızca silme işlemi arayüzü kilitler; tarama sürerken gezinilebilir
        .disabled(viewModel.showCleaningProgress)
        .overlay {
            if viewModel.showCleaningProgress { ProgressOverlay(viewModel: viewModel) }
        }
        .animation(.easeInOut(duration: 0.25), value: viewModel.showCleaningProgress)
        .onAppear {
            viewModel.refreshDiskStats()
            viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
        }
        // Ayarlardan dönünce izin durumu yeniden okunur
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.hasFullDiskAccess = FileSizeService.hasFullDiskAccess()
        }
    }

    private var canRescan: Bool {
        guard !viewModel.showCleaningProgress else { return false }
        switch viewModel.tab {
        case .clean: return !viewModel.isBusy
        case .projects: return !viewModel.projects.isScanning
        case .apps: return !viewModel.isScanningApps
        case .files:
            switch viewModel.filesMode {
            case .large: return !viewModel.isScanningLargeFiles
            case .duplicates: return !viewModel.duplicates.isScanning
            case .photos: return !viewModel.photos.isScanning
            }
        case .map: return !viewModel.diskMap.isScanning
        case .junk: return !viewModel.isScanningJunk
        case .background: return !viewModel.background.isLoading
        case .history: return false
        }
    }

    private func rescan() {
        switch viewModel.tab {
        case .clean: viewModel.startScan()
        case .projects: viewModel.startProjectScan()
        case .apps: viewModel.startAppsScan()
        case .files:
            switch viewModel.filesMode {
            case .large: viewModel.startLargeFilesScan()
            case .duplicates: viewModel.startScan(viewModel.duplicates)
            case .photos: viewModel.startScan(viewModel.photos)
            }
        case .map: viewModel.startMapScan()
        case .junk: viewModel.startJunkScan()
        case .background: viewModel.background.refresh()
        case .history: break
        }
    }
}
