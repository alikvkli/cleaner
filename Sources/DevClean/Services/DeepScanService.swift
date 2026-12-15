import AppKit

// MARK: - Derin Tarama
// Sabit listede olmayan, cihaza göre değişen hedefleri bulur. Her öğe ayrı satırdır;
// geri getirilemeyecek veya indirmesi pahalı olanlar varsayılan olarak seçilmez.

enum DeepScanService {

    private static let fm = FileManager.default
    private static var home: URL { fm.homeDirectoryForCurrentUser }
    private static let minSize: Int64 = 1_000_000

    static func targets(for type: CategoryType) async -> [CleanTarget] {
        switch type {
        case .docker: return await DockerService.targets()
        case .macos: return await xcode()
        case .appCache: return userCaches() + electronCaches() + containerCaches() + appMisc()
        case .system: return systemItems()
        case .userData: return userDataItems()
        case .gradle: return gradle() + androidSDK()
        case .node: return node()
        case .python: return pythonModels()
        case .flutter: return flutter() + dartAnalysis()
        case .rust: return versions(".rustup/toolchains", "Rust toolchain", .rust)
        case .unity: return unityEditors()
        default: return []
        }
    }

    /// İndirilmiş araç sürümleri: hangisinin kullanıldığı bilinemez, bu yüzden hiçbiri seçili gelmez
    private static func versions(_ path: String, _ label: String, _ type: CategoryType, _ risk: RiskLevel = .medium) -> [CleanTarget] {
        children(path).compactMap {
            make($0, "\(label): \($0.lastPathComponent)", "Kullanan proje varsa yeniden indirilmesi gerekir", risk, type, preselect: false)
        }
    }

    private static func flutter() -> [CleanTarget] {
        ["/opt/homebrew/share/flutter/bin/cache", "/usr/local/share/flutter/bin/cache"].flatMap { base in
            subdirs(URL(fileURLWithPath: base)).filter { ["artifacts", "downloads", "pkg"].contains($0.lastPathComponent) }.compactMap {
                make($0, "Flutter SDK: \($0.lastPathComponent)", "Motor dosyaları — ilk flutter komutunda yeniden indirilir", .medium, .flutter, preselect: false)
            }
        } + versions("fvm/versions", "FVM Flutter sürümü", .flutter)
    }

    // MARK: Unity

    /// Unity Hub ile kurulmuş Editor sürümleri: hangisini hangi projenin kullandığı bilinemez, hiçbiri seçili gelmez
    private static func unityEditors() -> [CleanTarget] {
        ["/Applications/Unity/Hub/Editor", home.appendingPathComponent("Applications/Unity/Hub/Editor").path].flatMap { base in
            subdirs(URL(fileURLWithPath: base)).compactMap {
                make($0, "Unity Editor \($0.lastPathComponent)", "Bu sürümü kullanan projeler için Unity Hub'dan yeniden kurulması gerekir", .medium, .unity, preselect: false)
            }
        }
    }

    // MARK: Gradle / Android

    private static func gradle() -> [CleanTarget] {
        children(".gradle/caches").compactMap {
            make($0, "Gradle cache: \($0.lastPathComponent)", "Bağımlılık / derleme önbelleği — yeniden indirilir veya üretilir", .medium, .gradle)
        } + children(".gradle/wrapper/dists").compactMap {
            make($0, "Gradle sürümü: \($0.lastPathComponent)", "Wrapper dağıtımı — kullanan proje varsa yeniden indirilir", .medium, .gradle)
        }
    }

