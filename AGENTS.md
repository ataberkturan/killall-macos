# AGENTS.md

Native macOS menu bar app that restarts macOS system services (Dock, Notification
Center, Bluetooth, Core Audio and so on) from one place. Product scope lives in
[docs/PRD.md](docs/PRD.md). Read it before adding or changing features.

Status: the backend is real. The app restarts the user's own services itself, and system services through a
privileged helper that an administrator approves once. The helper needs a build signed with the team's
certificate; an ad hoc build runs without it. What has been tried on a real Mac is in
[docs/COMPATIBILITY.md](docs/COMPATIBILITY.md).

```bash
swift test --package-path Core
xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build build
open build/Build/Products/Debug/KillAll.app
```

Without the team's certificate, add `CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=` to the `xcodebuild` command.
An ad hoc Release build also needs `ENABLE_HARDENED_RUNTIME=NO`: with the hardened runtime, macOS refuses to load
Sparkle into it.

`Scripts/make-catalog.py` regenerates `Catalog.json` and the helper's `AllowedSystemJobs.swift` from
`docs/SERVICES.md` and this Mac's launchd property lists, so run it on the newest supported macOS;
`Scripts/make-icon.py` regenerates the app icon and the menu bar glyph.
`Scripts/release.sh` makes the notarized release and signs its appcast. It uploads the app to Apple, so ask before
running it. It publishes nothing; never publish a release without asking.
It also fills in the Homebrew cask from `Support/killall.rb`; the result goes into the tap `ataberkturan/homebrew-tap`.
Build numbers count commits, so never rewrite or shorten `main`'s history after the first release: a lower number is an
update nobody is offered.

## Principles

- **One job.** Get a broken service running again in two clicks. A change that makes
  that path longer is not done.
- **Never restart the Mac.** The app exists so people don't have to. Never reboot, shut down
  or log out, and never offer that as a fix. Services whose restart ends the login session
  (`WindowServer`, `loginwindow`) stay on the locked list.
- **Menu bar only.** `LSUIElement` is true. No Dock icon, no main window. The two exceptions are the onboarding window
  and Sparkle's update window, which opens only after someone chooses the update item in the menu.
- **Native.** Standard AppKit controls, SF Symbols, system colors and fonts. Follow
  the Human Interface Guidelines.
- **Honest results.** Never report a restart as successful without checking it.

## Architecture: MV on AppKit

View, service and store, without view models. The folders follow the `swiftui-mv` skill; its SwiftUI
parts (`@Environment`, `body`, style protocols) don't apply here.

