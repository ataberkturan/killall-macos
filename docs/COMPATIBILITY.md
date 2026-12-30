# Compatibility

What happened when each service was restarted through the app. One row per try.
"Result" is what the app showed. "Came back" is the seconds until a new instance ran, or "no".
The steps are in Task 12 of [the backend plan](superpowers/plans/2026-12-29-backend.md).

Rows marked "backend" ran the app's restart code from a small test program, not from the menu.

| Service | macOS | Runs as | Result | Came back | Signal that ended it | Notes |
|---|---|---|---|---|---|---|
| Notification Center (`NotificationCenter`) | 27.0.1 (26A434) | user | Restarted (backend) | under 1 | SIGTERM | December 29, 2026. New PID, still running 5 s later. |
| Audio (`coreaudiod`) | 27.0.1 (26A434) | `_coreaudiod` | Restarted | under 1 | not recorded | December 29, 2026. From the menu, through the helper. New PID, still running 8 s later. |

## Menu and alerts

Run in the real menu with a stand-in backend that restarts nothing, and with queued `NSEvent`s instead of a real
mouse and keyboard.

| Check | macOS | Result |
|---|---|---|
| Double click on a category tile | 27.0.1 (26A434) | December 29, 2026. The category opens and the second click does nothing. |
| Click, double click and triple click on category tiles, before the fix below | 26.6.2 (25G83) | December 29, 2026. Failed with system mouse events (`CGEvent`) on tiles whose category is short: the same click also reached a row of the new screen, or closed the menu. A single click on Camera asked to restart Brightness & Night Shift. |
| The same mouse-up arriving twice on a category tile | 27.0.1 (26A434) | December 29, 2026. The category opens and nothing else happens, on all 16 tiles. |
| Click, double click and triple click on category tiles, after the fix | 26.6.2 (25G83) | December 29, 2026. All 116 tries with system mouse events (`CGEvent`) opened the category and did nothing else. Not yet tried with a real mouse. |
| Return and Esc in an alert, with another app in front | 27.0.1 (26A434) | December 29, 2026. Both close it, and the other app is in front again. |
| Clicking the menu bar icon while an alert is open | 27.0.1 (26A434) | December 29, 2026. The menu stays shut and the alert comes forward. |
| Redrawing while the menu is open, through `RestartStore.changes(of:)` | 27.0.1 (26A434) | December 30, 2026. Works. A finished scan, a restart beginning and ending, and Open at Login all showed up without closing the menu, and the row chosen with the Down key stayed selected. |
| Category icons in System Settings colors | 27.0.1 (26A434) | December 30, 2026. Looked at in screenshots of the open menu, light and dark. Every symbol is within 0.25 points of the middle of its square. Increase Contrast, Reduce Transparency and macOS 15 not tried. |
| Typing, Down, Return and Esc after the icon change | 27.0.1 (26A434) | December 30, 2026. Works. The keyboard is in the search field when the menu opens, and the home screen is drawn before the first opening. |
| ⌘A and ⌘V in the search field | 27.0.1 (26A434) | December 30, 2026. Works in 3 of 3 runs; before, ⌘A did nothing. ⌘C and ⌘X only checked to reach the text, so that the clipboard stayed as it was. |
| Esc right after typing | 27.0.1 (26A434) | December 30, 2026. VoiceOver would hear only the home screen. Before, it also got "20 results" 0.6 seconds later. Read from the app's announcements, not from VoiceOver. |
| Tooltips of service rows | 27.0.1 (26A434) | December 30, 2026. AppKit's tooltip area is still there after drawing; before, the row removed it. The tooltip itself and the pointer's highlight not yet looked at with a real mouse. |
| Typing right after the menu opens | 27.0.1 (26A434) | December 30, 2026. The keys arrived in 11 of 12 runs of this version. In one, plain keys didn't reach the field while ⌘ keys did. It didn't happen again, and its cause is unknown. |

## Onboarding

Run in the real window and menu controller with a stand-in backend (no real helper, nothing restarted) and queued
`NSEvent`s, on an ad hoc build.

| Check | macOS | Result |
|---|---|---|
| All pages with Return and with clicks, Back, waiting, Ready, Done | 27.0.1 (26A434) | December 29, 2026. Works. Finished onboarding doesn't open again. |
| Approval arrives while another app is in front | 27.0.1 (26A434) | December 29, 2026. The page changes to Ready and the app doesn't take the focus. |
| The app quits on the approval page | 27.0.1 (26A434) | December 29, 2026. The next launch opens the approval page. |
| A service that needs the helper is chosen | 27.0.1 (26A434) | December 29, 2026. The approval page opens in front. |
| Esc and ⌘W | 27.0.1 (26A434) | December 29, 2026. Both close the window, and the other app is in front again. |
| Held Return and a triple click on Continue | 27.0.1 (26A434) | December 29, 2026. Each moves on one page only and nothing is requested. |
| Tab order | 27.0.1 (26A434) | December 29, 2026. Read from the key view loop: every button and the checkbox is in it. Not yet tried with a real keyboard. |
| Ad hoc build | 27.0.1 (26A434) | December 29, 2026. The approval page is skipped and Ready says this copy can't restart system services. |
| Light and dark mode | 27.0.1 (26A434) | December 29, 2026. Looked at in screenshots. |

