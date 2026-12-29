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
    let isManual: Bool
    let toggle: () -> Void

    var needsReview: Bool { risk == .high }
}

extension ResultItem {
    @MainActor
    static func items(for result: ScanResult, viewModel: DashboardViewModel) -> [ResultItem] {
        let type = result.categoryType
        let fixed = result.targets.filter { $0.exists && $0.size > 0 }.map { t in
            ResultItem(
                id: t.id, title: t.name,
                detail: t.isManual ? "Ayarlardan kaldırılır" : describe(t.riskLevel, t.description),
                path: t.path.path, size: t.size, isSelected: t.isSelected,
                risk: t.isManual ? .high : t.riskLevel, isManual: t.isManual
            ) { viewModel.toggleTarget(t.id, in: type) }
        }
        let scanned = result.scannedTargets.map { s in
            ResultItem(
                id: s.id, title: "\(s.parentProject)/\(s.patternName)",
                detail: s.isTrackedByGit ? "Git'te takip ediliyor; Çöp Kutusu'na taşınır"
                    : (s.lastUsedDescription ?? "Proje derleme / bağımlılık dizini"),
                path: s.path.path, size: s.size, isSelected: s.isSelected,
                risk: s.needsReview ? .high : s.riskLevel, isManual: false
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
