# Onboarding Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A first-launch window that says what KillAll is for, shows how to use it, asks for every approval the app needs, and shows whether each one is in place.

**Architecture:** Which page is shown, and what the approval step is doing, is a value type in `RestartCore` (`OnboardingState`, next to `MenuState`) and is unit tested without AppKit. `RestartStore` gains a cheap read of the helper's status and a three-way Open at Login status. The rule "register, then open System Settings only if still needed" moves from `HelperClient` into `SystemRestartService`, where a fake helper can test it. The window is plain AppKit in `App/Views/Onboarding`; `AppDelegate` creates its controller and hands it the store.

**Tech stack:** Swift 6, AppKit, Swift Testing, ServiceManagement, Xcode 27.2. No new dependency.

**Spec:** [the onboarding design](../specs/2026-12-29-onboarding-design.md). Where this plan differs (copy, the Ready page's status line, the points under "Decisions"), this plan wins, and Task 8 brings the spec in line.

**Status:** Tasks 1 to 8 are built. "Hand checks with the owner" are open.

Written on December 29, 2026 on macOS 27.0.1 (26A434). Nothing was built, run or registered while planning.

## Global constraints

- Everything in [AGENTS.md](../../../AGENTS.md). In particular: AppKit only, no SwiftUI; `LSUIElement` stays true; standard controls, system colors and fonts; no `NSVisualEffectView` or custom window background; no force unwraps.
- The menu works the whole time. Nothing here adds a click to the restart path, and nobody has to finish onboarding before restarting something.
- No text promises that a restart fixes a problem, and none suggests restarting the Mac.
- The page 2 picture never restarts anything and takes no clicks or keys.
- Unit tests use no real helper, no `SMAppService`, no signals and no `UserDefaults.standard`.
- While building and checking: **do not** register the helper, flip switches in System Settings or restart a real service without asking the owner first. Those steps are in "Hand checks with the owner".
- All new text goes through `String(localized:)` and names the app with `appName`.
- No commits unless the owner asks.

## Permission audit

Read from the code, the build settings and Apple's documentation. The app has no entitlements file, is not sandboxed (`ENABLE_APP_SANDBOX = NO`), uses the hardened runtime with no exceptions, and its generated Info.plist has no usage description key.

| Permission or approval | Needed | Evidence | Where onboarding asks | How status is read | Denied or revoked later |
|---|---|---|---|---|---|
| **Background item: the helper daemon** (System Settings, Login Items & Extensions; an administrator turns on the KillAll switch) | Yes, for root services only | `HelperClient`: `SMAppService.daemon(plistName:)`. SDK header: a daemon "will not be bootstrapped until an admin approves" it | Page 3 | `SMAppService.daemon.status` → `HelperStatus`, about once a second while page 3 is open, and on every scan | Rows read "Needs one-time approval". Choosing one opens page 3 again. Turning the switch off makes macOS quit the app (seen on 27.0.1), so page 3 survives a relaunch |
| **Open at Login** (`SMAppService.mainApp`) | Optional | `SystemLoginItem` | Ready page, a checkbox, off by default | `SMAppService.mainApp.status` → new `LoginItemStatus` | Checkbox and menu item show off. If macOS reports `requiresApproval`, turning it on explains that it is switched off in System Settings and offers to open them. Today that state is collapsed to "off" and the failure alert shows a raw system error |
| Accessibility | No | No `AXIsProcessTrusted`, event tap or `CGEvent` in `App`, `Helper` or `Core/Sources`. Posting VoiceOver announcements needs no permission | Not asked | | |
| Automation (Apple Events) | No | No `NSAppleScript`, no Apple Events. `openSystemSettingsLoginItems()` and `NSRunningApplication.activate(from:)` send none | Not asked | | |
| Full Disk Access | No | The app and the helper read only `/System/Library/Launch*`, `/Library/Apple/System/Library/Launch*` and the process table (`proc_listallpids`, `proc_pidpath`, `sysctl`). None of it is protected by TCC | Not asked | | |
| Notifications | No | No `UserNotifications`. The PRD forbids them: Notification Center may be the service being restarted | Not asked | | |
| Input Monitoring, Screen Recording, Bluetooth, Local Network, App Management, Developer Tools | No | None of the frameworks or calls is used. Restarting `bluetoothd` is a signal, not a Bluetooth API | Not asked | | |

Two things macOS does by itself, which are not requests of ours: it posts its own notification when the helper or the login item is registered, and it asks the administrator to authenticate when the switch is turned on. Step 3 on page 3 covers the second.

**Result:** the app needs one approval and offers one optional setting. Both are in the onboarding, both show their state there, and no other permission is requested because none is used.

## Decisions

Each resolves a gap between the spec and the code.

1. **Registration that doesn't take.** If the status is still "not registered" after `register()` (missing plist, bad signature, the app running from a read-only or translocated path), System Settings would open with no KillAll in it. System Settings is opened only when the status is `requiresApproval`. Otherwise page 3 shows a failure line.
2. **Where the "don't open Settings when already enabled" rule lives.** `HelperClient` can't be unit tested. `PrivilegedHelper.requestApproval()` is split into `register()` and `openSettings()`, and `SystemRestartService.requestHelperApproval()` holds the sequence.
3. **Polling.** Starts when page 3 appears, not when the button is clicked, so a relaunch into page 3 notices a switch that was turned on in the meantime. It stops when the page or the window goes away. It calls `RestartStore.refreshHelperStatus()`, which reads only the helper and runs a full `refresh()` only when the status changed, because row availability depends on it.
4. **Approval arrives while System Settings is in front.** The page changes, the window is not reordered and the app is not activated. So that the person still sees it worked, the menu bar icon shows its checkmark with "System Services Allowed", which also announces it to VoiceOver.
5. **Focus.** `RestartAlerts.bringForward()` and `giveFocusBack()` move to an `NSApplication` extension that alerts and the window share. The window comes forward on first launch, on resume, and when a system service is chosen. Closing it gives the focus back to the app used before, as alerts do.
6. **Window lifetime.** One `NSWindow`, `isReleasedWhenClosed = false`, owned by a controller that `AppDelegate` keeps. `[.titled, .closable]` only: a minimized window of an app without a Dock icon is hard to find again. The app has no main menu, so the window handles ⌘W and Esc itself. ⌘Q is not handled.
7. **Existing users.** No record, but the helper is enabled or Open at Login is on: this is not a first launch. Onboarding is recorded as finished and nothing opens. This also keeps a login launch from putting a window in front.
8. **What is remembered.** One `UserDefaults` string, `onboardingProgress`, read and written by `SavedOnboardingProgress`: `notStarted` on pages 1 and 2 (quitting there shows page 1 again), `awaitingApproval` on page 3, `finished` on Ready and when the person closes the window (`windowShouldClose`; `windowWillClose` also runs when the app quits). An unknown value reads as `notStarted`.
9. **Revoked after finishing.** Onboarding does not reopen by itself. The rows say "Needs one-time approval", and choosing one opens page 3.
10. **Ad hoc build.** Page 2 leads to Ready, and Ready says plainly that this copy restarts only the person's own services. Choosing a system service keeps today's alert and never opens the window.
11. **Alerts.** One `RestartAlerts`, created by `AppDelegate`, shared by the menu and the window. Alerts are app-modal, so one shown while the window is open sits in front of it. "Allow Restarting System Services?" is deleted: page 3 replaces it.
12. **Service chosen while the window is already open.** The window goes to page 3 (or Ready if enabled) and comes forward.
13. **After Ready, from the menu.** The service is not restarted automatically: a restart long after the click would surprise. Ready says to choose it again.
14. **`requiresApproval` for Open at Login.** Kept as its own state instead of "off", see the table above.

## Final copy

The owner asked for short texts and the look of Apple's own welcome windows. This table replaces the spec's copy; the
strings are in `OnboardingPageView+Content.swift`.

| Page | Text |
|---|---|
| **1 Purpose** (app icon) | **Welcome to KillAll** · Restart what’s stuck, not your Mac. · Rows: **When Something Stops Working** Sound, Bluetooth and notifications run on macOS services that can get stuck. **Restart Just That Service** It’s quick, and it often helps. **Keep Your Apps Open** No need to quit your other apps or log out. · `Continue` |
| **2 Usage** (picture of the menu) | **Describe the Problem** · Click KillAll in the menu bar, type what’s wrong and choose a service to restart it. · `Continue` `Back` |
| **3 Approval** (three service icons) | **Allow System Services** · To restart services like Audio, Bluetooth and Wi-Fi, KillAll needs an administrator’s approval once. · 1 Open System Settings 2 Turn on KillAll 3 Confirm if macOS asks for a password · Dock, Finder and Notification Center work without it. · `Open System Settings` `Not Now` |
| 3, waiting | Waiting for approval… (replaces the line about Dock) |
| 3, failed | Couldn’t add KillAll. Move it to Applications and try again. |
| **Ready** (app icon) | **KillAll Is Ready** · Find it in the menu bar when something gets stuck. · System services are allowed · ☐ Open at login · `Done` |
| Ready, after a service was chosen | Subtitle instead: Choose the service again to restart it. |
| Ready, ad hoc build | Status instead: This copy can’t restart system services. |
| Menu bar icon, on approval | System Services Allowed |
| Open at Login alert, `requiresApproval` | **Open at Login Is Turned Off in System Settings** · Turn on KillAll under Login Items & Extensions, then try again. · `Open System Settings` `Cancel` |

**Layout, as prototyped:** 520 by 580 points on every page, transparent title bar with only the close button, picture,
30-point bold title, one sentence, rows, then two extra-large capsule buttons with the standard
`.glass` bezel, the main one tinted. The main button never moves. The prototype code is gone.
Page 3 has no Back button: `canGoBack` is true on page 2 only.

**The list's name (spec's open question 1): not settled, so the copy doesn't name it.** The pane is "Login Items & Extensions" on both versions. For the list, Apple's Mac User Guide says "App Background Activity" for macOS 26 and for macOS 27, but the pane's own string table on this Mac (27.0.1, `LoginItems.appex`, `Localizable.loctable`) has "Background App Activity" and no "App Background Activity". The two sources disagree and the pane was not opened to look. `openSystemSettingsLoginItems()` opens the right pane, so the name isn't needed.

