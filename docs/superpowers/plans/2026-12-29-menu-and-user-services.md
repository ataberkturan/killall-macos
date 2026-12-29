# Menu and User Services Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A menu bar app that finds a macOS service by name or problem and restarts it, for every catalog service that belongs to the current user.

**Architecture:** A local Swift package, `Core`, holds everything that doesn't need AppKit: catalog, search, menu state, process lookup and restarting. A thin AppKit app draws the menu from `Core`'s state. System calls sit behind protocols, so tests never touch a real process.

**Tech Stack:** Swift 6, AppKit, Swift Testing, libproc, ServiceManagement, Xcode 27.2. No third-party dependencies.

**Spec:** [the design](../specs/2026-12-29-app-design-and-icon-design.md) for everything a person sees, drawn in [docs/design/screens.html](../../design/screens.html), and [docs/PRD.md](../../PRD.md), with service texts in [docs/SERVICES.md](../../SERVICES.md) and rules in [AGENTS.md](../../../AGENTS.md)

## Scope

The PRD has three parts that can each ship and be tested alone. This is the first.

1. **This plan:** the menu, search and user services. Root services, including Audio and Bluetooth in Favorites, appear but are disabled.
2. **Next plan:** the privileged helper, root services and Other Services. It depends on the result of Task 1.
3. **Last plan:** signing, notarization and release. The app icon already exists and is wired in here (Task 6).

**Progress, December 29, 2026:** the interface was built first, on sample data, at the owner's request.
Done: Task 5, Task 6 and the interface of Task 7, plus the approval, locked and Other Services rows.
Not started: Tasks 1, 3, 4 and 8, the search engine and launchd data of Task 2, and Open at Login's
registration. `App/Services/PreviewRestartService.swift` stood in for all of them. [The backend plan](2026-12-29-backend.md)
replaced those tasks and deleted it.

The code has since moved to the MV layers in [AGENTS.md](../../../AGENTS.md). Where this plan differs,
the code wins: `MenuModel` is split into `MenuState` (screen, selection) and `RestartStore`
(availability, restarts in flight, confirmations), and Tasks 2, 3, 4 and 7 implement the `RestartService` protocol.

## Global Constraints

- Deployment target macOS 26.0. Swift 6 language mode with complete concurrency checking.
- AppKit only: no SwiftUI import, `NSHostingView` or `MenuBarExtra`. No private API.
- `LSUIElement` is true. No Dock icon and no main window.
- Never restart, shut down or log out of the Mac, and never suggest it.
- Never signal `WindowServer`, `loginwindow`, `launchd`, `watchdogd`, `logd`, `opendirectoryd` or `securityd`.
- Match processes by full executable path, never by name.
- Don't use `launchctl kickstart -k`. `kickstart` without `-k` is allowed to start a stopped service.
- No `NSVisualEffectView`, custom menu background, hard-coded colors or `UIDesignRequiresCompatibility`.
- UI text, code and comments are in English. User-facing strings go through `String(localized:)`.
- Say "restarted", never "fixed", after a restart.
- The board in `docs/design/screens.html` fixes layout, order, text and states. Never copy its hex colors, glass or symbol artwork into code; use system colors and SF Symbols.
- **Ask the user before restarting any real service on their Mac.**
- Approval of this plan covers its commits on `docs/prd-and-agents` or a branch made from it. It does not cover pushing.

## Review Focus

1. The service quits between opening the menu and choosing it: no error, shown as "Starts When Needed" (Task 4).
2. Several processes share one path, or belong to another logged-in user: every instance of the current user is signalled and no one else's (Tasks 3, 4).
3. Return is pressed twice, or a service is chosen again while restarting: the second request is ignored (Task 4).
4. A very long paste, emoji or only filler words in search: no crash or hang, and "No Results" when nothing matches (Task 2).
5. An always-running service doesn't come back: the app starts it, and explains the failure if that doesn't work either (Task 4).
6. The menu is opened again while a restart is still running: that row reads "Restarting…", not "Not Running", and can't be chosen again (Tasks 5, 7).

## File Structure

