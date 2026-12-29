import SwiftUI

// MARK: - Temizleme Onayı
// Kategoriye göre değil sonuca göre gruplar: ne yeniden oluşur, ne geri alınabilir, ne tamamen gider.
// Geri getirilemeyen öğeler, kullanıcı bu ekranda açıkça istemedikçe silinmez.

struct CleanConfirmSheet: View {
    var viewModel: DashboardViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var includePermanent = false

    var body: some View {
        let plan = CleanPlan(results: scope)
        let size = plan.size(includingPermanent: includePermanent)

        VStack(spacing: 20) {
            header(plan, size: size)
            if plan.rowCount > 7 {
                // Kaydırma çubuğu görünür kalır; aşağıda öğe olduğu gizlenmez
                ScrollView { groups(plan).padding(.trailing, 12) }
                    .scrollIndicators(.visible)
                    .frame(height: 360)
            } else {
                groups(plan)
            }
            footer(plan, size: size)
        }
        .padding(28)
        .frame(width: 480)
    }

    private var scope: [ScanResult] { viewModel.cleanScope.apply(to: viewModel.categoriesWithContent) }

    // MARK: - Başlık: sıvı, silinecek kısmı gösterir

    private func header(_ plan: CleanPlan, size: Int64) -> some View {
        let all = plan.size(includingPermanent: true)
        return VStack(spacing: 14) {
            Orb(color: ColorPalette.idle, level: all > 0 ? Double(size) / Double(all) : 0) {
                Image(systemName: "trash").font(.system(size: 34, weight: .medium))
            }
            .frame(width: 100, height: 100)
            .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text(size > 0 ? "\(ByteFormatter.format(size)) temizlensin mi?" : "Silinecek öğe yok")
                    .font(.title.weight(.bold).monospacedDigit())
                    .contentTransition(.numericText())
                Text(summary(plan))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .animation(.snappy(duration: 0.3), value: size)
    }

    private func summary(_ plan: CleanPlan) -> String {
        if includePermanent, !plan.permanent.isEmpty { return "Bazı öğeler geri getirilemeyecek şekilde silinecek." }
        if plan.regenerates.isEmpty, plan.trash.isEmpty { return "Seçtiklerin geri getirilemez; silmek için aşağıdan izin ver." }
        return plan.trash.isEmpty ? "Kişisel dosyalarına dokunulmaz." : "Çöp Kutusu'na gidenleri istersen geri alabilirsin."
    }

    // MARK: - Gruplar

    private func groups(_ plan: CleanPlan) -> some View {
        VStack(spacing: 12) {
            if !plan.regenerates.isEmpty {
                group("Yeniden oluşur", "Gerektiğinde uygulamalar kendisi oluşturur veya indirir.",
                      "arrow.triangle.2.circlepath", ColorPalette.clean, plan.regenerates)
            }
            if !plan.trash.isEmpty {
                group("Çöp Kutusu'na taşınır", "Yer, Çöp Kutusu'nu boşaltınca açılır.",
                      "trash", ColorPalette.idle, plan.trash)
            }
            if !plan.permanent.isEmpty {
                group("Geri getirilemez", includePermanent ? "Kalıcı olarak silinecek." : "Açmazsan silinmez.",
                      "exclamationmark.triangle", .orange, plan.permanent, isDimmed: !includePermanent) {
                    Toggle("Geri getirilemeyenleri de sil", isOn: $includePermanent)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
        }
    }

    private func group<Trailing: View>(
        _ title: String, _ note: String, _ icon: String, _ color: Color, _ rows: [CleanPlan.Row],
        isDimmed: Bool = false, @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline)
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                trailing()
            }
            VStack(spacing: 8) {
                ForEach(rows) { row in
                    HStack(spacing: 12) {
                        Text(row.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text(ByteFormatter.format(row.size))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.leading, 36)
            .opacity(isDimmed ? 0.5 : 1)
        }
        .padding(16)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Düğmeler

    private func footer(_ plan: CleanPlan, size: Int64) -> some View {
        VStack(spacing: 12) {
            if includePermanent && plan.needsPassword {
                Label("Sistem öğeleri için yönetici parolan istenecek.", systemImage: "lock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                PanelButton(title: "Vazgeç", prominent: false) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                PanelButton(title: "Temizle") {
                    viewModel.startClean(skipping: includePermanent ? [] : Set(plan.permanent.map(\.id)))
                    dismiss()
                }
                .tint(includePermanent && !plan.permanent.isEmpty ? Color.red : Color.accentColor)
                .keyboardShortcut(.defaultAction)
                .disabled(size == 0)
            }
        }
    }
}

// MARK: - Temizlik Planı

/// Seçili öğeleri, silinince başlarına ne geleceğine göre ayırır
struct CleanPlan {
    struct Row: Identifiable {
        let id: UUID
        let name: String
        let size: Int64
    }

    /// Kategori başına tek satır; tek tek görmek onay için gerekmez
    private(set) var regenerates: [Row] = []
    private(set) var trash: [Row] = []
    private(set) var permanent: [Row] = []
    private(set) var needsPassword = false

    /// Kendiliğinden yeniden oluşan seçili öğeler; menü çubuğu yalnızca bunu vaat eder
    var safeSize: Int64 { regenerates.reduce(0) { $0 + $1.size } }
    var rowCount: Int { regenerates.count + trash.count + permanent.count }

    init(results: [ScanResult]) {
        for result in results {
            var safeSize: Int64 = 0
            for t in result.targets where t.isSelected && t.exists && t.size > 0 {
                let row = Row(id: t.id, name: t.name, size: t.size)
                if t.action == .trashItem {
                    trash.append(row)
                } else if t.riskLevel == .high {
                    permanent.append(row)
                    if case .admin = t.action { needsPassword = true }
                } else {
                    safeSize += t.size
                }
            }
            for s in result.scannedTargets where s.isSelected {
                let row = Row(id: s.id, name: "\(s.parentProject)/\(s.patternName)", size: s.size)
                if s.isTrackedByGit {
                    trash.append(row)
                } else if s.needsReview {
                    permanent.append(row)
                } else {
                    safeSize += s.size
                }
            }
            if safeSize > 0 {
                regenerates.append(Row(id: result.id, name: result.categoryType.displayName, size: safeSize))
            }
        }
        regenerates.sort { $0.size > $1.size }
        trash.sort { $0.size > $1.size }
        permanent.sort { $0.size > $1.size }
    }

    func size(includingPermanent: Bool) -> Int64 {
        (regenerates + trash + (includingPermanent ? permanent : [])).reduce(0) { $0 + $1.size }
    }
}
