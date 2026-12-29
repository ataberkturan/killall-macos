# Onboarding design

Date: December 29, 2026. Status: built. The texts, the layout and some decisions changed afterwards:
[the plan](../plans/2026-12-29-onboarding.md) wins where they differ. What was tried is in
[COMPATIBILITY.md](../../COMPATIBILITY.md).

## Why

KillAll lives only in the menu bar. Someone who opens it for the first time sees no window, isn't told that they can
type a problem, and meets the approval for system services only when they choose one, in the middle of a problem.

The owner asked for an onboarding that says what the app is, walks people through the approval step by step, and is
clear: not long, not complicated, and not so simple that it says nothing. Animation is welcome but not required.

**Goals**

- After it, a person knows what KillAll does, where it is and that they can describe a problem.
- The approval is explained before it is asked for, and the window shows when it has worked.

**Non-goals:** a feature tour, a list of services, tips later on, accounts, analytics.

**It has failed if** people have to finish it before they can restart anything, or if it claims a restart always
fixes the problem.

## Approaches

| Approach | Trade-off |
|---|---|
| **Three short pages in one window** (recommended) | One idea per page, and the approval gets room for its steps and its status. Two more clicks than a single page. |
| One page with everything | Fastest, but the approval steps compete with the introduction. |
| Inside the menu | No new window, but the menu closes when System Settings opens, which is when the steps are needed. |

## Flow

```
first launch → 1 What it does → 2 How to use it → 3 Approval → Ready → menu bar only
                                                     └ Not Now ──────→ menu bar only
later: a service that needs the helper is chosen → 3 Approval → Ready
```

The menu works the whole time. Closing the window counts as finishing.

## Pages and copy

The app's language is English. All text is localizable, and the name comes from `appName`.

### 1. What it does

Picture: the app icon.

> **Fix a Stuck Mac Without Restarting It**
>
> When sound cuts out, Bluetooth drops or a notification won't close, the macOS service behind it is often stuck.
> KillAll restarts just that service, so your apps stay open.
>
> `Continue`

"Often" matters: a restart doesn't fix every problem, and the PRD says the app must not promise that.

### 2. How to use it

Picture: the menu's search field with "no sound" in it and the Audio row below.

> **Describe the Problem**
>
> Click the KillAll icon in the menu bar and type what's wrong. Choose a service to restart it. If that would
> interrupt something, like a call, KillAll asks first.
>
> `Back` `Continue`

This is the only animation: "no sound" is typed letter by letter, then the Audio row appears. It plays once. With
Reduce Motion the finished picture is shown. The picture is decoration: it takes no clicks or keys and never restarts
anything.

### 3. Approval

> **Allow System Services**
>
> macOS runs services like Audio, Bluetooth and Wi-Fi for everyone who uses this Mac, so an administrator has to let
> KillAll restart them. You only do this once.
>
> 1. Click Open System Settings.
> 2. Find KillAll in the list and turn it on.
> 3. Enter an administrator password if macOS asks. KillAll never sees it.
>
> `Not Now` `Open System Settings`

After Open System Settings is clicked, a line below the steps says "Waiting for approval…".

If the person chooses Not Now, services that belong to them, such as Dock, Finder and Notification Center, still work.

### Ready

Page 3 changes to this by itself once the helper is enabled.

> **KillAll Is Ready**
>
> You'll find it in the menu bar.
>
> ☐ Open KillAll at login
>
> `Done`

The checkbox starts with the current setting, which is off for a new install, and applies at once.

## Behavior