```
Core/Package.swift                              library RestartCore + tests
Core/Sources/RestartCore/Models/                 Service, Catalog, RestartResult
Core/Sources/RestartCore/Enums/                  ServiceCategory, RiskLevel, Availability, RowState, RestartOutcome
Core/Sources/RestartCore/Resources/Catalog.json generated, checked in
Core/Sources/RestartCore/Services/TextMatching.swift folding, tokens, stems, typos
Core/Sources/RestartCore/Services/ServiceSearch.swift ranking
Core/Sources/RestartCore/Services/ProcessLookup.swift protocol + libproc version
Core/Sources/RestartCore/Services/ServiceRestarter.swift signal, wait, verify
Core/Sources/RestartCore/Services/RestartService.swift protocol the store uses
Core/Sources/RestartCore/DataStore/RestartStore.swift  app state and restart rules
Core/Sources/RestartCore/Views/Menu/MenuState.swift    what the menu shows and what is selected
Core/Tests/RestartCoreTests/*Tests.swift        one file per source file
Scripts/make-catalog.py                         SERVICES.md + launchd plists -> Catalog.json
KillallMac.xcodeproj                            app target, links Core
App/main.swift, AppDelegate.swift               launch
App/Views/StatusItem/                           status item, menu, wiring
App/Views/Menu/                                 search row, content view, rows, tiles, category style
App/DesignSystem/                               ChoiceView, IconView, menu label
App/Resources/AppIcon.icon                      Icon Composer document (exists, generated)
App/Resources/Assets.xcassets/MenuBarIcon.imageset menu bar template glyph (SVG)
Scripts/make-icon.py                            draws the icon document and the menu bar glyph (exists)
App/Views/Alerts/RestartAlerts.swift            confirmation and failure alerts
docs/COMPATIBILITY.md                           what happened when each service was tried
```

---

### Task 1: Confirm the restart method on this Mac

No code depends on this, but the next plan does. Do it first because it is the largest risk.

**Files:** Create `docs/COMPATIBILITY.md`

**Interfaces:** Produces the table later tasks fill in: `Service | macOS | Signal | Came back | Seconds | Notes`.

- [ ] **Step 1: Ask the user** for permission to restart Notification Center (banners disappear briefly) and Core Audio (sound stops briefly). Stop here without a yes.
- [ ] **Step 2: Restart Notification Center** as the user.

Record the PID from `pgrep -x -u $(id -u) NotificationCenter`, run `kill -TERM <pid>`, then run `pgrep` again.
Expected: a new PID within 5 seconds.

- [ ] **Step 3: Have the user restart Core Audio** in their own terminal, because it needs their password: `sudo kill -TERM $(pgrep -x coreaudiod)`. Compare `pgrep -x coreaudiod` before and after.
Expected: a new PID. "Operation not permitted" means root services need a different approach. Record it and tell the user before the next plan is written.

- [ ] **Step 4: Record both results and commit** (`docs: record first restart results`).

### Task 2: Catalog and search

**Files:**
- Create: `Core/Package.swift`, `Service.swift`, `Catalog.swift`, `Catalog.json`, `TextMatching.swift`, `ServiceSearch.swift`, `Scripts/make-catalog.py`
- Test: `CatalogTests.swift`, `ServiceSearchTests.swift`

**Interfaces — Produces:**

```swift
public enum RiskLevel: String, Codable, Sendable { case safe, disruptive, locked }
public enum Relaunch: String, Codable, Sendable { case always, onDemand }
public enum ServiceCategory: String, Codable, CaseIterable, Sendable  // raw values are the 16 SERVICES.md headings, in order
public struct Service: Codable, Hashable, Identifiable, Sendable {
    public let id: String            // process name, e.g. "coreaudiod"
    public let name, summary: String
    public let problems: [String]
    public let category: ServiceCategory
    public let paths: [String]       // full executable paths
    public let label: String         // launchd label
    public let relaunch: Relaunch
    public let risk: RiskLevel
    public let interruption: String? // required when risk is .disruptive
}
public struct Catalog: Sendable {
    public let services: [Service]
    public static let favorites = ["NotificationCenter", "coreaudiod", "bluetoothd", "Dock"]
    public static func bundled() throws -> Catalog
    public func service(id: String) -> Service?
    public func services(in: ServiceCategory) -> [Service]
}
public struct ServiceSearch: Sendable {
    public init(_ services: [Service])
    public func results(for query: String) -> [Service]   // at most 8
}
```

