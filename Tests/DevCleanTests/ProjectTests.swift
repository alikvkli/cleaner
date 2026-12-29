import XCTest

final class ProjectTests: XCTestCase {
    // MARK: Son kullanım

    func testActivityUsesNewestEvidence() throws {
        let home = try TestFolder()
        func probe(_ path: String) -> (root: String, days: Double?) {
            let root = ProjectActivity.root(for: home[path], home: home.url)
            let activity = ProjectActivity.detect(root: root, ignored: ["node_modules", "target", "Pods"])
            return (root.lastPathComponent, activity.lastUsed.map { -$0.timeIntervalSinceNow / 86_400 })
        }
        try home.write("P/old/.git/logs/HEAD", daysAgo: 300)
        try home.write("P/old/src/a.js", daysAgo: 320)
        try home.write("P/old/node_modules/x.js", daysAgo: 1)
        try home.write("P/old/.DS_Store", daysAgo: 0)
        XCTAssertEqual(try XCTUnwrap(probe("P/old").days), 300, accuracy: 1)

        try home.write("P/dirty/.git/logs/HEAD", daysAgo: 300)
        try home.write("P/dirty/src/deep/a.js", daysAgo: 2)
        XCTAssertEqual(try XCTUnwrap(probe("P/dirty").days), 2, accuracy: 1, "commit edilmemiş değişiklik")

        try home.write("P/mono/.git/logs/HEAD", daysAgo: 1)
        try home.write("P/mono/packages/ui/package.json", daysAgo: 400)
        XCTAssertEqual(probe("P/mono/packages/ui").root, "mono")

        try home.write("P/tool/.git/logs/HEAD", daysAgo: 300)
        try home.write("P/tool/bin/run.sh", daysAgo: 3)
        XCTAssertLessThan(try XCTUnwrap(probe("P/tool").days), 4, "bin içinde kaynak olabilir")

        try home.write("package.json", daysAgo: 1)
        try home.write("Z/loose/a.txt", daysAgo: 500)
        XCTAssertEqual(probe("Z/loose").root, "loose", "ev klasörünün kendisi proje sayılmaz")

        try home.shell("mkdir E")
        XCTAssertNil(probe("E").days, "kanıt yoksa eski denmez")
    }

    func testStaleProjectsAreOldAndSafe() {
        func folder(_ path: String, _ days: Double?, git: Bool = false, risk: RiskLevel = .low, root: String) -> ScannedTarget {
            ScannedTarget(path: URL(fileURLWithPath: path), size: 10, parentProject: "x", patternName: "node_modules", isTrackedByGit: git, riskLevel: risk,
                          projectRoot: URL(fileURLWithPath: root), lastUsed: days.map { Date().addingTimeInterval(-$0 * 86_400) })
        }
        let npm = CleanTarget(path: URL(fileURLWithPath: "/h/.npm"), name: "npm", description: "", riskLevel: .low, categoryType: .node, size: 5, exists: true)
        let results = [ScanResult(categoryType: .node, targets: [npm], scannedTargets: [
            folder("/h/a/node_modules", 200, root: "/h/a"), folder("/h/a/p/node_modules", 200, root: "/h/a"), folder("/h/b/node_modules", 20, root: "/h/b"),
            folder("/h/c/node_modules", nil, root: "/h/c"), folder("/h/d/vendor", 900, git: true, root: "/h/d"), folder("/h/e/Builds", 900, risk: .high, root: "/h/e")
        ], totalSize: 0, scanDate: Date())]
        let stale = StaleProject.all(in: results)
        XCTAssertEqual(stale.map(\.name), ["a"])
        XCTAssertEqual(stale.first?.size, 20)
        let scoped = CleanScope.staleProjects.apply(to: results)
        XCTAssertTrue(scoped[0].targets.isEmpty)
        XCTAssertEqual(scoped[0].scannedTargets.count, 2)
    }

    // MARK: Gönderilmemiş kod

    private func makeRepositories() throws -> TestFolder {
        let folder = try TestFolder()
        try folder.shell("""
        g init --bare up.x; mkdir code; cd code
        mk(){ g init "$1"; ( cd "$1"; echo a>a; g add .; g commit -m i ); }
        mk clean; ( cd clean; g remote add origin ../../up.x; g push -u origin main )
        for n in dirty ahead stash "det ached" orphan; do g clone -b main ../up.x "$n"; done
        ( cd dirty; echo b>>a; echo n>new )
        ( cd ahead; g commit --allow-empty -m x; g checkout -b other; g commit --allow-empty -m y; g checkout main )
        ( cd stash; echo z>>a; g stash )
        ( cd "det ached"; g checkout --detach; g commit --allow-empty -m d )
        ( cd orphan; g commit --allow-empty -m k; g checkout --orphan bos; g rm -rf --cached .; rm -f a )
        mk local; g init empty
        mkdir -p plain/packages/p plain/node_modules/z; echo '{}'>plain/package.json; echo '{}'>plain/packages/p/package.json
        echo '{}'>plain/node_modules/z/package.json; mk plain/inner
        mkdir broken notes; echo bozuk>broken/.git; ln -s clean link
        """)
        return folder
    }

    func testFinderListsTopLevelProjects() throws {
        let folder = try makeRepositories()
        XCTAssertEqual(ProjectFinder.roots(in: folder["code"]).map(\.lastPathComponent),
                       ["ahead", "broken", "clean", "det ached", "dirty", "empty", "local", "orphan", "plain", "inner", "stash"])
    }

