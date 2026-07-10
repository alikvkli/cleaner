import SwiftUI

// MARK: - Risk Seviyesi

enum RiskLevel: String, Codable, CaseIterable {
    case low = "low"
    case medium = "medium"
    case high = "high"

    var label: String {
        switch self {
        case .low: return "Düşük Risk"
        case .medium: return "Orta Risk"
        case .high: return "Yüksek Risk"
        }
    }

    var color: Color {
        switch self {
        case .low: return .green
        case .medium: return .orange
        case .high: return .red
        }
    }

    var icon: String {
        switch self {
        case .low: return "checkmark.shield.fill"
        case .medium: return "exclamationmark.triangle.fill"
        case .high: return "xmark.shield.fill"
        }
    }
}

// MARK: - Kategori Tipi

enum CategoryType: String, CaseIterable, Identifiable, Codable {
    case node = "node"
    case flutter = "flutter"
    case gradle = "gradle"
    case composer = "composer"
    case python = "python"
    case ruby = "ruby"
    case docker = "docker"
    case macos = "macos"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .node: return "Node.js / npm"
        case .flutter: return "Flutter / Dart"
        case .gradle: return "Gradle / Kotlin"
        case .composer: return "Composer / PHP"
        case .python: return "Python"
        case .ruby: return "Ruby"
        case .docker: return "Docker"
        case .macos: return "macOS / Xcode"
        }
    }

    var icon: String {
        switch self {
        case .node: return "cube.box.fill"
        case .flutter: return "bird.fill"
        case .gradle: return "hammer.fill"
        case .composer: return "music.note.list"
        case .python: return "chevron.left.forwardslash.chevron.right"
        case .ruby: return "diamond.fill"
        case .docker: return "shippingbox.fill"
        case .macos: return "apple.logo"
        }
    }
}

// MARK: - Tarama Pattern

struct ScanPattern: Identifiable {
    let id = UUID()
    let directoryName: String        // Aranacak dizin adı (ör. "node_modules")
    let markerFile: String?          // Yanında bulunması gereken dosya (ör. "package.json")
    let description: String          // Türkçe açıklama
    let riskLevel: RiskLevel
}

// MARK: - Temizleme Kategorisi Protokolü

protocol CleanCategory {
    var type: CategoryType { get }

    /// Sabit yoldaki hedefler (cache dizinleri vb.)
    var fixedTargets: [CleanTarget] { get }

    /// Proje taramasıyla bulunan hedefler (node_modules, vendor vb.)
    var scanPatterns: [ScanPattern] { get }
}
