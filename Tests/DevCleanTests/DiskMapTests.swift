import XCTest

final class DiskMapTests: XCTestCase {
    private let mb: Int64 = 1_000_000

    private func sampleRoot() -> DiskNode {
        var builder = DiskTreeBuilder()
        builder.enter("/h", level: 0, size: 0)
        builder.enter("/h/a", level: 1, size: 0)
        builder.file(size: 5 * mb, level: 2) { "/h/a/big" }
        builder.file(size: 10, level: 2) { XCTFail("küçük dosyada yol üretilmemeli"); return "" }
        builder.enter("/h/a/X.app", level: 2, size: 0)
        builder.enter("/h/a/X.app/C", level: 3, size: 0)
        builder.file(size: 7 * mb, level: 4) { XCTFail("paketin içi listelenmemeli"); return "" }
        builder.leave(level: 1)
        builder.enter("/h/tiny", level: 1, size: 100) // kapanışı gelmeyen, okunamayan klasör
        builder.file(size: 2 * mb, level: 1) { "/h/f" }
        builder.leave(level: 0)
        return DiskMapService.root(builder.roots, names: ["/h": "Ev"], used: 100 * mb)
    }

    func testTree() throws {
        let root = sampleRoot(), home = try XCTUnwrap(root.node(at: "/h")), app = try XCTUnwrap(root.node(at: "/h/a/X.app"))
        XCTAssertEqual(root.size, 100 * mb)
        XCTAssertEqual(root.children.reduce(0) { $0 + $1.size }, 100 * mb, "ölçülemeyen alan da gösterilir")
        XCTAssertEqual(home.size, 14 * mb + 110)
        XCTAssertEqual(home.children.map(\.name), ["a", "f"])
        XCTAssertEqual(home.smallCount, 1)
        XCTAssertEqual(app.kind, .package)
        XCTAssertFalse(app.canEnter)
        XCTAssertNil(root.node(at: "/h/ab"))
    }

    func testRemovingUpdatesParents() {
        var root = sampleRoot()
        root.remove("/h/a")
        XCTAssertEqual(root.size, 88 * mb - 10)
        XCTAssertEqual(root.node(at: "/h")?.size, 2 * mb + 100)
        root.remove("/yok/x")
        XCTAssertEqual(root.size, 88 * mb - 10)
    }

    func testSelectionNeverCountsTwice() throws {
        let root = sampleRoot(), big = try XCTUnwrap(root.node(at: "/h/a/big")), a = try XCTUnwrap(root.node(at: "/h/a"))
        var selection = DiskSelection()
        selection.toggle(big)
        XCTAssertGreaterThan(selection.level(of: a), 0.4)
        selection.toggle(a)
        selection.toggle(big)
        XCTAssertEqual(selection.items.map(\.path), ["/h/a"])
        XCTAssertEqual(selection.size, 12 * mb + 10)
    }

    func testSizeCountsHardLinksOnceAndSkipsSymlinks() throws {
        let folder = try TestFolder()
        try folder.write("a/f", Data(repeating: 7, count: 1_000_000))
        try folder.write("dis/g", Data(repeating: 7, count: 5_000_000))
        try folder.shell("ln a/f a/ikinci; ln -s ../dis a/bag")
        let size = FileSizeService.size(at: folder["a"])
        XCTAssertGreaterThanOrEqual(size, 1_000_000)
        XCTAssertLessThan(size, 1_200_000)
    }
}
