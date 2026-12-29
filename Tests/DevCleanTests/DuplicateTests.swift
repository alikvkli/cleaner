import CoreGraphics
import ImageIO
import XCTest

final class DuplicateTests: XCTestCase {
    private let size = 2_000_000

    func testOnlyIdenticalUserFilesAreGrouped() throws {
        let home = try TestFolder()
        let data = Data(repeating: 1, count: size)
        var middle = data
        middle[size / 2] = 9 // baş ve son parça aynı
        for path in ["Documents/rapor.pdf", "Downloads/rapor (1).pdf", "Desktop/baska.pdf", "Documents/proje/x.bin", "Documents/web/node_modules/y.bin",
                     "Documents/Foto.photoslibrary/z.bin", "Documents/koru/k.bin", "Documents/.gizli"] { try home.write(path, data) }
        try home.write("Documents/orta.pdf", middle)
        try home.write("Documents/kucuk1")
        try home.write("Documents/kucuk2")
        try home.write("Documents/proje/.git/HEAD")
        try home.write("Documents/web/package.json")
        try home.shell("cd Documents; ln rapor.pdf baglanti.pdf; ln -s rapor.pdf kisayol.pdf")
        var protection = ProtectionList()
        protection.add(ProtectedItem(path: home["Documents/koru"].path, name: ""))

        let scan = DuplicateFinder.candidates(in: ["Desktop", "Documents", "Downloads", "Yok"].map { home[$0] }, protection: protection)
        XCTAssertEqual(scan.files.count, 4, "\(scan.files.map(\.name))")
        XCTAssertEqual(scan.skippedProjects, 2)
        XCTAssertTrue(scan.unreadable.isEmpty, "olmayan klasör hata değildir")

        let groups = DuplicateFinder.groups(scan.files)
        XCTAssertEqual(groups.count, 1)
        var group = try XCTUnwrap(groups.first)
        XCTAssertEqual(group.files.count, 3)
        XCTAssertEqual(group.files.last?.name, "rapor (1).pdf", "İndirilenler'deki kopya en sondadır")

        group.selectExtras()
        XCTAssertFalse(group.selected.contains(group.original.path))
        XCTAssertNil(DuplicateFinder.blockReason(group.files[2], in: group))
        try Data([1]).write(to: URL(fileURLWithPath: group.original.path))
        XCTAssertNotNil(DuplicateFinder.blockReason(group.files[2], in: group), "kalacak kopya değiştiyse taşınmaz")
        try FileManager.default.removeItem(atPath: group.original.path)
        XCTAssertNotNil(DuplicateFinder.blockReason(group.files[2], in: group), "kalacak kopya yoksa taşınmaz")
    }

    func testUnreadableFolderIsReported() throws {
        let home = try TestFolder()
        try home.shell("mkdir Kapali; chmod 000 Kapali")
        defer { try? home.shell("chmod 700 Kapali") }
        XCTAssertEqual(DuplicateFinder.candidates(in: [home["Kapali"]], protection: ProtectionList()).unreadable.count, 1)
    }

    private func file(_ path: String, created: Double = 1, size: Int64 = 5, shared: Bool = false, pixels: Int = 0) -> DuplicateFile {
        DuplicateFile(path: path, size: size, created: Date(timeIntervalSince1970: created), modified: Date(), sharesStorage: shared, pixels: pixels)
    }

    func testLastCopyCannotBeSelected() {
        var group = DuplicateGroup(id: "", files: [file("/a"), file("/b"), file("/c")])
        for path in ["/a", "/b", "/c"] { group.toggle(path) }
        XCTAssertEqual(group.selected, ["/a", "/b"])
        XCTAssertFalse(group.canToggle("/c"))
        group.remove(["/a"])
        XCTAssertEqual(group.files.count, 2)
    }

    func testChoiceOfOriginal() {
        XCTAssertEqual(DuplicateGroup(id: "", files: [file("/a/x copy.mov", created: 1), file("/a/x.mov", created: 9)]).original.name, "x.mov")
        XCTAssertEqual(DuplicateGroup(id: "", files: [file("/a/y", created: 9), file("/b/y", created: 1)]).original.path, "/b/y")
        XCTAssertEqual(DuplicateGroup(id: "", files: [file("/z", size: 3, pixels: 9), file("/Downloads/a", size: 7, pixels: 9)]).original.path, "/Downloads/a")
        XCTAssertEqual(DuplicateGroup(id: "", files: [file("/a", shared: true), file("/b", shared: true)]).extraSize, 0)
        XCTAssertTrue(["a (2).pdf", "a kopyası.pdf", "a copy 3.pdf"].allSatisfy(DuplicateGroup.looksCopied))
        XCTAssertFalse(["photocopy.pdf", "2024 (final).pdf", "copy.pdf"].contains(where: DuplicateGroup.looksCopied))
    }

    // MARK: Benzer fotoğraflar

    /// Birkaç renkli daireden oluşan bir "fotoğraf"
    private func writePhoto(_ url: URL, seed: Int, width: Int, height: Int, type: String) throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        var state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 | 1
        func random() -> CGFloat {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return CGFloat(state % 1000) / 1000
        }
        let w = CGFloat(width), h = CGFloat(height)
        context.setFillColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        for _ in 0..<24 {
            let shade = random(), radius = (0.08 + random() * 0.2) * w
            context.setFillColor(red: shade, green: shade, blue: shade, alpha: 1)
            context.fillEllipse(in: CGRect(x: random() * w - radius / 2, y: random() * h - radius / 2, width: radius, height: radius))
        }
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, type as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    func testPhotosAreReadAndGrouped() async throws {
        let folder = try TestFolder()
        try writePhoto(folder["buyuk.jpg"], seed: 1, width: 1600, height: 1200, type: "public.jpeg")
        try writePhoto(folder["kucuk.png"], seed: 1, width: 800, height: 600, type: "public.png")
        try writePhoto(folder["baska.jpg"], seed: 2, width: 1600, height: 1200, type: "public.jpeg")
        try folder.write("bozuk.jpg")
        let files = DuplicateFinder.candidates(in: [folder.url], protection: ProtectionList(), minSize: 1, extensions: PhotoFinder.extensions).files
        XCTAssertEqual(files.count, 4)
        let groups = await PhotoFinder.groups(files) { _, _ in }
        XCTAssertEqual(groups.map { $0.files.map(\.name) }, [["buyuk.jpg", "kucuk.png"]])
        XCTAssertEqual(groups.first?.selected, [], "fotoğraf kendiliğinden seçilmez")
    }

    func testBlankPagesAreNotSimilar() throws {
        let blank = try XCTUnwrap(PhotoPrint(luma: [UInt8](repeating: 250, count: PhotoPrint.width * PhotoPrint.height), pixelWidth: 10, pixelHeight: 10))
        XCTAssertFalse(blank.isSimilar(to: blank))
        XCTAssertNil(PhotoPrint(luma: [], pixelWidth: 1, pixelHeight: 1))
    }
}