Catalog decisions:

- `make-catalog.py` reads names, summaries and problems from `docs/SERVICES.md`, and paths, labels and `KeepAlive` from `/System/Library/LaunchAgents` and `LaunchDaemons`. It fails if a service has no path. Some plists have no `Label`; skip them.
- `usbmuxd` has no plist there. Use `/Library/Apple/System/Library/PrivateFrameworks/MobileDevice.framework/Versions/A/Resources/usbmuxd` and label `com.apple.usbmuxd`.
- `softwareupdated` has two paths. Keep both.
- The type is `ServiceCategory` because the Objective-C runtime already exports a `Category`.
- `relaunch` is `.always` when `KeepAlive` is `true` or a dictionary with `SuccessfulExit: false`. Everything else is `.onDemand`.
- Risk is `.safe` except for these, whose `interruption` text is exact:

| Services | Interruption |
|---|---|
| Finder | Finder windows will close and file copies in progress will stop. |
| pboard | The item you last copied will be lost. |
| sharingd, wifip2pd | AirDrop transfers in progress will stop. |
| replayd | Screen recording and sharing in progress will stop. |
| callservicesd | Calls in progress may end. |
| ContinuityCaptureAgent, appleh13camerad, cameracaptured | Apps using the camera will lose video for a moment. |
| coreaudiod, audiomxd | Sound will stop for a moment. |
| bluetoothd | Bluetooth devices will disconnect for a moment. |
| airportd | Wi-Fi will disconnect for a moment. |
| nesessionmanager | VPN connections will disconnect. |
| AirPlayXPCHelper | AirPlay will disconnect. |
| hidd | The keyboard and mouse will stop responding for a moment. |
| backupd | A backup in progress will stop. |
| softwareupdated | Update downloads in progress will stop. |

- [ ] **Step 1: Write the failing catalog tests**

```swift
@Test func hasEveryDocumentedService() throws {
    let c = try Catalog.bundled()
    #expect(c.services.count == 83)
    #expect(Set(c.services.map(\.id)).count == 83)
    #expect(ServiceCategory.allCases.allSatisfy { !c.services(in: $0).isEmpty })
}
@Test func textsMatchServicesDocument() throws   // parse docs/SERVICES.md via #filePath; name, summary, problems equal
@Test func everyServiceIsUsable() throws {
    for s in try Catalog.bundled().services {
        #expect(!s.paths.isEmpty && s.paths.allSatisfy { $0.hasPrefix("/") })
        #expect((3...6).contains(s.summary.split(separator: " ").count))
        #expect((s.risk == .disruptive) == (s.interruption != nil))
    }
}
@Test func lockedServicesAreNotInCatalog() throws // none of the seven names in Global Constraints
@Test func favoritesExist() throws                // every Catalog.favorites id resolves
```

- [ ] **Step 2: Run** `swift test --package-path Core`. Expected: fails to compile, `Catalog` not found.
- [ ] **Step 3: Implement the types and script, and generate `Catalog.json`** with `python3 Scripts/make-catalog.py`.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Write the failing search tests**

```swift
@Test func everyDocumentedPhraseIsInTopThree() throws // each problem, name and id
@Test(arguments: [
    ("no sound", "coreaudiod"), ("my speakers are not working", "coreaudiod"),
    ("my notifcation wont close", "NotificationCenter"), ("airpods not connecting", "bluetoothd"),
    ("i cant copy and paste", "pboard"), ("wifi keeps disconnecting", "airportd"),
    ("internet is not working", "mDNSResponder"), ("COREAUDIOD", "coreaudiod"),
    ("blúetooth", "bluetoothd"), ("dock", "Dock")])
func findsServiceFirst(query: String, id: String) throws
@Test func dropsWeakMatches() throws // "no sound" contains neither "airportd" nor "mDNSResponder"
@Test(arguments: ["", "   ", "xyzzy", "🔇", "?!"]) func findsNothing(query: String) throws
@Test func fillerOnlyQueryDoesNotCrash() throws // "is the my"
@Test(.timeLimit(.minutes(1))) func longPasteIsFast() throws // 100,000 characters return in under 0.1 s
```

