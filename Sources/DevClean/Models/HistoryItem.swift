import Foundation

struct CleanHistoryItem: Identifiable, Codable {
    let id: UUID
    let date: Date
    let freedSize: Int64
    let categoryTypes: [CategoryType]
    let details: [String]

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var formattedSize: String {
        ByteFormatter.format(freedSize)
    }
}
