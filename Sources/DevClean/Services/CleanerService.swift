import Foundation

// MARK: - Temizleme Servisi

actor CleanerService {

    /// Seçilen hedefleri temizle
    func clean(
        results: [ScanResult],
        progress: @escaping (CleanProgress) -> Void
    ) async -> Int64 {

        // Toplam silinecek öğe sayısını hesapla
        let allTargets = results.flatMap { $0.targets.filter { $0.isSelected && $0.exists && $0.size > 0 } }
        let allScanned = results.flatMap { $0.scannedTargets.filter { $0.isSelected } }
        let totalItems = allTargets.count + allScanned.count

        progress(.started(totalItems: totalItems))

        var totalFreed: Int64 = 0
        var current = 0

        // 1. Sabit hedefleri temizle
        for result in results {
            for target in result.targets where target.isSelected && target.exists && target.size > 0 {
                current += 1
                let path = target.path.path
                progress(.cleaning(path: path, current: current, total: totalItems))

                if target.categoryType == .docker {
                    // Docker komut bazlı temizleme
                    do {
                        let dockerType = dockerTypeForTarget(target.name)
                        let freed = try await ShellService.dockerPrune(type: dockerType)
                        totalFreed += freed
                        progress(.cleaned(path: target.name, freedSize: freed))
                    } catch {
                        progress(.error(path: target.name, message: error.localizedDescription))
                    }
                } else {
                    // Dosya sistemi bazlı temizleme
                    let freed = await deleteDirectory(at: target.path)
                    totalFreed += freed
                    if freed > 0 {
                        progress(.cleaned(path: path, freedSize: freed))
                    } else {
                        progress(.error(path: path, message: "Silinemedi veya zaten boş"))
                    }
                }
            }

            // 2. Tarama ile bulunan hedefleri temizle
            for scanned in result.scannedTargets where scanned.isSelected {
                current += 1
                let path = scanned.path.path
                progress(.cleaning(path: path, current: current, total: totalItems))

                let freed = await deleteDirectory(at: scanned.path)
                totalFreed += freed
                if freed > 0 {
                    progress(.cleaned(path: path, freedSize: freed))
                } else {
                    progress(.error(path: path, message: "Silinemedi veya zaten boş"))
                }
            }
        }

        progress(.completed(totalFreed: totalFreed))
        return totalFreed
    }

    // MARK: - Silme İşlemleri

    private func isPathSafeToDelete(at url: URL) -> Bool {
        let path = url.standardized.path.lowercased()
        
        // Kritik sistem dizinleri kontrolü
        if path == "/" || path == "/system" || path == "/library" || path == "/usr" || path == "/var" || path == "/bin" || path == "/sbin" {
            return false
        }
        
        let home = FileManager.default.homeDirectoryForCurrentUser.standardized.path.lowercased()
        if path == home {
            return false
        }
        
        // Kişisel ana klasörlerin kendisinin silinmesini kesinlikle önle
        let personalFolders = [
            home + "/desktop",
            home + "/documents",
            home + "/downloads",
            home + "/pictures",
            home + "/music",
            home + "/movies",
            home + "/library"
        ]
        if personalFolders.contains(path) {
            return false
        }
        
        // Fotoğrafların, albümlerin ve fotoğraf kütüphanelerinin korunması
        if path.contains("/pictures") || path.contains("/photos") || path.contains("photoslibrary") {
            return false
        }
        
        // Sadece izin verilen geliştirici hedefleri silinebilir
        let allowedSubstrings = [
            "node_modules", ".next", ".nuxt", "build", ".dart_tool",
            ".gradle", "vendor", "__pycache__", ".venv", "venv",
            ".tox", ".mypy_cache", ".pytest_cache", ".gem", ".bundle",
            "deriveddata", "archives", "ios devicesupport", "cocoapods",
            "homebrew", "avd", "logs", ".trash", ".npm", ".cache", "caches",
            "coresimulator"
        ]
        
        var isAllowed = false
        for allowed in allowedSubstrings {
            if path.contains(allowed) {
                isAllowed = true
                break
            }
        }
        
        return isAllowed
    }

    private func deleteDirectory(at url: URL) async -> Int64 {
        guard isPathSafeToDelete(at: url) else {
            return 0
        }
        
        let size = await FileSizeService.directorySize(at: url)
        do {
            try FileManager.default.removeItem(at: url)
            return size
        } catch {
            // Dizin içindeki dosyaları tek tek silmeyi dene
            return await deleteContents(of: url)
        }
    }

    /// Dizinin içeriğini sil ama dizini kendisini bırak
    private func deleteContents(of url: URL) async -> Int64 {
        guard isPathSafeToDelete(at: url) else {
            return 0
        }
        
        var freed: Int64 = 0
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: nil,
            options: []
        ) else { return 0 }

        for item in contents {
            guard isPathSafeToDelete(at: item) else { continue }
            let itemSize = await FileSizeService.directorySize(at: item)
            do {
                try FileManager.default.removeItem(at: item)
                freed += itemSize
            } catch {
                // Sessizce devam et
            }
        }
        return freed
    }

    // MARK: - Yardımcılar

    private func dockerTypeForTarget(_ name: String) -> String {
        if name.contains("image") { return "images" }
        if name.contains("build") { return "builder" }
        if name.contains("container") { return "containers" }
        if name.contains("volume") { return "volumes" }
        return "system"
    }
}
