import XCTest

final class BackgroundTests: XCTestCase {
    private func process(_ executable: String, pid: Int32 = 99_999, started: String = "x") -> PortProcess {
        PortProcess(pid: pid, ports: [1], isOpenToNetwork: false, command: "", executable: executable, startedAt: started)
    }

    func testParsing() {
        let found = PortService.parsePorts("p10\ncnode\nf20\nPTCP\nn*:3000\nf21\nPTCP\nn*:3000\nf22\nn127.0.0.1:9229\np11\ncpostgres\nn127.0.0.1:5432\nn[::1]:5432\np12\ncx\n")
        XCTAssertEqual(found.map(\.ports), [[3000, 9229], [5432]])
        XCTAssertEqual(found.map(\.isOpenToNetwork), [true, false])
        let details = PortService.parseDetails("   10  2048 01-02:03:04 Tue Dec  9 17:53:00 2026 /Applications/My App.app/Contents/MacOS/My App")
        XCTAssertEqual(details[10]?.executable, "/Applications/My App.app/Contents/MacOS/My App")
        XCTAssertEqual(["01-02:03:04", "02:03:04", "05:00", "00:09"].map(PortProcess.describe), ["1 gündür", "2 saattir", "5 dakikadır", "yeni başladı"])
        XCTAssertTrue(PortService.isUsable(output: "p1", error: "uyarı", exitCode: 1))
        XCTAssertFalse(PortService.isUsable(output: "", error: "yok", exitCode: 127))
    }

    func testOnlyOwnServersCanBeStopped() {
        for path in ["node", "/opt/homebrew/bin/node", "/Library/Java/JavaVirtualMachines/x.jdk/Contents/Home/bin/java",
                     "/opt/homebrew/Frameworks/Python.framework/Versions/3.12/Resources/Python.app/Contents/MacOS/Python"] {
            XCTAssertTrue(process(path).isDevServer, path)
        }
        for path in ["", "/usr/libexec/rapportd", "/Applications/D.app/Contents/MacOS/d", "/Library/PrivilegedHelperTools/x", "/System/x"] {
            XCTAssertFalse(process(path).isDevServer, path)
        }
        XCTAssertFalse(process("node", pid: ProcessInfo.processInfo.processIdentifier).isDevServer)
    }

    private func start(_ script: String) async throws -> (Process, PortProcess) {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/bin/bash")
        child.arguments = ["-c", script]
        try child.run()
        try await Task.sleep(for: .milliseconds(500))
        let text = try await ShellService.run("LC_ALL=C", arguments: ["ps", "-o", "pid=,rss=,etime=,lstart=,comm=", "-p", "\(child.processIdentifier)"]).output
        let details = try XCTUnwrap(PortService.parseDetails(text)[child.processIdentifier], text)
        return (child, process(details.executable, pid: child.processIdentifier, started: details.startedAt))
    }

    func testStopping() async throws {
        let (child, info) = try await start("exec sleep 60")
        var reused = info
        reused.startedAt = "başka"
        let refused = await PortService.stop(reused, force: false)
        XCTAssertNotNil(refused, "numarası başka sürece geçmişse dokunulmaz")
        XCTAssertTrue(child.isRunning)
        let stopped = await PortService.stop(info, force: false)
        XCTAssertNil(stopped)
        XCTAssertFalse(child.isRunning)
    }

    func testStubbornProcess() async throws {
        let (child, info) = try await start("trap '' TERM; while true; do sleep 0.2; done")
        let polite = await PortService.stop(info, force: false)
        XCTAssertNotNil(polite)
        XCTAssertTrue(child.isRunning)
        let forced = await PortService.stop(info, force: true)
        XCTAssertNil(forced)
    }

    func testStartupItems() throws {
        let states = StartupService.parseDisabled("\t\"com.a\" => disabled\n\t\"com.b\" => enabled\n\t\"com.c\" => true\n\t\"com.d\" => false\n")
        XCTAssertEqual(states, ["com.a": false, "com.b": true, "com.c": false, "com.d": true])
        func item(_ info: [String: Any]) throws -> StartupItem? {
            let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            return StartupService.item(data, plist: "/p", scope: .user, states: states, exists: { $0 == "/ok" })
        }
        XCTAssertNil(try item(["Label": "com.apple.x"]))
        let broken = try XCTUnwrap(item(["Label": "com.a", "ProgramArguments": ["/Applications/Z Q.app/Contents/x"], "KeepAlive": ["SuccessfulExit": false]]))
        XCTAssertFalse(broken.isEnabled)
        XCTAssertTrue(broken.isMissingProgram)
        XCTAssertEqual(broken.name, "Z Q")
        XCTAssertEqual(try item(["Label": "homebrew.mxcl.redis", "Program": "/ok"])?.name, "redis")
        XCTAssertEqual(try item(["Label": "com.d", "Program": "/ok", "Disabled": true])?.isEnabled, true)
    }

    // MARK: Terminal komutu

    func testCommandLine() throws {
        func parse(_ words: String...) -> CommandLineTool.Command { CommandLineTool.parse(words).command }
        XCTAssertEqual(parse(), .help)
        XCTAssertEqual(parse("scan"), .scan)
        XCTAssertEqual(parse("scan", "--help"), .help)
        XCTAssertEqual(parse("sil"), .unknown("sil"))
        XCTAssertEqual(parse("scan", "--yok"), .unknown("--yok"))
        XCTAssertTrue(CommandLineTool.parse(["ports", "--json"]).json)

        let folder = try TestFolder(), app = folder["My 'App"]
        try folder.write("My 'App", Data("#!/bin/sh\necho \"$@\" > \"\(folder["cikti"].path)\"".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: app.path)
        XCTAssertTrue(CommandLineTool.install(executable: app.path, folders: ["/yok", folder.url.path]).hasPrefix("Kuruldu"))
        try folder.shell("./devclean scan 'a b'")
        XCTAssertEqual(try String(contentsOf: folder["cikti"], encoding: .utf8), "--cli scan a b\n")
        try folder.write("devclean")
        XCTAssertTrue(CommandLineTool.install(executable: app.path, folders: [folder.url.path]).contains("dokunulmadı"), "başkasının komutu ezilmez")
    }
}
