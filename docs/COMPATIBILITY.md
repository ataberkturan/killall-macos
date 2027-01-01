# Compatibility

What happened when each service was restarted through the app. One row per try.
"Result" is what the app showed. "Came back" is the seconds until a new instance ran, or "no".
The steps are in Task 12 of [the backend plan](superpowers/plans/2026-12-29-backend.md).

Rows marked "backend" ran the app's restart code from a small test program, not from the menu.

| Service | macOS | Runs as | Result | Came back | Signal that ended it | Notes |
|---|---|---|---|---|---|---|
| Notification Center (`NotificationCenter`) | 27.0.1 (26A434) | user | Restarted (backend) | under 1 | SIGTERM | December 29, 2026. New PID, still running 5 s later. |
| Audio (`coreaudiod`) | 27.0.1 (26A434) | `_coreaudiod` | Restarted | under 1 | not recorded | December 29, 2026. From the menu, through the helper. New PID, still running 8 s later. |
| Audio (`coreaudiod`) | 27.0.1 (26A434) | `_coreaudiod` | Restarted | under 1 | not recorded | January 1, 2027. The published 0.1, installed with Homebrew. From the menu, through the helper. New PID, still running 9 s later. |
| Messages (`imagent`), before the fix below | 26.6.2 (25G83) | user | Messages Couldn't Be Restarted | no | not recorded | December 29, 2026. Commit `623d805`, ad hoc, on a virtual machine without an Apple Account. Failed in every recorded try and once stayed away for more than 30 minutes; its row then said Not Running and couldn't be chosen. Opening the Messages app started it. |
| Messages (`imagent`), after the fix | 27.0.1 (26A434) | user | Starts When Needed (backend) | not by itself | SIGTERM, exit status 0 | December 30, 2026. Gone after 0.2 s, result after 3.6 s. It stayed away for at least 1 min 40 s although the Messages app was open in the background, and started within a second when the app was brought to the front. |

### Services that launchd brings back only after an unclean exit

`imagent` has `KeepAlive` with `SuccessfulExit` false: launchd starts it again unless it exited with 0. It answers `SIGTERM`
with `exit(0)`, so launchd waits until something needs it. The app took the setting for a promise without a condition and
reported a failure. Since December 30, 2026 it reads the exit status, and shows "Messages Starts When Needed" when Messages
exited cleanly and stays away. Tried once with the real `imagent` on 27.0.1, from a small test program; **not yet from the
menu, and not on macOS 26**. Whether a new message starts `imagent` while the Messages app is closed or in the background is
not known.

These catalog services have the same setting. How they answer `SIGTERM` was read on 27.0.1 (26A434), December 30, 2026, from
their programs and the process table, without stopping any. "26.6.2" is what the test run above saw.

