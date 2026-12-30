import Foundation

public struct Worktree: Sendable, Hashable {
    public enum Head: Sendable, Hashable {
        case branch(String)
        case detached(String)
        case notGit

        public var text: String {
            switch self {
            case .branch(let name): name
            case .detached(let sha): sha.isEmpty ? "Unknown branch" : "Detached at \(sha)"
            case .notGit: "No git"
            }
        }
    }

    public var root: String
    public var repoPath: String
    public var head: Head

    public var name: String { root.lastPathComponent }

    public var repoName: String {
        let name = repoPath.lastPathComponent
        return name.hasSuffix(".git") ? String(name.dropLast(4)) : name
    }

    public var isTemporary: Bool {
        ["/private/tmp/", "/tmp/", "/private/var/folders/", "/var/folders/"].contains { root.hasPrefix($0) }
    }

    private static let manifests = [
        "package.json", "pyproject.toml", "requirements.txt", "manage.py", "Cargo.toml",
        "go.mod", "Gemfile", "composer.json", "Package.swift", "deno.json", "pom.xml", "build.gradle",
    ]

    /// Reads .git directly, to avoid a git process per server per refresh.
    public static func containing(_ folder: String, home: String = NSHomeDirectory()) -> Worktree {
        var manifestRoot: String?
        var current = folder
        // A dotfiles repo in the home folder shouldn't claim everything below it.
        while current != "/", current != home, !current.isEmpty {
            if let found = worktree(at: current) { return found }
            if manifestRoot == nil, manifests.contains(where: { exists("\(current)/\($0)") }) {
                manifestRoot = current
            }
            current = current.deletingLastPathComponent
        }
        let root = manifestRoot ?? folder
        return Worktree(root: root, repoPath: root, head: .notGit)
    }

    private static func worktree(at root: String) -> Worktree? {
        let dotGit = "\(root)/.git"
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit, isDirectory: &isFolder) else { return nil }

        var gitDir = dotGit
        if !isFolder.boolValue {
            guard let line = read(dotGit), line.hasPrefix("gitdir:") else { return nil }
            gitDir = resolve(line.dropFirst(7).trimmingCharacters(in: .whitespaces), from: root)
        }

        // Linked worktrees point back to the main repo through commondir.
        var repoPath = root
        if let common = read("\(gitDir)/commondir") {
            let commonDir = resolve(common, from: gitDir)
            repoPath = commonDir.lastPathComponent == ".git" ? commonDir.deletingLastPathComponent : commonDir
        }
        return Worktree(root: root, repoPath: repoPath, head: head(in: gitDir))
    }

    private static func head(in gitDir: String) -> Head {
        guard let head = read("\(gitDir)/HEAD") else { return .detached("") }
        let prefix = "ref: refs/heads/"
        return head.hasPrefix(prefix)
            ? .branch(String(head.dropFirst(prefix.count)))
            : .detached(String(head.prefix(7)))
    }

    private static func read(_ path: String) -> String? {
        (try? String(contentsOfFile: path, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func resolve(_ path: String, from base: String) -> String {
        let full = path.hasPrefix("/") ? path : "\(base)/\(path)"
        // Foundation turns /private/tmp into /tmp, which wouldn't match the kernel's paths.
        guard let real = realpath(full, nil) else { return full }
        defer { free(real) }
        return String(cString: real)
    }

    private static func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }
}
