import Darwin
import Foundation
import ServiceControl

/// Turns one look at the process table into what the menu needs: which services can be restarted, and which
/// Apple services run outside the catalog. It decides and does nothing else.
struct ServiceScanner {
    // MARK: - Properties
    private let catalog: Catalog
    private let index: LaunchdJobIndex
    private let processesByPath: [String: [RunningProcess]]
    private let helper: HelperStatus
    private let user: uid_t
    private let fileExists: (String) -> Bool

    // MARK: - Initialization
    init(catalog: Catalog, index: LaunchdJobIndex, processes: [RunningProcess], helper: HelperStatus, user: uid_t,
         fileExists: @escaping (String) -> Bool) {
        self.catalog = catalog
        self.index = index
        processesByPath = Dictionary(grouping: processes, by: \.path)
        self.helper = helper
        self.user = user
        self.fileExists = fileExists
    }

    // MARK: - Methods
    func availability(of services: [Service]) -> [String: Availability] {
        services.reduce(into: [:]) { $0[$1.id] = availability(of: $1) }
    }

    /// Everything else Apple runs through launchd, by process name. A job that shares its executable with a
    /// catalog service belongs to that service and isn't listed twice.
    ///
    /// Only the user's own copies can be restarted. The helper stops nothing outside `AllowedSystemJobs`, so a
    /// daemon is listed as locked.
    func others() -> [Service] {
        let names = Set(catalog.services.map(\.id))
        let programs = Set(catalog.services.flatMap(\.jobs).compactMap { index.definition(for: $0)?.program })
        let outside = index.definitions.filter { !names.contains($0.processName) && !programs.contains($0.program) }
        return Dictionary(grouping: outside, by: \.processName)
            .filter { $0.value.contains { isRunning($0) || isLockedAndRunning($0) } }
            .map { name, definitions in
                let own = definitions.filter { $0.job.domain == .user && isRunning($0) }.map(\.job)
                let isLocked = LockedServices.reason(forProcessNamed: name) != nil || own.isEmpty
                return Service.other(id: name, risk: isLocked ? .locked : .safe, jobs: isLocked ? definitions.map(\.job) : own)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func availability(of service: Service) -> Availability {
        let definitions = service.jobs.compactMap(index.definition)
        let running = definitions.filter(isRunning)
        if running.isEmpty { return definitions.contains { fileExists($0.program) } ? .notRunning : .missing }
        return running.contains { $0.job.domain == .system } && helper != .enabled ? .needsHelper : .ready
    }

    private func isRunning(_ definition: JobDefinition) -> Bool {
        let target = ServiceTarget(definition, user: user)
        return processesByPath[definition.program]?.contains(where: target.matches) ?? false
    }

    /// `loginwindow` is a daemon that runs as the person who is logged in, so `ServiceTarget` doesn't match it.
    /// That rule also decides what may be signalled and stays strict. This one only lists what nobody can restart.
    private func isLockedAndRunning(_ definition: JobDefinition) -> Bool {
        guard LockedServices.reason(forProcessNamed: definition.processName) != nil else { return false }
        return processesByPath[definition.program]?.contains { $0.parent == 1 && !$0.isZombie } ?? false
    }
}