    /// AVD config.ini dosyalarında adı geçmeyen system image'ler kullanılmıyordur.
    private static func androidSDK() -> [CleanTarget] {
        let sdk = "Library/Android/sdk/"
        let configs = children(".android/avd").filter { $0.pathExtension == "avd" }
            .compactMap { try? String(contentsOf: $0.appendingPathComponent("config.ini"), encoding: .utf8) }
        var result: [CleanTarget] = []
        for api in children(sdk + "system-images") {
            for variant in subdirs(api) {
                for abi in subdirs(variant) {
                    let rel = "system-images/\(api.lastPathComponent)/\(variant.lastPathComponent)/\(abi.lastPathComponent)"
                    let used = configs.contains { $0.contains(rel) }
                    result += [make(abi, "Android emülatör imajı: \(api.lastPathComponent)",
                                    (used ? "Bir sanal cihaz bunu kullanıyor; silinirse açılmaz" : "Hiçbir sanal cihaz kullanmıyor") + " • \(variant.lastPathComponent)/\(abi.lastPathComponent)",
                                    used ? .high : .medium, .gradle, preselect: false)].compactMap { $0 }
                }
            }
        }
        result += children(sdk + "ndk").compactMap {
            make($0, "Android NDK \($0.lastPathComponent)", "Native derleme araçları — gerekirse Gradle yeniden indirir", .medium, .gradle, preselect: false)
        }
        for (dir, label) in [("platforms", "Android platform"), ("sources", "Android kaynak kodu"), ("build-tools", "Android build-tools")] {
            result += versions(sdk + dir, label, .gradle)
        }
        result += versions(".konan", "Kotlin/Native", .gradle)
        result += [make(home.appendingPathComponent(".android/cache"), "Android SDK indirme önbelleği", "Yeniden indirilir", .low, .gradle)].compactMap { $0 }
        return result
    }

    // MARK: Node / Python

    private static func node() -> [CleanTarget] {
        let items: [(String, String, String)] = [
            (".npm/_npx", "npx cache", "npx ile bir kez çalıştırılmış paketler"),
            (".npm/_logs", "npm log'ları", "npm hata ve işlem kayıtları"),
            (".bun/install/cache", "Bun cache", "Bun paket önbelleği"),
            (".yarn/berry/cache", "Yarn Berry cache", "Yarn paket önbelleği"),
            (".cache/pkg", "pkg cache", "Önceden derlenmiş Node ikili dosyaları")
        ]
        // .expo kökü oturum bilgisi tutar; yalnızca indirme önbellekleri alınır
        return (items + [("Library/Application Support/Code/agent-host/sdk-cache", "VS Code ajan SDK önbelleği", "Yeniden indirilir")]
            + [".expo/ios-simulator-app-cache", ".expo/android-apk-cache"].map { ($0, "Expo Go önbelleği", "Yeniden indirilir") })
            .compactMap { make(home.appendingPathComponent($0.0), $0.1, $0.2, .low, .node) }
            + versions(".nvm/versions/node", "Node sürümü", .node, .high)
    }

    private static func pythonModels() -> [CleanTarget] {
        children(".cache/huggingface/hub").filter { $0.lastPathComponent.contains("--") }.compactMap {
            make($0, "HuggingFace: \($0.lastPathComponent)", "İndirilmiş yapay zekâ modeli / veri seti", .medium, .python, preselect: false)
        } + versions(".pyenv/versions", "Python sürümü", .python, .high) + [
            make(home.appendingPathComponent(".ollama/models"), "Ollama modelleri", "İndirilmiş yapay zekâ modelleri", .medium, .python, preselect: false),
            make(home.appendingPathComponent(".lmstudio/models"), "LM Studio modelleri", "İndirilmiş yapay zekâ modelleri", .medium, .python, preselect: false),
            make(home.appendingPathComponent("miniconda3/pkgs"), "Conda paket önbelleği", "Yeniden indirilir", .medium, .python, preselect: false),
            make(home.appendingPathComponent("anaconda3/pkgs"), "Conda paket önbelleği", "Yeniden indirilir", .medium, .python, preselect: false),
            make(home.appendingPathComponent("miniforge3/pkgs"), "Conda paket önbelleği", "Yeniden indirilir", .medium, .python, preselect: false),
            make(home.appendingPathComponent(".cache/uv"), "uv cache", "uv paket önbelleği", .low, .python),
            make(home.appendingPathComponent(".cache/pip"), "pip cache (XDG)", "pip paket önbelleği", .low, .python)
        ].compactMap { $0 }
    }

    // MARK: macOS

    // MARK: Xcode / Simülatör

    private static func xcode() async -> [CleanTarget] {
        var result = archives() + xcodeMisc()
        result += ["watchOS", "tvOS", "visionOS"].flatMap {
            versions("Library/Developer/Xcode/\($0) DeviceSupport", "\($0) DeviceSupport", .macos)
        }
        result += await simulators()
        return result
    }

