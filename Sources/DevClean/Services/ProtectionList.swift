import Foundation

// MARK: - Koruma Listesi
// Kullanıcının "bir daha önerme" dediği öğeler. Hem taramada hem silme anında uygulanır.

struct ProtectedItem: Codable, Identifiable, Hashable {
    let path: String
    let name: String
    var id: String { path }

    /// Docker öğeleri ve komutla silinenler gerçek bir dosya yolu taşımaz
    var isFile: Bool { !["/docker/", "/simruntime/", "/admin/"].contains { path.hasPrefix($0) } }
}

struct ProtectionList: Equatable {
    private(set) var items: [ProtectedItem] = []

    /// Korunan bir şeyi silecek her öğe engellenir: kendisi, içindekiler ve onu kapsayan üst klasörler
    func blocks(_ path: String) -> Bool {
        guard !items.isEmpty else { return false }
        let path = Self.normalize(path)
        // Docker'ın veri klasörü, korunan image ve volume'ları da içerir
        if path.hasSuffix("/com.docker.docker"), items.contains(where: { $0.path.hasPrefix("/docker/") }) { return true }
        return items.contains {
            let kept = Self.normalize($0.path)
            return kept == path || path.hasPrefix(kept + "/") || kept.hasPrefix(path + "/")
        }
    }

    func blocks(_ target: CleanTarget) -> Bool { blocks(target.protectionPath) }
    func blocks(_ target: ScannedTarget) -> Bool { blocks(target.path.path) }

    mutating func add(_ item: ProtectedItem) {
        guard !items.contains(where: { $0.path == item.path }) else { return }
        items.append(item)
    }

    mutating func remove(_ item: ProtectedItem) { items.removeAll { $0.path == item.path } }

    private static func normalize(_ path: String) -> String {
        URL(fileURLWithPath: path).standardized.path.lowercased()
    }

    // MARK: Kayıt

    private static let key = "devclean.protected"

    static func load() -> ProtectionList {
        guard let data = UserDefaults.standard.data(forKey: key),
              let items = try? JSONDecoder().decode([ProtectedItem].self, from: data) else { return ProtectionList() }
        return ProtectionList(items: items)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}

extension CleanTarget {
    /// Taramalar arasında değişmeyen kimlik
    var protectionPath: String {
        switch action {
        case .simctlRuntime(let id): return "/simruntime/\(id)"
        case .admin(let task): return "/admin/\(task.rawValue)"
        default: return path.path
        }
    }
}
