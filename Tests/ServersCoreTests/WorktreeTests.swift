import Foundation
import Testing
@testable import ServersCore

@Suite struct WorktreeTests {
    let folder = try! TempFolder()

    @Test func normalRepo() throws {
        try folder.git("init", "-q", "-b", "main", "app")
        try FileManager.default.createDirectory(atPath: folder["app/apps/web"], withIntermediateDirectories: true)
        try "{}".write(toFile: folder["app/apps/web/package.json"], atomically: true, encoding: .utf8)

        let found = Worktree.containing(folder["app/apps/web"])
        #expect(found.root == folder["app"])
        #expect(found.repoName == "app")
        #expect(found.head == .branch("main"))
    }

    @Test func linkedAndDetachedWorktrees() throws {
        try folder.git("init", "-q", "-b", "main", "app")
        try folder.git("-C", "app", "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "x")
        try folder.git("-C", "app", "worktree", "add", "-q", "-b", "feature/tabs", "../app-tabs")
        try folder.git("-C", "app", "worktree", "add", "-q", "--detach", "../app-check")

        let linked = Worktree.containing(folder["app-tabs"])
        #expect(linked.name == "app-tabs")
        #expect(linked.repoPath == folder["app"])
        #expect(linked.head == .branch("feature/tabs"))

        let detached = Worktree.containing(folder["app-check"])
        #expect(detached.repoPath == folder["app"])
        guard case .detached(let sha) = detached.head else { Issue.record("not detached"); return }
        #expect(sha.count == 7)
    }

    @Test func noGit() throws {
        try FileManager.default.createDirectory(atPath: folder["plain/src"], withIntermediateDirectories: true)
        #expect(Worktree.containing(folder["plain/src"]).root == folder["plain/src"])

        try "{}".write(toFile: folder["plain/package.json"], atomically: true, encoding: .utf8)
        let found = Worktree.containing(folder["plain/src"])
        #expect(found.root == folder["plain"])
        #expect(found.head == .notGit)
    }

    @Test func homeRepoIsIgnored() throws {
        try folder.git("init", "-q", "home")
        try FileManager.default.createDirectory(atPath: folder["home/site"], withIntermediateDirectories: true)
        #expect(Worktree.containing(folder["home/site"], home: folder["home"]).head == .notGit)
    }
}

final class TempFolder: Sendable {
    let path: String

    init() throws {
        let made = FileManager.default.temporaryDirectory.appending(path: "servers-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: true)
        // The kernel reports /private/var, not /var.
        path = made.path.withCString { realpath($0, nil) }.map { defer { free($0) }; return String(cString: $0) }!
    }

    deinit { try? FileManager.default.removeItem(atPath: path) }

    subscript(_ sub: String) -> String { "\(path)/\(sub)" }

    func git(_ args: String...) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = args
        process.currentDirectoryURL = URL(fileURLWithPath: path)
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }
}
