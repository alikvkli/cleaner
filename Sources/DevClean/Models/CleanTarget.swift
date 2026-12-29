import Foundation

// MARK: - Temizleme Aksiyonu
// Çoğu hedef dizin silinerek temizlenir; bazıları için doğru yol bir araç komutudur.

enum CleanAction: Hashable {
    case deleteFiles          // Dizini sil
    case deleteItem           // Derin taramada bulunan tek öğeyi sil
    case deleteContents       // Öğenin içini boşalt, klasörü bırak
    case simctlData(udid: String) // Kapalı simülatörün yeniden üretilebilir verisini boşalt
    case trashItem            // Çöp Kutusu'na taşı (geri alınabilir)
    case admin(AdminTask)     // Yönetici parolası gerekir
    case androidDevice        // Sanal cihazı, kayıt dosyasıyla (.ini) birlikte sil
    case simctlDevice(String)
    case simctlRuntime(String)
    case dockerContainer(String)
    case dockerImage(refs: [String])
    case dockerVolume(String)
    case dockerBuildCache
    case brewCleanup          // brew cleanup -s --prune=all

    /// Container'lar image'lardan, simülatörler runtime'lardan önce silinmeli
    var order: Int {
        switch self {
        case .simctlData: return -1 // cihazın kendisinden önce
        case .dockerContainer, .simctlDevice, .androidDevice: return 0
        case .dockerImage, .dockerVolume, .simctlRuntime: return 1
        case .trashItem: return 4 // çöp boşaltma ve alt öğelerden sonra
        case .admin: return 3
        default: return 2
        }
    }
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
    var size: Int64
    let parentProject: String     // Üst proje adı
    let patternName: String       // Hangi pattern ile bulundu
    var isSelected: Bool = true   // Kullanıcı tarafından seçili mi
    var isTrackedByGit = false    // Çöp Kutusu'na taşınır, toplu seçime girmez
    var riskLevel: RiskLevel = .low
    var projectRoot: URL          // Deponun / projenin kök klasörü
    var lastUsed: Date? = nil     // Projedeki son etkinlik; belirlenemediyse nil

    /// "Proje/android/app/build": her Android projesinde aynı görünen "app/build" yerine hangi proje olduğu okunur
    var displayName: String {
        let root = projectRoot.path
        guard path.path.hasPrefix(root + "/") else { return "\(parentProject)/\(patternName)" }
        return projectRoot.lastPathComponent + path.path.dropFirst(root.count)
    }

    /// Yalnızca elle seçilebilir: Git'te kayıtlı veya yeniden üretilemeyebilecek klasör (ör. Unity Builds)
    var needsReview: Bool { isTrackedByGit || riskLevel == .high }

    /// Altı aydır dokunulmamış projenin yeniden üretilebilir klasörü mü? Tarihi bilinmeyen proje eski sayılmaz.
    var isStaleLeftover: Bool {
        guard !needsReview, let lastUsed,
              let limit = Calendar.current.date(byAdding: .month, value: -6, to: Date()) else { return false }
        return lastUsed < limit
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
