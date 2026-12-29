import Foundation
import Observation

// MARK: - Disk Haritası Durumu

@Observable
@MainActor
final class DiskMapModel {
    private(set) var root: DiskNode?
    private(set) var isScanning = false
    private(set) var measured: Int64 = 0
    private(set) var scanningPath = ""
    /// Açık klasörün yolu
    private(set) var currentPath = DiskMapService.rootPath
    var selection = DiskSelection()

    @ObservationIgnored private var task: Task<DiskNode?, Never>?
    @ObservationIgnored private var scanID = 0

    var current: DiskNode? { root.flatMap { $0.node(at: currentPath) ?? $0 } }

    /// Kökten açık klasöre kadar olan yol
    var trail: [DiskNode] {
        guard var node = root else { return [] }
        var result = [node]
        while node.path != currentPath,
              let next = node.children.first(where: { currentPath == $0.path || currentPath.hasPrefix($0.path + "/") }) {
            result.append(next)
            node = next
        }
        return result
    }

    func start(used: Int64) {
        guard !isScanning else { return }
        isScanning = true
        measured = 0
        scanningPath = ""
        scanID += 1
        let id = scanID
        let work = Task.detached(priority: .userInitiated) {
            DiskMapService.scan(used: used) { p in
                Task { @MainActor in
                    guard self.scanID == id, self.isScanning else { return }
                    self.measured = p.measured
                    self.scanningPath = p.path
                }
            }
        }
        task = work
        Task {
            let result = await work.value
            guard scanID == id else { return }
            isScanning = false
            task = nil
            // İptal edilirse önceki harita korunur
            guard let result else { return }
            root = result
            selection = DiskSelection()
            if result.node(at: currentPath) == nil { currentPath = DiskMapService.rootPath }
        }
    }

    func cancel() {
        scanID += 1
        task?.cancel()
        task = nil
        isScanning = false
    }

    func open(_ node: DiskNode) { if node.canEnter { currentPath = node.path } }

    func goUp() {
        let trail = trail
        if trail.count > 1 { currentPath = trail[trail.count - 2].path }
    }

    func remove(_ paths: Set<String>) {
        paths.forEach { root?.remove($0) }
        selection.remove(paths)
        // Açık klasörün kendisi taşındıysa var olan en yakın üst klasöre çıkılır
        while root?.node(at: currentPath) == nil, currentPath != DiskMapService.rootPath {
            let parent = (currentPath as NSString).deletingLastPathComponent
            currentPath = root?.node(at: parent) == nil && parent == "/" ? DiskMapService.rootPath : parent
        }
    }
}
