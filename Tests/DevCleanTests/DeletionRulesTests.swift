import XCTest

/// Neyin silinebileceğini belirleyen kurallar. Buradaki bir hata kullanıcının dosyasına mal olur.
final class DeletionRulesTests: XCTestCase {
    private let home = FileManager.default.homeDirectoryForCurrentUser.path

    // MARK: Temizle

    func testProjectFolders() {
        func allowed(_ path: String) -> Bool { CleanPolicy.allowsProject(URL(fileURLWithPath: path)) }
        for path in ["/P/a/node_modules", "/P/a/ios/Pods", "/P/a/target"] { XCTAssertTrue(allowed(home + path), path) }
        for path in ["", "/P/a", "/P/a/src", "/P/a/my_node_modules", "/Library/x/node_modules", "/Pictures/x/build", "/P/node_modules/../../Documents"] {
            XCTAssertFalse(allowed(home + path), path)
        }
        XCTAssertFalse(allowed("/Users/Shared/a/node_modules"))
        XCTAssertFalse(allowed("/node_modules"))
    }

    func testDynamicItemsStayInsideTheirRoots() {
        func allowed(_ path: String) -> Bool { CleanPolicy.allowsDynamic(URL(fileURLWithPath: home + path)) }
        for path in ["/Library/Caches/x", "/.gradle/caches/8.1", "/.android/avd/a.avd", "/Library/Containers/com.x/Data/Library/Caches"] { XCTAssertTrue(allowed(path), path) }
        for path in ["/Library/Caches", "/.gradle/caches", "/Documents/a", "/Library/Containers/com.x/Data/Documents", "/Library/Caches/../Mail"] {
            XCTAssertFalse(allowed(path), path)
        }
    }

    func testTrash() {
        func allowed(_ path: String) -> Bool { CleanPolicy.allowsTrash(URL(fileURLWithPath: path)) }
        for path in [home + "/.vscode", home + "/Library/Application Support/Steam", "/Applications/X.app"] { XCTAssertTrue(allowed(path), path) }
        for path in [home + "/.ssh", home + "/.Trash", home + "/.aws", home + "/Documents", "/Applications/DevClean.app", "/Applications/Utilities",
                     home + "/Library/Application Support/AddressBook", home + "/Library/Containers/com.apple.mail"] { XCTAssertFalse(allowed(path), path) }
    }

    func testSymlinkIsNeverDeleted() throws {
        let folder = try TestFolder()
        try folder.shell("mkdir real; ln -s real node_modules")
        XCTAssertTrue(FileSizeService.isSymlink(folder["node_modules"]))
        XCTAssertFalse(CleanPolicy.allowsTrash(folder["node_modules"]))
    }

    // MARK: Harita

    private func mapReason(_ path: String, protected: [String] = []) -> String? {
        var list = ProtectionList()
        protected.forEach { list.add(ProtectedItem(path: home + $0, name: "")) }
        return DiskMapPolicy.reason(path, home: home, protection: list)
    }

    func testMapLocksSensitivePlaces() {
        for path in ["", "/Documents", "/Library", "/Library/Caches", "/.ssh", "/.ssh/id_rsa", "/.config/x", "/.Trash/a", "/Pictures/A.photoslibrary",
                     "/Pictures/A.photoslibrary/x", "/Library/Mail/V10", "/Library/Messages/chat.db", "/Library/Mobile Documents/com~apple~CloudDocs/a",
                     "/Library/Keychains/x", "/Library/Application Support/AddressBook/x", "/Library/Containers/com.apple.mail/Data",
                     "/Library/Application Support/MobileSync/Backup/1", "/P/r/.git", "/P/r/.git/objects", "/Applications/X.app", "/P/../.ssh/a",
                     "/Library/Application Support/DevClean"] {
            XCTAssertNotNil(mapReason(home + path), path)
        }
        for path in ["/Applications/X.app", "/Library/Caches", "/opt/homebrew", "/Users/Shared/a"] { XCTAssertNotNil(mapReason(path), path) }
    }