    private static func xcodeMisc() -> [CleanTarget] {
        // /var/folders: kullanıcıya ait geçici alan
        let temp = fm.temporaryDirectory.resolvingSymlinksInPath()
        var result = [make(temp.deletingLastPathComponent().appendingPathComponent("C/clang"), "Clang modül önbelleği", "Derleyici önbelleği — yeniden üretilir", .low, .macos)].compactMap { $0 }
        result += subdirs(temp).filter { $0.lastPathComponent.hasPrefix("XcodeDistPipeline") && isOlder($0, days: 1) }.compactMap {
            make($0, "Xcode dağıtım artığı", "Tamamlanmış App Store yüklemesinden kalan geçici dosyalar", .low, .macos)
        }
        return result
    }

    private static func dartAnalysis() -> [CleanTarget] {
        [make(home.appendingPathComponent(".dartServer/.analysis-driver"), "Dart analiz önbelleği", "IDE analiz sunucusu verisi — yeniden üretilir", .low, .flutter)].compactMap { $0 }
    }

    // MARK: Uygulama Önbellekleri

    /// Kendi kategorisi olan önbellekler burada tekrar sayılmaz.
    private static let ownedCaches: Set<String> = Set(
        CategoryRegistry.allCategories.flatMap(\.fixedTargets).map(\.path)
            .filter { $0.deletingLastPathComponent().path.hasSuffix("/Library/Caches") }
            .map(\.lastPathComponent)
    )

    private static func userCaches() -> [CleanTarget] {
        children("Library/Caches").compactMap { url in
            let name = url.lastPathComponent
            guard !ownedCaches.contains(name) else { return nil }
            if name.hasPrefix("com.apple."), name != "com.apple.dt.Xcode", name != "com.apple.python" {
                return make(url, "Önbellek: \(name)", "macOS önbelleği — ilgili uygulama açıkken temizlemek sorun çıkarabilir",
                            .medium, .appCache, preselect: false, action: .deleteContents)
            }
            let big = name.hasPrefix("ms-playwright")
            return make(url, "Önbellek: \(name)", big ? "İndirilmiş test tarayıcıları" : "Uygulama önbelleği — kendiliğinden yeniden oluşur",
                        big ? .medium : .low, .appCache, preselect: !isAppRunning(name))
        }
    }

    static let electronCacheNames: Set<String> = [
        "Cache", "Code Cache", "GPUCache", "CachedData", "CachedExtensionVSIXs",
        "ShaderCache", "GrShaderCache", "DawnWebGPUCache", "DawnGraphiteCache"
    ]

    /// VS Code, Claude, Postman gibi Chromium tabanlı uygulamaların Application Support içindeki önbellekleri
    private static func electronCaches() -> [CleanTarget] {
        var found: [CleanTarget] = []
        for app in children("Library/Application Support") {
            let name = app.lastPathComponent
            func walk(_ url: URL, _ depth: Int) {
                for child in subdirs(url) {
                    if electronCacheNames.contains(child.lastPathComponent) {
                        let running = isAppRunning(name)
                        if let t = make(child, "\(name): \(child.lastPathComponent)",
                                        running ? "Uygulama şu an açık; kapattıktan sonra temizle" : "Uygulama önbelleği — kendiliğinden yeniden oluşur",
                                        .low, .appCache, preselect: !running) { found.append(t) }
                    } else if depth < 2 {
                        walk(child, depth + 1)
                    }
                }
            }
            // com.apple.* klasörleri sistemindir
            if !name.hasPrefix("com.apple.") { walk(app, 0) }
        }
        return found
    }

