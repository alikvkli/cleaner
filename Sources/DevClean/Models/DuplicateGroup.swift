import Foundation

// MARK: - Kopya Grubu

struct DuplicateFile: Identifiable, Equatable, Sendable {
    let path: String
    let size: Int64
    let created: Date
    let modified: Date
    /// Finder'da çoğaltılan dosyalar diskte aynı alanı paylaşabilir; silmek çok az yer açar
    var sharesStorage = false
    /// Yalnızca fotoğraflarda dolu
    var pixels = 0

    var id: String { path }
    var name: String { (path as NSString).lastPathComponent }
}

struct DuplicateGroup: Identifiable, Equatable, Sendable {
    /// İçeriğin özeti
    let id: String
    /// İlk dosya, kalması önerilendir
    private(set) var files: [DuplicateFile]
    private(set) var selected: Set<String> = []

    init(id: String, files: [DuplicateFile]) {
        self.id = id
        self.files = files.sorted { Self.isBetterOriginal($0, than: $1) }
    }

    var original: DuplicateFile { files[0] }
    var selectedFiles: [DuplicateFile] { files.filter { selected.contains($0.path) } }

    /// Biri kalıp diğerleri silinince açılacağı kesin olan yer
    var extraSize: Int64 { Self.freed(files.dropFirst()) }
    var selectedSize: Int64 { Self.freed(selectedFiles[...]) }

    private static func freed(_ files: ArraySlice<DuplicateFile>) -> Int64 {
        files.reduce(0) { $0 + ($1.sharesStorage ? 0 : $1.size) }
    }

    /// Seçilmemiş son kopya seçilemez: en az biri hep kalır
    func canToggle(_ path: String) -> Bool { selected.contains(path) || files.count - selected.count > 1 }

    mutating func toggle(_ path: String) {
        guard files.contains(where: { $0.path == path }), canToggle(path) else { return }
        if selected.remove(path) == nil { selected.insert(path) }
    }

    mutating func selectExtras() { selected = Set(files.dropFirst().map(\.path)) }
    mutating func clearSelection() { selected = [] }

    mutating func remove(_ paths: Set<String>) {
        files.removeAll { paths.contains($0.path) }
        selected.subtract(paths)
    }

    // MARK: Hangisi kalsın?

    /// İndirilenler'de olmayan, adında kopya izi bulunmayan ve en eski dosya asıl sayılır
    static func isBetterOriginal(_ a: DuplicateFile, than b: DuplicateFile) -> Bool {
        // Benzer fotoğraflarda önce çözünürlük, sonra dosya boyutu
        if a.pixels != b.pixels { return a.pixels > b.pixels }
        if a.pixels > 0, a.size != b.size { return a.size > b.size }
        let ka = (inDownloads(a), looksCopied(a.name) ? 1 : 0), kb = (inDownloads(b), looksCopied(b.name) ? 1 : 0)
        if ka != kb { return ka < kb }
        if a.created != b.created { return a.created < b.created }
        return a.path < b.path
    }

    private static func inDownloads(_ file: DuplicateFile) -> Int { file.path.contains("/Downloads/") ? 1 : 0 }

    /// "rapor (1).pdf", "rapor kopyası.pdf", "rapor copy 2.pdf"
    static func looksCopied(_ name: String) -> Bool {
        let base = (name as NSString).deletingPathExtension.lowercased()
        return base.range(of: #"(\(\d+\)|[ _-](kopyası|kopya|copy)( \d+)?)$"#, options: .regularExpression) != nil
    }
}