    func testGitStates() async throws {
        let folder = try makeRepositories()
        func work(_ name: String) async throws -> GitWork {
            guard case .repository(let work) = await GitSafety.check(folder["code/" + name]) else { throw CocoaError(.featureUnsupported) }
            return work
        }
        let clean = try await work("clean"), dirty = try await work("dirty"), ahead = try await work("ahead"), stash = try await work("stash")
        XCTAssertTrue(clean.isPushed)
        XCTAssertEqual(dirty.changedFiles, 2)
        XCTAssertEqual(ahead.unpushedCommits, 2, "başka daldaki commit de sayılır")
        XCTAssertEqual(stash.stashes, 1)
        let detached = try await work("det ached"), local = try await work("local"), empty = try await work("empty"), orphan = try await work("orphan")
        XCTAssertEqual(detached.unpushedCommits, 1)
        XCTAssertFalse(local.hasRemote || local.isPushed)
        XCTAssertFalse(empty.hasCommits || empty.isPushed)
        XCTAssertEqual(orphan.unpushedCommits, 1)
        let broken = await GitSafety.check(folder["code/broken"]), plain = await GitSafety.check(folder["code/plain"])
        XCTAssertEqual(broken, .unknown, "okunamayan depo güvenli sayılmaz")
        XCTAssertEqual(plain, .notRepository)
    }

    func testRisksBeforeDeleting() async throws {
        let folder = try makeRepositories()
        let risks = await GitSafety.risks(in: ["clean", "dirty", "notes"].map { folder["code/" + $0] })
        XCTAssertEqual(risks.map(\.root.lastPathComponent), ["dirty"])

        try folder.shell("mkdir -p .vscode/ext proj; echo '{}'>.vscode/ext/package.json; echo '{}'>proj/package.json; g clone -b main up.x .tool; echo q>.tool/yeni")
        let inHome = await GitSafety.risks(in: [".vscode", "proj", ".tool"].map { folder[$0] }, home: folder.url.standardizedFileURL.path)
        XCTAssertEqual(inHome.map(\.root.lastPathComponent), ["proj", ".tool"], "araç klasöründeki proje dosyası uyarı üretmez")
    }

    // MARK: Uyutma

    private func steps(_ folders: [String], _ files: [String], text: String = "") -> [WakeStep] {
        WakePlan.steps(for: folders, root: "/r", read: { _ in text }, exists: { files.contains($0) })
    }

    func testWakeCommands() {
        XCTAssertEqual(steps(["/r/ios/Pods", "/r/.dart_tool", "/r/node_modules", "/r/build"], ["/r/yarn.lock"], text: "sdk: flutter").map(\.command),
                       ["yarn install", "flutter pub get", "pod install"])
        XCTAssertEqual(steps(["/r/node_modules", "/r/p/a/node_modules"], ["/r/pnpm-lock.yaml"]), [WakeStep(directory: "/r", command: "pnpm install --frozen-lockfile")])
        XCTAssertEqual(steps(["/r/p/node_modules"], ["/package-lock.json"]), [WakeStep(directory: "/r/p", command: "npm install")], "proje dışındaki kilide bakılmaz")
        XCTAssertEqual(steps(["/r/vendor/bundle"], []), [WakeStep(directory: "/r", command: "bundle install")])
        XCTAssertEqual(steps(["/r/.dart_tool"], [], text: "name: x").first?.command, "dart pub get")
    }

    func testUnlistedPythonEnvironmentIsKept() {
        XCTAssertFalse(WakePlan.canRecreate("/r/.venv", exists: { _ in false }))
        XCTAssertTrue(WakePlan.canRecreate("/r/.venv", exists: { $0 == "/r/uv.lock" }))
    }

    func testPathsCannotEscapeTheScript() throws {
        let folder = try TestFolder()
        let evil = "/yok/a'; touch \(folder["PWNED"].path); '"
        try folder.write("s.sh", Data(WakePlan.script([WakeStep(directory: evil, command: "true")]).utf8))
        try folder.shell("bash s.sh >/dev/null 2>&1 || true")
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder["PWNED"].path))
    }

    func testSleepRecord() {
        let record = SleepRecord(root: "/r", date: Date(), size: 1, folders: ["/r/a", "/r/b"])
        XCTAssertTrue(record.isAsleep(exists: { $0 == "/r" }))
        XCTAssertFalse(record.isAsleep(exists: { ["/r", "/r/b"].contains($0) }))
        XCTAssertFalse(record.isAsleep(exists: { _ in false }), "silinmiş proje")
    }

    // MARK: Adlar

    func testReadableNames() {
        XCTAssertEqual(DeepScanService.avdName(config: "a=b\navd.ini.displayname = Pixel 9 API 36\n", fallback: "x"), "Pixel 9 API 36")
        XCTAssertEqual(DeepScanService.avdName(config: "", fallback: "Pixel_7"), "Pixel 7")
        XCTAssertEqual(DeepScanService.runtimeName("com.apple.CoreSimulator.SimRuntime.iOS-18-2"), "iOS 18.2")
        XCTAssertEqual(DeepScanService.huggingFaceName("models--meta--llama-3-8b"), "meta/llama-3-8b")
    }
}
