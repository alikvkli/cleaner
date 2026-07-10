import Foundation

actor HistoryService {
    private static let key = "devclean.history"

    static func loadHistory() -> [CleanHistoryItem] {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return []
        }
        do {
            let decoder = JSONDecoder()
            return try decoder.decode([CleanHistoryItem].self, from: data).sorted { $0.date > $1.date }
        } catch {
            return []
        }
    }

    static func saveHistory(_ history: [CleanHistoryItem]) {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(history)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            // Sessizce devam et
        }
    }

    static func addRecord(freedSize: Int64, categoryTypes: [CategoryType], details: [String]) {
        guard freedSize > 0 else { return }
        var current = loadHistory()
        let newItem = CleanHistoryItem(
            id: UUID(),
            date: Date(),
            freedSize: freedSize,
            categoryTypes: categoryTypes,
            details: details
        )
        current.append(newItem)
        saveHistory(current)
    }

    static func clearAll() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
