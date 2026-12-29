import Darwin
import Testing
@testable import ServiceControl

struct SignalSenderTests {
    /// The rule is a pure function, so it is tested without a system call. No test ever calls the real `send`.
    @Test func onlyTermAndKillToAnOrdinaryProcessArePermitted() {
        #expect(SystemSignalSender.isPermitted(SIGTERM, to: 4242, own: 100))
        #expect(SystemSignalSender.isPermitted(SIGKILL, to: 4242, own: 100))
        #expect(!SystemSignalSender.isPermitted(SIGTERM, to: 1, own: 100))
        #expect(!SystemSignalSender.isPermitted(SIGTERM, to: 0, own: 100))
        #expect(!SystemSignalSender.isPermitted(SIGTERM, to: -1, own: 100))
        #expect(!SystemSignalSender.isPermitted(SIGTERM, to: 100, own: 100))
        #expect(!SystemSignalSender.isPermitted(SIGSTOP, to: 4242, own: 100))
        #expect(!SystemSignalSender.isPermitted(0, to: 4242, own: 100))
    }
}
