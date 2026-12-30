import Darwin
import Foundation

public enum Killer {
    public enum Outcome: Sendable, Equatable {
        case stopped
        case failed(String)
    }

    public static func stop(_ server: Server, grace: Duration = .seconds(3)) async -> Outcome {
        guard server.proc.isAlive else { return .stopped }

        let root = launcher(of: server)
        var targets = tree(from: root)
        // Top down, so a launcher goes before it can restart its child.
        var refused = signal(targets, SIGTERM)
        await wait(for: targets, upTo: grace)

        let survivors = targets.filter(\.isAlive)
        if !survivors.isEmpty {
            // A launcher that ignored the first signal may have started new children.
            targets = unique(survivors.flatMap(tree))
            refused = signal(targets, SIGKILL)
            await wait(for: targets, upTo: .seconds(2))
        }

        guard targets.contains(where: \.isAlive) else { return .stopped }
        return .failed(refused == EPERM ? "macOS didn't allow it" : "Still running")
    }

    /// Climbs through package managers and watchers, never past a terminal, editor or agent.
    static func launcher(of server: Server) -> Proc {
        guard let root = server.worktree?.root else { return server.proc }
        let parents = Proc.parents()
        let mine = Set([getpid()] + Scanner.ancestors(of: getpid(), parents: parents))
        let family = Set([server.proc.pid] + Scanner.descendants(of: server.proc.pid, parents: parents))

        var top = server.proc
        for pid in Scanner.ancestors(of: server.proc.pid, parents: parents) {
            guard !mine.contains(pid), let proc = Proc.read(pid) else { break }
            if Classifier.isWrapperShell(proc) { continue }
            guard Classifier.isLauncher(proc), isInside(proc.cwd, root) else { break }
            // Something running several servers (turbo, concurrently) isn't this one's to stop.
            let others = Scanner.descendants(of: pid, parents: parents).filter { !family.contains($0) }
            if ([pid] + others).contains(where: { !Proc.listeningPorts($0).isEmpty }) { break }
            top = proc
        }
        return top
    }

    private static func isInside(_ folder: String?, _ root: String) -> Bool {
        guard let folder else { return false }
        return folder == root || folder.hasPrefix("\(root)/")
    }

    private static func tree(from root: Proc) -> [Proc] {
        [root] + Scanner.descendants(of: root.pid, parents: Proc.parents()).compactMap(Proc.read)
    }

    private static func unique(_ procs: [Proc]) -> [Proc] {
        var seen = Set<pid_t>()
        return procs.filter { seen.insert($0.pid).inserted }
    }

    private static func signal(_ procs: [Proc], _ signal: Int32) -> errno_t {
        var error: errno_t = 0
        for proc in procs where proc.pid > 1 && proc.pid != getpid() && proc.isAlive {
            if kill(proc.pid, signal) != 0, errno != ESRCH { error = errno }
        }
        return error
    }

    private static func wait(for procs: [Proc], upTo limit: Duration) async {
        let deadline = ContinuousClock.now + limit
        while ContinuousClock.now < deadline, procs.contains(where: \.isAlive) {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}
