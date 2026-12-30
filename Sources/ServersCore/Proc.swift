import Darwin
import Foundation

public struct Proc: Sendable, Hashable {
    public var pid: pid_t
    public var ppid: pid_t = 1
    public var name: String
    public var path = ""
    public var args: [String] = []
    /// nil when macOS can't name it, e.g. it was deleted.
    public var cwd: String?
    public var started = Date.distantPast
}

extension Proc {
    public static func read(_ pid: pid_t) -> Proc? {
        guard let info = bsdInfo(pid), info.pbi_uid == getuid() else { return nil }
        let path = executablePath(pid)
        let name = path.isEmpty ? string(info.pbi_comm) : path.lastPathComponent
        return Proc(
            pid: pid,
            ppid: pid_t(info.pbi_ppid),
            name: name,
            path: path,
            args: arguments(pid),
            cwd: workingDirectory(pid),
            started: startDate(info)
        )
    }

    /// Start time guards against a reused pid.
    public var isAlive: Bool {
        guard let info = Self.bsdInfo(pid) else { return false }
        return Self.startDate(info) == started
    }

    private static func allPIDs() -> [pid_t] {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return pids.prefix(max(0, Int(count))).filter { $0 > 0 }
    }

    static func parents() -> [pid_t: pid_t] {
        var parents: [pid_t: pid_t] = [:]
        for pid in allPIDs() {
            if let info = bsdInfo(pid) { parents[pid] = pid_t(info.pbi_ppid) }
        }
        return parents
    }

    static func listeningPorts(_ pid: pid_t) -> [UInt16] {
        let stride = MemoryLayout<proc_fdinfo>.stride
        let needed = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard needed > 0 else { return [] }
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(needed) / stride + 16)
        let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * stride))
        guard used > 0 else { return [] }

        var ports = Set<UInt16>()
        for fd in fds.prefix(Int(used) / stride) where fd.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
            var socket = socket_fdinfo()
            let size = Int32(MemoryLayout<socket_fdinfo>.size)
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &socket, size) == size,
                  Int(socket.psi.soi_kind) == Int(SOCKINFO_TCP)
            else { continue }
            let tcp = socket.psi.soi_proto.pri_tcp
            guard tcp.tcpsi_state == TSI_S_LISTEN else { continue }
            ports.insert(UInt16(truncatingIfNeeded: tcp.tcpsi_ini.insi_lport).byteSwapped)
        }
        return ports.sorted()
    }

    static func bsdInfo(_ pid: pid_t) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        return proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size ? info : nil
    }

    private static func startDate(_ info: proc_bsdinfo) -> Date {
        Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1e6)
    }

    private static func executablePath(_ pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return "" }
        return string(buffer)
    }

    private static func workingDirectory(_ pid: pid_t) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let path = string(info.pvi_cdir.vip_path)
        return path.isEmpty ? nil : path
    }

    /// KERN_PROCARGS2 is argc, the executable path, NUL padding, then argv.
    private static func arguments(_ pid: pid_t) -> [String] {
        var mib = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return [] }
        var data = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &data, &size, nil, 0) == 0, size > 4 else { return [] }

        let argc = data.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
        var index = 4
        while index < size, data[index] != 0 { index += 1 }
        while index < size, data[index] == 0 { index += 1 }

        var args: [String] = []
        while args.count < argc, index < size {
            let end = data[index..<size].firstIndex(of: 0) ?? size
            args.append(String(decoding: data[index..<end], as: UTF8.self))
            index = end + 1
        }
        return args
    }

    private static func string<T>(_ tuple: T) -> String {
        withUnsafeBytes(of: tuple) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }

    private static func string(_ chars: [CChar]) -> String {
        String(decoding: chars.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
