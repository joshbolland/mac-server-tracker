import Foundation

public struct Server: Sendable, Hashable, Identifiable {
    public var proc: Proc
    public var ports: [UInt16]
    public var worktree: Worktree?
    public var isMissing = false

    public struct ID: Sendable, Hashable {
        var pid: pid_t
        var started: Date
    }

    public var id: ID { ID(pid: proc.pid, started: proc.started) }
    public var port: UInt16 { ports.first ?? 0 }
    public var portList: String { ports.map(String.init).joined(separator: ", ") }
    public var url: URL { URL(string: "http://localhost:\(port)")! }
    public var isSystem: Bool { Classifier.isSystem(proc) }

    public var name: String {
        if let worktree { return worktree.name }
        if let bundle = Classifier.appBundle(proc) {
            return bundle.lastPathComponent.deletingPathExtension
        }
        // claude's binary is named after its version.
        if Classifier.isAgent(proc), let first = proc.args.first {
            return first.lastPathComponent
        }
        return proc.name
    }

    public var command: String {
        guard let first = proc.args.first, !first.isEmpty else { return proc.name }
        return ([first.lastPathComponent] + proc.args.dropFirst())
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    public var uptime: String {
        let seconds = Int(-proc.started.timeIntervalSinceNow)
        return switch seconds {
        case ..<60: "now"
        case ..<3600: "\(seconds / 60)m"
        case ..<86400: "\(seconds / 3600)h"
        default: "\(seconds / 86400)d"
        }
    }
}

public struct Group: Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var servers: [Server]
}

public struct Snapshot: Sendable, Equatable {
    public var groups: [Group]
    public var other: [Server]

    public init(groups: [Group] = [], other: [Server] = []) {
        self.groups = groups
        self.other = other
    }

    public var servers: [Server] { groups.flatMap(\.servers) }
}
