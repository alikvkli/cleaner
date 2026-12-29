import Foundation

// MARK: - Disk Uyarı Kuralı

enum DiskAlertPolicy {
    static let thresholds = [10, 20, 50, 100] // GB
    /// Disk dolu kaldıkça her gün en fazla bir kez hatırlatılır
    static let interval: TimeInterval = 24 * 3600

    static func shouldAlert(free: Int64, thresholdGB: Int, last: Date?, now: Date = Date()) -> Bool {
        guard free < Int64(thresholdGB) * 1_000_000_000 else { return false }
        guard let last, last <= now else { return true }
        return now.timeIntervalSince(last) >= interval
    }

    /// Menü çubuğunda yer kaplamayan kısa yazım: "119 GB"
    static func shortFree(_ bytes: Int64) -> String {
        bytes >= 1_000_000_000 ? "\(bytes / 1_000_000_000) GB" : ByteFormatter.format(bytes)
    }
}
