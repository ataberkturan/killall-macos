import Foundation
import Testing
@testable import ServiceControl

/// The team identifier is written in four places: `HelperConstants`, the launchd plist, the Xcode project and the export options.
struct ProjectSigningTests {
    @Test func projectSignsWithTheSameTeam() throws {
        let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let project = try String(contentsOf: repository.appending(path: "KillallMac.xcodeproj/project.pbxproj"), encoding: .utf8)
        #expect(project.contains("DEVELOPMENT_TEAM = \(HelperConstants.teamIdentifier);"))
        #expect(project.contains("PRODUCT_BUNDLE_IDENTIFIER = \"\(HelperConstants.helperIdentifier)\";"))
        #expect(project.contains("PRODUCT_BUNDLE_IDENTIFIER = \"\(HelperConstants.appIdentifier)\";"))
        // The helper must not be debuggable by other processes, and nothing is signed ad hoc by default.
        let configurations = project.split(separator: "\n").filter { $0.contains("isa = XCBuildConfiguration") }
        let helper = configurations.filter { $0.contains("PRODUCT_BUNDLE_IDENTIFIER = \"\(HelperConstants.helperIdentifier)\";") }
        #expect(helper.count == 2)
        #expect(helper.allSatisfy { $0.contains("CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO;") })
        // A release helper accepts only a Developer ID client without `get-task-allow`.
        let releases = configurations.filter { $0.contains("PRODUCT_BUNDLE_IDENTIFIER") && $0.contains("name = Release;") }
        #expect(releases.count == 2)
        #expect(releases.allSatisfy { $0.contains("CODE_SIGN_IDENTITY = \"Developer ID Application\";") })
        #expect(releases.allSatisfy { $0.contains("CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO;") })
        // The handshake compares builds, so app and helper must inherit one version from the project.
        let versions = configurations.filter { $0.contains("CURRENT_PROJECT_VERSION") }
        #expect(versions.count == 2)
        #expect(versions.allSatisfy { !$0.contains("PRODUCT_BUNDLE_IDENTIFIER") })
        #expect(!project.contains("CODE_SIGN_IDENTITY = \"-\""))
        // The export signs the released app again, with the team in its own options.
        let options = try Data(contentsOf: repository.appending(path: "Support/ExportOptions.plist"))
        let export = try PropertyListSerialization.propertyList(from: options, format: nil) as? [String: Any]
        #expect(export?["teamID"] as? String == HelperConstants.teamIdentifier)
    }
}
