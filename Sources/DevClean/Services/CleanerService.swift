import Foundation

struct CleanFailure: Identifiable, Sendable {
    let id = UUID()
    let name: String
    let message: String
}

struct CleanReport: Sendable {
    var freed: Int64 = 0
    var failures: [CleanFailure] = []
    var trashed: Int64 = 0
    var details: [String] = []
    var freeBefore: Int64 = 0
    var freeAfter: Int64 = 0
    /// Tamamen temizlenen öğeler: sonuç listesinden yeniden tarama yapmadan çıkarılır
    var cleanedIDs: Set<UUID> = []
    /// Kısmen temizlenen öğeler ve kazanılan alan: boyutları düşülerek listede kalır
    var partialFreed: [UUID: Int64] = [:]
}

// MARK: - Silme Politikası

enum CleanPolicy {
    private static let home = FileManager.default.homeDirectoryForCurrentUser.path

    /// Bu dizinlerin KENDİSİ asla silinmez; yalnızca altlarındaki taranmış öğeler silinebilir.
    private static let dynamicRoots: [String] = [
        ".gradle/caches", ".gradle/wrapper/dists", "Library/Android/sdk/system-images", "Library/Android/sdk/ndk",
        ".npm", ".bun/install", ".yarn/berry", ".cache", "Library/Caches", "Library/Application Support",
        "Library/Developer/Xcode/Archives", ".dartServer", ".gemini",
        "Library/Android/sdk/platforms", "Library/Android/sdk/sources", "Library/Android/sdk/build-tools",
        ".claude/projects", "Library/Developer/Xcode/iOS DeviceSupport", "Library/Developer/Xcode/watchOS DeviceSupport",
        "Library/Developer/Xcode/tvOS DeviceSupport", "Library/Developer/Xcode/visionOS DeviceSupport",
        "Library/iTunes", "Music/Music/Previous Libraries.localized", ".ollama", ".lmstudio", ".expo",
        ".android", "Library/Developer/XCTestDevices", "fvm/versions", ".rustup/toolchains", ".nvm/versions/node",
        ".pyenv/versions", ".konan", "miniconda3", "anaconda3", "miniforge3", "Library/Containers", "Library/Group Containers"
    ].map { home + "/" + $0 } + {
        let temp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        return ["/opt/homebrew/share/flutter/bin/cache", "/usr/local/share/flutter/bin/cache", "/Applications/Unity/Hub/Editor", home + "/Applications/Unity/Hub/Editor", temp.path, temp.deletingLastPathComponent().appendingPathComponent("C").path]
    }()

    private static let fixed: Set<String> = Set(
        CategoryRegistry.allCategories.flatMap(\.fixedTargets).map { normalize($0.path) }
    )
    private static let patterns: [String] =
        CategoryRegistry.allCategories.flatMap(\.scanPatterns).map(\.directoryName)

    /// "..", "." temizlenir; /private/var ve /var gibi eş yollar tek biçime indirilir
    private static func normalize(_ url: URL) -> String {
        let path = (url.path as NSString).standardizingPath
        return path.hasPrefix("/private/") ? String(path.dropFirst(8)) : path
    }

    static func allows(_ target: CleanTarget) -> Bool {
        switch target.action {
        case .trashItem: return allowsTrash(target.path)
        case .deleteFiles, .brewCleanup: return allowsFixed(target.path)
        case .deleteItem, .deleteContents, .simctlData, .androidDevice: return allowsDynamic(target.path)
        default: return true // araç komutları dosya yolu kullanmaz
        }
    }

    /// Çöpe taşınabilenler: uygulamalar, uygulama veri klasörleri ve ev dizinindeki gizli araç klasörleri
    static func allowsTrash(_ url: URL) -> Bool {
        let path = normalize(url), root = normalize(URL(fileURLWithPath: home))
        let name = (path as NSString).lastPathComponent, parent = (path as NSString).deletingLastPathComponent
        guard !isProtected(url), name != "com.fatalsoft.cleaner", name != "DevClean", name != "DevClean.app" else { return false }
        if parent == "/Applications" || parent == root + "/Applications" { return name.hasSuffix(".app") }
        if parent == root {
            // Anahtarlar ve çöpün kendisi taşınmaz
            return name.hasPrefix(".") && ![".Trash", ".ssh", ".gnupg", ".aws", ".kube"].contains(name)
        }
        // Apple'ın sistem veritabanları (kişiler, fotoğraflar, TCC…) taşınırsa hesap verisi bozulur
        return !name.contains("com.apple.") && ["Application Support", "Containers", "Group Containers", "Caches"]
            .contains { parent == root + "/Library/" + $0 }
            && !["AddressBook", "CallHistoryDB", "CallHistoryTransactions", "MobileSync", "CloudDocs", "FileProvider", "Knowledge", "FaceTime", "iCloud", "DifferentialPrivacy"].contains(name)
    }

    static func allowsFixed(_ url: URL) -> Bool {
        fixed.contains(normalize(url)) && !isProtected(url)
    }

