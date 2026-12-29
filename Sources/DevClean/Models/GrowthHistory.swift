import Foundation

// MARK: - Boyut Kaydı
// Her taramanın boyutları saklanır; "son 7 günde ne büyüdü?" bunlardan hesaplanır.
// Ölçülemeyen kategori 0 değil "bilinmiyor" sayılır: Docker kapalıyken yapılan tarama, açılınca sahte artış üretmez.

struct SizeSnapshot: Codable, Equatable {
    struct Category: Codable, Equatable {
        var total: Int64
        /// Öğe kimliği → boyut; küçükler tutulmaz
        var items: [String: Int64]
    }

    /// Kategoriler yeniden düzenlenince artırılır; eski düzenin kayıtları karşılaştırılmaz
    static let currentLayout = 1
    static let minItemSize: Int64 = 10_000_000

    var layout = SizeSnapshot.currentLayout
    var date: Date
    var hasFullDiskAccess: Bool
    var protectedPaths: Set<String>
    var categories: [String: Category]

    init(results: [ScanResult], date: Date, hasFullDiskAccess: Bool, dockerRunning: Bool,
         unmeasured: Set<CategoryType>, protection: ProtectionList) {
        self.date = date
        self.hasFullDiskAccess = hasFullDiskAccess
        protectedPaths = Set(protection.items.map(\.path))
        categories = [:]
        for result in results where !unmeasured.contains(result.categoryType) {
            var items: [String: Int64] = [:]
            for t in result.targets where t.size >= Self.minItemSize { items[t.protectionPath, default: 0] += t.size }
            for s in result.scannedTargets where s.size >= Self.minItemSize { items[s.path.path, default: 0] += s.size }
            categories[Self.key(result.categoryType, dockerRunning: dockerRunning)] = Category(total: result.totalSize, items: items)
        }
    }

    /// Docker kapalıyken bütün verisi "Uygulama Verileri"nde tek satırdır; iki durum birbiriyle karşılaştırılmaz
    static func key(_ type: CategoryType, dockerRunning: Bool) -> String {
        type == .userData && !dockerRunning ? "userData.dockerStopped" : type.rawValue
    }

    /// Bu kayıt, yeni taramaya karşı sahte artış üretmeden kullanılabilir mi?
    /// Yeni eklenen koruma yalnızca küçültür; kaldırılmış koruma ise eski öğeyi yeni gibi gösterirdi.
    func isComparable(to newer: SizeSnapshot) -> Bool {
        layout == newer.layout && hasFullDiskAccess == newer.hasFullDiskAccess && protectedPaths.isSubset(of: newer.protectedPaths)
    }

    /// Aynı günün taramalarından en düşük boyutlar kalır; temizlik sonrası yeniden büyüme böylece görülür
    func mergingLowest(_ newer: SizeSnapshot) -> SizeSnapshot {
        guard isComparable(to: newer) else { return newer }
        var merged = newer
        merged.date = min(date, newer.date)
        for (key, old) in categories {
            guard let new = newer.categories[key] else { merged.categories[key] = old; continue }
            // Kayıtta olmayan öğe küçük demektir: iki taramada da bulunanlar kalır
            let items = old.items.reduce(into: [String: Int64]()) { r, item in
                if let size = new.items[item.key] { r[item.key] = min(size, item.value) }
            }
            merged.categories[key] = Category(total: min(old.total, new.total), items: items)
        }
        return merged
    }
}

// MARK: - Büyüme Raporu

struct GrowthReport {
    static let minCategoryGrowth: Int64 = 300_000_000
    static let minItemGrowth: Int64 = 200_000_000

    struct Row: Identifiable {
        let type: CategoryType
        let growth: Int64
        var id: CategoryType { type }
    }

    let days: Int
    let categories: [Row]
    /// Öğe kimliği → artış
    let items: [String: Int64]

    var total: Int64 { categories.reduce(0) { $0 + $1.growth } }

    /// Dönem içindeki en düşük boyuta göre artış: arada temizlik yapıldıysa sonrasında büyüyen kısım sayılır.
    /// - Returns: Başka bir günden karşılaştırılabilir kayıt yoksa nil
    init?(current: SizeSnapshot, history: [SizeSnapshot], dockerRunning: Bool, calendar: Calendar = .current) {
        let past = history.filter {
            $0.date < current.date && !calendar.isDate($0.date, inSameDayAs: current.date) && $0.isComparable(to: current)
        }.sorted { $0.date < $1.date }
        func age(_ s: SizeSnapshot) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: s.date), to: calendar.startOfDay(for: current.date)).day ?? 0
        }
        // En az 7 günlük en yeni kayıt; yoksa eldeki en eski
        guard let base = past.last(where: { age($0) >= 7 }) ?? past.first else { return nil }
        let window = past.filter { $0.date >= base.date }

        var rows: [Row] = []
        var items: [String: Int64] = [:]
        for type in CategoryType.allCases {
            let key = SizeSnapshot.key(type, dockerRunning: dockerRunning)
            let old = window.compactMap { $0.categories[key] }
            // Dönemin başında ölçülmemişse artış bilinemez
            guard let now = current.categories[key], base.categories[key] != nil, let lowest = old.map(\.total).min() else { continue }
            let growth = now.total - lowest
            if growth >= GrowthReport.minCategoryGrowth { rows.append(Row(type: type, growth: growth)) }
            for (id, size) in now.items {
                let diff = size - (old.map { $0.items[id] ?? 0 }.min() ?? 0)
                if diff >= GrowthReport.minItemGrowth { items[id] = diff }
            }
        }
        days = age(base)
        categories = rows.sorted { $0.growth > $1.growth }
        self.items = items
    }

    /// "Son 7 günde" / "Dünden beri"
    var period: String { days <= 1 ? "Dünden beri" : "Son \(days) günde" }
}
