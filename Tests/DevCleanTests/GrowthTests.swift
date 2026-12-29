import XCTest

final class GrowthTests: XCTestCase {
    private let gb: Int64 = 1_000_000_000, now = Date()

    private func snapshot(_ days: Double, docker: Int64? = nil, items: [String: Int64] = [:], user: Int64 = 0, running: Bool = true,
                          access: Bool = true, protected: [String] = []) -> SizeSnapshot {
        func result(_ type: CategoryType, _ size: Int64, _ items: [String: Int64]) -> ScanResult {
            ScanResult(categoryType: type, targets: items.map {
                CleanTarget(path: URL(fileURLWithPath: $0.key), name: "", description: "", riskLevel: .low, categoryType: type, size: $0.value)
            }, scannedTargets: [], totalSize: size, scanDate: now)
        }
        var list = ProtectionList()
        protected.forEach { list.add(ProtectedItem(path: $0, name: "")) }
        return SizeSnapshot(results: [result(.docker, docker ?? 0, items), result(.userData, user, [:])], date: now.addingTimeInterval(-days * 86_400),
                            hasFullDiskAccess: access, dockerRunning: running, unmeasured: docker == nil ? [.docker] : [], protection: list)
    }

    private func report(_ current: SizeSnapshot, _ history: [SizeSnapshot], running: Bool = true) -> GrowthReport? {
        GrowthReport(current: current, history: history, dockerRunning: running)
    }

    private func docker(_ report: GrowthReport?) -> Int64? { report?.categories.first { $0.type == .docker }?.growth }

    func testBaseline() {
        XCTAssertNil(report(snapshot(0, docker: 8 * gb), []))
        XCTAssertNil(report(snapshot(0, docker: 8 * gb), [snapshot(0, docker: gb)]), "aynı gün kendisiyle karşılaşmaz")
        let result = report(snapshot(0, docker: 10 * gb), [snapshot(30, docker: 0), snapshot(8, docker: 2 * gb), snapshot(3, docker: 5 * gb)])
        XCTAssertEqual(docker(result), 8 * gb)
        XCTAssertEqual(result?.days, 8)
        XCTAssertEqual(docker(report(snapshot(0, docker: 8 * gb), [snapshot(7, docker: 10 * gb), snapshot(4, docker: 0)])), 8 * gb)
    }

    func testNoFalseGrowth() throws {
        XCTAssertNil(docker(report(snapshot(0, docker: 20 * gb), [snapshot(7)])), "Docker o gün ölçülmemişti")
        XCTAssertEqual(report(snapshot(0, docker: 20 * gb, user: gb), [snapshot(7, user: 30 * gb, running: false)])?.categories.count, 0)
        XCTAssertNil(report(snapshot(0, docker: 9 * gb), [snapshot(7, docker: 0, access: false)]), "izin sonradan verildi")
        XCTAssertNil(report(snapshot(0, docker: 9 * gb), [snapshot(7, docker: 0, protected: ["/a"])]), "koruma kaldırıldı")
        XCTAssertEqual(docker(report(snapshot(0, docker: 9 * gb, protected: ["/a"]), [snapshot(7, docker: 0)])), 9 * gb)
        XCTAssertEqual(report(snapshot(0, docker: 2 * gb), [snapshot(7, docker: 9 * gb)])?.categories.count, 0)
        var old = snapshot(7, docker: 0)
        old.layout = 0
        XCTAssertNil(report(snapshot(0, docker: 9 * gb), [old]))
    }

    func testStoreKeepsLowestOfTheDay() throws {
        let day = Calendar.current.startOfDay(for: now).addingTimeInterval(-86_400 * 5 + 3_600)
        var before = snapshot(0, docker: 8 * gb, items: ["/docker/a": 5 * gb, "/docker/b": 3 * gb])
        var after = snapshot(0, docker: gb, items: ["/docker/b": gb])
        before.date = day
        after.date = day
        let merged = GrowthStore.adding(after, to: GrowthStore.adding(before, to: []))
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].categories["docker"]?.total, gb)
        XCTAssertEqual(GrowthStore.adding(before, to: merged), merged, "aynı gün yeniden büyüme tabanı silmez")
        XCTAssertEqual((0..<60).reduce([SizeSnapshot]()) { GrowthStore.adding(snapshot(Double($1), docker: 1), to: $0) }.count, 35)
    }

    func testDiskAlert() {
        func alerts(_ free: Int64, _ hours: Double?) -> Bool {
            DiskAlertPolicy.shouldAlert(free: free * gb, thresholdGB: 20, last: hours.map { now.addingTimeInterval(-$0 * 3_600) }, now: now)
        }
        XCTAssertTrue(alerts(19, nil))
        XCTAssertFalse(alerts(20, nil))
        XCTAssertFalse(alerts(5, 23))
        XCTAssertTrue(alerts(5, 24))
        XCTAssertEqual(DiskAlertPolicy.shortFree(119_170_000_000), "119 GB")
    }
}
