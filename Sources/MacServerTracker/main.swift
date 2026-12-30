import Foundation
import ServersCore

if CommandLine.arguments.contains("--list") {
    printServers()
} else {
    MacServerTrackerApp.main()
}

func printServers() {
    func line(_ server: Server) -> String {
        "  \(server.portList)  pid \(server.proc.pid)  \(server.uptime)"
    }
    let snapshot = Scanner.scan()
    for group in snapshot.groups {
        print(group.name)
        for server in group.servers {
            guard let worktree = server.worktree else { continue }
            print(line(server), worktree.root, server.isMissing ? "Folder deleted" : worktree.head.text, separator: "  ")
        }
    }
    print("Other")
    for server in snapshot.other { print(line(server), server.name, separator: "  ") }
}