| Situation | What happens |
|---|---|
| First launch | Page 1 opens and comes to the front. |
| Finished, Not Now, or window closed | Never opens by itself again. |
| App quits while page 3 is open | The next launch opens page 3 again. |
| Helper already enabled when page 3 would open | Ready is shown. System Settings is not opened. |
| Registering enables the helper at once, because macOS remembers an earlier approval | Ready is shown. System Settings is not opened. |
| Service that needs the helper is chosen later | Page 3 opens, in place of today's "Allow Restarting System Services?" alert. After Ready the person chooses the service again, as today. |
| Ad hoc build (`HelperStatus.unsupportedBuild`) | Page 3 is skipped: page 2 leads to Ready. Choosing a system service still shows the "Can't Be Restarted by This Copy" alert. |
| Approval arrives while System Settings is in front | The page changes, but KillAll does not take the focus. |
| Open at Login fails | The existing alert is shown and the checkbox goes back. |

### Facts from testing on macOS 27.0.1

- Turning the KillAll switch **off** in System Settings makes macOS quit the app. Turning it on again doesn't reopen it.
  That is why page 3 has to survive a relaunch.
- macOS can remember an approval after the helper was unregistered. `register()` then enables it at once, but
  `HelperClient.requestApproval()` still opens System Settings. The person finds a switch that is already on, turns
  it off, and the app quits. This happened on December 29, 2026. `requestApproval()` must check the status again after
  `register()` and open System Settings only if the helper isn't enabled.
- `register()` reports "Operation not permitted" while the approval is missing. That is expected, not a failure.
- A Debug build signed with Apple Development can register the helper, so all of this can be tried without Developer ID.

## How it fits the project

These are proposals for the builder, except where AGENTS.md already decides.

- AppKit only: a standard titled `NSWindow` with a close button and standard controls. No custom background and no
  `NSVisualEffectView`. No SwiftUI.
- `LSUIElement` stays true, so no Dock icon appears. The window has to be brought to the front explicitly.
  `RestartAlerts.bringForward()` explains why plain `activate()` isn't enough, and `giveFocusBack()` what to do after.
- Views go in `App/Views/Onboarding`. `AppDelegate` creates the window's controller and passes it the store.
- Which page comes next is a rule without AppKit: put it in Core next to `MenuState`, so it can be unit tested.
- The helper's status comes from `RestartStore.helper`. macOS sends no notification when it changes, so look about once
  a second while page 3 is open and stop when it closes. `RestartStore.refresh()` scans every process as well;
  a call that reads only the helper's status is better for this.
- Remember in `UserDefaults` whether onboarding is finished and whether page 3 was open.
- The app icon and `CategoryStyle` symbols are enough for the pictures. No new artwork is needed.

**Accessibility:** Return presses the default button and Esc closes the window. Tab reaches every control. VoiceOver
reads the title first when a page changes, and hears when the approval arrives. The picture on page 2 is hidden from
VoiceOver, because the text says the same.

## Documents to change with it

- `AGENTS.md`, "Menu bar only": no main window, except the onboarding window. Still no Dock icon.
- `docs/PRD.md`: the same exception in Goals, and a short Onboarding section. "Permissions" says the app asks the first
  time a root service is restarted; it now asks during onboarding as well.
- `docs/COMPATIBILITY.md`: what was tried.

## Checks

Unit tests, with no real helper: page order; skipping page 3 when the helper is enabled or the build is ad hoc; resuming
at page 3; not opening again once finished; System Settings not opened when registering enables the helper.

By hand, on a build signed by the team:

- [ ] First launch, all pages, approval, Ready, Done. A second launch opens nothing.
- [ ] Not Now, then choose Audio: page 3 opens.
- [ ] Turn the switch off while page 3 is open, reopen the app: page 3 is there.
- [ ] Approval remembered from earlier: Ready without System Settings.
- [ ] Keyboard only, and VoiceOver.
- [ ] Light and dark mode, Reduce Transparency, Increase Contrast, Reduce Motion.

## Still open

1. **Where the switch is.** Check what System Settings calls the list on macOS 26 and 27 before naming it in step 2. The
   copy above avoids the name on purpose.
2. **Opening it again.** There is no "Show Onboarding" menu item. Default: leave it out.