| Layer | Where | Holds |
|---|---|---|
| Models, Enums | `Core/.../Models`, `Enums` | data shapes and shared enums |
| Services | `Core/.../Services` (protocol), `App/Services` | the work: search, scanning, restarting. No app state. `App/Services` holds only what needs ServiceManagement, XPC or Sparkle |
| Updates | `Core/.../Services/UpdateService` (protocol), `App/Services/SparkleUpdater` | finding and installing new versions; only `SparkleUpdater` imports Sparkle. `RestartStore` keeps the found version. Whatever an update must not cut off (what a chosen row starts, a change of the helper's registration or of Open at Login) runs inside its `holdingUpdates`, and until that is over it holds back the installation and the quit an installation causes (`holdsQuit`) |
| Shared with the helper | `Core/.../ServiceControl` | process table, exit statuses, signals, launchd job index, locked list, stop sequence, helper contract. Foundation, Darwin and Security only |
| Helper | `Helper` | the launch daemon: an XPC listener around `HelperRequestHandler` |
| DataStore | `Core/.../DataStore/RestartStore` | app state and the rules that depend on it. `@Observable` |
| Views | `App/Views/<Surface>` | drawing, input, alerts. `Core/.../Views/Menu/MenuState` is the menu's own state, in Core so it can be tested |
| DesignSystem | `App/DesignSystem` | reusable views that know no service, store or category |
| Resources, Utils | `App/Resources`, `App/Utils` | assets; general helpers |

- `AppDelegate` creates the service and the store and passes them to initializers. Views never create a service.
- Views read the store and call its methods; they don't change its state directly.
- Show store changes with Observation, through `RestartStore.changes(of:)`. Group code with `// MARK: - Properties`, `Initialization`, `Methods`.

## UI: AppKit only

- Do not import SwiftUI or use `NSHostingView`, `MenuBarExtra` or SwiftUI scenes.
- The app surface is an `NSStatusItem` with an `NSMenu`. Its content is custom `NSView`s set
  with `NSMenuItem.view`: the search field, large service rows and category tiles.
- The open menu takes arrow keys, Tab, Return and Esc before any view in it. `MenuApplication` passes them
  to `StatusItemController+Keyboard` first. Test keys with queued `NSEvent`s or a real keyboard: calling
  the field's delegate directly skips the menu and hides bugs.
- `MenuApplication` passes clicks along too, so that the second click of a double click never reaches the screen
  the first one opened.
- A click that changes the screen does so after the menu is done with that click, and no row takes a click until the next
  mouse-down. Otherwise the menu shrinks under the pointer and the same click can restart a service. Test clicks with
  the pointer on the target; queued events alone don't show this.
- The onboarding window (`App/Views/Onboarding`) explains the app and asks for the helper's approval, also later when a
  service needs it. Keep its texts to one sentence. It looks like the welcome windows of Apple's apps: standard window,
  `NSButton`s with the `.glass` bezel (push buttons on macOS 15), no glass behind content. It must never stand in the way of the menu.
- An alert is shown only through `RestartAlerts`. It waits for the menu to close, takes the keyboard, and gives the
  focus back afterwards. Sparkle's own update alerts are the exception.
- Custom rows need their own selection, keyboard handling and accessibility role, label and
  press action. Don't call private menu API to highlight items.
- **Search is the core feature.** Typing must work as
  soon as the menu opens, and the arrow keys, Return and Esc must work without the mouse.
  Test any menu change against this.
- People search by describing a problem ("no sound"), not just by name. Every catalog service
  needs a description of about four or five words and a problem list. Keep both in
  [docs/SERVICES.md](docs/SERVICES.md).
- Search matching lives outside AppKit and is unit tested, including case and
  diacritic folding.
- Keep a strong reference to the status item. Its button image is a template image.
- Build menu contents in `NSMenuDelegate`. Never block the main thread while a menu opens.
- Menu titles use title-style capitalization. Add an ellipsis only when more input is needed.
- Unavailable items are disabled, not hidden.
- UI text, code, comments and docs are in English. Keep user-facing strings localizable.

## Liquid Glass

Everything the app shows must be fully compatible with Liquid Glass. Build with the current SDK.

The deployment target is macOS 15, which has no Liquid Glass. Put newer API behind `#available(macOS 26, *)` and give
macOS 15 the standard control it knows. `Observations` needs macOS 26 too: use `RestartStore.changes(of:)`. Before using an
SF Symbol, check that macOS 15 has it, because a missing one is just blank.

- Let standard AppKit components provide the material. Don't add custom backgrounds,
  `NSVisualEffectView`, hard-coded colors or fixed control heights.
- Use `NSGlassEffectView` only when no standard component fits, group several with
  `NSGlassEffectContainerView`, and never put glass on glass.
- Never set `UIDesignRequiresCompatibility`.
- Make the app icon in Icon Composer with separate layers.
- Check changes in light and dark mode, over light and dark wallpapers, and with Reduce
  Transparency, Increase Contrast and Reduce Motion.

## Restarting services

- **Send signals; don't use `launchctl kickstart -k`.** Since macOS 14.4 it is not
  permitted for critical system processes, and Apple recommends `kill` instead
  ([release notes](https://developer.apple.com/documentation/macos-release-notes/macos-14_4-release-notes#Core-Audio), 123028502).
- **Match the full executable path, never just the name.** iOS Simulator runtimes run
  processes with the same names (`geod`, `AccessibilityUIServer`), so `killall <name>`
  can hit the wrong process.
- Re-check the PID's path and owner immediately before signalling, because PIDs are reused.
- Send `SIGTERM` first. Use `SIGKILL` only if the process survives the timeout.
- Few services have `KeepAlive`; most return because something asks for them. A new instance is "restarted",
  none is "starts when needed", and only a kept-alive service that stays away is a failure.
- `KeepAlive` with `SuccessfulExit` false is a promise with a condition: launchd brings the service back unless it exited
  with 0. `imagent` does that on `SIGTERM`, Dock exits with 1. So `ExitWatcher` reads the exit status before the
  result is decided. The kernel gives it only for the user's own processes; an unknown status counts as not clean.
- Processes owned by the current user are signalled by the app. Everything else goes
  through the privileged helper.
- Whoever stops a process doesn't decide the result. The app reads the process table afterwards.
- A service is a process name plus launchd jobs (label and domain). Resolve paths from Apple's property lists
  at run time; never store them. Jobs that share an executable are restarted once.
- A process belongs to a job only when its resolved path is the job's program, its parent is PID 1, its owner
  fits (this user for agents, a UID below 500 for daemons) and it is Apple's code. Check all of it and the
  start time again before every signal.
- Don't run `launchctl` or any other subprocess.
- Never disable, unload or edit an Apple service, and never ask users to turn off SIP.

## Privileged helper

The helper runs as root, so treat every message to it as hostile.

- Register it with `SMAppService.daemon(plistName:)`. Do not use `SMJobBless`,
  `AuthorizationExecuteWithPrivileges`, or `sudo` through AppleScript.
- Both XPC sides enforce a code signing requirement.
- The XPC interface accepts one string, the launchd label of a system job. Never a PID, path,
  signal number or shell command. The helper resolves the label itself and enforces `LockedServices`.
- The helper stops only the labels in `AllowedSystemJobs`, the catalog's system jobs. `Scripts/make-catalog.py`
  writes that file; a test keeps it equal to `Catalog.json`. Never turn it back into a list of what is refused:
  anyone on the Mac can use the helper once an administrator has approved it.
- The helper logs only labels it has looked up, never a client's raw text.
- The team identifier is in `HelperConstants`, `Support/…helper.plist` and the project. Tests keep them equal.
- An ad hoc build never registers the helper and says so. Never relax a signature check to make a build work.
- Never run a shell. Keep the helper small and free of third-party dependencies.

## Swift

- Swift 6 language mode with complete concurrency checking. UI code is `@MainActor`.
- Keep the service catalog, risk rules and process matching free of AppKit so they can
  be unit tested.
- Prefer Apple frameworks. Ask before adding a dependency. The only one is Sparkle, pinned to an exact version and
  linked by the app target only, never by `Core` or the helper.
- No force unwraps or `try!` outside tests.

## Documentation

Look up Apple APIs through the Sosumi MCP server before using them; do not rely on
memory. Check availability against the deployment target. If Sosumi and the SDK disagree,
the SDK's `.swiftinterface` or header wins.

## Skills

| Task | Skill |
|---|---|
| Writing Swift | `write-swift` |
| Reviewing concurrency | `swift-concurrency-pro` |
| Writing tests | `swift-testing-pro` |
| Design review | `apple-design-skill` |
| VoiceOver and keyboard | `appkit-accessibility-auditor` |
| Helper and XPC review | `security-audit` |
| Notarization | `asc-notarization` |

`appkit-interop` and `window-management` assume a SwiftUI app. Use them only as API
reference; the AppKit-only rule above wins.

## Testing and safety

- Unit tests never signal real processes. `FakeSystem` stands in for the process table, the clock and signals.
  Tests about "this Mac" only read. No test calls `SystemSignalSender.send`.
- **Do not restart a real service on the developer's Mac without asking first.** Name the
  service and what it will interrupt. Never signal `WindowServer` or `loginwindow`: both
  end the login session.
- Before calling a UI change done, open the real menu and run the Liquid Glass checks above.
- Record what you verified and on which macOS version.

## Git

- Work on a branch, not `main`. Commit or push only when asked.
- Never commit signing certificates, keys or notarization credentials.
