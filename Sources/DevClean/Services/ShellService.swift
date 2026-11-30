import Foundation

// MARK: - Shell Komut Servisi

enum ShellService {

    struct ShellResult {
        let output: String
        let error: String
        let exitCode: Int32
    }

    struct ShellError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Finder'dan açılan uygulamalar yalnızca /usr/bin:/bin:/usr/sbin:/sbin PATH'ini alır;
    /// docker, brew, vb. bulunabilsin diye bilinen dizinler eklenir.
    private static let environment: [String: String] = {
        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        let extra = ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.docker/bin", "\(home)/.orbstack/bin",
                     "/Applications/Docker.app/Contents/Resources/bin", "/opt/local/bin"]
        env["PATH"] = (extra + [env["PATH"] ?? "", "/usr/bin:/bin:/usr/sbin:/sbin"]).joined(separator: ":")
        return env
    }()

    /// Komutu çalıştırır. Çıktı dosyaya yazılır: pipe tamponu dolup komutun kilitlenmesi mümkün olmaz.
    static func run(_ command: String, arguments: [String] = [], timeout: TimeInterval = 60) async throws -> ShellResult {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("devclean-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let outURL = dir.appendingPathComponent("out"), errURL = dir.appendingPathComponent("err")
        fm.createFile(atPath: outURL.path, contents: nil)
        fm.createFile(atPath: errURL.path, contents: nil)
        let out = try FileHandle(forWritingTo: outURL), err = try FileHandle(forWritingTo: errURL)
        defer { try? out.close(); try? err.close() }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [command] + arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = out
        process.standardError = err
        try process.run()

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning {
            if Date() > deadline {
                process.terminate()
                throw ShellError(message: "\(command) zaman aşımına uğradı")
            }
            try await Task.sleep(for: .milliseconds(30))
        }

        func text(_ url: URL) -> String {
            String(decoding: (try? Data(contentsOf: url)) ?? Data(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return ShellResult(output: text(outURL), error: text(errURL), exitCode: process.terminationStatus)
    }

    /// Sıfırdan farklı çıkış kodunu hata sayar.
    @discardableResult
    static func runChecked(_ command: String, _ arguments: [String], timeout: TimeInterval = 900) async throws -> String {
        let result = try await run(command, arguments: arguments, timeout: timeout)
        guard result.exitCode == 0 else {
            throw ShellError(message: result.error.isEmpty ? "\(command) hata kodu: \(result.exitCode)" : result.error)
        }
        return result.output
    }

    static func json(_ command: String, _ arguments: [String]) async -> [String: Any]? {
        guard let text = try? await runChecked(command, arguments, timeout: 120) else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
    }
}
