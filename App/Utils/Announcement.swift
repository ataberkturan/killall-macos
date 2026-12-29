import AppKit

/// Has VoiceOver say something that isn't visible as a focus change. Does nothing without VoiceOver.
func announce(_ text: String) {
    NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                         userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
}
