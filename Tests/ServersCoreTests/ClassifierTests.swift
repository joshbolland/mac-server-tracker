import Foundation
import Testing
@testable import ServersCore

@Suite struct ClassifierTests {
    let home = "/Users/me"

    private func isDev(_ name: String, _ path: String, _ args: [String], cwd: String?) -> Bool {
        Classifier.isDevServer(Proc(pid: 9, name: name, path: path, args: args, cwd: cwd), home: home)
    }

    @Test func devServers() {
        #expect(isDev("node", "/opt/homebrew/bin/node", ["next-server (v16.4.6)"], cwd: "/Users/me/code/app"))
        #expect(isDev("node", "/opt/homebrew/bin/node", ["node", "server.mjs"], cwd: "/private/tmp/x/check"))
        #expect(isDev("node", "/opt/homebrew/bin/node", ["node", "x.js"], cwd: "/Users/me/.codex/worktrees/a1/app"))
        for python in [
            "/Library/Frameworks/Python.framework/Versions/3.13/Resources/Python.app/Contents/MacOS/Python",
            "/Applications/Xcode.app/Contents/Developer/Library/Frameworks/Python3.framework/Versions/3.9/Resources/Python.app/Contents/MacOS/Python",
        ] {
            #expect(isDev("Python", python, [python, "-m", "http.server"], cwd: "/Users/me/code/app"))
        }
    }

    @Test func agentsAreNeverDevServers() {
        let cwd = "/Users/me/code/app"
        #expect(!isDev("2.1.90", "/Users/me/.local/share/claude/versions/2.1.90", ["claude"], cwd: cwd))
        #expect(!isDev("claude", "/Users/me/.vscode/extensions/anthropic.claude-code/claude", ["/x/claude", "--foo"], cwd: cwd))
        #expect(!isDev("node", "/opt/homebrew/bin/node", ["node", "/opt/homebrew/bin/codex"], cwd: cwd))
        #expect(!isDev("node", "/opt/homebrew/bin/node", ["node", "/x/gemini.js"], cwd: cwd))
    }

    @Test func appsAndServicesAreOther() {
        #expect(!isDev("Code Helper", "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper.app/Contents/MacOS/Code Helper", [], cwd: "/Users/me/code/app"))
        #expect(!isDev("Plex Media Server", "/Applications/Plex Media Server.app/Contents/MacOS/Plex Media Server", [], cwd: "/"))
        #expect(!isDev("postgres", "/opt/homebrew/bin/postgres", [], cwd: "/opt/homebrew/var/postgresql@17"))
        #expect(!isDev("node", "/opt/homebrew/bin/node", ["node"], cwd: home))
        #expect(!isDev("node", "/opt/homebrew/bin/node", ["node"], cwd: nil))
        #expect(!isDev("thing", "/x/thing", ["thing"], cwd: "/Users/me/.thing"))
    }

    @Test func wrapperShells() {
        func wraps(_ args: [String]) -> Bool {
            Classifier.isWrapperShell(Proc(pid: 9, name: "zsh", args: args))
        }
        #expect(wraps(["sh", "-c", "next dev"]))
        #expect(wraps(["zsh", "-lc", "next dev"]))
        #expect(!wraps(["-zsh"]))
        #expect(!wraps(["zsh", "-i"]))
        #expect(!wraps(["bash", "dev.sh", "-c"]))
        #expect(!wraps(["bash", "--norc"]))
    }
}

@Suite struct ScannerTests {
    private func node(_ pid: pid_t, _ port: UInt16, cwd: String) -> Server {
        Server(proc: Proc(pid: pid, name: "node", args: ["node"], cwd: cwd), ports: [port])
    }

    @Test func groupsAndFolds() throws {
        let folder = try TempFolder()
        try folder.git("init", "-q", "app")
        try folder.git("init", "-q", "Zed")

        let claude = Server(proc: Proc(pid: 2, name: "claude", args: ["claude"], cwd: folder["app"]), ports: [50000])
        let snapshot = Scanner.arrange(
            [
                node(30, 9000, cwd: folder["Zed"]),
                node(12, 4001, cwd: folder["app"]),
                node(11, 4000, cwd: folder["app"]),
                node(20, 3000, cwd: folder["app"]),
                claude,
            ],
            // 12 is a child of 11, and claude started both 11 and 20.
            parents: [12: 11, 11: 10, 10: 2, 20: 2, 2: 1, 30: 1]
        )
        #expect(snapshot.groups.map(\.name) == ["app", "Zed"])
        #expect(snapshot.groups[0].servers.map(\.ports) == [[3000], [4000, 4001]])
        #expect(snapshot.other == [claude])
    }
}
