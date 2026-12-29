import Foundation
import Observation

// MARK: - Projeler Durumu

@Observable
@MainActor
final class ProjectsModel {
    private(set) var projects: [DevProject] = []
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var done = 0
    private(set) var total = 0
    private(set) var currentName = ""

    @ObservationIgnored private var task: Task<[DevProject]?, Never>?
    @ObservationIgnored private var scanID = 0

    /// Yalnızca bu Mac'te olan kod
    var atRisk: [DevProject] { projects.filter { !$0.git.isPushed } }
    var asleep: [DevProject] { projects.filter(\.isAsleep) }
    /// Altı aydır dokunulmamış ve yer kaplayanlar
    var forgotten: [DevProject] { projects.filter { $0.isForgotten && $0.size > 0 } }
    var totalSize: Int64 { projects.reduce(0) { $0 + $1.size } }

    func start(protection: ProtectionList) {
        guard !isScanning else { return }
        isScanning = true
        done = 0
        total = 0
        currentName = ""
        scanID += 1
        let id = scanID
        let work = Task.detached(priority: .userInitiated) {
            await Self.scan(protection: protection) { done, total, name in
                Task { @MainActor in
                    guard self.scanID == id, self.isScanning, done >= self.done else { return }
                    self.done = done
                    self.total = total
                    self.currentName = name
                }
            }
        }
        task = work
        Task {
            let result = await work.value
            guard scanID == id else { return }
            isScanning = false
            task = nil
            guard let result else { return }
            projects = result
            hasScanned = true
        }
    }

    func cancel() {
        scanID += 1
        task?.cancel()
        task = nil
        isScanning = false
    }

    /// - Returns: İptal edilirse nil
    nonisolated static func scan(protection: ProtectionList, progress: @escaping @Sendable (Int, Int, String) -> Void) async -> [DevProject]? {
        let roots = ProjectFinder.roots(in: FileManager.default.homeDirectoryForCurrentUser)
        let sleeping = Dictionary(SleepStore.load().map { ($0.root, $0) }, uniquingKeysWith: { $1 })
        let scanner = ScannerService()
        var result: [DevProject] = []
        for (index, root) in roots.enumerated() {
            if Task.isCancelled { return nil }
            progress(index, roots.count, root.lastPathComponent)
            async let git = GitSafety.check(root)
            let found = await scanner.inspect(project: root, protection: protection)
            result.append(DevProject(
                root: root, git: await git, lastUsed: found.lastUsed,
                folders: found.targets.filter { WakePlan.canRecreate($0.path.path) }
                    .map { .init(path: $0.path.path, name: String($0.displayName.dropFirst(root.lastPathComponent.count + 1)), size: $0.size) }
                    .sorted { $0.size > $1.size },
                sleep: sleeping[root.path]
            ))
        }
        return Task.isCancelled ? nil : result.sorted { $0.size == $1.size ? $0.root.path < $1.root.path : $0.size > $1.size }
    }

    /// Taşınan klasörleri çıkarır; hepsi taşınan proje uykuya geçer
    func didMove(_ paths: Set<String>, date: Date = Date()) {
        for i in projects.indices {
            let moved = projects[i].folders.filter { paths.contains($0.path) }
            guard !moved.isEmpty else { continue }
            projects[i].folders.removeAll { paths.contains($0.path) }
            projects[i].moved += moved
            guard projects[i].folders.isEmpty else { continue }
            let all = projects[i].moved, earlier = projects[i].sleep
            let record = SleepRecord(
                root: projects[i].root.path, date: date, size: (earlier?.size ?? 0) + all.reduce(0) { $0 + $1.size },
                folders: Array(Set((earlier?.folders ?? []) + all.map(\.path))).sorted()
            )
            projects[i].moved = []
            SleepStore.add(record)
            projects[i].sleep = record
        }
    }

    /// Başka sekmeden silinenler; proje uyutulmuş sayılmaz
    func forget(_ paths: Set<String>) {
        for i in projects.indices {
            projects[i].folders.removeAll { folder in paths.contains { folder.path == $0 || folder.path.hasPrefix($0 + "/") } }
        }
        projects.removeAll { p in paths.contains { p.root.path == $0 || p.root.path.hasPrefix($0 + "/") } }
    }

    /// Terminal'de kurulum bitmiş olabilir; uygulamaya dönünce bakılır
    func refreshSleep() {
        for i in projects.indices where projects[i].sleep?.isAsleep() == false { projects[i].sleep = nil }
    }
}
