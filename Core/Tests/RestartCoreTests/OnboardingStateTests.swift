import Foundation
import Testing
@testable import RestartCore

struct OnboardingStateTests {
    // MARK: - Methods
    private func launch(_ progress: OnboardingProgress = .notStarted, helper: HelperStatus = .notRegistered,
                        loginItem: LoginItemStatus = .disabled) -> OnboardingState? {
        .atLaunch(progress: progress, helper: helper, loginItem: loginItem)
    }

    private func atApproval() throws -> OnboardingState {
        try #require(.forChosenService(helper: .notRegistered))
    }

    // MARK: - Pages
    @Test func pagesGoInOrder() throws {
        var state = try #require(launch())
        #expect(state.page == .purpose)
        #expect(state.entry == .firstLaunch)
        state.advance(helper: .notRegistered)
        #expect(state.page == .usage)
        state.advance(helper: .notRegistered)
        #expect(state.page == .approval)
        state.advance(helper: .notRegistered)
        #expect(state.page == .approval)
    }

    @Test(arguments: [HelperStatus.enabled, .unsupportedBuild])
    func approvalIsSkippedWhenNotNeeded(helper: HelperStatus) throws {
        var state = try #require(launch())
        state.advance(helper: helper)
        state.advance(helper: helper)
        #expect(state.page == .ready)
    }

    @Test func onlyTheUsagePageGoesBack() throws {
        var state = try #require(launch())
        #expect(!state.canGoBack)
        state.advance(helper: .notRegistered)
        #expect(state.canGoBack)
        state.goBack()
        #expect(state.page == .purpose)
        state.goBack()
        #expect(state.page == .purpose)
        #expect(try !atApproval().canGoBack)
    }

    // MARK: - Opening
    @Test(arguments: [HelperStatus.enabled, .requiresApproval, .notRegistered, .unsupportedBuild])
    func finishedNeverOpensAgain(helper: HelperStatus) {
        #expect(launch(.finished, helper: helper) == nil)
    }

    @Test func anExistingInstallIsNotOnboarded() {
        #expect(launch(helper: .enabled) == nil)
        #expect(launch(loginItem: .enabled) == nil)
    }

    @Test(arguments: [(HelperStatus.notRegistered, OnboardingPage.approval, ApprovalRequest.notAsked),
                      (.requiresApproval, .approval, .waiting), (.enabled, .ready, .notAsked), (.unsupportedBuild, .ready, .notAsked)])
    func resumesAtTheApproval(helper: HelperStatus, page: OnboardingPage, request: ApprovalRequest) throws {
        let state = try #require(launch(.awaitingApproval, helper: helper, loginItem: .enabled))
        #expect(state.page == page)
        #expect(state.request == request)
        #expect(state.entry == .resumed)
    }

    @Test func aChosenServiceOpensTheApproval() {
        #expect(OnboardingState.forChosenService(helper: .notRegistered)?.page == .approval)
        #expect(OnboardingState.forChosenService(helper: .requiresApproval)?.page == .approval)
        #expect(OnboardingState.forChosenService(helper: .enabled)?.page == .ready)
        #expect(OnboardingState.forChosenService(helper: .unsupportedBuild) == nil)
        #expect(OnboardingState.forChosenService(helper: .enabled)?.entry == .serviceChosen)
    }

    // MARK: - Approval
    @Test(arguments: [(HelperStatus.requiresApproval, OnboardingPage.approval, ApprovalRequest.waiting),
                      (.notRegistered, .approval, .failed), (.enabled, .ready, .notAsked)])
    func requestEndedFollowsTheStatus(helper: HelperStatus, page: OnboardingPage, request: ApprovalRequest) throws {
        var state = try atApproval()
        let isReady = state.requestEnded(helper: helper)
        #expect(isReady == (page == .ready))
        #expect(state.page == page)
        #expect(state.request == request)
    }

    @Test func approvalArrivingMovesToReady() throws {
        var state = try atApproval()
        let before = state
        let stillWaiting = state.helperChanged(to: .requiresApproval)
        #expect(!stillWaiting)
        #expect(state == before)
        let arrived = state.helperChanged(to: .enabled)
        #expect(arrived)
        #expect(state.page == .ready)
        let arrivedTwice = state.helperChanged(to: .enabled)
        #expect(!arrivedTwice)
    }

    /// macOS answered late, or the helper was added in another way.
    @Test func aFailedRequestStartsWaitingOnceTheHelperIsAdded() throws {
        var state = try atApproval()
        state.requestEnded(helper: .notRegistered)
        #expect(state.request == .failed)
        state.helperChanged(to: .requiresApproval)
        #expect(state.request == .waiting)
    }

    /// Registering anew can fail for good. Then there is no switch to wait for.
    @Test func aRenewalThatFailsStopsTheWaiting() throws {
        var state = try atApproval()
        state.requestEnded(helper: .requiresApproval)
        #expect(state.request == .waiting)
        state.requestEnded(helper: .notRegistered)
        #expect(state.request == .failed)
    }

    /// The window can move on while System Settings is being opened.
    @Test func answersOnAnotherPageChangeNothing() throws {
        var state = try #require(launch())
        let before = state
        let moved = [state.helperChanged(to: .enabled), state.requestEnded(helper: .enabled)]
        #expect(moved == [false, false])
        #expect(state == before)
    }

    // MARK: - Remembering
    @Test func progressFollowsThePage() throws {
        var state = try #require(launch())
        #expect(state.progress == .notStarted)
        state.advance(helper: .notRegistered)
        #expect(state.progress == .notStarted)
        state.advance(helper: .notRegistered)
        #expect(state.progress == .awaitingApproval)
        state.helperChanged(to: .enabled)
        #expect(state.progress == .finished)
    }

    @Test func progressIsSavedAndLoaded() throws {
        let suite = "OnboardingStateTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(SavedOnboardingProgress(defaults: defaults).load() == .notStarted)
        SavedOnboardingProgress(defaults: defaults).save(.awaitingApproval)
        #expect(SavedOnboardingProgress(defaults: defaults).load() == .awaitingApproval)
    }

    @Test func storedProgressSurvivesNonsense() {
        #expect(OnboardingProgress(stored: nil) == .notStarted)
        #expect(OnboardingProgress(stored: "x") == .notStarted)
        #expect(OnboardingProgress(stored: OnboardingProgress.awaitingApproval.rawValue) == .awaitingApproval)
    }
}
