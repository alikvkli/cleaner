import SwiftUI

// MARK: - Sonuç Tablosu
// Öğeler iki gruba ayrılır: güvenle temizlenebilenler ve kullanıcının gözden geçirmesi gerekenler.

struct ResultItem: Identifiable {
    let id: UUID
    let title: String
    let detail: String
    let path: String
    let size: Int64
    let isSelected: Bool
    let risk: RiskLevel
    let note: String?
    let isManual: Bool
    let icon: String
    let toggle: () -> Void

    var needsReview: Bool { risk == .high }
}

extension ResultItem {
    @MainActor
    static func items(for result: ScanResult, viewModel: DashboardViewModel) -> [ResultItem] {
        let type = result.categoryType
        let fixed = result.targets.filter { $0.exists && $0.size > 0 }.map { t in
            ResultItem(
                id: t.id, title: t.name, detail: t.description, path: t.path.path, size: t.size,
                isSelected: t.isSelected, risk: t.isManual ? .high : t.riskLevel,
                note: t.isManual ? "Ayarlardan kaldırılır" : nil, isManual: t.isManual,
                icon: icon(for: t)
            ) { viewModel.toggleTarget(t.id, in: type) }
        }
        let scanned = result.scannedTargets.map { s in
            ResultItem(
                id: s.id, title: "\(s.parentProject)/\(s.patternName)",
                detail: s.isTrackedByGit ? "Git'te takip ediliyor — Çöp Kutusu'na taşınır" : "Proje derleme / bağımlılık dizini",
                path: s.path.path, size: s.size, isSelected: s.isSelected,
                risk: s.needsReview ? .high : s.riskLevel, note: s.lastUsedDescription, isManual: false,
                icon: "folder.fill"
            ) { viewModel.toggleScannedTarget(s.id, in: type) }
        }
        return (fixed + scanned).sorted { $0.size > $1.size }
    }

    private static func icon(for t: CleanTarget) -> String {
        switch t.action {
        case .trashItem: return t.path.pathExtension == "app" ? "app.fill" : "folder.fill"
        case .admin: return "lock.shield.fill"
        case .manual: return "gearshape.fill"
        case .simctlDevice, .simctlData: return "iphone"
        case .simctlRuntime: return "cpu.fill"
        case .dockerContainer, .dockerImage, .dockerVolume, .dockerBuildCache: return "shippingbox.fill"
        case .brewCleanup: return "mug.fill"
        default: return t.riskLevel == .medium ? "arrow.down.circle.fill" : "archivebox.fill"
        }
    }
}

extension [ResultItem] {
    var totalSize: Int64 { reduce(0) { $0 + $1.size } }

    /// Toplu seçim durumu. Gözden geçirilecek öğeler yalnızca elle seçilmişse sayılır.
    var checkState: CheckState {
        let flags = filter { !$0.isManual && (!$0.needsReview || $0.isSelected) }.map(\.isSelected)
        if !flags.contains(true) { return .off }
        return flags.allSatisfy { $0 } ? .on : .mixed
    }
}

/// Tek panelde satırlar
struct ResultTable: View {
    let items: [ResultItem]

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(items) { ResultRow(item: $0) }
        }
        .padding(.vertical, 6)
        .contentPanel()
    }
}

struct ResultRow: View {
    let item: ResultItem

    var body: some View {
        ItemRow(
            title: item.title, detail: item.detail, size: item.size, isSelected: item.isSelected,
            isManual: item.isManual, tooltip: item.path, toggle: item.toggle
        ) {
            Image(systemName: item.icon)
                .foregroundStyle(.secondary)
        } notes: {
            if !item.isManual && item.risk == .medium { RiskBadgeView(level: item.risk) }
            if let note = item.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
