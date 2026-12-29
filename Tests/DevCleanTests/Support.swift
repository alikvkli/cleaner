import Foundation
import XCTest

/// Bütün dosya testleri kendi geçici klasöründe çalışır; kullanıcının dosyalarına dokunulmaz
final class TestFolder {
    let url: URL

    init() throws {
        let made = FileManager.default.temporaryDirectory.appendingPathComponent("devclean-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        // macOS'ta /var, /private/var'a bağdır; tarayıcıların döndürdüğü gerçek yol kullanılır
        guard let real = realpath(made.path, nil) else { throw CocoaError(.fileNoSuchFile) }
        defer { free(real) }
        url = URL(fileURLWithPath: String(cString: real), isDirectory: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    subscript(_ path: String) -> URL { url.appendingPathComponent(path) }

    func write(_ path: String, _ data: Data = Data("x".utf8), daysAgo: Double? = nil) throws {
        let file = self[path]
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
        if let daysAgo {
            try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-daysAgo * 86_400)], ofItemAtPath: file.path)
        }
    }

    /// Klasörün içinde bir kabuk betiği çalıştırır; `g` kullanıcının git ayarlarından bağımsızdır
    func shell(_ script: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.currentDirectoryURL = url
        process.environment = [
            "PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin", "HOME": url.path, "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "a", "GIT_AUTHOR_EMAIL": "a@a", "GIT_COMMITTER_NAME": "a", "GIT_COMMITTER_EMAIL": "a@a"
        ]
        process.arguments = ["-c", "set -e; g(){ git -c init.defaultBranch=main \"$@\" >/dev/null 2>&1; }\n" + script]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, "Hazırlık betiği başarısız: \(script)")
    }
}
