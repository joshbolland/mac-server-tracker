import Foundation
import Testing
@testable import ServersCore

@Suite(.serialized) struct KillerTests {
    let folder = try! TempFolder()

    private static let serve = """
        import http.server, sys
        s = http.server.HTTPServer(('127.0.0.1', 0), http.server.BaseHTTPRequestHandler)
        open(sys.argv[1], 'w').write(str(s.server_port))
        s.serve_forever()
        """
    private static let watch = """
        import signal, subprocess, sys
        if 'stubborn' in sys.argv: signal.signal(signal.SIGTERM, signal.SIG_IGN)
        while True: subprocess.run([sys.executable, 'serve.py', 'port'])
        """

    init() throws {
        try Self.serve.write(toFile: folder["serve.py"], atomically: true, encoding: .utf8)
        try Self.watch.write(toFile: folder["watch.py"], atomically: true, encoding: .utf8)
    }

    private func start(_ command: String...) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = command
        process.currentDirectoryURL = URL(fileURLWithPath: folder.path)
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    private func server(_ file: String = "port", not old: UInt16? = nil) async throws -> Server {
        for _ in 0..<200 {
            if let text = try? String(contentsOfFile: folder[file], encoding: .utf8), let port = UInt16(text),
               port != old, let found = find(port) { return found }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw CocoaError(.fileReadUnknown)
    }

    private func find(_ port: UInt16) -> Server? {
        Scanner.scan().servers.first { $0.ports.contains(port) }
    }

    private var leftovers: [Server] {
        Scanner.scan().servers.filter { $0.worktree?.root == folder.path }
    }

    @Test(arguments: ["polite", "stubborn"]) func launcherThatRestarts(manner: String) async throws {
        let launcher = try start("python3", "watch.py", manner)
        let first = try await server()

        // Prove it does restart when only the child goes.
        kill(first.proc.pid, SIGKILL)
        let second = try await server(not: first.port)
        #expect(second.proc.pid != first.proc.pid)

        #expect(Killer.launcher(of: second).pid == launcher.processIdentifier)
        #expect(await Killer.stop(second, grace: .milliseconds(300)) == .stopped)
        try await Task.sleep(for: .milliseconds(500))
        #expect(leftovers.isEmpty)
        #expect(!launcher.isRunning)
    }

    @Test func shellSurvives() async throws {
        // Same shape as a terminal: a shell with no -c, running a server.
        try "python3 serve.py port\nsleep 30\n".write(toFile: folder["run.sh"], atomically: true, encoding: .utf8)
        let script = try start("bash", "run.sh")
        defer { script.terminate() }

        let server = try await server()
        #expect(Killer.launcher(of: server).pid == server.proc.pid)
        #expect(await Killer.stop(server) == .stopped)
        #expect(script.isRunning)
    }

    @Test func launcherOfSeveralServersSurvives() async throws {
        let both = "import subprocess,sys\n[p.wait() for p in [subprocess.Popen([sys.executable,'serve.py',f]) for f in ('port','port2')]]"
        try both.write(toFile: folder["both.py"], atomically: true, encoding: .utf8)
        let launcher = try start("python3", "both.py")
        let first = try await server("port")
        let second = try await server("port2")

        #expect(await Killer.stop(first) == .stopped)
        #expect(launcher.isRunning)
        #expect(find(second.port) != nil)
        // With one left, the launcher goes too.
        #expect(await Killer.stop(second) == .stopped)
        #expect(leftovers.isEmpty)
    }

    @Test func reusedPIDIsLeftAlone() async throws {
        let process = try start("python3", "serve.py", "port")
        defer { process.terminate() }
        var stale = try await server()
        stale.proc.started -= 60
        #expect(await Killer.stop(stale) == .stopped)
        #expect(process.isRunning)
    }
}
