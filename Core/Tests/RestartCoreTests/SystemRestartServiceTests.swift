import Darwin
import ServiceControl
import Testing
import TestSupport
@testable import RestartCore

/// The whole backend against a scripted Mac. Nothing here touches a real process.
struct SystemRestartServiceTests {
    // MARK: - Properties
    let system = FakeSystem()
    let catalog: Catalog
    let dockPath = "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock"
    let messagesPath = "/System/Library/PrivateFrameworks/IMCore.framework/imagent.app/Contents/MacOS/imagent"
    let centerPath = "/System/Library/CoreServices/NotificationCenter.app/Contents/MacOS/NotificationCenter"
    let bluetoothPath = "/usr/sbin/bluetoothd"
    let audioPath = "/usr/sbin/coreaudiod"
    let prefsPath = "/usr/sbin/cfprefsd"
    let pboardPath = "/usr/libexec/pboard"
    let syncPath = "/usr/libexec/syncdefaultsd"
    let storesPath = "/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/Metadata.framework/Versions/A/Support/mds_stores"
    let loginWindowPath = "/System/Library/CoreServices/loginwindow.app/Contents/MacOS/loginwindow"
    let windowServerPath = "/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer"

    var index: LaunchdJobIndex {
        LaunchdJobIndex(definitions: [
            .init(job: .init(label: "com.apple.Dock.agent", domain: .user), program: dockPath, relaunch: .unlessCleanExit),
            .init(job: .init(label: "com.apple.imagent", domain: .user), program: messagesPath, relaunch: .unlessCleanExit),
            .init(job: .init(label: "com.apple.notificationcenterui.agent", domain: .user), program: centerPath, relaunch: .always),
            .init(job: .init(label: "com.apple.bluetoothd", domain: .system), program: bluetoothPath, relaunch: .unlessCleanExit),
            .init(job: .init(label: "com.apple.pboard", domain: .user), program: pboardPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.audio.coreaudiod", domain: .system), program: audioPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.cfprefsd.xpc.agent", domain: .user), program: prefsPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.cfprefsd.xpc.daemon", domain: .system), program: prefsPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.syncdefaultsd", domain: .user), program: syncPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.loginwindow", domain: .system), program: loginWindowPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.WindowServer", domain: .system), program: windowServerPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.metadata.mds.index", domain: .system), program: storesPath, relaunch: .onDemand),
            .init(job: .init(label: "com.apple.metadata.mds.index.readonly", domain: .system), program: storesPath, relaunch: .always),
            .init(job: .init(label: "com.apple.cfprefsd.twin", domain: .system), program: prefsPath, relaunch: .onDemand),
        ])
    }

    // MARK: - Initialization
    init() throws { catalog = try Catalog.bundled() }

    // MARK: - Methods
    private func service(_ id: String) throws -> Service { try #require(catalog.service(id: id)) }

    private func make(helper status: HelperStatus = .enabled, reply: FakeHelper.Mode = .real, missing: Set<String> = []) -> SystemRestartService {
        let index = index
        // mds_stores stands in for a catalog service with two labels and one executable, as softwareupdated is.
        let allowed = AllowedSystemJobs.labels.union(["com.apple.metadata.mds.index", "com.apple.metadata.mds.index.readonly"])
        let handler = HelperRequestHandler(stopper: ServiceStopper(system), allowed: allowed) { index }
        return SystemRestartService(catalog: catalog, lookup: system, exits: system, stopper: ServiceStopper(system),
                                    helper: FakeHelper(status: status, mode: reply, handler: handler), user: 501,
                                    index: { index }, fileExists: { !missing.contains($0) }, sleep: { [system] in system.sleep($0) })
    }

    // MARK: - Approval
    /// Statuses in the order the helper gives them, then how often it is registered and System Settings is opened.
    @Test(arguments: [
        ([HelperStatus.notRegistered, .requiresApproval], 1, 1),
        // macOS remembered an earlier approval. Opening System Settings would show a switch that is already on.
        ([.notRegistered, .enabled], 1, 0),
        ([.requiresApproval], 0, 1),
        ([.enabled], 0, 0),
        ([.unsupportedBuild], 0, 0),
        // Registering didn't take, so System Settings has nothing to show.
        ([.notRegistered, .notRegistered], 1, 0),
    ])
    func approvalOpensSettingsOnlyWhenSomeoneHasToAllowIt(statuses: [HelperStatus], registrations: Int, openings: Int) async {
        let helper = ScriptedHelper(statuses), index = index
        let service = SystemRestartService(catalog: catalog, lookup: system, exits: system, stopper: ServiceStopper(system), helper: helper,
                                           user: 501, index: { index })
        await service.requestHelperApproval()
        #expect(await helper.registrations == registrations)
        #expect(await helper.openings == openings)
    }

    /// Only a registration that is waiting for the approval is renewed. An enabled helper may be in the middle of a stop.
    @Test(arguments: [(HelperStatus.requiresApproval, 1), (.enabled, 0), (.notRegistered, 0), (.unsupportedBuild, 0)])
    func onlyAWaitingRegistrationIsRenewed(status: HelperStatus, renewals: Int) async {
        let helper = ScriptedHelper([status]), index = index
        let service = SystemRestartService(catalog: catalog, lookup: system, exits: system, stopper: ServiceStopper(system), helper: helper,
                                           user: 501, index: { index })
        await service.renewHelperRegistration()
        #expect(await helper.renewals == renewals)
        #expect(await helper.openings == 0)
    }

    @Test func helperStatusComesFromTheHelper() async {
        #expect(await make(helper: .requiresApproval).helperStatus() == .requiresApproval)
    }

    // MARK: - Availability
    @Test func ownRunningServiceIsReady() async {
        system.add(dockPath, pid: 10)
        #expect(await make().scan().availability["Dock"] == .ready)
    }

    @Test func systemServiceNeedsTheHelperUntilItIsEnabled() async {
        system.add(audioPath, pid: 20, uid: 202)
        #expect(await make(helper: .requiresApproval).scan().availability["coreaudiod"] == .needsHelper)
        #expect(await make(helper: .unsupportedBuild).scan().availability["coreaudiod"] == .needsHelper)
        #expect(await make(helper: .enabled).scan().availability["coreaudiod"] == .ready)
    }

    @Test func stoppedServiceIsNotRunningAndNeverNeedsTheHelper() async {
        let snapshot = await make(helper: .notRegistered).scan()
        #expect(snapshot.availability["Dock"] == .notRunning)
        #expect(snapshot.availability["coreaudiod"] == .notRunning)
        #expect(snapshot.helper == .notRegistered)
    }

    @Test func serviceWithoutAJobOrAFileOnThisMacIsMissing() async {
        system.add(dockPath, pid: 10)
        #expect(await make().scan().availability["Finder"] == .missing)
        #expect(await make(missing: [audioPath]).scan().availability["coreaudiod"] == .missing)
        // A process that runs wins over a file that can't be seen.
        #expect(await make(missing: [dockPath]).scan().availability["Dock"] == .ready)
    }

    @Test func someoneElsesCopyAndSimulatorCopiesDoNotCount() async {
        system.add(dockPath, pid: 10, uid: 502)
        system.add(dockPath, pid: 11, parent: 777)
        system.add("/Library/Developer/CoreSimulator/RuntimeRoot" + dockPath, pid: 12)
        #expect(await make().scan().availability["Dock"] == .notRunning)
    }

    @Test func serviceWithAUserAndASystemCopy() async {
        system.add(prefsPath, pid: 30)
        #expect(await make(helper: .notRegistered).scan().availability["cfprefsd"] == .ready)
        system.add(prefsPath, pid: 31, uid: 0)
        #expect(await make(helper: .notRegistered).scan().availability["cfprefsd"] == .needsHelper)
        #expect(await make(helper: .enabled).scan().availability["cfprefsd"] == .ready)
    }

    // MARK: - Other Services
    @Test func runningServicesOutsideTheCatalogAreFoundBySearch() async {
        system.add(syncPath, pid: 40)
        system.add(windowServerPath, pid: 41, uid: 88)
        system.add(prefsPath, pid: 42, uid: 0)
        system.add(storesPath, pid: 43, uid: 0)
        let backend = make()
        #expect(backend.search("syncdef").isEmpty)
        let snapshot = await backend.scan()
        let found = backend.search("syncdef")
        #expect(found.map(\.id) == ["syncdefaultsd"])
        #expect(found.first?.category == nil)
        #expect(found.first?.jobs == [LaunchdJob(label: "com.apple.syncdefaultsd", domain: .user)])
        #expect(snapshot.availability["syncdefaultsd"] == .ready)
        #expect(backend.search("windowserver").first?.risk == .locked)
        // A daemon outside the catalog is shown, but the helper would refuse it, so it is locked.
        #expect(backend.search("mds_stores").first { $0.id == "mds_stores" }?.risk == .locked)
        // The twin job runs cfprefsd, which the catalog already has.
        #expect(backend.search("cfprefsd").map(\.id) == ["cfprefsd"])
    }

    /// loginwindow is a daemon that runs as the person who is logged in.
    @Test func loginwindowIsListedAsLockedAndNeverSignalled() async throws {
        system.add(loginWindowPath, pid: 44, uid: 501)
        let backend = make()
        _ = await backend.scan()
        let found = try #require(backend.search("loginwindow").first)
        #expect(found.id == "loginwindow")
        #expect(found.risk == .locked)
        #expect(await backend.restart(found) == .failed(.permissionDenied))
        #expect(system.signals.isEmpty)
    }

    /// Only locked services get past the owner rule. Any other daemon still has to run as a system account.
    @Test func otherDaemonsUnderAPersonsAccountAreNotListed() async {
        system.add(storesPath, pid: 45, uid: 501)
        let backend = make()
        _ = await backend.scan()
        #expect(backend.search("mds_stores").allSatisfy { $0.id != "mds_stores" })
    }

    @Test func catalogResultsComeBeforeOtherServices() async {
        system.add(syncPath, pid: 40)
        system.add(dockPath, pid: 10)
        let backend = make()
        _ = await backend.scan()
        let ids = backend.search("sync").map(\.id)
        #expect(ids.last == "syncdefaultsd")
        #expect(ids.count > 1)
    }

    @Test func serviceThatStoppedIsNoLongerListed() async {
        let backend = make()
        _ = await backend.scan()
        #expect(backend.search("syncdefaultsd").isEmpty)
    }

    // MARK: - Restarting
    @Test func keptAliveServiceReturnsWithANewInstance() async throws {
        system.add(dockPath, pid: 10, .init(returnsAfter: 0.3))
        #expect(await make().restart(try service("Dock")) == .restarted)
        #expect(system.signals.map(\.signal) == [SIGTERM])
        #expect(system.all().map(\.pid) == [5001])
    }

    @Test func onDemandServiceMayStayStopped() async throws {
        system.add(pboardPath, pid: 11)
        #expect(await make().restart(try service("pboard")) == .startsWhenNeeded)
        #expect(system.now == 3)
    }

    @Test func onDemandServiceThatReturnsIsRestarted() async throws {
        system.add(pboardPath, pid: 11, .init(returnsAfter: 1))
        #expect(await make().restart(try service("pboard")) == .restarted)
    }

    /// launchd waits out its throttle interval before it starts a service that had only just been started.
    @Test func keptAliveServiceMayTakeTenSeconds() async throws {
        system.add(dockPath, pid: 10, .init(returnsAfter: 11))
        #expect(await make().restart(try service("Dock")) == .restarted)
    }

    @Test func keptAliveServiceThatNeverReturnsFails() async throws {
        system.add(dockPath, pid: 10)
        #expect(await make().restart(try service("Dock")) == .failed(.didNotReturn))
        #expect(system.now == 15)
    }

    /// `imagent` answers `SIGTERM` with `exit(0)`. launchd then has no reason to start it again before something needs it.
    @Test func cleanExitTurnsAConditionalPromiseIntoOnDemand() async throws {
        system.add(messagesPath, pid: 12, .init(termStatus: 0))
        #expect(await make().restart(try service("imagent")) == .startsWhenNeeded)
        #expect(system.now == 3)
        #expect(system.signals.map(\.signal) == [SIGTERM])
    }

    @Test func cleanExitWithANewInstanceIsRestarted() async throws {
        system.add(messagesPath, pid: 12, .init(returnsAfter: 1, termStatus: 0))
        #expect(await make().restart(try service("imagent")) == .restarted)
    }

    /// Dock exits with 1 so that launchd brings it back. 256 is how `wait` reports that.
    @Test(arguments: [SIGTERM, 256])
    func uncleanExitMustBringTheServiceBack(status: Int32) async throws {
        system.add(dockPath, pid: 10, .init(termStatus: status))
        #expect(await make().restart(try service("Dock")) == .failed(.didNotReturn))
        #expect(system.now == 15)
    }

    /// It ignored `SIGTERM`, and dying of `SIGKILL` is not a clean exit.
    @Test func killedServiceMustComeBack() async throws {
        system.add(messagesPath, pid: 12, .init(exitsAfterTerm: nil, termStatus: 0))
        #expect(await make().restart(try service("imagent")) == .failed(.didNotReturn))
    }

    @Test func oneUncleanExitAmongSeveralMustBringTheServiceBack() async throws {
        system.add(messagesPath, pid: 12)
        system.add(messagesPath, pid: 13)
        system.script(pid: 12, .init(termStatus: 0))
        #expect(await make().restart(try service("imagent")) == .failed(.didNotReturn))
    }

    /// `KeepAlive` true has no condition, so it doesn't matter how the process ended.
    @Test func cleanExitDoesntExcuseAServiceThatIsAlwaysKeptAlive() async throws {
        system.add(centerPath, pid: 14, .init(termStatus: 0))
        #expect(await make().restart(try service("NotificationCenter")) == .failed(.didNotReturn))
    }

    /// The kernel doesn't tell the app how a system process ended, so the app doesn't assume the harmless case.
    @Test func unknownExitOfASystemServiceStaysAFailure() async throws {
        system.add(bluetoothPath, pid: 15, uid: 0, .init(termStatus: 0))
        #expect(await make().restart(try service("bluetoothd")) == .failed(.didNotReturn))
        #expect(system.now == 15)
    }

    @Test func onDemandServiceThatAlreadyQuitIsNotAnError() async throws {
        #expect(await make().restart(try service("pboard")) == .startsWhenNeeded)
        #expect(system.signals.isEmpty)
    }

    /// It crashed after the menu was drawn. launchd should bring it back, and if it doesn't that is no success.
    @Test func keptAliveServiceThatIsDownFailsUnlessItReturns() async throws {
        #expect(await make().restart(try service("Dock")) == .failed(.didNotReturn))
        #expect(system.now == 15)
        system.arrive(dockPath, pid: 70, after: 5)
        #expect(await make().restart(try service("Dock")) == .restarted)
        #expect(system.signals.isEmpty)
    }

    @Test func survivorOfBothSignalsFails() async throws {
        system.add(dockPath, pid: 10, .init(exitsAfterTerm: nil, exitsAfterKill: nil))
        #expect(await make().restart(try service("Dock")) == .failed(.didNotStop))
        #expect(system.signals.map(\.signal) == [SIGTERM, SIGKILL])
    }

    @Test func refusedSignalIsPermissionDenied() async throws {
        system.add(dockPath, pid: 10, .init(signalError: EPERM))
        #expect(await make().restart(try service("Dock")) == .failed(.permissionDenied))
    }

    @Test func lockedServiceIsRefusedWithoutASignal() async {
        system.add(windowServerPath, pid: 41, uid: 88)
        let locked = Service.other(id: "WindowServer", risk: .locked, jobs: [.init(label: "com.apple.WindowServer", domain: .system)])
        let mislabelled = Service.other(id: "WindowServer", risk: .safe, jobs: locked.jobs)
        #expect(await make().restart(locked) == .failed(.permissionDenied))
        #expect(await make().restart(mislabelled) == .failed(.permissionDenied))
        #expect(system.signals.isEmpty)
    }

    @Test func serviceWithNoJobOnThisMacIsNotASuccess() async {
        #expect(await make().restart(.other(id: "ghostd", risk: .safe, jobs: [.init(label: "com.apple.ghostd", domain: .user)])) == .failed(.permissionDenied))
    }

    // MARK: - Through the helper
    @Test func systemServiceIsStoppedByTheHelperAndCheckedHere() async throws {
        system.add(audioPath, pid: 20, uid: 202, .init(returnsAfter: 0.2))
        #expect(await make().restart(try service("coreaudiod")) == .restarted)
        #expect(system.signals.map(\.pid) == [20])
    }

    @Test func bothCopiesAreRestarted() async throws {
        system.add(prefsPath, pid: 30, .init(returnsAfter: 0.2))
        system.add(prefsPath, pid: 31, uid: 0, .init(returnsAfter: 0.2))
        #expect(await make().restart(try service("cfprefsd")) == .restarted)
        #expect(Set(system.signals.map(\.pid)) == [30, 31])
    }

    /// Two labels, one executable, as mds_stores has. The second label must not stop the instance that just came back.
    @Test func jobsThatShareAnExecutableAreRestartedOnce() async {
        system.add(storesPath, pid: 50, uid: 0, .init(returnsAfter: 0.2))
        let stores = Service.other(id: "mds_stores", risk: .safe, jobs: [
            .init(label: "com.apple.metadata.mds.index", domain: .system), .init(label: "com.apple.metadata.mds.index.readonly", domain: .system),
        ])
        #expect(await make().restart(stores) == .restarted)
        #expect(system.signals.map(\.pid) == [50])
    }

    /// launchd promises to bring one of the two back, so a stopped service is a failure.
    @Test func jobsThatShareAnExecutableKeepTheStrongerPromise() async {
        system.add(storesPath, pid: 50, uid: 0)
        let stores = Service.other(id: "mds_stores", risk: .safe, jobs: [
            .init(label: "com.apple.metadata.mds.index", domain: .system), .init(label: "com.apple.metadata.mds.index.readonly", domain: .system),
        ])
        #expect(await make().restart(stores) == .failed(.didNotReturn))
    }

    @Test func unreachableHelperWithTheServiceStillRunningFails() async throws {
        system.add(audioPath, pid: 20, uid: 202)
        #expect(await make(reply: .unreachable).restart(try service("coreaudiod")) == .failed(.helperUnavailable))
        #expect(system.signals.isEmpty)
    }

    /// The reply was lost, but the helper did its work. The process table says so.
    @Test func lostReplyAfterARealRestartIsStillASuccess() async throws {
        system.add(audioPath, pid: 20, uid: 202, .init(returnsAfter: 0.2))
        #expect(await make(reply: .stopsButReplyIsLost).restart(try service("coreaudiod")) == .restarted)
    }

    /// A helper that claims success is not believed.
    @Test func helperThatClaimsSuccessWithoutStoppingAnythingFails() async throws {
        system.add(audioPath, pid: 20, uid: 202)
        #expect(await make(reply: .claims(.stopped)).restart(try service("coreaudiod")) == .failed(.didNotStop))
    }

    @Test func helperRefusalIsPermissionDenied() async throws {
        system.add(audioPath, pid: 20, uid: 202)
        #expect(await make(reply: .claims(.locked)).restart(try service("coreaudiod")) == .failed(.permissionDenied))
    }

    @Test func worstOutcomeWins() {
        #expect(SystemRestartService.merge([.restarted, .failed(.didNotReturn)]) == .failed(.didNotReturn))
        #expect(SystemRestartService.merge([.failed(.didNotReturn), .failed(.permissionDenied)]) == .failed(.permissionDenied))
        #expect(SystemRestartService.merge([.startsWhenNeeded, .restarted]) == .restarted)
        #expect(SystemRestartService.merge([.startsWhenNeeded]) == .startsWhenNeeded)
        #expect(SystemRestartService.merge([]) == .failed(.permissionDenied))
    }
}

