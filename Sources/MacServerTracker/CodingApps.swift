import AppKit
import Observation
import UniformTypeIdentifiers

struct CodingApp: Identifiable, Hashable {
    let id: String
    let url: URL
    let name: String

    init?(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        id = bundleID
        self.url = url
        name = bundleID == "com.microsoft.VSCode" ? "VS Code" : url.deletingPathExtension().lastPathComponent
    }

    @MainActor var icon: NSImage {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    @MainActor func open(_ folder: String) {
        let target = id == "com.apple.dt.Xcode" ? Self.xcodeProject(in: folder) : URL(fileURLWithPath: folder)
        NSWorkspace.shared.open([target], withApplicationAt: url, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Xcode wants a project, often one level down (ios/App.xcodeproj).
    static func xcodeProject(in folder: String) -> URL {
        let root = URL(fileURLWithPath: folder)
        let files = FileManager.default
        func contents(_ url: URL) -> [URL] {
            ((try? files.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
                .sorted { $0.path < $1.path }
        }
        let top = contents(root)
        let below = top.filter { $0.hasDirectoryPath && $0.pathExtension.isEmpty && $0.lastPathComponent != "node_modules" }
        for level in [top, below.flatMap(contents)] {
            for type in ["xcworkspace", "xcodeproj"] {
                if let project = level.first(where: { $0.pathExtension == type }) { return project }
            }
            if let package = level.first(where: { $0.lastPathComponent == "Package.swift" }) { return package }
        }
        return root
    }
}

@MainActor @Observable
final class CodingApps {
    private static let known = [
        "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.todesktop.230313mzl4w4u92",
        "com.exafunction.windsurf", "dev.zed.Zed", "com.apple.dt.Xcode", "com.anthropic.claudefordesktop",
        "com.openai.codex", "com.sublimetext.4", "com.panic.Nova", "com.jetbrains.WebStorm",
        "com.jetbrains.intellij", "com.jetbrains.pycharm", "com.google.android.studio",
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
    ]
    private static let chosenKey = "codingApp"
    private static let addedKey = "addedCodingApps"

    private(set) var installed: [CodingApp] = []
    var chosenID: String {
        didSet { UserDefaults.standard.set(chosenID, forKey: Self.chosenKey) }
    }

    var chosen: CodingApp? { installed.first { $0.id == chosenID } ?? installed.first }

    init() {
        chosenID = UserDefaults.standard.string(forKey: Self.chosenKey) ?? Self.known[0]
        reload()
    }

    func reload() {
        let added = UserDefaults.standard.stringArray(forKey: Self.addedKey) ?? []
        let latest = (Self.known + added).compactMap(CodingApp.init(bundleID:))
        if latest != installed { installed = latest }
    }

    func chooseAnother() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.prompt = "Choose"
        panel.message = "Choose an app to open worktrees with"
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url,
              let id = Bundle(url: url)?.bundleIdentifier else { return }
        if !installed.contains(where: { $0.id == id }) {
            let added = UserDefaults.standard.stringArray(forKey: Self.addedKey) ?? []
            UserDefaults.standard.set(added + [id], forKey: Self.addedKey)
            reload()
        }
        chosenID = id
    }
}
