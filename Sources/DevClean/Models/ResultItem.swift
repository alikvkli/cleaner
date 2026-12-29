import Foundation

// MARK: - Sonuç Öğesi
// Kategori içeriği iki gruba ayrılır: güvenle temizlenebilenler ve kullanıcının gözden geçirmesi gerekenler.

struct ResultItem: Identifiable {
    let id: UUID
    let title: String
    let detail: String
    let path: String
    let size: Int64
    let isSelected: Bool
    let risk: RiskLevel
    /// Sağ tık menüsündeki koruma seçenekleri
    let protect: [ProtectOption]
    let toggle: () -> Void

    var needsReview: Bool { risk == .high }
}

struct ProtectOption: Identifiable {
    let title: String
    let item: ProtectedItem
    var id: String { title }

    static func project(_ root: URL) -> ProtectOption {
        ProtectOption(title: "“\(root.lastPathComponent)” Projesini Koru",
                      item: ProtectedItem(path: root.path, name: root.lastPathComponent))
    }
}

extension ResultItem {
    @MainActor
    static func items(for result: ScanResult, viewModel: DashboardViewModel) -> [ResultItem] {
        let type = result.categoryType
        let growth = viewModel.growth
        /// "+2,1 GB · " — son dönemde belirgin büyüyen öğeler
        func grown(_ id: String) -> String {
            growth?.items[id].map { "+\(ByteFormatter.format($0)) · " } ?? ""
        }
        let fixed = result.targets.filter { $0.exists && $0.size > 0 }.map { t in
            ResultItem(
                id: t.id, title: t.name,
                detail: grown(t.protectionPath) + describe(t.riskLevel, t.description),
                path: t.path.path, size: t.size, isSelected: t.isSelected,
                risk: t.riskLevel,
                protect: [ProtectOption(title: "Bunu Bir Daha Önerme", item: ProtectedItem(path: t.protectionPath, name: t.name))]
            ) { viewModel.toggleTarget(t.id, in: type) }
        }
        let scanned = result.scannedTargets.map { s in
            ResultItem(
                id: s.id, title: s.displayName,
                detail: grown(s.path.path) + (s.isTrackedByGit ? "Git'te takip ediliyor; Çöp Kutusu'na taşınır"
                    : (s.lastUsedDescription ?? "Proje derleme / bağımlılık dizini")),
                path: s.path.path, size: s.size, isSelected: s.isSelected,
                risk: s.needsReview ? .high : s.riskLevel,
                protect: [
                    ProtectOption(title: "Bunu Bir Daha Önerme",
                                  item: ProtectedItem(path: s.path.path, name: s.displayName)),
                    .project(s.projectRoot)
                ]
            ) { viewModel.toggleScannedTarget(s.id, in: type) }
        }
        return (fixed + scanned).sorted { $0.size > $1.size }
    }

    private static func describe(_ risk: RiskLevel, _ text: String) -> String {
        risk == .medium ? "Yeniden indirilir · \(text)" : text
    }
}

extension [ResultItem] {
    var totalSize: Int64 { reduce(0) { $0 + $1.size } }
}
