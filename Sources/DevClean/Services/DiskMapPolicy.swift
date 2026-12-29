import Foundation

// MARK: - Harita Silme Kuralı
// Haritada her şey görünür ama her şey taşınamaz. Emin olunamayan yer kapalıdır.

enum DiskMapPolicy {
    private static let standardFolders: Set<String> = [
        "Applications", "Desktop", "Documents", "Downloads", "Library", "Movies", "Music", "Pictures", "Public", "Sites"
    ]
    private static let secrets: Set<String> = [".Trash", ".ssh", ".gnupg", ".aws", ".kube", ".config", ".password-store"]
    private static let libraries: Set<String> = ["photoslibrary", "photolibrary", "musiclibrary", "tvlibrary"]

    /// Taşınamıyorsa kullanıcıya gösterilecek neden; taşınabiliyorsa nil
    static func reason(
        _ path: String, home: String, protection: ProtectionList,
        allowsAppData: (URL) -> Bool = { CleanPolicy.allowsTrash($0) }
    ) -> String? {
        if path.hasPrefix("/Applications/") || path.hasPrefix(home + "/Applications/") { return "Uygulamalar sekmesinden kaldır" }
        guard path.hasPrefix(home + "/") else { return "macOS'a veya bütün kullanıcılara ait" }
        let parts = path.dropFirst(home.count + 1).split(separator: "/").map(String.init)
        guard let first = parts.first, !parts.contains(".."), !parts.contains(".") else { return "Geçersiz yol" }

        if parts.count == 1, standardFolders.contains(first) { return "macOS'un standart klasörü; içine girip seç" }
        if secrets.contains(first) { return first == ".Trash" ? "Zaten Çöp Kutusu'nda" : "Anahtar ve ayarlar içerir" }
        if parts.contains(where: { libraries.contains(($0 as NSString).pathExtension.lowercased()) }) {
            return "Kütüphaneyi kendi uygulamasından yönet"
        }
        if parts.contains(".git") { return "Git deposunun parçası" }
        if protection.blocks(path) { return "Koruma listesinde" }
        if first == "Library" {
            // Yalnızca uygulama verileri; Mail, Mesajlar, iCloud Drive gibi yerler kapalı
            guard parts.count >= 3 else { return "macOS'un standart klasörü; içine girip seç" }
            let owner = URL(fileURLWithPath: home + "/" + parts.prefix(3).joined(separator: "/"))
            guard allowsAppData(owner) else { return "Sistem verisi veya Temizle sekmesinden yönetilir" }
        } else if first.hasPrefix(".") {
            guard allowsAppData(URL(fileURLWithPath: home + "/" + first)) else { return "Anahtar ve ayarlar içerir" }
        }
        return nil
    }
}
