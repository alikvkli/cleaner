import SwiftUI

// MARK: - Renk Paleti

enum ColorPalette {

    /// Kategori ana renkleri
    static func color(for category: CategoryType) -> Color {
        switch category {
        case .node:     return Color.green
        case .flutter:  return Color.blue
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
        }
    }

    /// Kategori gradient'leri
    static func gradient(for category: CategoryType) -> LinearGradient {
        let base = color(for: category)
        return LinearGradient(
            colors: [base, base.opacity(0.8)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Arka plan - macOS pencere arka planı
    static let backgroundGradient = LinearGradient(
        colors: [
            Color(nsColor: .windowBackgroundColor),
            Color(nsColor: .windowBackgroundColor)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Kart arka planı (control background)
    static let cardBackground = Color(nsColor: .controlBackgroundColor)

    /// Seçili kart arka planı
    static let cardSelected = Color(nsColor: .selectedControlColor).opacity(0.15)

    /// Başarılı temizleme rengi
    static let successGreen = Color.green

    /// Uyarı rengi
    static let warningOrange = Color.orange
}
