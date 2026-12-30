import Foundation

public enum Classifier {
    private static let agents: Set<String> = [
        "claude", "codex", "gemini", "opencode", "aider", "cursor-agent", "amp",
    ]
    private static let shells: Set<String> = [
        "sh", "bash", "zsh", "fish", "dash", "ksh", "tcsh", "csh", "nu",
    ]
    private static let interpreters: Set<String> = ["node", "bun", "deno", "python", "python3", "ruby"]

    private static let launchers: Set<String> = [
        "node", "bun", "bunx", "deno", "npm", "npx", "pnpm", "pnpx", "yarn", "corepack", "nodemon",
        "tsx", "turbo", "nx", "vite", "next", "uv", "uvicorn", "gunicorn", "flask", "poetry",
        "ruby", "rails", "puma", "foreman", "php", "go", "air", "cargo", "cargo-watch",
        "watchexec", "make", "just",
    ]

    private static let toolFolders = [
        "/opt/", "/usr/", "/System/", "/Library/", "/Applications/", "/bin/", "/sbin/", "/private/var/db/",
    ]

    public static func isDevServer(_ proc: Proc, home: String = NSHomeDirectory()) -> Bool {
        guard let cwd = proc.cwd, cwd != "/", cwd != home, !isAgent(proc) else { return false }
        if appBundle(proc) != nil || isSystem(proc) { return false }
        if proc.path.hasPrefix("\(home)/.vscode/extensions/") || proc.path.hasPrefix("\(home)/.cursor/extensions/") {
            return false
        }
        // Homebrew's folder is itself a git repo, so databases would look like projects.
        if toolFolders.contains(where: { "\(cwd)/".hasPrefix($0) }) { return false }
        if cwd.hasPrefix("\(home)/Library/") { return false }
        // Tools keep their data in ~/.something, but Codex and Cursor put worktrees there too.
        return !cwd.hasPrefix("\(home)/.") || cwd.contains("/worktrees/")
    }

    public static func isAgent(_ proc: Proc) -> Bool {
        !names(proc).isDisjoint(with: agents)
    }

    public static func isSystem(_ proc: Proc) -> Bool {
        ["/System/", "/usr/libexec/", "/usr/sbin/", "/sbin/"].contains { proc.path.hasPrefix($0) }
    }

    public static func appBundle(_ proc: Proc) -> String? {
        // Python's own binary lives in a Python.app.
        guard !proc.path.contains("/Python.app/Contents/MacOS/"),
              let end = proc.path.range(of: ".app/")
        else { return nil }
        return String(proc.path[..<end.lowerBound]) + ".app"
    }

    static func isLauncher(_ proc: Proc) -> Bool {
        guard !isAgent(proc), appBundle(proc) == nil else { return false }
        return names(proc).contains { launchers.contains($0) || $0.hasPrefix("python") }
    }

    /// `sh -c "next dev"`, as package managers run it. A shell someone types in has no -c.
    static func isWrapperShell(_ proc: Proc) -> Bool {
        shells.contains(proc.name) && proc.args.dropFirst().prefix { $0.hasPrefix("-") }
            .contains { !$0.hasPrefix("--") && $0.contains("c") }
    }

    private static func names(_ proc: Proc) -> Set<String> {
        var names: Set = [proc.name.lowercased()]
        if let first = proc.args.first { names.insert(base(first)) }
        if proc.args.count > 1, !names.isDisjoint(with: interpreters) { names.insert(base(proc.args[1])) }
        return names
    }

    private static func base(_ arg: String) -> String {
        let word = arg.split(separator: " ").first.map(String.init) ?? arg
        let file = word.lastPathComponent.lowercased()
        return [".js", ".cjs", ".mjs"].contains(where: file.hasSuffix) ? file.deletingPathExtension : file
    }
}