    /// Aynı ürünün daha yeni sürümü varken kalan eski JetBrains / Android Studio klasörleri
    private static func jetBrainsOldVersions() -> [CleanTarget] {
        var result: [CleanTarget] = []
        for root in ["Library/Application Support/JetBrains", "Library/Application Support/Google"] {
            var byProduct: [String: [(version: String, url: URL)]] = [:]
            for url in children(root) {
                let name = url.lastPathComponent
                guard let r = name.range(of: #"20\d\d\.\d.*$"#, options: .regularExpression) else { continue }
                byProduct[String(name[..<r.lowerBound]), default: []].append((String(name[r]), url))
            }
            for (_, versions) in byProduct {
                let sorted = versions.sorted { $0.version.compare($1.version, options: .numeric) == .orderedAscending }
                result += sorted.dropLast().compactMap {
                    make($0.url, "Eski IDE sürümü: \($0.url.lastPathComponent)", "Daha yeni sürüm yüklü — eski ayarlar ve eklentiler", .high, .userData)
                }
            }
        }
        return result
    }

    private static func archives() -> [CleanTarget] {
        children("Library/Developer/Xcode/Archives").flatMap { subdirs($0) }.filter { $0.pathExtension == "xcarchive" }.compactMap {
            make($0, "Arşiv: \($0.deletingPathExtension().lastPathComponent)", "App Store gönderimi ve dSYM içerebilir; geri getirilemez", .high, .macos)
        }
    }

    /// App Store uygulamalarının sandbox önbellekleri (yalnızca Caches; belge ve veriye dokunulmaz)
    private static func containerCaches() -> [CleanTarget] {
        let sandbox = children("Library/Containers").map { ($0, $0.appendingPathComponent("Data/Library/Caches")) }
        let groups = children("Library/Group Containers").map { ($0, $0.appendingPathComponent("Library/Caches")) }
        return (sandbox + groups).compactMap { root, caches in
            let id = root.lastPathComponent
            let apple = id.contains("com.apple.")
            guard FileSizeService.exists(at: caches), !FileSizeService.isSymlink(caches) else { return nil }
            return make(caches, "Önbellek: \(id)", "Sandbox uygulama önbelleği — kendiliğinden yeniden oluşur", .low, .appCache,
                        preselect: !apple && !isAppRunning(id), action: .deleteContents)
        }
    }

    private static func appMisc() -> [CleanTarget] {
        let support = home.appendingPathComponent("Library/Application Support")
        return [make(support.appendingPathComponent("Google/GoogleUpdater/crx_cache"), "Google güncelleyici önbelleği", "Chrome güncelleme paketleri", .low, .appCache)].compactMap { $0 }
    }

    // MARK: macOS Sistem

    private static func systemItems() -> [CleanTarget] {
        children("Library/iTunes").filter { $0.lastPathComponent.hasSuffix("Software Updates") }.compactMap {
            make($0, "iOS kurulum dosyaları: \($0.lastPathComponent)", "İndirilmiş iPhone/iPad .ipsw dosyaları", .medium, .system)
        } + [
            make(home.appendingPathComponent("Library/Application Support/com.apple.wallpaper/aerials/videos"), "Hareketli duvar kâğıtları",
                 "İndirilmiş videolar — kullanılıyorsa yeniden indirilir", .medium, .system, preselect: false, action: .deleteContents)
        ].compactMap { $0 }
    }

    // MARK: Uygulama Verileri

    private static func userDataItems() -> [CleanTarget] {
        let support = home.appendingPathComponent("Library/Application Support")
        return jetBrainsOldVersions() + children(".claude/projects").compactMap {
            make($0, "Claude Code geçmişi: \($0.lastPathComponent)", "Sohbet kayıtları ve proje belleği — geri getirilemez", .high, .userData)
        } + children("Music/Music/Previous Libraries.localized").compactMap {
            make($0, "Eski müzik kütüphanesi: \($0.lastPathComponent)", "Müzik uygulamasının eski veritabanı yedeği", .high, .userData)
        } + [
            make(support.appendingPathComponent("Claude/vm_bundles"), "Claude sanal makinesi", "Claude Cowork VM diski — yeniden indirilir, içindeki oturum verisi kaybolur", .high, .userData),
            make(home.appendingPathComponent(".gemini/antigravity/conversations"), "Antigravity konuşmaları (eski)", "Yapay zekâ konuşma geçmişi — geri getirilemez", .high, .userData),
            make(home.appendingPathComponent(".gemini/antigravity-ide/conversations"), "Antigravity IDE konuşmaları", "Yapay zekâ konuşma geçmişi — geri getirilemez", .high, .userData),
            make(home.appendingPathComponent(".gemini/antigravity-ide/brain"), "Antigravity IDE çalışma verisi", "Ajanın plan ve çıktı dosyaları — geri getirilemez", .high, .userData)
        ].compactMap { $0 }
    }

    static func isSimulatorShutdown(_ udid: String) async -> Bool {
        let list = await ShellService.json("xcrun", ["simctl", "list", "devices", "-j"])
        let devices = (list?["devices"] as? [String: [[String: Any]]] ?? [:]).values.flatMap { $0 }
        return devices.first { $0["udid"] as? String == udid }?["state"] as? String == "Shutdown"
    }

    private static func simulators() async -> [CleanTarget] {
        var result: [CleanTarget] = []
        var usedRuntimes: Set<String> = []
        let list = await ShellService.json("xcrun", ["simctl", "list", "devices", "-j"])
        for (runtime, devices) in list?["devices"] as? [String: [[String: Any]]] ?? [:] {
            if !devices.isEmpty { usedRuntimes.insert(runtime) }
            for d in devices {
                guard let udid = d["udid"] as? String, let name = d["name"] as? String,
                      let data = d["dataPath"] as? String else { continue }
                let open = d["state"] as? String != "Shutdown"
                let dead = d["isAvailable"] as? Bool == false
                let url = URL(fileURLWithPath: data).deletingLastPathComponent()
                // Cihazı ve kurulu uygulamaları silmeden boşaltılabilen kısım
                var shared: Int64 = 0
                if !dead && !open {
                    for (sub, label) in [("Library/Application Support/PRBPosterExtensionDataStore", "duvar kâğıdı önbelleği"), ("Library/Caches", "önbellek")] {
                        if let t = make(url.appendingPathComponent("data/" + sub), "Simülatör \(name): \(label)",
                                        "Yeniden üretilir; cihaz ve uygulamalar kalır", .low, .macos, action: .simctlData(udid: udid)) {
                            result.append(t); shared += t.size
                        }
                    }
                }
                if var t = make(url, "Simülatör: \(name)",
                                dead ? "Runtime'ı kaldırılmış, artık kullanılamıyor" : (open ? "Şu an AÇIK • " : "") + "Cihaz ve içindeki uygulama verisi silinir",
                                dead ? .low : .high, .macos, action: .simctlDevice(udid)) {
                    t.size = max(1, t.size - shared) // alt satırlar iki kez sayılmasın
                    result.append(t)
                }
            }
        }
        let runtimes = await ShellService.json("xcrun", ["simctl", "runtime", "list", "-j"])
        for (id, value) in runtimes ?? [:] {
            guard let r = value as? [String: Any], r["deletable"] as? Bool == true,
                  let size = (r["sizeBytes"] as? NSNumber)?.int64Value else { continue }
            let used = usedRuntimes.contains(r["runtimeIdentifier"] as? String ?? "")
            result.append(CleanTarget(
                path: URL(fileURLWithPath: r["path"] as? String ?? "/"), name: "Simülatör runtime \(r["version"] as? String ?? "")",
                description: used ? "Mevcut simülatörler bunu kullanıyor; silinirse çalışmazlar" : "Hiçbir simülatör kullanmıyor — Xcode'dan yeniden indirilebilir",
                riskLevel: used ? .high : .medium, categoryType: .macos,
                size: size, isSelected: false, exists: true, action: .simctlRuntime(id)
            ))
        }
        return result
    }

    // MARK: Yardımcılar

    private static func children(_ relative: String) -> [URL] { subdirs(home.appendingPathComponent(relative)) }

    private static func subdirs(_ url: URL) -> [URL] {
        ((try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true && !FileSizeService.isSymlink($0) }
    }

    private static func make(_ url: URL, _ name: String, _ detail: String, _ risk: RiskLevel, _ type: CategoryType,
                             preselect: Bool = true, action: CleanAction = .deleteItem) -> CleanTarget? {
        let size = FileSizeService.size(at: url)
        guard size >= minSize else { return nil }
        return CleanTarget(path: url, name: name, description: detail, riskLevel: risk, categoryType: type,
                           size: size, isSelected: preselect && risk != .high, exists: true, action: action)
    }

    private static func isOlder(_ url: URL, days: Double) -> Bool {
        guard let d = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else { return false }
        return Date().timeIntervalSince(d) > days * 86400
    }

    private static func isAppRunning(_ folder: String) -> Bool {
        let name = folder.lowercased()
        return NSWorkspace.shared.runningApplications.contains { app in
            guard app.activationPolicy == .regular else { return false }
            let id = app.bundleIdentifier?.lowercased() ?? ""
            let appName = app.localizedName?.lowercased() ?? ""
            if name == id || name == appName { return true }
            if name == "code" { return id == "com.microsoft.vscode" }
            return name == "google" && id.hasPrefix("com.google.chrome")
                || name == "jetbrains" && id.hasPrefix("com.jetbrains.")
        }
    }
}
