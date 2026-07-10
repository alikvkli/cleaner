import Foundation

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
}
