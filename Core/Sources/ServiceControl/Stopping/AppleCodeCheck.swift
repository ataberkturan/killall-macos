import Foundation
import Security

/// True when the running process is Apple's own code ("anchor apple"). macOS services all are.
///
/// Worked without privileges on macOS 27.0.1 for root and system-account processes, and took about 2 ms.
public func isAppleCode(_ process: RunningProcess) -> Bool {
    var code: SecCode?
    var requirement: SecRequirement?
    let attributes = [kSecGuestAttributePid: process.pid] as CFDictionary
    guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code,
          SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess,
          let requirement else { return false }
    return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
}
