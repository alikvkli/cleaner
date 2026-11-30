import SwiftUI

// MARK: - Kategori Detay Görünümü

struct CategoryDetailView: View {
    var viewModel: DashboardViewModel
    let categoryType: CategoryType

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Başlık
                header

                if categoryType == .docker { DockerNotice(viewModel: viewModel) }

                if let result = viewModel.result(for: categoryType) {
                    if result.hasContent {
                        // Sabit hedefler
                        if !result.targets.filter({ $0.exists && $0.size > 0 }).isEmpty {
                            fixedTargetsSection(result: result)
                        }

                        // Tarama ile bulunan hedefler
                        if !result.scannedTargets.isEmpty {
                            scannedTargetsSection(result: result)
                        }
                    } else {
                        emptyState
                    }
                } else {
                    needsScanState
                }
            }
            .padding(24)
        }
    }

    // MARK: - Başlık

    private var header: some View {
        HStack(spacing: 16) {
            CategoryIcon(type: categoryType, size: 32)
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 4) {
                Text(categoryType.displayName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.primary)

                Text(Strings.categoryDescription(for: categoryType))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let result = viewModel.result(for: categoryType), result.hasContent {
                VStack(alignment: .trailing, spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(result.formattedSize)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("toplam")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    cleanButton(result: result)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(ColorPalette.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Sabit Hedefler

    private func fixedTargetsSection(result: ScanResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Genel Önbellek Dosyaları")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                let allFixedSelected = result.targets.filter { $0.exists && $0.size > 0 && $0.riskLevel != .high }.allSatisfy { $0.isSelected }
                let allScannedSelected = result.scannedTargets.filter { !$0.isTrackedByGit }.allSatisfy { $0.isSelected }
                let allSelected = allFixedSelected && (result.scannedTargets.isEmpty || allScannedSelected)

                Button(allSelected ? "Seçimi Kaldır" : "Tümünü Seç") {
                    viewModel.toggleAll(in: categoryType)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .font(.caption)
            }

            ForEach(result.targets.filter { $0.exists && $0.size > 0 }.sorted { $0.size > $1.size }) { target in
                targetRow(target: target)
            }
        }
    }

    private func targetRow(target: CleanTarget) -> some View {
        HStack(spacing: 12) {
            // Checkbox
            Button(action: {
                viewModel.toggleTarget(target.id, in: categoryType)
            }) {
                Image(systemName: target.isManual ? "arrow.up.forward.app" : target.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(target.isSelected ? ColorPalette.color(for: categoryType) : .secondary)
            }
            .buttonStyle(.plain)

            // Bilgi
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(target.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)

                    if target.isManual {
                        Text("Ayarlarda Kaldır").font(.caption2.weight(.medium)).foregroundStyle(.blue)
                    } else {
                        RiskBadgeView(level: target.riskLevel)
                    }
                }

                Text(target.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Text(target.path.path)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            // Boyut
            VStack(alignment: .trailing, spacing: 2) {
                Text(ByteFormatter.format(target.size))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)

                SizeBarView(
                    ratio: min(Double(target.size) / 5_000_000_000, 1.0),
                    color: ColorPalette.color(for: categoryType)
                )
                .frame(width: 80)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(ColorPalette.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(target.riskLevel == .high ? Color.red.opacity(0.3) : Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Taranmış Hedefler

    private func scannedTargetsSection(result: ScanResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Proje Dizinlerindeki Artıklar")
                .font(.headline)
                .foregroundStyle(.primary)

            ForEach(result.scannedTargets.sorted(by: { $0.size > $1.size })) { scanned in
                scannedRow(scanned: scanned)
            }
        }
    }

    private func scannedRow(scanned: ScannedTarget) -> some View {
        HStack(spacing: 12) {
            // Checkbox
            Button(action: {
                viewModel.toggleScannedTarget(scanned.id, in: categoryType)
            }) {
                Image(systemName: scanned.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(scanned.isSelected ? ColorPalette.color(for: categoryType) : .secondary)
            }
            .buttonStyle(.plain)

            Image(systemName: "folder.fill")
                .foregroundStyle(ColorPalette.color(for: categoryType).opacity(0.7))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("\(scanned.parentProject)/\(scanned.patternName)")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)

                    if scanned.isTrackedByGit { RiskBadgeView(level: .high) }

                    if let lastUsed = scanned.lastUsedDescription {
                        Text(lastUsed)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(scanned.path.path)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Text(ByteFormatter.format(scanned.size))
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(ColorPalette.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Temizle Butonu

    private func cleanButton(result: ScanResult) -> some View {
        Button(action: {
            viewModel.categoryToClean = categoryType
            viewModel.showCleanConfirm = true
        }) {
            let catSelectedSize = result.selectedSize
            Label("Temizle (\(ByteFormatter.format(catSelectedSize)))", systemImage: "trash.fill")
                .font(.body.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .tint(ColorPalette.color(for: categoryType))
        .disabled(viewModel.appState == .scanning || viewModel.appState == .cleaning || result.selectedSize == 0)
    }

    // MARK: - Boş Durumlar

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(ColorPalette.color(for: categoryType))

            Text(Strings.emptyCategory)
                .font(.title3.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var needsScanState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Önce tarama yapmanız gerekiyor")
                .font(.title3.weight(.medium))
                .foregroundStyle(.primary)

            Button("Tara") {
                viewModel.startScan()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}