## Files

```
Core/Sources/RestartCore/Enums/LoginItemStatus.swift           new   enabled, disabled, requiresApproval; LoginItemError
Core/Sources/RestartCore/Enums/OnboardingPage.swift            new   OnboardingPage, OnboardingProgress, OnboardingEntry, ApprovalRequest
Core/Sources/RestartCore/Views/Onboarding/OnboardingState.swift new  which page, and why; no AppKit
Core/Sources/RestartCore/Services/PrivilegedHelper.swift       edit  register() + openSettings() replace requestApproval()
Core/Sources/RestartCore/Services/RestartService.swift         edit  + helperStatus()
Core/Sources/RestartCore/Services/SystemRestartService.swift   edit  the approval sequence
Core/Sources/RestartCore/Services/LoginItemService.swift       edit  status() replaces isEnabled(); + openSettings()
Core/Sources/RestartCore/DataStore/RestartStore.swift          edit  refreshHelperStatus(), loginItem, openLoginItemSettings()
Core/Tests/RestartCoreTests/OnboardingStateTests.swift         new
Core/Tests/RestartCoreTests/{RestartStore,SystemRestartService,ThisMac}Tests.swift  edit  new tests; doubles follow the protocols

App/Utils/NSApplication+Focus.swift                            new   bringForward(), giveFocusBack()
App/Services/HelperClient.swift, SystemLoginItem.swift         edit  follow the protocols
App/Views/Alerts/RestartAlerts.swift                           edit  uses the focus helpers; approval alert removed; login item alert
App/Views/Onboarding/OnboardingWindowController.swift          new   window, state, persistence, polling, focus
App/Views/Onboarding/OnboardingPageView.swift                  new   draws one page from a description: picture, title, texts, steps, status, checkbox, buttons
App/Views/Onboarding/OnboardingPageView+Content.swift          new   the copy above, per page and state
App/Views/Onboarding/MenuPreviewView.swift                     new   page 2's picture and its one animation
App/Views/StatusItem/StatusItemController.swift (+Restarting)  edit  takes the shared alerts; onApprovalNeeded
App/AppDelegate.swift                                          edit  creates and wires the controller
AGENTS.md, docs/PRD.md, docs/COMPATIBILITY.md, the spec        edit  Task 8
```

