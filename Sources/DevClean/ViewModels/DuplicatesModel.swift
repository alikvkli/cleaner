import Foundation
import Observation

// MARK: - Kopya Dosya Durumu

@Observable
@MainActor
final class DuplicatesModel {
    private(set) var groups: [DuplicateGroup] = []
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var compared = 0
    private(set) var total = 0
    /// Son taramada neye bakıldı
    private(set) var scanned = DuplicateFinder.Candidates()

    private struct Outcome: Sendable {
        let scanned: DuplicateFinder.Candidates
        let groups: [DuplicateGroup]
    }

    @ObservationIgnored private var task: Task<Outcome?, Never>?
    @ObservationIgnored private var scanID = 0

    var extraSize: Int64 { groups.reduce(0) { $0 + $1.extraSize } }
    var selectedSize: Int64 { groups.reduce(0) { $0 + $1.selectedSize } }
    var selectedCount: Int { groups.reduce(0) { $0 + $1.selected.count } }

    func start(protection: ProtectionList) {
        guard !isScanning else { return }
        isScanning = true
        compared = 0
        total = 0
        scanID += 1
        let id = scanID
        let home = FileManager.default.homeDirectoryForCurrentUser
        let work = Task.detached(priority: .userInitiated) { () -> Outcome? in
            let scanned = DuplicateFinder.candidates(in: DuplicateFinder.folders.map { home.appendingPathComponent($0) }, protection: protection)
            let groups = DuplicateFinder.groups(scanned.files, progress: { done, total in
                Task { @MainActor in
                    guard self.scanID == id, self.isScanning else { return }
                    self.compared = max(self.compared, done)
                    self.total = total
                }
            })
            return Task.isCancelled ? nil : Outcome(scanned: scanned, groups: groups)
        }
        task = work
        Task {
            let result = await work.value
            guard scanID == id else { return }
            isScanning = false
            task = nil
            guard let result else { return }
            groups = result.groups
            scanned = result.scanned
            hasScanned = true
        }
    }

    func cancel() {
        scanID += 1
        task?.cancel()
        task = nil
        isScanning = false
    }

    func toggle(_ path: String, in group: String) { update(group) { $0.toggle(path) } }
    func selectExtras(in group: String) { update(group) { $0.selectExtras() } }
    func clearSelection(in group: String) { update(group) { $0.clearSelection() } }

    /// Yer açacağı kesin olmayan gruplar toplu seçime girmez
    func selectAllExtras() { for i in groups.indices where groups[i].extraSize > 0 { groups[i].selectExtras() } }
    func clearSelection() { for i in groups.indices { groups[i].clearSelection() } }

    func remove(_ paths: Set<String>) {
        for i in groups.indices { groups[i].remove(paths) }
        groups.removeAll { $0.files.count < 2 }
    }

    private func update(_ id: String, _ change: (inout DuplicateGroup) -> Void) {
        if let i = groups.firstIndex(where: { $0.id == id }) { change(&groups[i]) }
    }
}
