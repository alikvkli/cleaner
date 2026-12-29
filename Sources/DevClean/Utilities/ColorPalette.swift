import SwiftUI

// MARK: - Renk Paleti

enum ColorPalette {

    /// Kategori ana renkleri
    static func color(for category: CategoryType) -> Color {
        switch category {
        case .node:     return Color.green
        case .flutter:  return Color.blue
        case .unity:    return Color.primary
        case .gradle:   return Color.orange
        case .composer: return Color.purple
        case .python:   return Color.yellow
        case .ruby:     return Color.red
        case .docker:   return Color.teal
        case .rust:     return Color.brown
        case .go:       return Color.cyan
        case .dotnet:   return Color.indigo
        case .swift:    return Color.pink
        case .macos:    return Color.blue
        case .appCache: return Color.mint
        case .system:   return Color.gray
        case .userData: return Color(red: 0.55, green: 0.45, blue: 0.85)
        }
    }

    /// İçerik panellerinin zemini (control background)
    static let cardBackground = Color(nsColor: .controlBackgroundColor)
    static let separator = Color(nsColor: .separatorColor)
}