`App/` is a synchronized folder group, so new files need no project edit.

## Tasks

Run `swift test --package-path Core` after each Core task, and the `xcodebuild` line from AGENTS.md after each App task. Both must pass before the next task.

### Task 1: The approval sequence, testable

**Files:** `PrivilegedHelper.swift`, `RestartService.swift`, `SystemRestartService.swift`, `HelperClient.swift`, the three test files' doubles.

```swift
public protocol PrivilegedHelper: Sendable {
    func status() async -> HelperStatus
    /// Registers the launch daemon. Fails silently while the approval is missing; `status()` says the rest.
    func register() async
    /// Opens System Settings where an administrator allows the helper.
    func openSettings() async
    func stop(label: String) async -> HelperReply?
}
// RestartService gains:
func helperStatus() async -> HelperStatus
```

`SystemRestartService.requestHelperApproval()`: read the status; `unsupportedBuild` or `enabled` → return; `notRegistered` → `register()` and read again; open settings only if the status is now `requiresApproval`.

- [ ] Tests first, in `SystemRestartServiceTests`, with a new recording double (`ScriptedHelper`: an actor with a list of statuses to answer in turn, and counters for `register` and `openSettings`):
  - `approvalRegistersAndOpensSettings`: statuses `notRegistered`, then `requiresApproval` → 1 registration, 1 opening.
  - `rememberedApprovalDoesNotOpenSettings`: `notRegistered`, then `enabled` → 1 registration, 0 openings.
  - `waitingHelperIsNotRegisteredAgain`: `requiresApproval` → 0 registrations, 1 opening.
  - `enabledHelperIsLeftAlone`, `unsupportedBuildIsLeftAlone`: 0 and 0.
  - `failedRegistrationDoesNotOpenSettings`: `notRegistered` twice → 1 registration, 0 openings.
  - `helperStatusComesFromTheHelper`.
