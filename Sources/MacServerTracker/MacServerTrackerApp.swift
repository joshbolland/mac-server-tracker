import ServersCore
import SwiftUI

struct MacServerTrackerApp: App {
    @State private var list = ServerList()
    @State private var apps = CodingApps()

    var body: some Scene {
        MenuBarExtra {
            PanelView(list: list, apps: apps)
        } label: {
            let count = list.snapshot.servers.count
            HStack {
                Image(systemName: "server.rack")
                if count > 0 { Text("\(count)") }
            }
            .accessibilityLabel("Mac Server Tracker, \(count) running")
        }
        .menuBarExtraStyle(.window)
    }
}