| Service | On `SIGTERM` | 26.6.2 | If it stays away, the app shows |
|---|---|---|---|
| Finder, Control Center, Menu Bar Extras, Wallpaper | dies of the signal | came back | a failure |
| Siri, Spotlight | dies of the signal (Spotlight wasn't running; read from its program only) | Spotlight came back, Siri wasn't running | a failure |
| Dock | exits with 1, except at logout | came back | a failure |
| Window Manager | exits with 0 | came back | Starts When Needed |
| Messages | exits with 0 | stayed away | Starts When Needed |
| iMessage & FaceTime ID | handles it; status not determined | came back | depends on the status |
| Bluetooth, Location, Media Controls | exits cleanly | not tried, they need the helper | a failure, because the kernel doesn't tell the app how a system service ended |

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
| Hint for a Messages service that stays stopped | 27.0.1 (26A434) | December 30, 2026. Works from the menu and with Restart All. After the checkmark an alert says "Open Messages to start it."; Return and Esc close it. The row then says Not Running with the same hint, and Return leaves the menu open. Row looked at in dark mode only; the alert's texts read from its window. |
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

Rows marked Apple Development used a Debug build. The published 0.1 was approved and restarted Audio on 27.0.1 on January 1, 2027.

| Check | macOS | Signing | Result |
|---|---|---|---|
| Registering and approving | 27.0.1 (26A434) | Apple Development | December 29, 2026. Works without notarization. An administrator allowed it in System Settings and launchd started the helper as root. |
| A client with an ad hoc signature | 27.0.1 (26A434) | Apple Development | December 29, 2026. Rejected. The system log names the code signing requirement as the reason. |
| Exit when idle | 27.0.1 (26A434) | Apple Development | December 29, 2026. The helper exited 11 s after its last use, with status 0. |
| Registering again after an earlier approval | 27.0.1 (26A434) | Apple Development | December 29, 2026. macOS kept the approval and turned the helper on at once, but the app still opened System Settings. Turning the switch off there makes macOS quit the app. |
| Notarizing 0.1 | 27.0.1 (26A434) | Developer ID | December 30, 2026. Apple accepted the build of `5428610` without issues. A copy marked as downloaded passes `spctl` as "Notarized Developer ID". |
| Asking for the approval | 26.6.2 (25G83) | Developer ID | December 30, 2026. Opened from Finder. Not Now closes the onboarding, and choosing Audio brings the approval page back. KillAll is listed under Login Items & Extensions › App Background Activity. The run stopped before the switch was turned on. |
| The published 0.1 over an approved development build | 27.0.1 (26A434) | Developer ID | January 1, 2027. Failed: "The part of KillAll that restarts system services didn't respond." macOS kept the old approval and with it the rule that the helper is signed for development (validation category 3), so it refused the one signed with Developer ID (category 6) as a "Launch Constraint Violation". Registering anew didn't change the rule. |
| The published 0.1 without an earlier record | 27.0.1 (26A434) | Developer ID | January 1, 2027. After macOS had dropped the record, approving made a new one for category 6. The helper started and restarted Audio. |

Before installing a release on a Mac that has approved a development build, make macOS drop its record: delete the app, open
Login Items & Extensions, and wait until launchd no longer has the helper's job. That took about ten seconds.

## Updates

Version 0.1, build 25, was published on January 1, 2027. It is the only one. The update from
GitHub was tried with a test version, 0.0.1, that was never published. "Scratch copy" means a copy of the project
outside the repository, with its own bundle identifier. Its menu was driven by queued `NSEvent`s. Restarts, Open at Login
and, except in the "Whole update" rows, bringing the app forward were stand-ins. Where the focus goes afterwards was never
checked.

For the "Whole update" rows two versions of the scratch copy were archived and exported like a release, signed with
Developer ID but not notarized. The feed was signed with a throwaway key and came from a server on the same Mac. Code in
the copy pressed the buttons in Sparkle's windows. The helper was not registered.

| Check | macOS | Result |
|---|---|---|
| Menu item, with a stand-in updater | 27.0.1 (26A434) | December 30, 2026. Scratch copy, ad hoc. Between Open at Login and About; the title changes to Update to 0.2… and back. A change while the menu is open leaves the highlight where it was. Down, Up, Return and Esc work past it. An item that can't update is disabled and skipped. Accessibility role, title and label read inside the app. Light and dark looked at in images drawn from the menu. |
| Install during a restart, with a stand-in updater | 27.0.1 (26A434) | December 30, 2026. Scratch copy. An installation chosen while the confirmation is open waits for the answer, also for Cancel, and after Restart for the result. |
| The quit of an update that was already released | 27.0.1 (26A434) | December 30, 2026. Scratch copy, the quit event sent from another process as Sparkle does. During a restart, a Restart All, a confirmation or a failure alert the app stays until that is over, then quits by itself. A success has no alert, so it quits as soon as the checkmark appears. With nothing going on it quits at once. |
| Quitting during a restart without an update | 27.0.1 (26A434) | December 30, 2026. Scratch copy. The app quits at once, also when an installation is still waiting. While a confirmation is open macOS refuses the quit, as before. |
| Daily check with Sparkle 2.11.2 | 27.0.1 (26A434) | December 30, 2026. Scratch copy without the key and the signature settings, its feed answered inside the app. A found version is reported without a window, and the next check is scheduled a day later. A withdrawn version is cleared; a feed that can't be loaded keeps it. |
| Update window from the menu item's method | 27.0.1 (26A434) | December 30, 2026. Same setup, the method called directly. Opens with the newest version. Later keeps it, Skip clears it, and the next daily check doesn't report the skipped version. |
| Asking while Sparkle is busy | 27.0.1 (26A434) | December 30, 2026. Same setup. A request during a daily check, or while the next one is scheduled, waits and then opens one window, or one error alert if the feed fails. |
| Whole update | 27.0.1 (26A434) | December 30, 2026. The daily check found 0.0.2 without a window. Install Update, then Install and Relaunch, replaced the app, and the new version started by itself. |
| Whole update, Install during a restart | 27.0.1 (26A434) | December 30, 2026. A stand-in restart of 4 s finished first, then the app updated and relaunched. |
| Whole update, a restart begun after the install was released | 27.0.1 (26A434) | December 30, 2026. The installer's quit was held for the 4 s of the restart. Then the app quit by itself, updated and relaunched. |
| Whole update, one changed byte in the zip, or changed notes in the feed | 27.0.1 (26A434) | December 30, 2026. Both refused as improperly signed, and the old version stayed. The daily check of the changed feed showed nothing. |
| Whole update, no newer version, and no connection | 27.0.1 (26A434) | December 30, 2026. The daily check showed nothing. Asking said that the newest version is installed, or named the error. |
| Archive and export | 27.0.1 (26A434) | December 30, 2026. All 7 programs in the exported app, on both architectures, are signed with the team's Developer ID, hardened runtime and a timestamp. Not notarized or launched. |
| Ad hoc Release build | 27.0.1 (26A434) | December 30, 2026. With the hardened runtime it quits at launch, because macOS refuses to load Sparkle. With `ENABLE_HARDENED_RUNTIME=NO` it launches. |
| Release 0.1, build 25 | 27.0.1 (26A434) | January 1, 2027. Made by `Scripts/release.sh`: notarized with Sparkle in it, the zip and the appcast signed with the real key. The notarized copy ran for 8 s with Sparkle loaded; its menu wasn't opened. |
| Downloads of 0.1 | 27.0.1 (26A434) | January 1, 2027. The `latest` address returns the signed `appcast.xml`, and the zip is the one that was built. |
| Installing 0.1 with Homebrew | 27.0.1 (26A434) | January 1, 2027. Installed from the tap into a scratch folder, accepted as "Notarized Developer ID". |
| Update from GitHub, 0.0.1 to the published 0.1 | 27.0.1 (26A434) | January 1, 2027. 0.0.1 was notarized and signed with Developer ID. Its daily check found 0.1 without opening a window, and the menu said Update to 0.1…. Install Update, then Install and Relaunch, put the published 0.1 in its place, and it opened by itself. Open at Login stayed on. Done twice. |
| **A system service after that update** | 27.0.1 (26A434) | January 1, 2027. No new approval. The helper of 0.0.1 restarted Audio, then the update, then the helper of 0.1 restarted Audio. macOS kept the same record throughout. Approved first with 0.1, and 0.0.1 was then copied over it. |

Not tried before 0.1 was published, and still open before 0.2:

- With an update from GitHub: Later keeps it and Skip clears it.
- With a real restart: whether the success checkmark is seen before the relaunch.
- A copy opened from Downloads says it has to be moved.
- A second logged-in user whose old copy meets the new helper.
- The update window stays open while an install waits.
- The new menu item with a real keyboard, a real pointer and VoiceOver, and focus going back when the update window closes.
