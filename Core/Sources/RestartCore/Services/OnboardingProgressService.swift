import Foundation

/// Remembers how far the onboarding got.
public protocol OnboardingProgressService {
    func load() -> OnboardingProgress
    func save(_ progress: OnboardingProgress)
}

/// In the app's own preferences.
public struct SavedOnboardingProgress: OnboardingProgressService {
    // MARK: - Properties
    private static let key = "onboardingProgress"
    private let defaults: UserDefaults

    // MARK: - Initialization
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    // MARK: - Methods
    public func load() -> OnboardingProgress { OnboardingProgress(stored: defaults.string(forKey: Self.key)) }
    public func save(_ progress: OnboardingProgress) { defaults.set(progress.rawValue, forKey: Self.key) }
}