- [ ] Implement. Update `FakeHelper`, `NoHelper`, `StubService`, `SequenceService`.
- [ ] `HelperClient`: rename the private `register()` to `registerDaemon()`, add the two protocol methods (each guarded by `isSupportedBuild`), delete `requestApproval()`.

### Task 2: Store: helper status alone, and Open at Login in three states

**Files:** `LoginItemStatus.swift`, `LoginItemService.swift`, `RestartStore.swift`, `SystemLoginItem.swift`, `RestartAlerts.swift`, `StatusItemController.swift`, `RestartStoreTests.swift`.

```swift
public enum LoginItemStatus: Equatable, Sendable { case enabled, disabled, requiresApproval }
public enum LoginItemError: Error, Equatable { case requiresApproval }
public protocol LoginItemService: Sendable {
    func status() async -> LoginItemStatus
    func setEnabled(_ isEnabled: Bool) async throws
    func openSettings() async
}
// RestartStore
public private(set) var loginItem: LoginItemStatus = .disabled
public var opensAtLogin: Bool { loginItem == .enabled }
public func refreshHelperStatus() async
public func openLoginItemSettings() async
```

`setOpensAtLogin(true)` throws `LoginItemError.requiresApproval` whenever the status afterwards is `requiresApproval`, whether or not `setEnabled` threw. `SystemLoginItem.status()` maps `.enabled`, `.requiresApproval`, and everything else to `.disabled`.

- [ ] Tests first, in `RestartStoreTests`:
  - `helperStatusIsReadWithoutAScan`: a status that didn't change costs 0 scans.
  - `aChangedHelperStatusScansAgain`: the stub's helper goes `requiresApproval` → `enabled`; `store.helper == .enabled` and the scan counter went up by 1.
  - `openAtLoginThatNeedsApprovalIsOffAndSaysWhy`: the stub answers `requiresApproval` after `setEnabled(true)` → `LoginItemError.requiresApproval` is thrown and `opensAtLogin` is false.
  - the two existing Open at Login tests still pass with the new stub.
- [ ] Implement. `RestartAlerts.showLoginItemFailure` returns `Bool` (true: open System Settings) and shows the copy above for `LoginItemError.requiresApproval`; the menu's toggle calls `store.openLoginItemSettings()` on true.