    func testMapAllowsOrdinaryFiles() {
        for path in ["/Documents/film.mov", "/Downloads/a", "/P/r", "/P/r/node_modules", "/Movies/x", "/Library/Application Support/Steam",
                     "/Library/Application Support/Steam/steamapps/common", "/.ollama/models"] {
            XCTAssertNil(mapReason(home + path), path)
        }
    }

    func testMapHonoursProtection() {
        XCTAssertNotNil(mapReason(home + "/P/r", protected: ["/P/r/keep"]))
        XCTAssertNotNil(mapReason(home + "/P/r/x", protected: ["/P/r"]))
        XCTAssertNil(mapReason(home + "/P/q", protected: ["/P/r"]))
    }

    // MARK: Koruma listesi

    func testProtectionList() throws {
        var list = ProtectionList()
        XCTAssertFalse(list.blocks("/"))
        list.add(ProtectedItem(path: "/h/a", name: "a"))
        list.add(ProtectedItem(path: "/docker/Volume: db", name: "db"))
        XCTAssertTrue(list.blocks("/h/a/node_modules"))
        XCTAssertTrue(list.blocks("/H/A"), "büyük-küçük harf")
        XCTAssertTrue(list.blocks("/h"), "üst klasör korunan öğeyi de götürür")
        XCTAssertFalse(list.blocks("/h/ab/node_modules"), "benzer ad")
        XCTAssertTrue(list.blocks("/h/Library/Containers/com.docker.docker"))
        func target(_ path: String, _ action: CleanAction) -> CleanTarget {
            CleanTarget(path: URL(fileURLWithPath: path), name: "", description: "", riskLevel: .low, categoryType: .macos, action: action)
        }
        XCTAssertFalse(list.blocks(target("/", .simctlRuntime("X"))), "gerçek yolu olmayan öğe")
        XCTAssertFalse(list.blocks(target("/docker/Volume: other", .dockerVolume("other"))))
        XCTAssertEqual(try JSONDecoder().decode([ProtectedItem].self, from: JSONEncoder().encode(list.items)), list.items)
        list.remove(list.items[0])
        XCTAssertFalse(list.blocks("/h/a"))
    }

    // MARK: Onay ekranı

    func testPlanSeparatesPermanentItems() {
        func target(_ name: String, _ size: Int64, _ risk: RiskLevel, _ action: CleanAction, selected: Bool = true) -> CleanTarget {
            CleanTarget(path: URL(fileURLWithPath: "/x"), name: name, description: "", riskLevel: risk, categoryType: .macos, size: size, isSelected: selected, exists: true, action: action)
        }
        func folder(_ name: String, _ size: Int64, _ risk: RiskLevel = .low, git: Bool = false) -> ScannedTarget {
            ScannedTarget(path: URL(fileURLWithPath: "/p/" + name), size: size, parentProject: "p", patternName: name, isTrackedByGit: git, riskLevel: risk, projectRoot: URL(fileURLWithPath: "/p"))
        }
        func result(_ type: CategoryType, _ targets: [CleanTarget], _ scanned: [ScannedTarget]) -> ScanResult {
            ScanResult(categoryType: type, targets: targets, scannedTargets: scanned, totalSize: 0, scanDate: Date())
        }
        let plan = CleanPlan(results: [
            result(.docker, [target("img", 199, .medium, .deleteFiles), target("off", 999, .low, .deleteFiles, selected: false)], []),
            result(.macos, [target("log", 39, .high, .admin(.sharedCaches)), target("klasör", 10, .high, .trashItem)], []),
            result(.unity, [], [folder("Library", 5), folder("Builds", 7, .high), folder("vendor", 3, git: true)])
        ])
        XCTAssertEqual(plan.regenerates.map(\.size), [199, 5])
        XCTAssertEqual(plan.trash.map(\.size), [10, 3])
        XCTAssertEqual(plan.permanent.map(\.size), [39, 7])
        XCTAssertTrue(plan.needsPassword)
        XCTAssertEqual(plan.size(includingPermanent: false), 217)
        XCTAssertEqual(plan.size(includingPermanent: true), 263)
    }
}
