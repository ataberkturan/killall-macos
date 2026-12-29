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

## Helper

Run with a Debug build signed with Apple Development, not notarized. A Release build with Developer ID is still to be tried.

| Check | macOS | Signing | Result |
|---|---|---|---|
| Registering and approving | 27.0.1 (26A434) | Apple Development | December 29, 2026. Works without notarization. An administrator allowed it in System Settings and launchd started the helper as root. |
| A client with an ad hoc signature | 27.0.1 (26A434) | Apple Development | December 29, 2026. Rejected. The system log names the code signing requirement as the reason. |
| Exit when idle | 27.0.1 (26A434) | Apple Development | December 29, 2026. The helper exited 11 s after its last use, with status 0. |
| Registering again after an earlier approval | 27.0.1 (26A434) | Apple Development | December 29, 2026. macOS kept the approval and turned the helper on at once, but the app still opened System Settings. Turning the switch off there makes macOS quit the app. |
