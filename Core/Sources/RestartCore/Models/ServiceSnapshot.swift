/// One look at the Mac.
public struct ServiceSnapshot: Equatable, Sendable {
    // MARK: - Properties
    /// By service id, for catalog services and for services outside the catalog. A service without an entry is not running.
    public var availability: [String: Availability]
    public var helper: HelperStatus

    // MARK: - Initialization
    public init(availability: [String: Availability], helper: HelperStatus) {
        self.availability = availability
        self.helper = helper
    }
}