// MARK: - Test doubles
struct FakeHelper: PrivilegedHelper {
    enum Mode: Sendable { case real, unreachable, stopsButReplyIsLost, claims(HelperReply) }
    var status: HelperStatus
    var mode: Mode
    var handler: HelperRequestHandler

    func status() async -> HelperStatus { status }
    func register() async {}
    func renewRegistration() async {}
    func openSettings() async {}

    func stop(label: String) async -> HelperReply? {
        switch mode {
        case .real:
            return await handler.stop(label: label)
        case .unreachable:
            return nil
        case .stopsButReplyIsLost:
            _ = await handler.stop(label: label)
            return nil
        case .claims(let reply):
            return reply
        }
    }
}

/// Answers with the next status each time and stays on the last one.
private actor ScriptedHelper: PrivilegedHelper {
    private var statuses: [HelperStatus]
    var registrations = 0
    var renewals = 0
    var openings = 0

    init(_ statuses: [HelperStatus]) { self.statuses = statuses }

    func status() -> HelperStatus { statuses.count > 1 ? statuses.removeFirst() : statuses.first ?? .notRegistered }
    func register() { registrations += 1 }
    func renewRegistration() { renewals += 1 }
    func openSettings() { openings += 1 }
    func stop(label: String) -> HelperReply? { nil }
}