- [ ] **Step 6: Run them.** Expected: FAIL.
- [ ] **Step 7: Implement `ServiceSearch`** with the rules proven in the prototype:

  - Use only the first 100 characters. Fold case and diacritics with `en_US`, delete apostrophes, turn "wi-fi" into "wifi", then split on non-alphanumerics.
  - Drop filler words: my the a an is are i it to in on of and for me im its does do has have when with am be been. If nothing is left, keep them all.
  - Stem by removing the first matching suffix of ing, ed, es, s when 3 or more letters remain and the word doesn't end in "ss".
  - Word match quality: equal 1; prefix of 2 or more letters 0.85; one edit or one swapped pair, with both words at least 4 letters, 0.7.
  - Word weight: `log((services + 1) / documentFrequency) + 0.1`, with a frequency of 2 for unknown words.
  - `coverage(field)` is matched weight divided by total query weight. A service needs coverage of at least 0.45 over all its text.
  - Score = coverage of all text + best single problem + 0.6 × name and id + 0.3 × summary.
  - Add 2.5 when a problem equals the query. Add one of: 5 if the name or id equals it, 3 if the name starts with it, 2 if the name contains it or the id starts with it.
  - Drop results under 40% of the top score. Ties keep catalog order.

- [ ] **Step 8: Run all tests.** Expected: PASS.
- [ ] **Step 9: Commit** (`feat: add service catalog and search`).

### Task 3: Process lookup

**Files:** Create `ProcessLookup.swift`. Test `ProcessLookupTests.swift`.

**Interfaces — Produces:**

```swift
public struct RunningProcess: Hashable, Sendable { public let pid: pid_t; public let path: String; public let uid: uid_t }
public protocol ProcessLookup: Sendable {
    func all() -> [RunningProcess]
    func process(pid: pid_t) -> RunningProcess?
}
public struct SystemProcessLookup: ProcessLookup { public init() }
public enum Availability: Equatable, Sendable { case ready, needsHelper, notRunning, missing }
public func availability(of: Service, in: [RunningProcess], uid: uid_t,
                         fileExists: (String) -> Bool) -> Availability
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func findsItself() // process(pid: getpid()) has our uid and an absolute path
@Test func readsProcessesOfOtherUsers() // all() contains a process with uid 0
@Test func ignoresSimulatorCopies() // path "/Library/Developer/CoreSimulator/…/usr/libexec/sharingd" only -> .notRunning
@Test func ownProcessIsReady()      // our uid -> .ready
@Test func rootProcessNeedsHelper() // uid 0 -> .needsHelper
@Test func anotherUsersCopyDoesNotCount() // uid 502 only, we are 501 -> .notRunning
@Test func ownCopyWinsOverRootCopy() // both present -> .ready
@Test func serviceWithNoFileIsMissing()        // fileExists false for every path, no process -> .missing
@Test func oneExistingPathIsEnough()           // softwareupdated: one of two paths exists -> .notRunning
@Test func runningProcessWinsOverMissingFile() // process at the path but fileExists false -> .ready
```

System accounts have a uid below 500. A process owned by one of those needs the helper; one owned by another person is ignored. `.missing` means no process matched and no file exists at any of the service's paths; the app passes `FileManager.default.fileExists(atPath:)`.

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement** with `proc_listallpids`, `proc_pidpath` and `proc_pidinfo(PROC_PIDT_SHORTBSDINFO)`. Don't use `PROC_PIDTBSDINFO`: on this Mac it failed for 222 processes of other users, and the short version failed for none.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Commit** (`feat: find service processes by path`).

### Task 4: Restarting

**Files:** Create `ServiceRestarter.swift`. Test `ServiceRestarterTests.swift`.

**Interfaces — Consumes:** `Service`, `ProcessLookup`. **Produces:**

