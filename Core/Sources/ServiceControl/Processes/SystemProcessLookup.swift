import Darwin

/// The real process table, through libproc and sysctl. Works without privileges for every user's processes:
/// on macOS 27.0.1 `PROC_PIDTBSDINFO` fails for other users' processes, so it isn't used.
public struct SystemProcessLookup: ProcessLookup {
    // MARK: - Initialization
    public init() {}

    // MARK: - Methods
    /// One call for the whole table. Asking for each process in turn took eight times as long.
    public func all() -> [RunningProcess] {
        Self.table().compactMap { info in
            let pid = info.kp_proc.p_pid
            let isZombie = info.kp_proc.p_stat == SZOMB
            // A zombie has no path any more.
            guard pid > 0, let path = Self.path(of: pid) ?? (isZombie ? "" : nil) else { return nil }
            return RunningProcess(identity: ProcessIdentity(pid: pid, startTime: Self.startTime(in: info)), path: path,
                                  uid: info.kp_eproc.e_ucred.cr_uid, parent: info.kp_eproc.e_ppid, isZombie: isZombie)
        }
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

    private static func table() -> [kinfo_proc] {
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL]
        let stride = MemoryLayout<kinfo_proc>.stride
        // The table can grow between the two calls, so leave room, and try again if that wasn't enough.
        for _ in 0..<3 {
            var size = 0
            guard sysctl(&name, UInt32(name.count), nil, &size, nil, 0) == 0 else { return [] }
            var table = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 64)
            size = table.count * stride
            if sysctl(&name, UInt32(name.count), &table, &size, nil, 0) == 0 { return Array(table.prefix(size / stride)) }
            guard errno == ENOMEM else { return [] }
        }
        return []
    }

    private static func path(of pid: pid_t) -> String? {
        // PROC_PIDPATHINFO_MAXSIZE is 4 * MAXPATHLEN. The macro isn't imported into Swift.
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 4 * Int(MAXPATHLEN)) { buffer in
            let length = proc_pidpath(pid, buffer.baseAddress, UInt32(buffer.count))
            guard length > 0 else { return nil }
            return String(decoding: buffer.prefix(Int(length)), as: UTF8.self)
        }
    }

    private static func startTime(of pid: pid_t) -> UInt64? {
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        // Success with a size of 0 means there is no such process.
        guard sysctl(&name, UInt32(name.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return startTime(in: info)
    }

    private static func startTime(in info: kinfo_proc) -> UInt64 {
        let start = info.kp_proc.p_starttime
        return UInt64(start.tv_sec) * 1_000_000 + UInt64(start.tv_usec)
    }
}