    static func allowsDynamic(_ url: URL) -> Bool {
        let path = normalize(url)
        // Kapsayıcılar kullanıcı verisi tutar: yalnızca Caches klasörünün içi boşaltılabilir
        let simulators = normalize(URL(fileURLWithPath: home)) + "/Library/Developer/CoreSimulator/Devices/"
        if path.contains("/Library/Containers/") || path.contains("/Library/Group Containers/") {
            guard path.hasSuffix("/Library/Caches") else { return false }
        }
        if path.hasPrefix(simulators) {
            return !isProtected(url) && ["/data/Library/Caches", "/PRBPosterExtensionDataStore"].contains { path.hasSuffix($0) }
        }
        return !isProtected(url) && dynamicRoots.contains {
            path.hasPrefix(normalize(URL(fileURLWithPath: $0)) + "/")
        }
    }

    static func allowsProject(_ url: URL) -> Bool {
        let path = normalize(url)
        return path.hasPrefix(normalize(URL(fileURLWithPath: home)) + "/") && !path.hasPrefix(normalize(URL(fileURLWithPath: home)) + "/Library/") && !isProtected(url)
            && patterns.contains { path.hasSuffix("/" + $0) }
    }

    private static func isProtected(_ url: URL) -> Bool {
        let path = url.standardized.path.lowercased()
        return FileSizeService.isSymlink(url) || path.contains("/pictures/") || path.contains("photoslibrary")
    }
}

// MARK: - Temizleme Servisi

