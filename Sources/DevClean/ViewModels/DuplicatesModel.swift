import Foundation
import Observation

// MARK: - Kopya Dosya ve Benzer Fotoğraf Durumu

@Observable
@MainActor
final class DuplicatesModel {
    enum Kind { case exactCopies, similarPhotos }

    let kind: Kind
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

    init(kind: Kind) { self.kind = kind }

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
        let home = FileManager.default.homeDirectoryForCurrentUser, isPhotos = kind == .similarPhotos
        let work = Task.detached(priority: .userInitiated) { () -> Outcome? in
            let roots = (isPhotos ? PhotoFinder.folders : DuplicateFinder.folders).map { home.appendingPathComponent($0) }
            let scanned = isPhotos
                ? DuplicateFinder.candidates(in: roots, protection: protection, minSize: PhotoFinder.minSize, extensions: PhotoFinder.extensions)
                : DuplicateFinder.candidates(in: roots, protection: protection)
            let report: @Sendable (Int, Int) -> Void = { done, total in
                Task { @MainActor in
                    guard self.scanID == id, self.isScanning else { return }
                    self.compared = max(self.compared, done)
                    self.total = total
                }
            }
            let groups = isPhotos ? await PhotoFinder.groups(scanned.files, progress: report)
                : DuplicateFinder.groups(scanned.files, progress: report)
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
