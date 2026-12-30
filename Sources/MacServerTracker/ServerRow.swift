import AppKit
import ServersCore
import SwiftUI

struct ServerRow: View {
    let server: Server
    let list: ServerList
    let apps: CodingApps
    @State private var isHovered = false

    private var isStopping: Bool { list.stopping.contains(server.id) }

    var body: some View {
        HStack(spacing: 2) {
            Button(action: open) {
                HStack(spacing: 10) {
                    Text(String(server.port))
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .frame(width: 44, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(server.name).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
                            if server.worktree?.isTemporary == true { Tag("temp") }
                        }
                        Text(detail)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 8)
                    TimelineView(.everyMinute) { _ in Text(server.uptime) }
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(server.isMissing)
            .accessibilityHint("Opens the worktree in \(apps.chosen?.name ?? "your coding app")")

            IconButton("globe", "Open \(server.url.absoluteString)") { NSWorkspace.shared.open(server.url) }
            KillButton(label: "Kill \(server.name) on \(server.port)", isStopping: isStopping) {
                Task { await list.stop(server) }
            }
        }
        .rowBackground(isHovered: isHovered)
        .onHover { isHovered = $0 }
        .opacity(isStopping ? 0.5 : 1)
        .disabled(isStopping)
        .help(help)
        .contextMenu { menu }
    }

    private var detail: String {
        list.failures[server.id] ?? (server.isMissing ? "Folder deleted" : server.worktree?.head.text ?? "No git")
    }

    private var help: String {
        let ports = server.ports.count > 1 ? "\nPorts \(server.portList)" : ""
        return "\(server.proc.cwd ?? "")\n\(server.command)\(ports)"
    }

    @ViewBuilder private var menu: some View {
        if let folder = server.worktree?.root {
            if !server.isMissing {
                Menu("Open in") {
                    ForEach(apps.installed) { app in
                        Button { app.open(folder) } label: { AppLabel(app: app) }
                    }
                }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder)])
                }
            }
            Divider()
            Button("Copy URL") { copy(server.url.absoluteString) }
            Button("Copy path") { copy(folder) }
        }
    }

    private func open() {
        guard let folder = server.worktree?.root else { return }
        apps.chosen?.open(folder)
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

struct OtherRow: View {
    let server: Server
    let list: ServerList
    @State private var isHovered = false
    @State private var isAsking = false

    var body: some View {
        HStack(spacing: 6) {
            if isAsking {
                KillPrompt(question: "Kill \(server.name)?", confirm: "Kill", isAsking: $isAsking) {
                    await list.stop(server)
                }
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(server.name).font(.system(size: 12)).lineLimit(1)
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                if !server.isSystem {
                    KillButton(label: "Kill \(server.name)", isStopping: list.stopping.contains(server.id)) {
                        isAsking = true
                    }
                }
            }
        }
        .frame(minHeight: 28)
        .rowBackground(isHovered: isHovered || isAsking)
        .onHover { isHovered = $0 }
        .help(server.command)
    }

    private var detail: String {
        if let failure = list.failures[server.id] { return failure }
        if server.isSystem { return "\(server.portList) · part of macOS" }
        // The folder is the only way to tell two claude sessions apart.
        let showsFolder = Classifier.isAgent(server.proc) || Classifier.appBundle(server.proc) == nil
        guard showsFolder, let cwd = server.proc.cwd, cwd != "/" else { return server.portList }
        return "\(server.portList) · \((cwd as NSString).abbreviatingWithTildeInPath)"
    }
}
