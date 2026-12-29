import SwiftUI

// MARK: - Kategori İkonu
// Marka ikonları (Simple Icons, vektör SVG) asset catalog'da "Brand-*" adıyla tutulur.
// Marka ikonu olmayan kategoriler SF Symbols'e düşer.

extension CategoryType {
    /// Asset catalog'daki marka ikonu adı (yoksa nil → SF Symbol kullanılır)
    var brandAsset: String? {
        switch self {
        case .unity, .macos, .ai, .appCache, .system, .userData: return nil
        default: return "Brand-\(rawValue)"
        }
    }
}

struct CategoryIcon: View {
    let type: CategoryType
    var size: CGFloat = 18
    var color: Color? = nil

    var body: some View {
        Group {
            if let asset = type.brandAsset {
                Image(asset)
                    .resizable()
                    .renderingMode(.template)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } else {
                Image(systemName: type.icon)
                    .font(.system(size: size * 0.95, weight: .medium))
                    .frame(width: size, height: size)
            }
        }
        .foregroundStyle(color ?? ColorPalette.color(for: type))
    }
}

// MARK: - Kategori Simgesi (listelerde ve başlıklarda)

struct CategoryBadge: View {
    let type: CategoryType
    var size: CGFloat = 28

    var body: some View {
        CategoryIcon(type: type, size: size * 0.54, color: .white)
            .frame(width: size, height: size)
            .background(ColorPalette.color(for: type).gradient, in: Circle())
    }
}
