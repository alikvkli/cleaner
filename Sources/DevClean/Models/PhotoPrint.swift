import Foundation

// MARK: - Fotoğraf Parmak İzi
// 17×16 gri örnek: komşu noktaların hangisi daha açık? Yeniden boyutlandırma ve sıkıştırma bunu az değiştirir.

struct PhotoPrint: Equatable, Sendable {
    static let width = 17, height = 16

    let luma: [UInt8]
    let aspect: Double
    let pixels: Int
    private let bits: [UInt64]
    /// Ortalaması 0, uzunluğu 1 olan örnek; çarpımı iki fotoğrafın korelasyonudur
    private let normalized: [Float]
    /// Düz renkli görüntüler ve boş sayfalar birbirine benzer görünür; karşılaştırılmaz
    let hasDetail: Bool

    init?(luma: [UInt8], pixelWidth: Int, pixelHeight: Int) {
        guard luma.count == Self.width * Self.height, pixelWidth > 0, pixelHeight > 0 else { return nil }
        self.luma = luma
        aspect = Double(pixelWidth) / Double(pixelHeight)
        pixels = pixelWidth * pixelHeight
        var bits = [UInt64](repeating: 0, count: 4)
        var edges = 0
        for y in 0..<Self.height {
            for x in 0..<(Self.width - 1) {
                let difference = Int(luma[y * Self.width + x]) - Int(luma[y * Self.width + x + 1])
                let i = y * (Self.width - 1) + x
                if difference > 2 { bits[i / 64] |= 1 << UInt64(i % 64) }
                if abs(difference) > 2 { edges += 1 }
            }
        }
        self.bits = bits
        let mean = Float(luma.reduce(0) { $0 + Int($1) }) / Float(luma.count)
        let centered = luma.map { Float($0) - mean }
        let length = centered.reduce(0) { $0 + $1 * $1 }.squareRoot()
        normalized = length > 0 ? centered.map { $0 / length } : centered
        hasDetail = edges >= 64
    }

    func isSimilar(to other: PhotoPrint) -> Bool {
        guard hasDetail, other.hasDetail, abs(aspect - other.aspect) <= 0.03 * max(aspect, other.aspect) else { return false }
        var distance = 0
        for i in 0..<4 { distance += (bits[i] ^ other.bits[i]).nonzeroBitCount }
        guard distance <= 40 else { return false }
        var correlation: Float = 0
        for i in normalized.indices { correlation += normalized[i] * other.normalized[i] }
        guard correlation >= 0.97 else { return false }
        // Aynı düzendeki farklı ışık elenir
        var difference = 0
        for i in luma.indices { difference += abs(Int(luma[i]) - Int(other.luma[i])) }
        return difference <= 12 * luma.count
    }

    /// Her fotoğraf grubun en iyisiyle karşılaştırılır. Zincirleme benzerlik farklı kareleri birleştirmesin.
    static func group(_ photos: [(file: DuplicateFile, print: PhotoPrint)]) -> [DuplicateGroup] {
        let sorted = photos.sorted { DuplicateGroup.isBetterOriginal($0.file, than: $1.file) }
        var used = [Bool](repeating: false, count: sorted.count)
        var result: [DuplicateGroup] = []
        for i in sorted.indices where !used[i] {
            if Task.isCancelled { return [] }
            var files = [sorted[i].file]
            for j in (i + 1)..<max(sorted.count, i + 1) where !used[j] && sorted[i].print.isSimilar(to: sorted[j].print) {
                used[j] = true
                files.append(sorted[j].file)
            }
            if files.count > 1 { result.append(DuplicateGroup(id: "foto-\(sorted[i].file.path)", files: files)) }
        }
        return result.sorted { $0.extraSize == $1.extraSize ? $0.original.path < $1.original.path : $0.extraSize > $1.extraSize }
    }
}
