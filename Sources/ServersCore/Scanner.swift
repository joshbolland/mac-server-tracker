import Foundation

public enum Scanner {
    public static func scan() -> Snapshot {
        let parents = Proc.parents()
        // Sorted, so merged ports keep their order between scans.
        let listeners = parents.keys.sorted().compactMap { pid -> Server? in
            let ports = Proc.listeningPorts(pid)
            guard pid != getpid(), !ports.isEmpty, let proc = Proc.read(pid) else { return nil }
            return Server(proc: proc, ports: ports)
        }
        return arrange(listeners, parents: parents)
    }

    static func arrange(_ listeners: [Server], parents: [pid_t: pid_t]) -> Snapshot {
        var dev: [Server] = []
        var other: [Server] = []
        for var server in listeners {
            if Classifier.isDevServer(server.proc), let cwd = server.proc.cwd {
                server.worktree = Worktree.containing(cwd)
                server.isMissing = !FileManager.default.fileExists(atPath: cwd)
                dev.append(server)
            } else {
                other.append(server)
            }
        }

        dev = merge(dev, parents: parents) { $0.worktree?.root }
        other = merge(other, parents: parents) { Classifier.appBundle($0.proc) }

        let groups = Dictionary(grouping: dev) { $0.worktree?.repoPath ?? "" }.map { path, servers in
            Group(
                id: path, name: servers[0].worktree?.repoName ?? "",
                servers: servers.sorted { ($0.port, $0.proc.pid) < ($1.port, $1.proc.pid) }
            )
        }
        return Snapshot(
            groups: groups.sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) },
            other: other.sorted {
                ($0.name.lowercased(), $0.port, $0.proc.pid) < ($1.name.lowercased(), $1.port, $1.proc.pid)
            }
        )
    }

    /// Folds a listener into the topmost listening ancestor with the same key.
    private static func merge(
        _ servers: [Server], parents: [pid_t: pid_t], key: (Server) -> String?
    ) -> [Server] {
        let byPID = Dictionary(servers.map { ($0.proc.pid, $0) }, uniquingKeysWith: { a, _ in a })
        var merged = byPID
        for server in servers {
            guard let serverKey = key(server) else { continue }
            var top: pid_t?
            for pid in ancestors(of: server.proc.pid, parents: parents) {
                if let above = byPID[pid], key(above) == serverKey { top = pid }
            }
            guard let top else { continue }
            merged[server.proc.pid] = nil
            // The parent's port leads: it's the one to open in a browser.
            let known = merged[top]?.ports ?? []
            merged[top]?.ports += server.ports.filter { !known.contains($0) }
        }
        return Array(merged.values)
    }

    static func ancestors(of pid: pid_t, parents: [pid_t: pid_t]) -> [pid_t] {
        var found: [pid_t] = []
        var current = parents[pid] ?? 0
        while current > 1, !found.contains(current) {
            found.append(current)
            current = parents[current] ?? 0
        }
        return found
    }

    static func descendants(of pid: pid_t, parents: [pid_t: pid_t]) -> [pid_t] {
        let children = Dictionary(grouping: parents.keys) { parents[$0]! }
        var found: [pid_t] = []
        var queue = children[pid] ?? []
        while let next = queue.popLast() {
            guard next != pid, !found.contains(next) else { continue }
            found.append(next)
            queue.append(contentsOf: children[next] ?? [])
        }
        return found
    }
}
