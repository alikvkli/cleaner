import SwiftUI

// MARK: - Temizleme Sonucu Etiketi
// Düşük riskli öğelerde gürültü yaratmamak için etiket gösterilmez;
// yalnızca kullanıcının dikkat etmesi gereken durumlar işaretlenir.

struct RiskBadgeView: View {
    let level: RiskLevel
    var showLow = false

    var body: some View {
        if level != .low || showLow {
            Label(level.label, systemImage: level.icon)
                .font(.caption2.weight(.medium))
                .foregroundStyle(level.color)
                .help(level.explanation)
        }
    }
}
