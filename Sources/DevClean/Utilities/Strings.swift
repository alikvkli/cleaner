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
    static let noDataYet = "Henüz tarama yapılmadı"
    static let noDataDescription = "Başlamak için \"Tümünü Tara\" butonuna tıklayın.\nBilgisayarınızdaki geliştirici artıklarını bulalım."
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
    static let cleanConfirmTitle = "Temizleme Onayı"
    static let cleanConfirmMessage = "Seçilen dosyalar kalıcı olarak silinecek. Bu işlem geri alınamaz."
    static let cleanHighRiskWarning = "Bu öğelerde silinen veriler geri getirilemeyebilir. Devam etmek için onaylayın:"
    static let cancel = "İptal"
    static let confirmClean = "Temizle"
    static let cleaning = "Temizleniyor..."
    static func cleaningFile(_ path: String) -> String {
        "\(path) siliniyor..."
    }
    static func cleanComplete(_ size: String) -> String {
        "\(size) alan kazanıldı!"
    }

    // MARK: - Kategori Açıklamaları
    static func categoryDescription(for type: CategoryType) -> String {
        switch type {
        case .node:
            return "node_modules dizinleri, npm/yarn/pnpm cache ve build çıktıları"
        case .flutter:
            return "Flutter build cache, pub-cache ve .dart_tool dizinleri"
        case .unity:
            return "Proje Library/Temp/obj dizinleri, UPM paket önbelleği ve Unity Hub indirmeleri"
        case .gradle:
            return "Gradle cache, wrapper dağıtımları ve Maven repository"
        case .composer:
            return "Composer cache ve vendor dizinleri"
        case .python:
            return "Virtual environment'lar, __pycache__ ve pip/poetry cache"
        case .ruby:
            return "Gem cache, bundler cache ve vendor/bundle dizinleri"
        case .docker:
            return "Kullanılmayan image'lar, durmuş container'lar ve build cache"
        case .rust:
            return "Cargo registry, git cache ve proje target dizinleri"
        case .go:
            return "Go modül cache'i ve build cache"
        case .dotnet:
            return "NuGet paketleri ve proje bin/obj dizinleri"
        case .swift:
            return "SwiftPM cache, proje .build ve Pods dizinleri"
        case .macos:
            return "DerivedData, DeviceSupport, simülatörler, runtime'lar ve arşivler"
        case .appCache:
            return "Tarayıcı, Electron ve sandbox uygulamalarının yeniden oluşan önbellekleri"
        case .system:
            return "Log'lar, çöp kutusu, Homebrew, sistem günlükleri ve macOS verileri"
        case .userData:
            return "Uygulama veri klasörleri ve geri getirilemeyen veriler. Uygulama kaldırmak için Uygulama Temizliği'ni kullan."
        }
    }

    // MARK: - Risk Açıklamaları
    static func riskDescription(for level: RiskLevel) -> String {
        switch level {
        case .low:
            return "Güvenle silinebilir. İlgili paket yöneticisi ile tekrar yüklenebilir."
        case .medium:
            return "Silinebilir ancak yeniden indirilmesi zaman alabilir."
        case .high:
            return "Dikkatli olun! Silinirse geri getirilemeyebilir veya yeniden yapılandırma gerektirebilir."
        }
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
