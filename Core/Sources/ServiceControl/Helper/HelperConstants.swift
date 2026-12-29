import Foundation
import Security

/// What the app and its helper agree on. The team identifier is also in `Support/…helper.plist` and in the
/// project's `DEVELOPMENT_TEAM`; `HelperConstantsTests` keeps the three equal.
public enum HelperConstants {
    // MARK: - Properties
    public static let teamIdentifier = "Y4HWQ789F6"
    public static let appIdentifier = "com.ataberkturan.killall-macos"
    /// The helper's launchd label, Mach service name, signing identifier and executable name.
    public static let helperIdentifier = "com.ataberkturan.killall-macos.helper"
    public static let plistName = helperIdentifier + ".plist"

    private static let developerID = "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
        + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"\(teamIdentifier)\""
    private static let development = "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.1] exists"
        + " and certificate leaf[field.1.2.840.113635.100.6.1.12] exists and certificate leaf[subject.OU] = \"\(teamIdentifier)\""
    /// Entitlements that let other code run inside the app. A release client must have none of them.
    private static let injectionEntitlements = ["com.apple.security.get-task-allow", "com.apple.security.cs.disable-library-validation",
                                                "com.apple.security.cs.allow-dyld-environment-variables"]

    // MARK: - Methods
    /// What the helper demands of a client. Debug builds are signed with Apple Development and carry
    /// `get-task-allow`, so only a debug helper accepts them. An ad hoc build satisfies neither form.
    public static func clientRequirement(allowsDevelopmentSigning: Bool) -> String {
        guard !allowsDevelopmentSigning else { return "identifier \"\(appIdentifier)\" and (\(developerID) or \(development))" }
        return "identifier \"\(appIdentifier)\" and \(developerID)" + injectionEntitlements.map { " and !entitlement[\"\($0)\"]" }.joined()
    }

    /// What the app demands of the helper it talks to.
    public static func helperRequirement(allowsDevelopmentSigning: Bool) -> String {
        "identifier \"\(helperIdentifier)\" and " + (allowsDevelopmentSigning ? "(\(developerID) or \(development))" : developerID)
    }

    /// Whether this process is signed the way the other side will demand. False for an ad hoc build.
    public static func isRunningCode(satisfying requirementText: String) -> Bool {
        var code: SecCode?
        var requirement: SecRequirement?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(requirementText as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }
}
