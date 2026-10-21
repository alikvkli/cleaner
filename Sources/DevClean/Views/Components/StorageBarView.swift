import SwiftUI

// MARK: - Kategori Dağılım Şeridi (macOS Depolama çubuğu tarzı)

struct StorageBarView: View {
    let results: [ScanResult]

    private var total: Int64 { results.reduce(0) { $0 + $1.totalSize } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(results) { result in
                        let ratio = total > 0 ? Double(result.totalSize) / Double(total) : 0
                        RoundedRectangle(cornerRadius: 2)
                            .fill(ColorPalette.color(for: result.categoryType))
                            .frame(width: max(geo.size.width * ratio - 2, 3))
                            .help("\(result.categoryType.displayName): \(result.formattedSize)")
                    }
                }
            }
            .frame(height: 10)
            .clipShape(RoundedRectangle(cornerRadius: 5))

            HStack(spacing: 14) {
                ForEach(results) { result in
                    HStack(spacing: 5) {
                        Circle()
                            .fill(ColorPalette.color(for: result.categoryType))
                            .frame(width: 7, height: 7)
                        Text(result.categoryType.displayName.components(separatedBy: " / ").first ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}
