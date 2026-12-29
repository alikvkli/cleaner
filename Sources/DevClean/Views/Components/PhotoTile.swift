import AppKit
import SwiftUI

/// Diskten küçültülerek okunan fotoğraf
struct PhotoThumbnail: View {
    let path: String
    let maxPixel: Int
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            Color.primary.opacity(0.05)
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
            } else {
                Image(systemName: "photo").foregroundStyle(.tertiary)
            }
        }
        .task(id: path) {
            let path = path, maxPixel = maxPixel
            image = await Task.detached(priority: .userInitiated) { PhotoFinder.thumbnail(path, maxPixel: maxPixel) }.value
        }
    }
}

struct PhotoTile: View {
    let path: String
    let title: String
    let detail: String
    let isSelected: Bool
    var height: CGFloat = 120
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                PhotoThumbnail(path: path, maxPixel: Int(height * 3))
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(title).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(10)
            .background(
                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(isHovering ? 0.05 : 0),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }
        }
        .help(path)
        .accessibilityLabel("\(title), \(detail)\(isSelected ? ", seçili" : "")")
    }
}
