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
        formatter.string(fromByteCount: bytes)
    }

    /// Kısa format (ör. "4.8G")
    static func formatShort(_ bytes: Int64) -> String {
        if bytes >= 1_073_741_824 {
            return String(format: "%.1fG", Double(bytes) / 1_073_741_824)
        } else if bytes >= 1_048_576 {
            return String(format: "%.0fM", Double(bytes) / 1_048_576)
        } else if bytes >= 1024 {
            return String(format: "%.0fK", Double(bytes) / 1024)
        } else {
            return "\(bytes)B"
        }
    }
}
