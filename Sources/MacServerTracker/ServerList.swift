import Foundation
import Observation
import ServersCore

@MainActor @Observable
final class ServerList {
    private(set) var snapshot = Snapshot()
    private(set) var hasScanned = false
    private(set) var stopping: Set<Server.ID> = []
    private(set) var failures: [Server.ID: String] = [:]

    var isPanelOpen = false {
        didSet {
            guard oldValue != isPanelOpen else { return }
            if isPanelOpen { failures = [:] }
            startLoop()
        }
    }

    @ObservationIgnored private var loop: Task<Void, Never>?

    init() { startLoop() }

    func stop(_ server: Server) async {
        guard stopping.insert(server.id).inserted else { return }
        failures[server.id] = nil
        let outcome = await Killer.stop(server)
        if case .failed(let reason) = outcome { failures[server.id] = "Couldn't kill it: \(reason)" }
        await refresh()
        stopping.remove(server.id)
    }

    func stopAll() async {
        await withTaskGroup(of: Void.self) { tasks in
            for group in snapshot.groups {
                // One at a time per repo, so a shared launcher goes with its last server.
                tasks.addTask { for server in group.servers { await self.stop(server) } }
            }
        }
    }

    private func startLoop() {
        loop?.cancel()
        let isOpen = isPanelOpen
        loop = Task(priority: isOpen ? .userInitiated : .utility) { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(isOpen ? 2 : 10), tolerance: .seconds(isOpen ? 0 : 5))
            }
        }
    }

    private func refresh() async {
        let latest = await Self.scan()
        if latest != snapshot { snapshot = latest }
        hasScanned = true
    }

    @concurrent private static func scan() async -> Snapshot { Scanner.scan() }
}
