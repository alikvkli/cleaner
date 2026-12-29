import SwiftUI

// MARK: - Renk Paleti
// Baloncukların üstünde beyaz yazı durur; tonlar açık ve koyu temada bunu taşıyacak koyuluktadır.

enum ColorPalette {
    static let idle = hex(0x2F6FED)
    static let clean = hex(0x2E9E5B)
    static let warning = hex(0xD9731A)

    static func color(for category: CategoryType) -> Color {
        switch category {
        case .node: return hex(0x3C9A4E)
        case .flutter: return hex(0x1E88E5)
        case .unity: return hex(0x5A6070)
        case .gradle: return hex(0xD9731A)
        case .android: return hex(0x5F8F1E)
        case .composer: return hex(0x7E57C2)
        case .python: return hex(0xB7860B)
        case .ruby: return hex(0xD0342C)
        case .docker: return hex(0x0E8FB3)
        case .rust: return hex(0x8D5A3B)
        case .go: return hex(0x0097A7)
        case .dotnet: return hex(0x5B50D6)
        case .swift: return hex(0xE8552D)
        case .macos: return hex(0x2F6FED)
        case .ai: return hex(0xC2417F)
        case .appCache: return hex(0x17A58A)
        case .system: return hex(0x6B7280)
        case .userData: return hex(0x9055C8)
        }
    }

    static func color(for group: JunkGroup) -> Color {
        tone(JunkGroup.allCases.firstIndex(of: group) ?? 0)
    }

    /// Kendi rengi olmayan listeler için sırayla dönen tonlar
    static func tone(_ index: Int) -> Color {
        let tones: [UInt32] = [0x2F6FED, 0xD9731A, 0x0E8FB3, 0x9055C8, 0x17A58A, 0xB7860B, 0xE8552D, 0x5B50D6, 0x6B7280]
        return hex(tones[index % tones.count])
    }

    private static func hex(_ value: UInt32) -> Color {
        Color(
            red: Double(value >> 16 & 0xFF) / 255,
            green: Double(value >> 8 & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