```swift
public enum RestartResult: Equatable, Sendable {
    case restarted, startsWhenNeeded, alreadyInProgress, needsHelper, notAllowed
    case failed(RestartFailure)
}
public enum RestartFailure: Equatable, Sendable { case permissionDenied, didNotStop, didNotReturn }
public protocol SignalSender: Sendable { func send(_ signal: Int32, to pid: pid_t) -> Int32 }  // 0 or errno
public protocol ServiceStarter: Sendable { func start(label: String) async -> Bool }
public actor ServiceRestarter {
    public init(lookup: any ProcessLookup, signals: any SignalSender, starter: any ServiceStarter,
                clock: any Clock<Duration>, uid: uid_t)
    public func restart(_ service: Service) async -> RestartResult
}
public struct SystemSignalSender: SignalSender { public init() }
public struct LaunchctlStarter: ServiceStarter { public init() }
```

Behavior, in order:

1. `.locked` risk returns `.notAllowed`. A service already in progress returns `.alreadyInProgress`.
2. Take the current user's processes at the service's paths. If there are none: `.needsHelper` when a system account owns one, otherwise `.startsWhenNeeded`.
3. For each, look the PID up again and skip it if the path or uid changed. Send `SIGTERM`. `ESRCH` counts as stopped, `EPERM` returns `.failed(.permissionDenied)`.
4. Poll every 100 ms. After 3 seconds send `SIGKILL` to survivors, after the same recheck. If one still runs 2 seconds later, return `.failed(.didNotStop)`.
5. A new PID at the same path is `.restarted`. `.onDemand` services wait 1 second for it, then return `.startsWhenNeeded`.
6. `.always` services wait 5 seconds, then call `starter.start` once and wait 5 more. Still missing is `.failed(.didNotReturn)`.

- [ ] **Step 1: Write the failing tests** with a fake process table, a recording signal sender and a test clock that advances itself.

