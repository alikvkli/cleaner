import Foundation

// MARK: - Boyut Formatlama

enum ByteFormatter {
    private static let formatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
        f.countStyle = .file
        f.allowsNonnumericFormatting = false  // "Zero bytes" yerine "0 bytes"
        return f
    }()

    /// Int64 byte değerini okunabilir formata çevirir (ör. "4.8 GB")
    static func format(_ bytes: Int64) -> String {
        // Sistem biçimleyicisi sıfırı İngilizce "0 bytes" yazıyor
        bytes == 0 ? "0 KB" : formatter.string(fromByteCount: bytes)
    }
}
