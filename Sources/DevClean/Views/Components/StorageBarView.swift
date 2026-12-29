import SwiftUI

// MARK: - Kategori Dağılım Şeridi (macOS Depolama çubuğu tarzı)

struct StorageBarView: View {
    let results: [ScanResult]

    private var total: Int64 { results.reduce(0) { $0 + $1.totalSize } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(results) { result in
                        let ratio = total > 0 ? Double(result.totalSize) / Double(total) : 0
                        Rectangle()
                            .fill(ColorPalette.color(for: result.categoryType).gradient)
                            .frame(width: max(geo.size.width * ratio - 2, 3))
                            .help("\(result.categoryType.displayName): \(result.formattedSize)")
                    }
                }
                .frame(width: geo.size.width, alignment: .leading)
            }
            .frame(height: 14)
            .background(Color.primary.opacity(0.08))
            .clipShape(Capsule())

            // Kategori sayısı arttıkça lejant alt satıra geçer
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 130), spacing: 12, alignment: .leading)],
                alignment: .leading, spacing: 6
            ) {
                ForEach(results) { result in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(ColorPalette.color(for: result.categoryType))
                            .frame(width: 7, height: 7)
                        Text(result.categoryType.displayName.components(separatedBy: " / ").first ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
