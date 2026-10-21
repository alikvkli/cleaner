import Foundation

// MARK: - Sistem Artıkları Modeli

enum JunkGroup: String, CaseIterable, Identifiable, Sendable {
    case leftovers       // Silinmiş uygulamalardan kalanlar
    case logs            // Kayıtlar ve çökme raporları
    case installers      // Kurulum dosyaları (.dmg, .pkg…)
    case browsers        // Tarayıcı web görsel/medya önbellekleri
    case mailDownloads   // Mail ekleri ve geçici indirmeler
    case timeMachine     // Time Machine yerel anlık görüntüleri
    case backups         // iOS cihaz yedekleri

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leftovers: return "Silinmiş uygulamalardan kalanlar"
        case .logs: return "Kayıtlar ve çökme raporları"
        case .installers: return "Kurulum dosyaları"
        case .browsers: return "Tarayıcı web önbellekleri"
        case .mailDownloads: return "Mail geçici ekleri ve indirmeleri"
        case .timeMachine: return "Time Machine yerel anlık görüntüleri"
        case .backups: return "iPhone / iPad yedekleri"
        }
    }

    var subtitle: String {
        switch self {
        case .leftovers: return "Artık yüklü olmayan uygulamaların önbellek, tercih ve veri klasörleri"
        case .logs: return "Uygulamaların yazdığı eski log dosyaları; ihtiyaç olunca yeniden oluşur"
        case .installers: return "İndirilenler klasöründeki kurulum paketleri (.dmg, .pkg)"
        case .browsers: return "Chrome, Safari, Edge, Arc gibi tarayıcıların geçici web medya önbelleği (oturumlar korunur)"
        case .mailDownloads: return "Mail ile açılmış ve diske kaydedilmiş yerel ek dosyaları"
        case .timeMachine: return "Harici disk takılı değilken macOS'un yerel diskte tuttuğu APFS anlık yedeklemeleri"
        case .backups: return "Finder ile alınmış cihaz yedekleri; geri yükleme için gerekebilir"
        }
    }

    /// true: Çöp Kutusu'na taşınır (geri alınabilir). false: kalıcı silinir (yeniden üretilebilir veriler veya sistem komutu).
    var movesToTrash: Bool {
        switch self {
        case .logs, .browsers, .timeMachine: return false
        default: return true
        }
    }
}

struct JunkItem: Identifiable, Hashable, Sendable {
    let id: UUID
    let group: JunkGroup
    let name: String
    let detail: String
    let path: URL
    let size: Int64
    var isSelected: Bool

    var formattedSize: String { ByteFormatter.format(size) }

    init(id: UUID = UUID(), group: JunkGroup, name: String, detail: String, path: URL, size: Int64, isSelected: Bool) {
        self.id = id
        self.group = group
        self.name = name
        self.detail = detail
        self.path = path
        self.size = size
        self.isSelected = isSelected
    }
}
