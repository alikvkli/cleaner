import SwiftUI

// MARK: - Risk Seviyesi

enum RiskLevel: String, Codable, CaseIterable {
    case low = "low"
    case medium = "medium"
    case high = "high"

    /// Kullanıcıya gösterilen kısa ifade: "risk" yerine temizlemenin sonucunu anlatır
    var label: String {
        switch self {
        case .low: return "Otomatik yeniden oluşur"
        case .medium: return "Yeniden indirilecek"
        case .high: return "Veri kaybı olabilir"
        }
    }

    /// Detay ekranında gösterilen açıklama cümlesi
    var explanation: String {
        switch self {
        case .low: return "Güvenle silinebilir; gerektiğinde uygulamalar kendiliğinden yeniden oluşturur."
        case .medium: return "Silinebilir, ancak bir sonraki kullanımda yeniden indirilir veya derlenir; ilk açılış yavaş olabilir."
        case .high: return "Silinen veriler geri getirilemez. Ne sildiğinden emin değilsen seçme."
        }
    }

    /// Sakin, anlamlı renkler (kırmızı yerine uyarı için turuncu tonları)
    var color: Color {
        switch self {
        case .low: return .secondary
        case .medium: return .orange
        case .high: return .red
        }
    }

    var icon: String {
        switch self {
        case .low: return "arrow.triangle.2.circlepath"
        case .medium: return "arrow.down.circle"
        case .high: return "exclamationmark.triangle.fill"
        }
    }
}

// MARK: - Kategori Tipi

enum CategoryType: String, CaseIterable, Identifiable, Codable {
    case node = "node"
    case flutter = "flutter"
    case unity = "unity"
    case gradle = "gradle"
    case android = "android"
    case composer = "composer"
    case python = "python"
    case ruby = "ruby"
    case docker = "docker"
    case rust = "rust"
    case go = "go"
    case dotnet = "dotnet"
    case swift = "swift"
    case macos = "macos"          // Xcode / Simülatör (eski kayıtlarla uyum için ham değer korunur)
    case ai = "ai"
    case appCache = "appCache"
    case system = "system"
    case userData = "userData"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .node: return "Node.js / npm"
        case .flutter: return "Flutter / Dart"
        case .unity: return "Unity"
        case .gradle: return "Gradle / Kotlin"
        case .android: return "Android"
        case .composer: return "Composer / PHP"
        case .python: return "Python"
        case .ruby: return "Ruby"
        case .docker: return "Docker"
        case .rust: return "Rust / Cargo"
        case .go: return "Go"
        case .dotnet: return ".NET / NuGet"
        case .swift: return "Swift / CocoaPods"
        case .macos: return "Xcode / Simülatör"
        case .ai: return "Yapay Zekâ"
        case .appCache: return "Uygulama Önbellekleri"
        case .system: return "macOS Sistem"
        case .userData: return "Uygulama Verileri"
        }
    }

    var icon: String {
        switch self {
        case .node: return "hexagon.fill"
        case .flutter: return "chevron.right.2"
        case .unity: return "cube.fill"
        case .gradle: return "gearshape.fill"
        case .android: return "iphone.gen3"
        case .composer: return "shippingbox.fill"
        case .python: return "curlybraces"
        case .ruby: return "diamond.fill"
        case .docker: return "square.stack.3d.down.right.fill"
        case .rust: return "gearshape.2"
        case .go: return "g.circle"
        case .dotnet: return "dot.circle"
        case .swift: return "swift"
        case .macos: return "hammer.fill"
        case .ai: return "sparkles"
        case .appCache: return "square.stack.3d.up.fill"
        case .system: return "apple.logo"
        case .userData: return "externaldrive.fill"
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
