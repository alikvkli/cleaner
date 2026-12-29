import SwiftUI
import AppKit

// MARK: - Pencere Zemini

struct CanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        LinearGradient(
            colors: dark
                ? [Color(red: 0.11, green: 0.12, blue: 0.15), Color(red: 0.05, green: 0.055, blue: 0.08)]
                : [Color(red: 0.97, green: 0.975, blue: 0.985), Color(red: 0.89, green: 0.905, blue: 0.94)],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - Simge Karosu (uygulamalar ve dosyalar)

struct IconTile: View {
    let path: URL
    let title: String
    let detail: String
    let isSelected: Bool
    /// Çoklu seçimde köşede onay işareti gösterilir
    var showsCheck = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                AppIconView(path: path, size: 68)
                    .scaleEffect(isHovering ? 1.06 : 1)
                    .padding(.bottom, 2)
                Text(title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(detail)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(isHovering ? 0.05 : 0),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(alignment: .topTrailing) {
                if showsCheck && (isSelected || isHovering) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        .padding(10)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isHovering)
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Finder'da Göster") { NSWorkspace.shared.activateFileViewerSelecting([path]) }
        }
        .help(path.path)
        .accessibilityLabel("\(title), \(detail)\(isSelected ? ", seçili" : "")")
    }
}

struct TileGrid<Tiles: View>: View {
    @ViewBuilder let tiles: Tiles

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132, maximum: 180), spacing: 10)], spacing: 10) { tiles }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
    }
}

// MARK: - Uygulama / dosya simgesi (Finder ile aynı kaynak)

struct AppIconView: View {
    let path: URL
    var size: CGFloat = 32

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: path.path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

// MARK: - Bekleme ve boş durumlar: küre her yerde aynı dili konuşur

struct OrbStage: View {
    let color: Color
    let level: Double
    let icon: String
    let title: String
    let message: String
    var isFlowing = false

    var body: some View {
        VStack(spacing: 26) {
            Orb(color: color, level: level, isFlowing: isFlowing) {
                Image(systemName: icon).font(.system(size: 52, weight: .medium))
            }
            .frame(width: 180, height: 180)
            .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title).font(.title2.weight(.bold))
                Text(message)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
