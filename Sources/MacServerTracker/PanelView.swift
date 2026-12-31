import ServersCore
import ServiceManagement
import SwiftUI

struct PanelView: View {
    let list: ServerList
    @Bindable var apps: CodingApps
    @State private var isAskingKillAll = false
    @State private var isOtherOpen = false
    @State private var contentHeight: CGFloat = 0
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    private var count: Int { list.snapshot.servers.count }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                servers
                    .padding(8)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(contentHeight, 520))
            footer
        }
        .frame(width: 380)
        .onAppear {
            list.isPanelOpen = true
            apps.reload()
        }
        .onDisappear {
            list.isPanelOpen = false
            isAskingKillAll = false
            isOtherOpen = false
        }
    }

    private var servers: some View {
        VStack(alignment: .leading, spacing: 10) {
            if list.snapshot.groups.isEmpty, list.hasScanned {
                Text("No dev servers running")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
            ForEach(list.snapshot.groups) { group in
                VStack(alignment: .leading, spacing: 0) {
                    Text(group.name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                    ForEach(group.servers) { ServerRow(server: $0, list: list, apps: apps) }
                }
            }
            if !list.snapshot.other.isEmpty { other }
        }
    }

    private var other: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isOtherOpen.toggle() } label: {
                HStack(spacing: 5) {
                    Text("Other")
                    Text("\(list.snapshot.other.count)").monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .rotationEffect(.degrees(isOtherOpen ? 90 : 0))
                    Spacer()
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOtherOpen ? "Expanded" : "Collapsed")
            if isOtherOpen {
                ForEach(list.snapshot.other) { OtherRow(server: $0, list: list) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if isAskingKillAll {
                KillPrompt(
                    question: count == 1 ? "Kill 1 dev server?" : "Kill all \(count) dev servers?",
                    confirm: "Kill all", isAsking: $isAskingKillAll, kill: list.stopAll
                )
            } else {
                appPicker
                Spacer()
                if count > 0 { PillButton("Kill all") { isAskingKillAll = true } }
                settings
            }
        }
        .frame(height: 24)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.primary.opacity(0.05))
    }

    private var appPicker: some View {
        Menu {
            Picker("Open with", selection: $apps.chosenID) {
                ForEach(apps.installed) { AppLabel(app: $0).tag($0.id) }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Choose app…") { apps.chooseAnother() }
        } label: {
            HStack(spacing: 5) {
                if let app = apps.chosen {
                    Image(nsImage: app.icon)
                    Text("Open with \(app.name)")
                } else {
                    Text("Choose app")
                }
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            }
            .font(.system(size: 12))
            .contentShape(.rect)
        }
        .plainMenu()
    }

    private var settings: some View {
        Menu {
            Toggle("Launch at login", isOn: Binding(get: { opensAtLogin }, set: { setOpensAtLogin($0) }))
            Divider()
            Button("Quit Mac Server Tracker") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .plainMenu()
        .accessibilityLabel("Settings")
    }

    private func setOpensAtLogin(_ on: Bool) {
        if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
