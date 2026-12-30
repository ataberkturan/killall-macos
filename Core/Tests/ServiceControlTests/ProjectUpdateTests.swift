import Foundation
import Testing
@testable import ServiceControl

/// The updater's settings are in `Support/Info.plist`, the package that reads them in the Xcode project.
struct ProjectUpdateTests {
    private let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    private func info() throws -> [String: Any] {
        let data = try Data(contentsOf: repository.appending(path: "Support/Info.plist"))
        return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func updaterAcceptsOnlySignedUpdatesAndInstallsNoneByItself() throws {
        let info = try info()
        // The public key has its own test; no other key belongs here.
        #expect(Set(info.keys).subtracting(["SUPublicEDKey"]) == [
            "SUFeedURL", "SUEnableAutomaticChecks", "SUAllowsAutomaticUpdates",
            "SUVerifyUpdateBeforeExtraction", "SURequireSignedFeed", "SURequireFeedBundleIdentifier",
        ])
        #expect(info["SUFeedURL"] as? String
            == "https://github.com/ataberkturan/killall-macos/releases/latest/download/appcast.xml")
        #expect(info["SUEnableAutomaticChecks"] as? Bool == true)
        #expect(info["SUAllowsAutomaticUpdates"] as? Bool == false)
        #expect(info["SUVerifyUpdateBeforeExtraction"] as? Bool == true)
        #expect(info["SURequireSignedFeed"] as? Bool == true)
        #expect(info["SURequireFeedBundleIdentifier"] as? Bool == true)
    }

    @Test func updaterHasThePublicKey() throws {
        let key = try #require(try info()["SUPublicEDKey"] as? String)
        #expect(Data(base64Encoded: key)?.count == 32)
    }

    @Test func onlyTheAppGetsTheUpdater() throws {
        let project = try String(contentsOf: repository.appending(path: "KillallMac.xcodeproj/project.pbxproj"), encoding: .utf8)
        let lines = project.split(separator: "\n")
        let configurations = lines.filter { $0.contains("isa = XCBuildConfiguration") }
        let app = configurations.filter { $0.contains("PRODUCT_BUNDLE_IDENTIFIER = \"\(HelperConstants.appIdentifier)\";") }
        #expect(app.count == 2)
        #expect(app.allSatisfy { $0.contains("INFOPLIST_FILE = Support/Info.plist;") })
        let helper = configurations.filter { $0.contains("PRODUCT_BUNDLE_IDENTIFIER = \"\(HelperConstants.helperIdentifier)\";") }
        #expect(helper.count == 2)
        #expect(helper.allSatisfy { !$0.contains("INFOPLIST_FILE = Support/Info.plist;") })
        // A newer Sparkle is taken only on purpose.
        let package = try #require(lines.first { $0.contains("isa = XCRemoteSwiftPackageReference") })
        #expect(package.contains("kind = exactVersion;"))
        #expect(package.contains("version = 2.11.2;"))
        // The helper runs as root and takes no part in updates. A target names its packages by id.
        let product = try #require(lines.first { $0.contains("productName = Sparkle;") }?
            .split(whereSeparator: \.isWhitespace).first)
        let helperTarget = try #require(lines.first { $0.contains("/* KillAllHelper */ = {isa = PBXNativeTarget;") })
        #expect(!helperTarget.contains("Sparkle"))
        #expect(!helperTarget.contains(product))
        // Loading Sparkle must not cost the app its library validation.
        #expect(!project.contains("disable-library-validation"))
    }
}
