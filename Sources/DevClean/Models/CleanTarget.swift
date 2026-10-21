import Foundation

// MARK: - Temizleme Aksiyonu
// Çoğu hedef dizin silinerek temizlenir; bazıları için doğru yol bir araç komutudur.

enum CleanAction: Hashable {
    case deleteFiles          // Dizini sil
    case simctlUnavailable    // xcrun simctl delete unavailable
    case brewCleanup          // brew cleanup -s --prune=all
}

// MARK: - Temizleme Hedefi

struct CleanTarget: Identifiable, Hashable {
    let id = UUID()
    let path: URL                  // Hedef dizin/dosya yolu
    let name: String               // Görüntüleme adı (ör. "npm cache")
    let description: String        // Türkçe açıklama
    let riskLevel: RiskLevel       // Risk seviyesi
    let categoryType: CategoryType // Ait olduğu kategori
    var size: Int64 = 0            // Hesaplanan boyut (byte)
    var isSelected: Bool = true    // Kullanıcı tarafından seçili mi
    var exists: Bool = false       // Dizin/dosya mevcut mu
    var itemCount: Int = 0         // Bulunan öğe sayısı (proje taramada)
    var action: CleanAction = .deleteFiles

    // Yüksek riskli hedefler varsayılan olarak seçili değil
    var defaultSelected: Bool {
        riskLevel != .high
    }
}

// MARK: - Proje Tarama ile Bulunan Hedef

struct ScannedTarget: Identifiable, Hashable {
    let id = UUID()
    let path: URL
    let size: Int64
    let parentProject: String     // Üst proje adı
    let patternName: String       // Hangi pattern ile bulundu
    var isSelected: Bool = true   // Kullanıcı tarafından seçili mi
    var lastUsed: Date? = nil     // Projedeki son etkinlik (git/lock/manifest dosyalarından)

    static let staleAfter: TimeInterval = 90 * 24 * 3600

    /// Uzun süredir dokunulmamış proje mi? (bilinmiyorsa eski sayılır)
    var isStale: Bool {
        guard let lastUsed else { return true }
        return Date().timeIntervalSince(lastUsed) >= Self.staleAfter
    }

    /// "8 ay önce kullanıldı"
    var lastUsedDescription: String? {
        guard let lastUsed else { return nil }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.unitsStyle = .full
        return "\(f.localizedString(for: lastUsed, relativeTo: Date())) kullanıldı"
    }
}
