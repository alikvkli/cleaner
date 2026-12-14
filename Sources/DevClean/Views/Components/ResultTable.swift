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
            ForEach(Array(safe.enumerated()), id: \.element.id) { index, item in
                ResultRow(item: item, striped: index % 2 == 1)
            }

            if !review.isEmpty {
                reviewHeader
                if showReview {
                    ForEach(Array(review.enumerated()), id: \.element.id) { index, item in
                        ResultRow(item: item, striped: index % 2 == 1)
                    }
                }
            }
        }
        // Kategoride yalnızca elle seçilecek öğeler varsa grup açık gelir
        .onAppear { if safe.isEmpty { showReview = true } }
    }

    /// Liste içi bölüm başlığı (Finder / Sistem Ayarları tarzı açılır grup)
    private var reviewHeader: some View {
        let total = review.reduce(Int64(0)) { $0 + $1.size }
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { showReview.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showReview ? 90 : 0))
                    .frame(width: 12)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Elle Gözden Geçirilecekler")
                        .font(.subheadline.weight(.semibold))
                    Text("Uygulama verileri, kişisel veriler ve geri alınamayan öğeler. Hiçbiri otomatik seçilmez.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(review.count) öğe")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(ByteFormatter.format(total))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 90, alignment: .trailing)
            }
            .padding(.leading, 38)
            .padding(.trailing, 14)
            .padding(.vertical, 8)
            .overlay(alignment: .top) { Divider() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ResultRow: View {
    let item: ResultItem
    var striped = false

    var body: some View {
        HStack(spacing: 10) {
            if item.isManual {
                Button(action: item.toggle) {
                    Image(systemName: "arrow.up.forward.app")
                }
                .buttonStyle(.borderless)
                .help("İlgili ayarı aç")
                .frame(width: 16)
            } else {
                NativeCheckbox(state: item.isSelected ? .on : .off, action: item.toggle)
                    .frame(width: 16)
            }

            Image(systemName: item.icon)
                .foregroundStyle(.secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(item.title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !item.isManual && item.risk == .medium { RiskBadgeView(level: item.risk) }
                    if let note = item.note {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 12)

            Text(ByteFormatter.format(item.size))
                .monospacedDigit()
                .foregroundStyle(item.isSelected ? .primary : .secondary)
                .frame(width: 90, alignment: .trailing)
        }
        .font(.body)
        .padding(.leading, 38)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .background(striped ? Color(nsColor: .alternatingContentBackgroundColors[1]) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: item.toggle)
        .help(item.path)
    }
}
