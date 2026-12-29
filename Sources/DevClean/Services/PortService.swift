import Foundation

// MARK: - Dinleyen Süreçler
// lsof hangi portun kimde olduğunu, ps sürecin ne zamandır çalıştığını söyler. Yalnızca kullanıcının kendi süreçleri görünür.

struct PortProcess: Identifiable, Equatable, Sendable {
    let pid: Int32
    var ports: [Int]
    /// Yerel ağdaki başka cihazlar da bağlanabilir mi?
    var isOpenToNetwork: Bool
    var command: String
    var executable = ""
    /// Aynı numara sonradan başka sürece verilebilir; kapatmadan önce başlangıç anı da karşılaştırılır
    var startedAt = ""
    var uptime = ""
    var memory: Int64 = 0
    var folder: String?

    var id: Int32 { pid }
    var title: String { ":" + ports.map(String.init).joined(separator: ", ") }
    var name: String { executable.isEmpty ? command : (executable as NSString).lastPathComponent }

    /// Uygulamalar ve sistem süreçleri kendi yerlerinden kapatılır
    var isDevServer: Bool {
        guard !executable.isEmpty, pid != ProcessInfo.processInfo.processIdentifier else { return false }
        // macOS'ta python komutu, framework içindeki Python.app'ten çalışır; uygulama değildir
        if ["/Python.framework/", "/Python3.framework/"].contains(where: executable.contains) { return true }
        if executable.hasPrefix("/Library/Java/") { return true }
        return !executable.contains(".app/Contents/")
            && !["/System/", "/usr/libexec/", "/usr/sbin/", "/sbin/", "/Library/"].contains { executable.hasPrefix($0) }
    }

    var uptimeDescription: String { Self.describe(uptime) }

    /// ps biçimi: [[gün-]saat:]dakika:saniye
    static func describe(_ etime: String) -> String {
        let days = etime.split(separator: "-")
        let parts = (days.last ?? "").split(separator: ":").compactMap { Int($0) }
        if days.count == 2, let d = Int(days[0]), d > 0 { return "\(d) gündür" }
        if parts.count == 3, parts[0] > 0 { return "\(parts[0]) saattir" }
        if parts.count >= 2, parts[parts.count - 2] > 0 { return "\(parts[parts.count - 2]) dakikadır" }
        return "yeni başladı"
    }
}

enum PortService {
    static func list() async -> [PortProcess]? {
        guard let result = try? await ShellService.run("lsof", arguments: ["-nP", "-iTCP", "-sTCP:LISTEN", "-FpcPn"], timeout: 30),
              isUsable(output: result.output, error: result.error, exitCode: result.exitCode) else { return nil }
        var found = parsePorts(result.output)
        guard !found.isEmpty else { return [] }
        let pids = found.map { String($0.pid) }.joined(separator: ",")
        async let processDetails = details(pids)
        async let folders = ShellService.run("lsof", arguments: ["-a", "-p", pids, "-d", "cwd", "-Fpn"], timeout: 30)
        let info = await processDetails
        let cwd = parseFolders((try? await folders)?.output ?? "")
        for i in found.indices {
            if let d = info[found[i].pid] {
                found[i].executable = d.executable
                found[i].startedAt = d.startedAt
                found[i].uptime = d.uptime
                found[i].memory = d.memory
            }
            found[i].folder = cwd[found[i].pid].flatMap { $0 == "/" ? nil : $0 }
        }
        return found.sorted { ($0.ports.first ?? 0) < ($1.ports.first ?? 0) }
    }

    /// - Returns: Kapatılamadıysa nedeni
    static func stop(_ process: PortProcess, force: Bool) async -> String? {
        guard process.isDevServer, process.pid > 1 else { return "Bu süreç buradan kapatılmaz" }
        guard let now = await details(String(process.pid))[process.pid] else { return nil } // zaten kapanmış
        guard !process.startedAt.isEmpty, now.startedAt == process.startedAt, now.executable == process.executable else { return "Süreç değişmiş; listeyi yenile" }
        guard kill(process.pid, force ? SIGKILL : SIGTERM) == 0 else {
            return errno == ESRCH ? nil : "Kapatma izni yok"
        }
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(150))
            if kill(process.pid, 0) != 0 { return nil }
            if let state = await details(String(process.pid))[process.pid], state.startedAt != process.startedAt { return nil }
        }
        return force ? "Süreç kapanmadı" : "Süreç kapanma isteğine yanıt vermedi"
    }

    // MARK: Ayrıştırma

    /// lsof, dinleyen süreç yoksa veya okuyamadığı tek bir yer varsa da 1 ile çıkar; bunlar hata değildir
    static func isUsable(output: String, error: String, exitCode: Int32) -> Bool {
        exitCode == 0 || !output.isEmpty || error.isEmpty
    }

    static func parsePorts(_ text: String) -> [PortProcess] {
        var result: [PortProcess] = []
        for line in text.split(separator: "\n") {
            let value = String(line.dropFirst())
            switch line.first {
            case "p":
                guard let pid = Int32(value) else { continue }
                result.append(PortProcess(pid: pid, ports: [], isOpenToNetwork: false, command: ""))
            case "c":
                if let i = result.indices.last { result[i].command = value }
            case "n":
                guard let i = result.indices.last, let colon = value.lastIndex(of: ":"), let port = Int(value[value.index(after: colon)...]) else { continue }
                if !result[i].ports.contains(port) { result[i].ports.append(port) }
                let host = value[..<colon]
                if !(host.hasPrefix("127.") || host == "[::1]" || host == "localhost") { result[i].isOpenToNetwork = true }
            default: continue
            }
        }
        for i in result.indices { result[i].ports.sort() }
        return result.filter { !$0.ports.isEmpty }
    }

    static func parseFolders(_ text: String) -> [Int32: String] {
        var result: [Int32: String] = [:]
        var pid: Int32?
        for line in text.split(separator: "\n") {
            if line.first == "p" { pid = Int32(line.dropFirst()) }
            if line.first == "n", let pid { result[pid] = String(line.dropFirst()) }
        }
        return result
    }

    struct Details: Equatable { let startedAt: String; let uptime: String; let memory: Int64; let executable: String }

    /// Dil ayarı tarihin biçimini değiştirebilir; LC_ALL=C ile sabitlenir
    private static func details(_ pids: String) async -> [Int32: Details] {
        let result = try? await ShellService.run("LC_ALL=C", arguments: ["ps", "-o", "pid=,rss=,etime=,lstart=,comm=", "-p", pids], timeout: 15)
        return parseDetails(result?.output ?? "")
    }

    static func parseDetails(_ text: String) -> [Int32: Details] {
        var result: [Int32: Details] = [:]
        for line in text.split(separator: "\n") {
            // pid rss etime | Sal Ara 29 17:53:00 2026 | yol (boşluk içerebilir)
            let f = line.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: true)
            guard f.count == 9, let pid = Int32(f[0]), let rss = Int64(f[1]) else { continue }
            result[pid] = Details(startedAt: f[3...7].joined(separator: " "), uptime: String(f[2]), memory: rss * 1024,
                                  executable: f[8].trimmingCharacters(in: .whitespaces))
        }
        return result
    }
}
