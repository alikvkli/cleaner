import SwiftUI

// MARK: - Sonuç Tablosu
// Kategori içeriğini iki gruba ayırır: güvenle temizlenebilenler ve inceleme gerektirenler.
// Geri alınamaz öğeler varsayılan olarak katlı ayrı bir bölümde durur; liste kırmızı uyarılarla dolmaz.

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
                risk: s.isTrackedByGit ? .high : .low, note: s.lastUsedDescription, isManual: false,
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

struct ResultTable: View {
    let items: [ResultItem]
    @State private var showReview = false

    private var safe: [ResultItem] { items.filter { !$0.needsReview } }
    private var review: [ResultItem] { items.filter(\.needsReview) }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(safe) { ResultRow(item: $0) }

            if !review.isEmpty {
                if !safe.isEmpty { Divider().padding(.horizontal, 16).padding(.vertical, 6) }
                reviewHeader
                if showReview {
                    ForEach(review) { ResultRow(item: $0) }
                }
            }
        }
        .padding(.vertical, 6)
        // Kategoride yalnızca elle seçilecek öğeler varsa grup açık gelir
        .onAppear { if safe.isEmpty { showReview = true } }
    }

    /// Liste içi açılır grup başlığı
    private var reviewHeader: some View {
        let total = review.reduce(Int64(0)) { $0 + $1.size }
        return Button {
            withAnimation(.snappy(duration: 0.25)) { showReview.toggle() }
        } label: {
            HStack(spacing: 12) {
                DisclosureChevron(isOpen: showReview)
                    .frame(width: 16)
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Elle Gözden Geçirilecekler")
                        .font(.body.weight(.medium))
                    Text("Uygulama verileri, kişisel veriler ve geri alınamayan öğeler. Hiçbiri otomatik seçilmez.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Text("\(review.count) öğe · \(ByteFormatter.format(total))")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
