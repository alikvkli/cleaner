import SwiftUI

// MARK: - Tüm Sonuçlar (tek ekranda, kategori bazlı açılır liste)

struct AllResultsView: View {
    var viewModel: DashboardViewModel
    @State private var expanded: Set<CategoryType> = []

    private var results: [ScanResult] {
        viewModel.categoriesWithContent.sorted { $0.totalSize > $1.totalSize }
    }

    private var allExpanded: Bool {
        !results.isEmpty && results.allSatisfy { expanded.contains($0.categoryType) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            toolbar

            ForEach(results) { result in
                categoryBlock(result)
            }
        }
    }

    // MARK: Üst çubuk

    private var toolbar: some View {
        HStack {
            Text("Tarama Sonuçları")
                .font(.headline)

            Text("\(results.count) kategori")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Text("Seçili: \(ByteFormatter.format(viewModel.totalSelectedSize))")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)

            Button(allExpanded ? "Tümünü Daralt" : "Tümünü Genişlet") {
                withAnimation(.snappy(duration: 0.25)) {
                    expanded = allExpanded ? [] : Set(results.map(\.categoryType))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
            .font(.caption)
        }
    }

    // MARK: Kategori bloğu

    private func categoryBlock(_ result: ScanResult) -> some View {
        let type = result.categoryType
        let isOpen = expanded.contains(type)
        let color = ColorPalette.color(for: type)

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                selectionButton(for: result)

                CategoryIcon(type: type, size: 20)
                    .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 2) {
                    Text(type.displayName)
                        .font(.subheadline.weight(.semibold))
                    Text(summary(for: result))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let risk = highestRisk(result) {
                    RiskBadgeView(level: risk)
                }

                VStack(alignment: .trailing, spacing: 4) {
                    Text(result.formattedSize)
                        .font(.body.weight(.bold).monospacedDigit())
                    SizeBarView(
                        ratio: viewModel.totalCleanableSize > 0
                            ? Double(result.totalSize) / Double(viewModel.totalCleanableSize) : 0,
                        color: color
                    )
                    .frame(width: 90)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .padding(14)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy(duration: 0.25)) {
                    if isOpen { expanded.remove(type) } else { expanded.insert(type) }
                }
            }

            if isOpen {
                Divider().opacity(0.5)
                VStack(spacing: 0) {
                    ForEach(result.targets.filter { $0.exists && $0.size > 0 }.sorted { $0.size > $1.size }) { target in
                        itemRow(
                            title: target.name,
                            subtitle: "\(target.description) — \(target.path.path)",
                            size: target.size,
                            isSelected: target.isSelected,
                            icon: "shippingbox",
                            risk: target.isManual ? nil : target.riskLevel,
                            lastUsedText: target.isManual ? "Ayarlarda Kaldır" : nil,
                            isManual: target.isManual,
                            color: color
                        ) { viewModel.toggleTarget(target.id, in: type) }
                    }
                    ForEach(result.scannedTargets.sorted { $0.size > $1.size }) { scanned in
                        itemRow(
                            title: "\(scanned.parentProject)/\(scanned.patternName)",
                            subtitle: scanned.path.path,
                            size: scanned.size,
                            isSelected: scanned.isSelected,
                            icon: "folder",
                            risk: scanned.isTrackedByGit ? .high : nil,
                            lastUsedText: scanned.lastUsedDescription,
                            color: color
                        ) { viewModel.toggleScannedTarget(scanned.id, in: type) }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Satır

    private func itemRow(
        title: String, subtitle: String, size: Int64, isSelected: Bool,
        icon: String, risk: RiskLevel?, lastUsedText: String? = nil, isManual: Bool = false, color: Color, toggle: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Button(action: toggle) {
                Image(systemName: isManual ? "arrow.up.forward.app" : isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? color : .secondary)
            }
            .buttonStyle(.plain)

            Image(systemName: icon)
                .foregroundStyle(color.opacity(0.7))
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title).font(.callout.weight(.medium)).lineLimit(1)
                    if let risk { RiskBadgeView(level: risk) }
                    if let lastUsedText {
                        Text(lastUsedText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Text(ByteFormatter.format(size))
                .font(.callout.weight(.semibold).monospacedDigit())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .padding(.leading, 18)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
    }

    // MARK: Yardımcılar

    /// Kategori seçim durumu: hepsi / bir kısmı / hiçbiri
    private func selectionState(_ result: ScanResult) -> (all: Bool, none: Bool) {
        let flags = result.targets.filter { $0.exists && $0.size > 0 && ($0.riskLevel != .high || $0.isSelected) }.map(\.isSelected)
            + result.scannedTargets.filter { !$0.isTrackedByGit || $0.isSelected }.map(\.isSelected)
        return (flags.allSatisfy { $0 }, !flags.contains(true))
    }

    private func selectionButton(for result: ScanResult) -> some View {
        let state = selectionState(result)
        let name = state.all ? "checkmark.circle.fill" : (state.none ? "circle" : "minus.circle.fill")
        return Button {
            viewModel.toggleAll(in: result.categoryType)
        } label: {
            Image(systemName: name)
                .font(.title2)
                .foregroundStyle(state.none ? .secondary : ColorPalette.color(for: result.categoryType))
        }
        .buttonStyle(.plain)
    }

    private func summary(for result: ScanResult) -> String {
        let fixed = result.targets.filter { $0.exists && $0.size > 0 }.count
        let scanned = result.scannedTargets.count
        var parts: [String] = []
        if fixed > 0 { parts.append("\(fixed) önbellek") }
        if scanned > 0 { parts.append("\(scanned) proje dizini") }
        return parts.joined(separator: " • ")
    }

    private func highestRisk(_ result: ScanResult) -> RiskLevel? {
        let levels = result.targets.filter { $0.exists && $0.size > 0 }.map(\.riskLevel)
        if levels.contains(.high) { return .high }
        if levels.contains(.medium) { return .medium }
        return nil
    }
}