### Task 3: `OnboardingState`

**Files:** `OnboardingPage.swift`, `OnboardingState.swift`, `OnboardingStateTests.swift`.

```swift
public enum OnboardingPage: Equatable, Sendable { case purpose, usage, approval, ready }
public enum OnboardingProgress: String, Sendable {
    case notStarted, awaitingApproval, finished
    public init(stored: String?)            // nil or unknown → .notStarted
}
public enum OnboardingEntry: Equatable, Sendable { case firstLaunch, resumed, serviceChosen }
public enum ApprovalRequest: Equatable, Sendable { case notAsked, waiting, failed }

public struct OnboardingState: Equatable, Sendable {
    public private(set) var page: OnboardingPage
    public private(set) var request: ApprovalRequest
    public private(set) var entry: OnboardingEntry
    /// Nil: show nothing, and record onboarding as finished.
    public static func atLaunch(progress: OnboardingProgress, helper: HelperStatus, loginItem: LoginItemStatus) -> OnboardingState?
    /// A service that needs the helper was chosen. Nil for a build that can't use the helper: the alert says so.
    public static func forChosenService(helper: HelperStatus) -> OnboardingState?
    public var canGoBack: Bool { get }
    /// What to remember while this page is on screen.
    public var progress: OnboardingProgress { get }
    public mutating func advance(helper: HelperStatus)
    public mutating func goBack()
    /// Both return true when this call moved the page to Ready.
    @discardableResult public mutating func requestEnded(helper: HelperStatus) -> Bool
    @discardableResult public mutating func helperChanged(to helper: HelperStatus) -> Bool
}
```

- [ ] Tests first (parameterize where the table is the test):
  - `firstLaunchStartsAtThePurpose`; `pagesGoInOrder` (purpose → usage → approval, helper `notRegistered`).
  - `approvalIsSkippedWhenNotNeeded(helper: .enabled, .unsupportedBuild)`: usage → ready.
  - `backGoesOnePageAndStopsAtTheFirst`; `canGoBack` is true on usage only.
  - `finishedNeverOpensAgain`: `atLaunch(.finished, …)` is nil for every helper status.
  - `anExistingInstallIsNotOnboarded`: `.notStarted` with helper `.enabled`, or with login item `.enabled` → nil.
  - `resumesAtTheApproval`: `.awaitingApproval` with `notRegistered` → approval, `.notAsked`; with `requiresApproval` → approval, `.waiting`; with `.enabled` or `.unsupportedBuild` → ready. Entry is `.resumed`.
  - `aChosenServiceOpensTheApproval`: `notRegistered`/`requiresApproval` → approval; `.enabled` → ready; `.unsupportedBuild` → nil.
  - `requestEndedFollowsTheStatus`: `requiresApproval` → `.waiting`, false; `notRegistered` → `.failed`, false; `enabled` → ready, true.
  - `approvalArrivingMovesToReady`: `helperChanged(to: .enabled)` on approval → ready, true; on any other page → unchanged, false; a non-enabled status on approval → unchanged, false.
  - `progressFollowsThePage`: purpose, usage → `.notStarted`; approval → `.awaitingApproval`; ready → `.finished`.
  - `storedProgressSurvivesNonsense`: `OnboardingProgress(stored: nil)` and `(stored: "x")` are `.notStarted`; a raw value round-trips.
- [ ] Implement.

### Task 4: Focus helpers and one shared `RestartAlerts`

**Files:** `NSApplication+Focus.swift`, `RestartAlerts.swift`, `StatusItemController.swift`, `AppDelegate.swift`.

- [ ] Move the bodies and their comments, unchanged, to `extension NSApplication { func bringForward(); func giveFocusBack() }`. `RestartAlerts` and `bringAlertForward` call them.
- [ ] `StatusItemController.init(store:menuState:alerts:)`; `AppDelegate` creates the `RestartAlerts`.
- [ ] No behavior change. Build, then repeat the two alert rows of `docs/COMPATIBILITY.md` (Return and Esc with another app in front; clicking the menu bar icon while an alert is open) with a stand-in backend or a safe user service the owner agrees to.

### Task 5: The window and its pages

**Files:** `OnboardingWindowController.swift`, `OnboardingPageView.swift`, `OnboardingPageView+Content.swift`.