```swift
@Test func alwaysRunningServiceReturnsWithNewPID()     // .restarted, signals == [TERM]
@Test func onDemandServiceMayStayStopped()             // .startsWhenNeeded, starter not called
@Test func stubbornProcessIsKilledAfterThreeSeconds()  // signals == [TERM, KILL]
@Test func unkillableProcessFails()                    // .failed(.didNotStop)
@Test func permissionDenied()                          // EPERM -> .failed(.permissionDenied)
@Test func reusedPIDIsNeverSignalled()                 // path changes on recheck -> no signals
@Test func serviceThatAlreadyQuitIsNotAnError()        // no process -> .startsWhenNeeded
@Test func everyInstanceOfThisUserIsSignalled()        // two of ours and one of uid 502 -> two signals
@Test func rootServiceNeedsHelper()                    // no signals
@Test func lockedServiceIsRefused()                    // .notAllowed, no signals
@Test func secondRequestIsIgnoredWhileRestarting()     // .alreadyInProgress, one TERM
@Test func missingServiceIsStartedOnce()               // starter called once -> .restarted
@Test func serviceThatNeverReturnsFails()              // .failed(.didNotReturn)
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement `ServiceRestarter`.** `LaunchctlStarter` runs `/bin/launchctl` through `Process` with the arguments `kickstart` and `gui/<uid>/<label>`, without a shell and without `-k`.
- [ ] **Step 4: Run the tests.** Expected: PASS in under a few seconds, because the clock is fake.
- [ ] **Step 5: Commit** (`feat: restart services and verify the result`).

### Task 5: Menu state

**Files:** Create `MenuModel.swift`. Test `MenuModelTests.swift`.

**Interfaces — Consumes:** `Catalog`, `ServiceSearch`, `Availability`. **Produces:**

```swift
public enum MenuChoice: Hashable, Sendable { case service(Service), category(ServiceCategory), restartAll(ServiceCategory), back }
public enum RowState: Equatable, Sendable { case ready, restarting, needsHelper, notRunning, missing }
public enum MenuScreen: Equatable, Sendable { case home, category(ServiceCategory), results(String) }
public enum MenuMove: Sendable { case up, down, left, right }
public struct MenuModel: Sendable {
    public static let tileColumns = 4
    public init(catalog: Catalog, search: ServiceSearch)
    public private(set) var screen: MenuScreen
    public private(set) var choices: [MenuChoice]   // in drawing order
    public private(set) var selection: Int?
    public var availability: [String: Availability] // by service id; an absent id means .notRunning
    public var restarting: Set<String>              // service ids with a restart in flight
    public mutating func reset()
    public mutating func setQuery(_ text: String)
    public mutating func open(_ category: ServiceCategory)
    public mutating func goBack()                   // from a category to home
    public mutating func select(_ index: Int?)
    public mutating func move(_ move: MenuMove)
    public mutating func escape() -> Bool           // true when the menu should close
    public func isEnabled(_ choice: MenuChoice) -> Bool
    public func rowState(of service: Service) -> RowState
    public func restartAllTargets(in: ServiceCategory) -> [Service]
}
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func homeShowsFavoritesThenCategories()    // 4 services, 16 categories, no selection
@Test func typingShowsResultsAndSelectsFirst()   // "no sound" -> selection 0 is coreaudiod
@Test func blankQueryReturnsHome()               // "   "
@Test func openingCategoryListsItsServices()     // .back first, services, .restartAll last; selection 1, the first service
@Test func backReturnsHome()                     // activating .back gives .home; isEnabled(.back) is true
@Test func escapeClearsQueryThenCloses()         // false, then true
@Test func escapeLeavesCategory()                // false and .home
@Test func arrowsMoveByRowInTiles()              // down from tile 0 selects tile 4; up from tile 0 selects the last favorite
@Test func arrowsStopAtTheEnds()
@Test func disabledServicesCanBeSelectedButNotActivated() // isEnabled false for .needsHelper, .notRunning, .missing and restarting
@Test func rowStateFollowsPrecedence()           // missing, then restarting, then needsHelper, then notRunning, else ready
@Test func restartingRowIsNotReportedAsNotRunning() // id in restarting and availability .notRunning -> .restarting
@Test func restartAllCoversOnlyReadySafeServices()        // Interface excludes Finder
@Test func restartAllIsDisabledWithoutTargets()
@Test func noResultsHasNoSelection()
```

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement `MenuModel`.** Left and right only act on tiles. In a category, `escape()` and `goBack()` both return home; the view calls `goBack()` when `.back` is activated. Restart All targets are the category's services whose `rowState` is `.ready` and whose risk is `.safe`.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Commit** (`feat: add menu state and keyboard navigation`).

### Task 6: The app and its menu

**Files:** Create `KillallMac.xcodeproj`, everything in `App/`, except `RestartAlerts.swift`. Modify `AGENTS.md` (commands).

**Interfaces — Consumes:** `MenuModel`, `Catalog`, `ServiceSearch`, `SystemProcessLookup`. **Produces:**

```swift
@MainActor final class StatusItemController: NSObject, NSMenuDelegate, NSSearchFieldDelegate {
    init(catalog: Catalog)
    var onActivate: (MenuChoice) -> Void   // services and restartAll; categories are handled inside
}
```

Project: one app target, `KillallMac`, with a file-system-synchronized `App` group, linked to the local package `Core`. Bundle ID `com.ataberkturan.killall-macos`, sandbox off, hardened runtime on, local ad hoc signing, shared scheme.

Layout, from the approved prototype ([menu](../../images/menu.png), [search](../../images/search.png)):

- The menu holds two `NSMenuItem.view`s, search and content, then a separator, Open at Login, About and Quit. It is 400 points wide.
- Search: standard large `NSSearchField`, 14-point system font, no focus ring, placeholder "Search or Describe a Problem", 10-point side margins.
- Service row: 50 points high, 32-point rounded icon, 14-point semibold name, 12-point secondary summary, process name as the tooltip. Selected rows use `selectedContentBackgroundColor`, `alternateSelectedControlTextColor` text, a 12-point radius and an `arrow.clockwise` symbol.
- Category tile: four columns, 70 points high, 8-point gaps, 30-point icon, 11-point medium name, 14-point radius, `quaternarySystemFill`, or `secondarySystemFill` when selected.
- Headers are "Favorites" and "Categories". An empty search shows "No Results", centered, in secondary text.
- In a category the header is a button, `MenuChoice.back`: `chevron.left` and the category's full name ("Audio & Media"), in the header's font. Clicking it goes home.
- Restart All is a service-style row after a separator: gray `arrow.clockwise` icon, name "Restart All", subtitle "Restarts N safe services in this category" ("Restarts 1 safe service in this category" for one). With no targets it is disabled and reads "No safe services to restart".
- Rows by `RowState`. Dimmed means the name in `disabledControlTextColor` and the icon view at reduced alpha:

| `RowState` | Dimmed | Subtitle | Trailing edge |
|---|---|---|---|
| `.ready` | no | the summary | nothing; `arrow.clockwise` when selected |
| `.restarting` | yes | the summary | "Restarting…" |
| `.notRunning` | yes | the summary | "Not Running" |
| `.needsHelper` | yes | "Not available yet" | `lock.fill` |
| `.missing` | yes | "Not available on this Mac" | nothing |

- Trailing labels are 12-point secondary text. A selected row that isn't `.ready` keeps its label or lock and shows no restart symbol.
- The footer items are standard `NSMenuItem`s: Open at Login, About killall-macos, Quit killall-macos (⌘Q).
- Resolve layer colors again when the appearance changes.

| Category | Tile name | Symbol | System color |
|---|---|---|---|
| Interface | Interface | macwindow | blue |
| Notifications & Widgets | Notifications | bell.badge.fill | red |
| Audio & Media | Audio | speaker.wave.2.fill | pink |
| Bluetooth & Devices | Bluetooth | headphones | blue |
| Network | Network | wifi | cyan |
| AirDrop & Continuity | AirDrop | dot.radiowaves.left.and.right | teal |
| Camera & Display | Camera | camera.fill | gray |
| Spotlight | Spotlight | magnifyingglass | gray |
| iCloud & Accounts | iCloud | icloud.fill | cyan |
| Photos | Photos | photo.fill | orange |
| Messages & Calls | Messages | message.fill | green |
| Keyboard, Clipboard & Fonts | Keyboard | keyboard.fill | gray |
| Siri & Intelligence | Siri | sparkles | purple |
| Caches & Previews | Previews | eye.fill | indigo |
| Location, Calendar & Home | Location | location.fill | blue |
| Backup & Updates | Backup | clock.arrow.circlepath | green |

- [ ] **Step 1: Create the project** and an empty `LSUIElement` app with the status item (the `MenuBarIcon` asset, template, 18 points, accessibility label "Restart Services"). Add `docs/design/icon/menu-bar.svg` to `App/Assets.xcassets` as `MenuBarIcon`, rendered as a template image with vector data preserved. `App/AppIcon.icon` is already in the `App` group; set the target's app icon name to `AppIcon`.
Run: `xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build build`. Expected: `BUILD SUCCEEDED`. Add `build/` to `.gitignore`.
- [ ] **Step 2: Build the search row and content view** from `MenuModel.choices`. Give the field focus in `viewDidMoveToWindow`, using `RunLoop.main.perform(inModes: [.eventTracking, .default])`; the prototype showed this works while the menu tracks.
- [ ] **Step 3: Connect the keyboard** through `control(_:textView:doCommandBy:)`: arrows to `move`, Return to the selected choice, Esc to `escape()`. Clicking a category opens it in place. `onActivate` closes the menu first.
- [ ] **Step 4: Load availability off the main actor** in `menuWillOpen`. The menu opens immediately and rows update when it arrives; a full scan took about 36 ms on this Mac.
- [ ] **Step 5: Add accessibility:** rows and tiles are buttons with the full service or category name as the label, the summary as help, an enabled state and a press action. Moving the selection posts `.selectedChildrenChanged` and announces the selected name.
- [ ] **Step 6: Run the app and compare it with the board** (`docs/design/screens.html`: Home, Search results, Inside a category, No results, Row and tile states). Expected: same layout, order and text; typing works right after opening; the search text is empty each time.
- [ ] **Step 6b: Make the menu bar glyph readable.** Look at it in the real menu bar at 1x and 2x, in light and dark, next to Apple's status items. Adjust the `GLYPH` line in `Scripts/make-icon.py` (fewer or larger teeth, a heavier ring), rerun it and copy the SVG into the asset. If it still reads worse than its neighbors, use the SF Symbol `arrow.clockwise` instead and record that in the design document's Open section.
- [ ] **Step 7: Add the working build, test and run commands to `AGENTS.md` and commit** (`feat: add menu bar app with search`).

### Task 7: Restart from the menu

**Files:** Create `App/RestartAlerts.swift`. Modify `StatusItemController.swift`, `AppDelegate.swift`.

**Interfaces — Consumes:** `ServiceRestarter.restart(_:)`, `StatusItemController.onActivate`.

- [ ] **Step 1: Confirm disruptive services.** `NSAlert` with the title "Restart \(name)?", the service's `interruption` as text, and buttons Restart and Cancel. After the first Restart, remember the service ID in `UserDefaults` under `confirmedServices` and don't ask again.
- [ ] **Step 2: Show progress.** When a restart is requested, insert the service id into `MenuModel.restarting` and remove it when the result arrives. While the set isn't empty, the status item's image fades between full and half opacity (held at half with Reduce Motion) and its tooltip is "Restarting \(name)", or "Restarting N Services" for Restart All. With overlapping restarts the icon leaves this state only when the last one ends, then shows the last result.
- [ ] **Step 2b: Show the result** in the status item for 1.5 seconds: `checkmark.circle` for `.restarted` and `.startsWhenNeeded`, with "\(name) Restarted" or "\(name) Starts When Needed" as the tooltip and a VoiceOver announcement. Return to the idle glyph afterwards. `.alreadyInProgress` changes nothing.
- [ ] **Step 3: Show failures** in an alert titled "\(name) Couldn't Be Restarted", with one of:
  - `.permissionDenied`: "macOS didn't allow this service to be restarted."
  - `.didNotStop`: "The service is still running and didn't respond to the request."
  - `.didNotReturn`: "The service stopped but hasn't started again. macOS may start it when it's needed."
- [ ] **Step 4: Restart All** runs `restartAllTargets(in:)` one after another and shows one result. `.startsWhenNeeded` counts as restarted. All succeeded: the checkmark with the tooltip "N Services Restarted". Exactly one failed: the single-service alert from Step 3, with its reason. Two or more failed: an alert titled "N Services Couldn't Be Restarted" listing the failed names one per line, then a blank line and "The other N services in \(category) restarted." ("The other service in \(category) restarted." for one; no last sentence for none).
- [ ] **Step 5: Add Open at Login** with `SMAppService.mainApp`, its checkmark read from `status` whenever the menu opens. If registering throws, show the error and leave the item unchecked. About uses the standard about panel, brought to the front.
- [ ] **Step 6: Build, then check with the user's permission:** Notification Center restarts from one click, and reopening the menu at once shows its row as "Restarting…"; "notification stuck" and Return restarts it too; Finder asks first, and Cancel does nothing.
- [ ] **Step 7: Commit** (`feat: restart services from the menu`).

### Task 8: Try every user service and finish

**Files:** Modify `docs/COMPATIBILITY.md`, `docs/SERVICES.md`, `Catalog.json`, `README.md`.

- [ ] **Step 1: Ask the user for a time** when their work is saved, and show them the full list with interruptions. Skip anything they decline.
- [ ] **Step 2: Restart each user service through the app**, one at a time, and record the result. Stop at once if the session is affected, move that service to the locked list, and tell the user.
- [ ] **Step 3: Correct the catalog** where a service, relaunch type or description turned out wrong. Regenerate it and rerun `swift test --package-path Core`. Expected: PASS.
- [ ] **Step 4: Check Liquid Glass:** light and dark mode, light and dark wallpapers, each system Liquid Glass look, Reduce Transparency, Increase Contrast and Reduce Motion. Descriptions must stay readable. Compare light mode with the board's Light mode frames. Save light and dark screenshots to `docs/images/`.
- [ ] **Step 5: Check input:** the whole menu with a real keyboard, including typing right after opening, and with VoiceOver.
- [ ] **Step 6: Write the README** (what it does, macOS 26 or later, how to build, that root services come next) **and commit** (`docs: record service compatibility`).