With the real helper, on a Debug build signed with Apple Development and installed in Applications:

| Check | macOS | Result |
|---|---|---|
| First approval ever | 27.0.1 (26A434) | December 30, 2026. The button opened System Settings. Within about a second of the approval the page changed to Ready, with System Settings still open, so a running app does see the status change. |
| Approval macOS remembered | 27.0.1 (26A434) | December 29 and 30, 2026. Ready at once, and System Settings stays closed. |
| Switch turned off, then on again | 27.0.1 (26A434) | December 30, 2026. Failed twice: macOS took the approval but kept answering `requiresApproval`. The app then registered anew when System Settings quit, but at once, and macOS refused that too: it applies `unregister()` about half a second after the last request, and every further request starts that wait again. With a second between the two steps the helper was back in 6 of 6 runs from a loaded helper (registering at once: 0 of 2). Tried with the switch and System Settings already open: the window came back with Ready. macOS started the helper by itself that time, so **the app's renewal has not yet been needed with the real switch**. |
| Open at Login from the Ready page | 27.0.1 (26A434) | December 30, 2026. macOS registered the login item. It outlives deleting the app, and the next first launch then skips the onboarding, as for anyone who already uses the app. |
| Accessibility of the onboarding | 27.0.1 (26A434) | December 30, 2026. Checked inside the app with a stand-in backend and simulated settings; no system setting was changed. Accessibility tree: only texts and working controls, in reading order. Tab and Shift-Tab go through every control on every page, Space toggles Open at Login, Esc closes. Reduce Motion: no fade and no typing. Increase Contrast, light and dark: texts readable, nothing clipped. |
| Coming back from System Settings | 27.0.1 (26A434) | December 30, 2026. When System Settings quits, the window comes to the front and takes the keyboard; before, it stayed behind the app used last. Run twice with a stand-in approval and once with the real one, where it took about a second. It also returns when System Settings was opened without the app's button (3 runs, no approval). |

macOS drops its record of the approval only while the app is gone from the disk. To test a first launch again: run
`KillAll --unregister-helper` (Debug builds), delete the app, open Login Items & Extensions, wait for "Garbage collection complete" from `backgroundtaskmanagementd`
in the log, and only then install.

Still to be tried: the renewal after a real refused approval, the menu bar checkmark, Open at Login turned off in
System Settings, VoiceOver itself, Tab with a real keyboard, the display settings switched on in System Settings, Reduce Transparency, and macOS 26.

**macOS 15 has not been tried at all.** The app builds for it since December 30, 2026. Still to be tried there: the menu
with mouse and keyboard, the onboarding and its push buttons, the helper's approval, and which catalog services exist.

## Helper

Approved and used only with a Debug build signed with Apple Development. The notarized Release build of 0.1 has not been approved yet, so no service has been restarted with it.

| Check | macOS | Signing | Result |
|---|---|---|---|
| Registering and approving | 27.0.1 (26A434) | Apple Development | December 29, 2026. Works without notarization. An administrator allowed it in System Settings and launchd started the helper as root. |
| A client with an ad hoc signature | 27.0.1 (26A434) | Apple Development | December 29, 2026. Rejected. The system log names the code signing requirement as the reason. |
| Exit when idle | 27.0.1 (26A434) | Apple Development | December 29, 2026. The helper exited 11 s after its last use, with status 0. |
| Registering again after an earlier approval | 27.0.1 (26A434) | Apple Development | December 29, 2026. macOS kept the approval and turned the helper on at once, but the app still opened System Settings. Turning the switch off there makes macOS quit the app. |
| Notarizing 0.1 | 27.0.1 (26A434) | Developer ID | December 30, 2026. Apple accepted the build of `5428610` without issues. A copy marked as downloaded passes `spctl` as "Notarized Developer ID". |
| Asking for the approval | 26.6.2 (25G83) | Developer ID | December 30, 2026. Opened from Finder. Not Now closes the onboarding, and choosing Audio brings the approval page back. KillAll is listed under Login Items & Extensions › App Background Activity. The run stopped before the switch was turned on. |