```swift
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    var onApproved: () -> Void = {}
    init(store: RestartStore, alerts: RestartAlerts, catalog: Catalog, defaults: UserDefaults = .standard)
    func showAtLaunch()                 // after the first refresh
    /// False when the build can't use the helper, so the caller shows its alert.
    func showApproval() -> Bool
}
```

- [ ] Window: `[.titled, .closable]`, fixed size and transparent title bar as in the prototype, centered, `isReleasedWhenClosed = false`. A small `NSWindow` subclass closes on ⌘W (`performKeyEquivalent`) and Esc (`cancelOperation`).
- [ ] `OnboardingPageView`: built in the prototype; add the failed and ad hoc states from the copy table.
- [ ] The controller holds the `OnboardingState`, redraws on every change, and writes `state.progress` to `defaults` under `onboardingProgress` on every change. `windowWillClose` writes `.finished`, stops polling and calls `NSApp.giveFocusBack()`.
- [ ] Buttons: Continue → `advance(helper: store.helper)`; Back → `goBack()`; Not Now and Done → close; Open System Settings → disabled while `await store.requestHelperApproval()` runs, then `requestEnded(helper: store.helper)`.
- [ ] Polling: a task that lives while the page is `.approval`: `await store.refreshHelperStatus()`, `helperChanged(to: store.helper)`, sleep one second. Cancelled on page change and on close. When either call returns true, call `onApproved()`; do not activate the app or reorder the window.
- [ ] Ready: the checkbox and the status line follow `store.loginItem` and `store.helper` through `Observations`, as `StatusItemController.observeStore` does. The checkbox calls `store.setOpensAtLogin`; on failure it shows `alerts.showLoginItemFailure` and the observation puts it back.
- [ ] Showing: `makeKeyAndOrderFront`, then `NSApp.bringForward()`. `showApproval()` on an open window moves it to the approval page (or Ready) and brings it forward.
- [ ] Accessibility: on each page change post `.layoutChanged` for the window with the title label in `.uiElements`, and make the default button the window's `initialFirstResponder` (Return already presses it, so no focus ring is shown). Text labels stay accessibility elements here, unlike menu labels.

### Task 6: Wire it in

**Files:** `AppDelegate.swift`, `StatusItemController.swift`, `StatusItemController+Restarting.swift`, `RestartAlerts.swift`.

- [ ] `AppDelegate` keeps the controller. After the first `await store.refresh()`: `onboarding.showAtLaunch()`. The `--unregister-helper` path is untouched.
- [ ] `StatusItemController.onApprovalNeeded: () -> Bool`. `askForApproval(_:)` becomes: `if !onApprovalNeeded() { await alerts.showUnsupportedBuild(service) }`. Delete `RestartAlerts.askForApproval`.
- [ ] `onboarding.onApproved = { statusItem.icon.showDone(String(localized: "System Services Allowed")) }`.
- [ ] Check by reading the code that no path from the window reaches `store.restart`.

### Task 7: Page 2's picture

**Files:** `MenuPreviewView.swift`.

- [ ] The menu bar glyph (`NSImage(resource: .menuBarIcon)`, template) above a standard `NSSearchField` that is neither editable nor selectable and refuses first responder, above two `ServiceRow`s, Audio and System Sounds from the catalog, in state `.ready` (built in the prototype). The name and description come from the catalog, never from a second copy of the text.
- [ ] `hitTest` returns nil for the whole view and `setAccessibilityHidden(true)` hides it and its children (the row is a button otherwise).
- [ ] Animation: "no sound" one letter at a time, then the row fades in. Plays once per window. With `accessibilityDisplayShouldReduceMotion`, and on every later visit to the page, the finished picture is shown at once.
- [ ] If the row or the field looks wrong outside a menu (selection colors, glass), fall back to the category's `IconView` plus two labels. Say which was used.

### Task 8: Documents

