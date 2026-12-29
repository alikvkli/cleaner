import Foundation

// MARK: - Baloncuk Yerleşimi
// Daireleri büyükten küçüğe, birbirine değecek ama binmeyecek şekilde merkeze yakın dizer.

enum BubblePacking {
    struct Circle: Equatable {
        var x: Double
        var y: Double
        var r: Double
    }

    /// Ağırlıkları (byte) alana sığan dairelere çevirir. Sonuç, girdiyle aynı sıradadır.
    static func layout(weights: [Double], width: Double, height: Double, gap: Double = 8) -> [Circle] {
        guard let heaviest = weights.max(), heaviest > 0, width > 0, height > 0 else { return [] }
        // Alan boyutla orantılı; çok küçükler de tıklanabilir kalsın diye alt sınır var
        let unit = weights.map { max(($0 / heaviest).squareRoot(), 0.23) }
        let order = unit.indices.sorted { unit[$0] == unit[$1] ? $0 < $1 : unit[$0] > unit[$1] }
        let spacing = 0.02
        let packed = pack(order.map { unit[$0] + spacing }, aspect: width / height)

        let minX = packed.map { $0.x - $0.r }.min()!, maxX = packed.map { $0.x + $0.r }.max()!
        let minY = packed.map { $0.y - $0.r }.min()!, maxY = packed.map { $0.y + $0.r }.max()!
        // Az sayıda baloncuk ekranı kaplamasın
        let scale = min((width - gap * 2) / (maxX - minX), (height - gap * 2) / (maxY - minY), min(width, height) * 0.30)

        var result = [Circle](repeating: Circle(x: 0, y: 0, r: 0), count: weights.count)
        for (slot, index) in order.enumerated() {
            let c = packed[slot]
            result[index] = Circle(
                x: width / 2 + (c.x - (minX + maxX) / 2) * scale,
                y: height / 2 + (c.y - (minY + maxY) / 2) * scale,
                r: max((c.r - spacing) * scale, 1)
            )
        }
        return result
    }

    /// Her daire, yerleşmiş iki daireye teğet konumlar arasından merkeze en yakın boş yere konur
    private static func pack(_ radii: [Double], aspect: Double) -> [Circle] {
        var placed: [Circle] = []
        for r in radii {
            guard let first = placed.first else {
                placed.append(Circle(x: 0, y: 0, r: r))
                continue
            }
            // İlk dairenin sağı her zaman geçerli bir başlangıç değilse en sağa konur (yedek)
            var best = Circle(x: placed.map { $0.x + $0.r }.max()! + r, y: 0, r: r)
            var bestScore = Double.infinity
            func consider(_ x: Double, _ y: Double) {
                let score = x * x / (aspect * aspect) + y * y
                guard score < bestScore,
                      placed.allSatisfy({ hypot($0.x - x, $0.y - y) >= $0.r + r - 1e-9 }) else { return }
                bestScore = score
                best = Circle(x: x, y: y, r: r)
            }
            if placed.count == 1 { consider(first.r + r, 0) }
            for i in placed.indices {
                for j in placed.indices where j > i {
                    let a = placed[i], b = placed[j]
                    let ra = a.r + r, rb = b.r + r
                    let dx = b.x - a.x, dy = b.y - a.y
                    let d = hypot(dx, dy)
                    guard d > 0, d <= ra + rb else { continue }
                    let k = (ra * ra - rb * rb + d * d) / (2 * d)
                    let h2 = ra * ra - k * k
                    guard h2 >= 0 else { continue }
                    let h = h2.squareRoot()
                    for side in [1.0, -1.0] {
                        consider(a.x + (k * dx - side * h * dy) / d, a.y + (k * dy + side * h * dx) / d)
                    }
                }
            }
            placed.append(best)
        }
        return placed
    }
}