actor CleanerService {

    /// Seçilen hedefleri temizle
    func clean(results: [ScanResult], progress: @escaping (CleanProgress) -> Void) async -> CleanReport {
        let protection = ProtectionList.load() // son güvence: korunan öğe seçili gelse bile silinmez
        let targets = results.flatMap(\.targets).filter { $0.isSelected && $0.exists && $0.size > 0 && !protection.blocks($0) }
            .sorted { $0.action.order < $1.action.order }
        let scanned = results.flatMap(\.scannedTargets).filter { $0.isSelected && !protection.blocks($0) }
        let total = targets.count + scanned.count

        var report = CleanReport()
        report.freeBefore = FileSizeService.freeDiskSpace()
        progress(.started(totalItems: total))
        var current = 0

        func perform(_ id: UUID, _ name: String, _ path: String, _ work: () async throws -> Int64) async {
            current += 1
            progress(.cleaning(path: name, current: current, total: total))
            do {
                let freed = try await work()
                report.freed += freed
                report.details.append("\(name) (\(ByteFormatter.format(freed))): \(path)")
                report.cleanedIDs.insert(id)
                progress(.cleaned(path: name, freedSize: freed))
            } catch let partial as PartialDelete {
                report.freed += partial.freed
                report.partialFreed[id] = partial.freed
                if partial.freed > 0 {
                    report.details.append("\(name) (kısmen, \(ByteFormatter.format(partial.freed))): \(path)")
                }
                report.failures.append(CleanFailure(name: name, message: partial.message))
                progress(.error(path: name, message: partial.message))
            } catch {
                report.failures.append(CleanFailure(name: name, message: error.localizedDescription))
                progress(.error(path: name, message: error.localizedDescription))
            }
        }

        let adminTargets = targets.compactMap { t -> (CleanTarget, AdminTask)? in
            if case .admin(let task) = t.action { return (t, task) }
            return nil
        }
        if !adminTargets.isEmpty {
            // Hepsi için tek parola sorulur; sonuç dosya boyutu yeniden ölçülerek doğrulanır
            let outcome: Result<Set<AdminTask>, Error>
            do { outcome = .success(try await AdminTask.run(adminTargets.map(\.1))) } catch { outcome = .failure(error) }
            for (target, task) in adminTargets {
                await perform(target.id, target.name, target.path.path) {
                    guard try outcome.get().contains(task) else { throw ShellService.ShellError(message: "Yönetici komutu başarısız oldu") }
                    return max(0, target.size - task.size())
                }
            }
        }

        for target in targets where target.action.order != 3 {
            if target.action == .trashItem {
                await perform(target.id, target.name, target.path.path) {
                    guard CleanPolicy.allowsTrash(target.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
                    report.trashed += try self.trash(target.path)
                    return 0 // alan, çöp boşaltılınca açılır
                }
                continue
            }
            await perform(target.id, target.name, target.path.path) { try await self.run(target) }
        }
        for item in scanned {
            await perform(item.id, item.displayName, item.path.path) {
                guard CleanPolicy.allowsProject(item.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
                if item.isTrackedByGit {
                    report.trashed += try self.trash(item.path)
                    return 0
                }
                return try self.delete(item.path, keepRoot: false)
            }
        }

        // Docker Desktop, boşalan blokları diske gecikmeli iade eder
        if targets.contains(where: { $0.categoryType == .docker }) { try? await Task.sleep(for: .seconds(5)) }
        report.freeAfter = FileSizeService.freeDiskSpace()
        progress(.completed(totalFreed: report.freed))
        return report
    }

    private func run(_ target: CleanTarget) async throws -> Int64 {
        switch target.action {
        case .deleteFiles:
            guard CleanPolicy.allowsFixed(target.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
            return try delete(target.path, keepRoot: true)
        case .deleteItem:
            guard CleanPolicy.allowsDynamic(target.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
            return try delete(target.path, keepRoot: false)
        case .deleteContents:
            guard CleanPolicy.allowsDynamic(target.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
            return try delete(target.path, keepRoot: true)
        case .simctlData(let udid):
            guard CleanPolicy.allowsDynamic(target.path) else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
            // Taramadan sonra açılmış simülatörün verisine dokunulmaz
            guard await DeepScanService.isSimulatorShutdown(udid) else { throw ShellService.ShellError(message: "Simülatör açık; kapatıp yeniden dene") }
            return try delete(target.path, keepRoot: true)
        case .androidDevice:
            guard CleanPolicy.allowsDynamic(target.path), target.path.pathExtension == "avd" else { throw ShellService.ShellError(message: "Güvenlik kuralı engelledi") }
            guard await !DeepScanService.isEmulatorRunning() else { throw ShellService.ShellError(message: "Android emülatörü açık; kapatıp yeniden dene") }
            let freed = try delete(target.path, keepRoot: false)
            // Kalan .ini, cihazı Android Studio'da bozuk gösterir
            try? FileManager.default.removeItem(at: target.path.deletingPathExtension().appendingPathExtension("ini"))
            return freed
        case .trashItem, .admin:
            throw ShellService.ShellError(message: "Desteklenmeyen işlem")
        case .brewCleanup:
            // brew, önbelleğin yanında eski sürümleri de kaldırır; brew yoksa yalnızca önbellek silinir
            _ = try? await ShellService.runChecked("brew", ["cleanup", "-s", "--prune=all"])
            let remaining = FileSizeService.size(at: target.path)
            let freedByBrew = max(0, target.size - remaining)
            do {
                return freedByBrew + (try delete(target.path, keepRoot: true))
            } catch let partial as PartialDelete {
                throw PartialDelete(freed: freedByBrew + partial.freed, message: partial.message)
            }
        case .simctlDevice(let udid):
            try await ShellService.runChecked("xcrun", ["simctl", "delete", udid])
            return target.size
        case .simctlRuntime(let id):
            try await ShellService.runChecked("xcrun", ["simctl", "runtime", "delete", id])
            return target.size
        // Docker komutlarında -f yok: taramadan sonra kullanılmaya başlanan öğeyi Docker'ın kendisi reddeder
        case .dockerContainer(let id):
            try await ShellService.runChecked("docker", ["container", "rm", id])
            return target.size
        case .dockerImage(let refs):
            try await ShellService.runChecked("docker", ["image", "rm"] + refs)
            return target.size
        case .dockerVolume(let name):
            try await ShellService.runChecked("docker", ["volume", "rm", name])
            return target.size
        case .dockerBuildCache:
            try await ShellService.runChecked("docker", ["builder", "prune", "-a", "-f"])
            return target.size
        }
    }

    // MARK: - Silme İşlemleri

    private func trash(_ url: URL) throws -> Int64 {
        let size = FileSizeService.size(at: url)
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        return size
    }

    private struct PartialDelete: Error {
        let freed: Int64
        let message: String
    }

    /// Kazanılan alan önce/sonra ölçülerek bulunur; silinemeyen her şey hata olarak bildirilir.
    private func delete(_ url: URL, keepRoot: Bool) throws -> Int64 {
        let before = FileSizeService.size(at: url)
        var errors: [Error] = []
        if keepRoot {
            do {
                for item in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                    removeTree(item, &errors)
                }
            } catch { errors.append(error) }
        } else {
            removeTree(url, &errors)
        }
        let freed = max(0, before - FileSizeService.size(at: url))
        if let first = errors.first {
            let denied = errors.contains { ($0 as NSError).code == NSFileWriteNoPermissionError || ($0 as NSError).code == NSFileReadNoPermissionError }
            let reason = denied ? "izin yok (Tam Disk Erişimi gerekebilir)" : first.localizedDescription
            throw PartialDelete(freed: freed, message: "\(errors.count) öğe silinemedi: \(reason)")
        }
        return freed
    }

    private func removeTree(_ url: URL, _ errors: inout [Error]) {
        let fm = FileManager.default
        do {
            try fm.removeItem(at: url)
        } catch {
            if (error as NSError).code == NSFileNoSuchFileError { return }
            // Tek bir kilitli dosya tüm dizini engellemesin; salt okunur dizinler (ör. Go modülleri) yazılabilir yapılır
            guard !FileSizeService.isSymlink(url), FileSizeService.exists(at: url) else { errors.append(error); return }
            try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
            guard let items = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) else { errors.append(error); return }
            let count = errors.count
            for item in items { removeTree(item, &errors) }
            if errors.count == count {
                do { try fm.removeItem(at: url) } catch { errors.append(error) }
            }
        }
    }
}
