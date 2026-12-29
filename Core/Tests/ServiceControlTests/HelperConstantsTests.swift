import Foundation
import Security
import Testing
@testable import ServiceControl

struct HelperConstantsTests {
    /// `NSXPCConnection.setCodeSigningRequirement` throws an Objective-C exception on a malformed string.
    @Test(arguments: [true, false])
    func requirementsCompile(_ development: Bool) {
        for text in [HelperConstants.clientRequirement(allowsDevelopmentSigning: development),
                     HelperConstants.helperRequirement(allowsDevelopmentSigning: development)] {
            var requirement: SecRequirement?
            #expect(SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, "\(text)")
        }
    }

    @Test func releaseClientMustBeDeveloperIDWithoutInjection() {
        let release = HelperConstants.clientRequirement(allowsDevelopmentSigning: false)
        #expect(!release.contains("100.6.2.1]"))
        #expect(release.contains("!entitlement[\"com.apple.security.get-task-allow\"]"))
        #expect(release.contains("subject.OU] = \"\(HelperConstants.teamIdentifier)\""))
    }

    /// The test runner is not signed by the team, exactly like an ad hoc build of the app.
    @Test func codeNotSignedByTheTeamFailsClosed() {
        #expect(!HelperConstants.isRunningCode(satisfying: HelperConstants.clientRequirement(allowsDevelopmentSigning: true)))
        #expect(!HelperConstants.isRunningCode(satisfying: "not a requirement"))
    }

    private var repository: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    @Test func launchdPlistMatchesTheConstants() throws {
        let data = try Data(contentsOf: repository.appending(path: "Support/\(HelperConstants.plistName)"))
        let plist = try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let constraint = try #require(plist["SpawnConstraint"] as? [String: String])
        #expect(plist["Label"] as? String == HelperConstants.helperIdentifier)
        #expect((plist["MachServices"] as? [String: Bool])?[HelperConstants.helperIdentifier] == true)
        #expect(plist["BundleProgram"] as? String == "Contents/MacOS/\(HelperConstants.helperIdentifier)")
        #expect(plist["AssociatedBundleIdentifiers"] as? [String] == [HelperConstants.appIdentifier])
        #expect(constraint == ["team-identifier": HelperConstants.teamIdentifier, "signing-identifier": HelperConstants.helperIdentifier])
        // Nothing that would keep it running, start it at boot or run a different program.
        #expect(Set(plist.keys) == ["Label", "BundleProgram", "MachServices", "AssociatedBundleIdentifiers", "SpawnConstraint"])
    }
}
