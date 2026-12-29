import Foundation

// MARK: - Türkçe UI Metinleri
// Doğal Türkçe dil, teknik terimler İngilizce

enum Strings {

    // MARK: - Genel
    static let appName = "DevClean"
    static let appTagline = "Geliştirici ortamını temiz tut"

    // MARK: - Dashboard
    static let dashboardTitle = "Genel Bakış"
    static let totalCleanable = "Temizlenebilir Alan"
    static let scanButton = "Tümünü Tara"
    static let cleanButton = "Seçilenleri Temizle"
    static let scanning = "Taranıyor..."
    static let lastScan = "Son tarama"

    // MARK: - Tarama
    static let scanningCategory = "tarananıyor..."
    static func scanningProgress(_ category: String) -> String {
        "\(category) taranıyor..."
    }
    static func foundItems(_ count: Int, _ size: String) -> String {
        "\(count) öğe bulundu, toplam \(size)"
    }
    static let scanComplete = "Tarama tamamlandı!"
    static func scanSummary(_ size: String) -> String {
        "Toplam \(size) temizlenebilir alan bulundu"
    }

    // MARK: - Temizleme
    static let cleaning = "Temizleniyor..."
    static func cleaningFile(_ path: String) -> String {
        "\(path) siliniyor..."
    }
    static func cleanComplete(_ size: String) -> String {
        "\(size) alan kazanıldı!"
    }

    // MARK: - Boş Durumlar
    static let notInstalled = "Bu araç kurulu değil"
    static let nothingFound = "Temizlenecek bir şey bulunamadı"
    static let emptyCategory = "Bu kategoride temizlenecek dosya yok"

    // MARK: - Sidebar
    static let overview = "Genel Bakış"
    static let categories = "Kategoriler"
    static let settings = "Ayarlar"

    // MARK: - Ayarlar
    static let scanDepth = "Tarama Derinliği"
    static let scanRoot = "Tarama Dizini"
}
