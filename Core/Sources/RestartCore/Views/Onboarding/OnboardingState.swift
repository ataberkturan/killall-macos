/// Which onboarding page is shown and how far the approval is. No AppKit, so the rules can be tested.
public struct OnboardingState: Equatable, Sendable {
    // MARK: - Properties
    public private(set) var page: OnboardingPage
    public private(set) var request: ApprovalRequest
    public let entry: OnboardingEntry

    /// The approval stands alone when it is resumed or a service led to it, so only the page before it goes back.
    public var canGoBack: Bool { page == .usage }

    /// What to remember while this page is on screen.
    public var progress: OnboardingProgress {
        switch page {
        case .purpose, .usage: .notStarted
        case .approval: .awaitingApproval
        case .ready: .finished
        }
    }

    // MARK: - Methods
    /// Nil: show nothing, and record the onboarding as finished.
    public static func atLaunch(progress: OnboardingProgress, helper: HelperStatus, loginItem: LoginItemStatus) -> Self? {
        switch progress {
        case .finished:
            nil
        case .awaitingApproval:
            Self(approvalWith: helper, entry: .resumed)
        case .notStarted:
            // Someone who used the app before there was an onboarding. It also must not open during login.
            helper == .enabled || loginItem == .enabled ? nil : Self(page: .purpose, request: .notAsked, entry: .firstLaunch)
        }
    }

    /// A service that needs the helper was chosen. Nil for a build that can't use the helper.
    public static func forChosenService(helper: HelperStatus) -> Self? {
        helper == .unsupportedBuild ? nil : Self(approvalWith: helper, entry: .serviceChosen)
    }

    public mutating func advance(helper: HelperStatus) {
        switch page {
        case .purpose: page = .usage
        case .usage: self = Self(approvalWith: helper, entry: entry)
        case .approval, .ready: break
        }
    }

    public mutating func goBack() { if canGoBack { page = .purpose } }

    /// The helper was registered, as far as that worked. True when this moved the page to Ready.
    @discardableResult
    public mutating func requestEnded(helper: HelperStatus) -> Bool {
        guard page == .approval else { return false }
        if helperChanged(to: helper) { return true }
        request = helper == .requiresApproval ? .waiting : .failed
        return false
    }

    /// True when this moved the page to Ready.
    @discardableResult
    public mutating func helperChanged(to helper: HelperStatus) -> Bool {
        guard page == .approval else { return false }
        if request == .failed, helper == .requiresApproval { request = .waiting }
        guard helper == .enabled else { return false }
        page = .ready
        request = .notAsked
        return true
    }
}

// MARK: - Initialization
private extension OnboardingState {
    /// The approval, or Ready when there is nothing to approve.
    init(approvalWith helper: HelperStatus, entry: OnboardingEntry) {
        switch helper {
        case .enabled, .unsupportedBuild: self.init(page: .ready, request: .notAsked, entry: entry)
        case .requiresApproval: self.init(page: .approval, request: .waiting, entry: entry)
        case .notRegistered: self.init(page: .approval, request: .notAsked, entry: entry)
        }
    }
}
