import Darwin

/// The real process table, through libproc and sysctl. Works without privileges for every user's processes:
/// on macOS 27.0.1 `PROC_PIDTBSDINFO` fails for other users' processes, so it isn't used.
public struct SystemProcessLookup: ProcessLookup {
    // MARK: - Initialization
    public init() {}

    // MARK: - Methods
    public func all() -> [RunningProcess] {
        // The table can grow between the two calls, so leave room.
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(estimate) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard count > 0 else { return [] }
        return pids.prefix(Int(count)).compactMap { $0 > 0 ? process(pid: $0) : nil }
    }

    public func process(pid: pid_t) -> RunningProcess? {
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size,
              let startTime = Self.startTime(of: pid) else { return nil }
        let isZombie = info.pbsi_status == UInt32(SZOMB)
        // A zombie has no path any more.
        guard let path = Self.path(of: pid) ?? (isZombie ? "" : nil) else { return nil }
        return RunningProcess(identity: ProcessIdentity(pid: pid, startTime: startTime), path: path,
                              uid: info.pbsi_uid, parent: pid_t(info.pbsi_ppid), isZombie: isZombie)
    }

    private static func path(of pid: pid_t) -> String? {
        // PROC_PIDPATHINFO_MAXSIZE is 4 * MAXPATHLEN. The macro isn't imported into Swift.
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private static func startTime(of pid: pid_t) -> UInt64? {
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        // Success with a size of 0 means there is no such process.
        guard sysctl(&name, UInt32(name.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let start = info.kp_proc.p_starttime
        return UInt64(start.tv_sec) * 1_000_000 + UInt64(start.tv_usec)
    }
}
