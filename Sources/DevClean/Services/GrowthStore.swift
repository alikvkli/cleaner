import Foundation

// MARK: - Boyut Kayıtlarının Saklanması
// Yalnızca bu Mac'te tutulur. Gün başına tek kayıt vardır.

enum GrowthStore {
    private static let maxDays = 35

    private static var file: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DevClean/size-history.json")
    }

    static func load() -> [SizeSnapshot] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([SizeSnapshot].self, from: data)) ?? []
    }

    static func save(_ history: [SizeSnapshot]) {
        guard let data = try? JSONEncoder().encode(history) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    static func adding(_ new: SizeSnapshot, to history: [SizeSnapshot], calendar: Calendar = .current) -> [SizeSnapshot] {
        var history = history
        if let i = history.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: new.date) }) {
            history[i] = history[i].mergingLowest(new)
        } else {
            history.append(new)
        }
        return Array(history.sorted { $0.date < $1.date }.suffix(maxDays))
    }
}
