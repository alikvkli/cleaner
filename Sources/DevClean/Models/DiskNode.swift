import Foundation

// MARK: - Disk Ağacı

struct DiskNode: Identifiable, Equatable {
    enum Kind: Equatable {
        case folder
        /// Uygulama, fotoğraf kütüphanesi gibi: Finder'da tek parça görünür, içine girilmez
        case package
        case file
        /// Ölçülemeyen veya macOS'a ait alan; gerçek bir yolu yoktur
        case remainder
    }

    let path: String
    var name: String
    var size: Int64
    let kind: Kind
    var children: [DiskNode] = []
    /// Tek tek tutulmayacak kadar küçük öğeler
    var smallSize: Int64 = 0
    var smallCount = 0

    var id: String { path }
    var canEnter: Bool { kind == .folder && !children.isEmpty }

    /// Kökten başlayarak verilen yola iner
    func node(at path: String) -> DiskNode? {
        if path == self.path { return self }
        guard let next = children.first(where: { path == $0.path || path.hasPrefix($0.path + "/") }) else { return nil }
        return next.node(at: path)
    }

    /// Öğeyi çıkarır ve üst klasörlerin boyutunu düşürür
    @discardableResult
    mutating func remove(_ path: String) -> Int64 {
        if let i = children.firstIndex(where: { $0.path == path }) {
            let removed = children.remove(at: i).size
            size -= removed
            return removed
        }
        guard let i = children.firstIndex(where: { path.hasPrefix($0.path + "/") }) else { return 0 }
        let removed = children[i].remove(path)
        size -= removed
        children.sort { $0.size > $1.size }
        return removed
    }
}

// MARK: - Ağacı Kuran

/// Dosya sistemi gezgininden gelen olayları ağaca çevirir. Milyonlarca dosya bellekte tutulmaz:
/// sınırın altındakiler yalnızca toplama eklenir.
struct DiskTreeBuilder {
    static let packages: Set<String> = [
        "app", "photoslibrary", "photolibrary", "musiclibrary", "tvlibrary", "imovielibrary", "fcpbundle", "logicx",
        "band", "xcarchive", "framework", "bundle", "xcodeproj", "xcworkspace", "sparsebundle", "utm", "pvm"
    ]

    private struct Frame {
        var node: DiskNode
        let level: Int
        let isInsidePackage: Bool
    }

    let minSize: Int64
    private var stack: [Frame] = []
    private(set) var roots: [DiskNode] = []
    private(set) var measured: Int64 = 0

    init(minSize: Int64 = 1_000_000) { self.minSize = minSize }

    mutating func enter(_ path: String, level: Int, size: Int64) {
        leave(level: level)
        let name = (path as NSString).lastPathComponent
        let parent = stack.last
        let isPackage = level > 0 && Self.packages.contains((name as NSString).pathExtension.lowercased())
        measured += size
        stack.append(Frame(
            node: DiskNode(path: path, name: name, size: size, kind: isPackage ? .package : .folder), level: level,
            isInsidePackage: parent.map { $0.isInsidePackage || $0.node.kind == .package } ?? false
        ))
    }

    /// Yol yalnızca gerektiğinde üretilir (küçük dosyalarda metin oluşturulmaz)
    mutating func file(size: Int64, level: Int, path: () -> String) {
        leave(level: level)
        guard let top = stack.indices.last else { return }
        measured += size
        if size >= minSize, !stack[top].isInsidePackage, stack[top].node.kind == .folder {
            let path = path()
            add(DiskNode(path: path, name: (path as NSString).lastPathComponent, size: size, kind: .file), to: top)
        } else {
            addSmall(size, to: top)
        }
    }

    /// Verilen düzeydeki ve altındaki açık klasörleri kapatır
    mutating func leave(level: Int) {
        while let frame = stack.last, frame.level >= level {
            stack.removeLast()
            var node = frame.node
            node.children.sort { $0.size > $1.size }
            guard let top = stack.indices.last else { roots.append(node); continue }
            if node.size >= minSize, !frame.isInsidePackage {
                add(node, to: top)
            } else {
                addSmall(node.size, to: top)
            }
        }
    }

    private mutating func add(_ node: DiskNode, to index: Int) {
        stack[index].node.size += node.size
        stack[index].node.children.append(node)
    }

    private mutating func addSmall(_ size: Int64, to index: Int) {
        stack[index].node.size += size
        stack[index].node.smallSize += size
        stack[index].node.smallCount += 1
    }
}

// MARK: - Seçim

/// Bir klasör seçiliyse içindekiler ayrıca tutulmaz; hiçbir şey iki kez sayılmaz veya taşınmaz.
struct DiskSelection: Equatable {
    private(set) var items: [DiskNode] = []

    var size: Int64 { items.reduce(0) { $0 + $1.size } }

    func contains(_ path: String) -> Bool { items.contains { $0.path == path } }
    /// Üst klasörü seçili olduğu için seçili sayılan öğe
    func isInsideSelected(_ path: String) -> Bool { items.contains { path.hasPrefix($0.path + "/") } }

    mutating func toggle(_ node: DiskNode) {
        if contains(node.path) {
            items.removeAll { $0.path == node.path }
        } else if !isInsideSelected(node.path) {
            items.removeAll { $0.path.hasPrefix(node.path + "/") }
            items.append(DiskNode(path: node.path, name: node.name, size: node.size, kind: node.kind))
        }
    }

    mutating func remove(_ paths: Set<String>) { items.removeAll { paths.contains($0.path) } }

    /// Baloncuktaki sıvı: öğenin ne kadarı seçili
    func level(of node: DiskNode) -> Double {
        if contains(node.path) || isInsideSelected(node.path) { return 1 }
        let inside = items.filter { $0.path.hasPrefix(node.path + "/") }.reduce(Int64(0)) { $0 + $1.size }
        return node.size > 0 ? min(Double(inside) / Double(node.size), 1) : 0
    }
}