- [ ] `AGENTS.md`, "Menu bar only": no Dock icon and no main window; the one exception is the onboarding window. Under "UI: AppKit only": the approval is asked for in the onboarding window, not in an alert.
- [ ] `docs/PRD.md`: the same exception in Goals; a short Onboarding section (what the three pages are for, that the menu works throughout, that closing counts as finishing); "Permissions" says the app asks during onboarding and again when a root service is chosen without the approval, and lists the audit's result in two sentences.
- [ ] The spec: status "built"; replace its copy with the final copy; close open question 1 with the finding above; point to this plan for the decisions.
- [ ] `docs/COMPATIBILITY.md`: an "Onboarding" table with one row per hand check below, filled in only with what was really tried, with macOS version and signing.

## Verification

Before calling it done, by the implementer, without touching the helper or any service:

- [ ] `swift test --package-path Core` passes, including every test named above.
- [ ] Both builds succeed: the team-signed `xcodebuild` line, and the ad hoc one with `CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`.
- [ ] `grep -rn "import SwiftUI\|NSHostingView\|NSVisualEffectView" App` finds nothing.
- [ ] Ad hoc build, after `defaults delete com.ataberkturan.killall-macos onboardingProgress`: page 1, 2, then Ready with the "this copy" line; Done; a second launch opens nothing. This build never registers anything.
- [ ] In that build: light and dark, Reduce Motion (page 2 shows the finished picture), Increase Contrast, Reduce Transparency; Return, Esc, ⌘W, and Tab with Keyboard Navigation on; the menu still opens and takes typing while the window is open.

## Hand checks with the owner

These need a team-signed build, an administrator, and changes in System Settings. Ask first, do them together, and record each in `docs/COMPATIBILITY.md`.

- [ ] First launch, all pages, approval, Ready, Done. A second launch opens nothing.
- [ ] The switch is turned on while System Settings is in front: the page changes to Ready, KillAll does not take the focus, and the menu bar icon shows its checkmark. **This also settles whether a running app sees `SMAppService.status` change.** If it doesn't, `HelperClient.status()` creates a fresh `SMAppService.daemon` for each read; try that before anything else.
- [ ] Not Now, then choose Audio in the menu: page 3 opens. After Ready, choosing Audio again restarts it (the owner agrees to the sound cutting out).
- [ ] Turn the switch off while page 3 is open (macOS quits the app), reopen it: page 3 is there.
- [x] Approval remembered from earlier (`--unregister-helper`, then onboarding): Ready without System Settings opening.
- [x] The switch is turned off and on again with System Settings already open: Ready, and the window comes back.
- [ ] The same when macOS 27.0.1 keeps answering `requiresApproval`: after System Settings quits or the window is clicked, `HelperClient.renewRegistration()` has to bring Ready. It didn't happen in the last trial.
- [ ] Open at Login from the Ready checkbox: on, off, and the menu item agrees. Then remove KillAll from the Open at Login list in System Settings and note which status the app reports; if it is `requiresApproval`, check the new alert.
- [ ] VoiceOver: the title is read when a page changes, the picture is skipped, and the approval is announced.
- [ ] macOS 26 as well as 27, if a Mac or VM with 26 is at hand; the menu checks were run on 26.6.2 before.

## Not verified while planning

- ~~That `SMAppService.daemon.status` changes inside a running app when the switch is turned on.~~ Seen on December 30, 2026. The fallback isn't needed.
- That `SMAppService.mainApp` ever reports `requiresApproval`. The header says the status is returned "if the user revokes consent"; which action in System Settings does that for a main-app login item is unknown.
- What the list is called on screen, see "The list's name".
- That posting `.layoutChanged` makes VoiceOver read the title. If it doesn't, use `announce(_:)` with the title.
- That macOS offers Touch ID for this switch. The copy doesn't depend on it.
- That `register()` fails cleanly from a translocated or read-only path. The failure line is written for it; it was not tried.

## Open questions for the owner

1. **A way back to the onboarding.** Closing the window on page 1, even by Esc, ends it for good. Default, as in the spec: no menu item. The approval is still reachable by choosing a system service. The alternative is one more standard menu item, "Welcome to KillAll".
2. **Running from outside Applications.** A first launch from Downloads or a disk image may be translocated by Gatekeeper, and a helper registered from there breaks when the app moves. Default: out of scope here, for the release plan; the failure line on page 3 is the only guard.
3. **⌘Q in the window.** The app has no main menu, so it does nothing. Default: leave it, quitting stays in the menu.
