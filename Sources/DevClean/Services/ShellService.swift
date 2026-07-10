import Foundation

// MARK: - Shell Komut Servisi

enum ShellService {

    struct ShellResult {
        let output: String
        let error: String
        let exitCode: Int32
    }

    /// Shell komutu çalıştır ve sonucu döndür
    static func run(_ command: String, arguments: [String] = []) async throws -> ShellResult {
        let process = Process()
        let outputPipe = Pipe()
        let errorPipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [command] + arguments
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        try process.run()
        process.waitUntilExit()

        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()

        return ShellResult(
            output: String(data: outputData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            error: String(data: errorData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            exitCode: process.terminationStatus
        )
    }

    // MARK: - Docker Komutları

    /// Docker sistem disk kullanımını al
    static func dockerSystemDf() async -> [String: Int64] {
        var result: [String: Int64] = [:]

        guard let shellResult = try? await run("docker", arguments: ["system", "df", "--format", "{{.Type}}\t{{.Size}}\t{{.Reclaimable}}"]),
              shellResult.exitCode == 0 else {
            return result
        }

        for line in shellResult.output.components(separatedBy: "\n") {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { continue }
            let typeName = parts[0]
            let reclaimable = parseDockerSize(parts[2])
            result[typeName] = reclaimable
        }

        return result
    }

    /// Docker prune komutu çalıştır
    static func dockerPrune(type: String) async throws -> Int64 {
        let arguments: [String]
        switch type {
        case "images":
            arguments = ["image", "prune", "-a", "-f"]
        case "containers":
            arguments = ["container", "prune", "-f"]
        case "volumes":
            arguments = ["volume", "prune", "-f"]
        case "builder":
            arguments = ["builder", "prune", "-a", "-f"]
        default:
            arguments = ["system", "prune", "-f"]
        }

        let result = try await run("docker", arguments: arguments)
        // Docker prune çıktısından kazanılan alanı parse et
        return parseDockerReclaimedSpace(result.output)
    }

    // MARK: - Yardımcılar

    private static func parseDockerSize(_ sizeStr: String) -> Int64 {
        // "2.5GB (30%)" veya "500MB" gibi formatları parse et
        let cleaned = sizeStr
            .replacingOccurrences(of: "(", with: " ")
            .components(separatedBy: " ")
            .first ?? sizeStr

        let number = cleaned.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression)
        guard let value = Double(number) else { return 0 }

        if cleaned.hasSuffix("TB") { return Int64(value * 1_099_511_627_776) }
        if cleaned.hasSuffix("GB") { return Int64(value * 1_073_741_824) }
        if cleaned.hasSuffix("MB") { return Int64(value * 1_048_576) }
        if cleaned.hasSuffix("kB") || cleaned.hasSuffix("KB") { return Int64(value * 1024) }
        if cleaned.hasSuffix("B") { return Int64(value) }

        return 0
    }

    private static func parseDockerReclaimedSpace(_ output: String) -> Int64 {
        // "Total reclaimed space: 2.5GB" gibi formatı parse et
        guard let range = output.range(of: "reclaimed space:"),
              let sizePart = output[range.upperBound...].trimmingCharacters(in: .whitespaces).components(separatedBy: "\n").first else {
            return 0
        }
        return parseDockerSize(sizePart)
    }
}
