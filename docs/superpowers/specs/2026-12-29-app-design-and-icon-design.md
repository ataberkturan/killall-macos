# App design and icon

Status: draft for approval, December 29, 2026

Scope: how every surface of the app looks and behaves, and the app icon. Product rules stay in
[PRD.md](../../PRD.md) and [AGENTS.md](../../../AGENTS.md); where this document and the
[first plan](../plans/2026-12-29-menu-and-user-services.md) disagree, this document wins and
the plan is updated (see [Changes to the first plan](#changes-to-the-first-plan)).

## Intent

The PRD approved two dark-mode screenshots: the home menu and search results. Everything else
a person can see was undecided: the inside of a category, rows that can't be restarted, the
menu bar icon while a restart runs, every alert, light mode and the app icon. This document
decides them so the implementation doesn't have to invent any of it.

## Where to look

| What | Where |
|---|---|
| Every screen and state, drawn | [docs/design/screens.html](../../design/screens.html) (open in a browser) |
| The same board, for comments | <https://claude.ai/artifact/WLowsGLgSYXNAW3m5TySJ7> (private to the owner) |
| App icon, Icon Composer document | [App/Resources/AppIcon.icon](../../../App/Resources/AppIcon.icon) |
| Menu bar glyph | [docs/design/icon/menu-bar.svg](../../design/icon/menu-bar.svg) |
| Icon renders in four appearances | [docs/design/icon/app-icon-preview.png](../../design/icon/app-icon-preview.png) |
| Rejected icon directions | [docs/design/icon-concepts/](../../design/icon-concepts/) |

**The board is an HTML drawing, not AppKit output.** It is binding for layout, order, text,
which states exist and what each one shows. It is not binding for the glass, exact colors,
symbol artwork or how alerts are drawn: the system provides those. Hex colors in the board
approximate system colors and must never be copied into code.

## Goals

- Every state a row, tile, the menu bar icon or an alert can be in is drawn and named.
- An app icon that reads as "restart a system service", is built in layers in Icon Composer
  and holds up in the Default, Dark, Tinted and Clear appearances.
- Nothing here lengthens the two-click path: open the menu, choose a service.

## Non-goals

- A settings window, onboarding or any other window. The app stays a menu and alerts.
- A final product name. Text uses the working title "killall-macos"; keep it in one
  localizable place.
- Marketing artwork, a website or screenshots for distribution.

## Anti-goals

- A row or alert that says "fixed". The app only ever says "restarted".
- Any wording or symbol that suggests restarting the Mac. This is why the power-symbol icon
  direction was rejected.
- Hiding a service to simplify a screen. Unavailable services are dimmed and explained.
- Custom-drawn glass, backgrounds or hard-coded colors to match the board more closely.

## Approaches considered

### App icon

Seven directions were drawn as SVG layers and rendered with Icon Composer's own renderer.

| Direction | Idea | Why not |
|---|---|---|
| Loop | Restart arrow around a square | Says restart, says nothing about services |
| Tiles | Category tiles, one becomes an arrow | Arrow vanishes at 16 pt; looks like a launcher |
| Row | Selected menu row with an arrow | Arrow unreadable below 32 pt and in Dark |
| Gear | Gear inside a restart arrow | Two symbols side by side; reads as "settings" |
| Power | Power ring that becomes an arrow | Suggests restarting the Mac |
| Pulse | Heartbeat inside a restart arrow | Reads as a health or activity app |
| **Cog-arrow**, chosen | A gear whose ring is the restart arrow | — |

The owner picked cog-arrow: it is the only direction where "service" and "restart" are one
shape.

### Menu bar icon

| Option | Trade-off |
|---|---|
| **Template glyph drawn from the app icon**, chosen | Recognizable as this app; needs its own simplified drawing to survive 18 pt |
| SF Symbol `arrow.clockwise` (the first plan) | Free and crisp, but identical to a generic reload button |

The current glyph in `menu-bar.svg` is a first draft: its teeth merge at 16–18 pt. See
[Left to the builder](#left-to-the-builder) for the fallback rule.

### Rows that can't be restarted

| Option | Trade-off |
|---|---|
| **Dim the row and say why in its subtitle or at its trailing edge**, chosen | One more line of state per row; nothing ever disappears |
| Hide them | Shorter lists, but breaks "unavailable items are disabled, not hidden" and makes search look broken |
| A separate "Unavailable" section | Moves a service away from where people expect it |

## Menu

Unless stated here, sizes and fonts are the ones in Task 6 of the first plan: a 400-point
menu, 50-point service rows with a 32-point icon, four columns of 70-point tiles.

### Order of content

1. Search field.
2. Content, one of: home, a category, results, "No Results".
3. Separator.
4. Open at Login (checkmark when on), About killall-macos, Quit killall-macos (⌘Q).

The three footer items are standard `NSMenuItem`s, not custom views.

### Home

"Favorites" header, four service rows, "Categories" header, sixteen tiles. As approved in the
PRD. Nothing is selected when the menu opens.

### Inside a category

- The header is the category's full name with a back chevron before it, for example
  "‹ Audio & Media". It is a button: clicking it returns home. Esc does the same.
- Service rows follow, in catalog order.
- A separator, then a **Restart All** row with a gray restart icon and the subtitle
  "Restarts N safe services in this category", where N is the number of ready, safe services.
  With one, "Restarts 1 safe service in this category". When N is 0 the row is disabled and
  reads "No safe services to restart".
- Services that still need approval are not ready, so they are not counted and not restarted.
  N grows once the helper is approved.
- The first service row is selected when the category opens.

### Results

- A flat list, at most 8 catalog results, first one selected.
- Other Services matches follow under an "Other Services" header, at most 5.
- "No Results" is centered secondary text in place of the list. Nothing is selected.

### Row states

Every service row has exactly one availability from this table. Selection is separate and
combines with any of them. "Dimmed" means the name in `disabledControlTextColor` and the
colored icon at a reduced alpha, since a custom icon has no system disabled appearance.

| State | Looks like | Subtitle | Trailing edge | Return or click |
|---|---|---|---|---|
| Ready | Normal | The service's description | Nothing | Restarts (after confirmation if disruptive) |
| Restarting | Dimmed | The description | "Restarting…" | Nothing; row is disabled |
| Not running | Dimmed | The description | "Not Running" | Nothing; row is disabled |
| Needs approval | Normal | "Needs one-time approval" | Lock symbol | Shows the approval alert |
| Not on this Mac | Dimmed | "Not available on this Mac" | Nothing | Nothing; row is disabled |
| Locked | Dimmed | "Can't be restarted: ends your session" | Lock symbol | Nothing; row is disabled |

- **Selected** adds the selection background and light text to any row. A ready row also shows
  the restart symbol at its trailing edge; a row that already has a trailing label or lock
  keeps it.
- **Other Services rows** use a gray gear icon and "Background macOS service" where a catalog
  row has its description, and always ask for confirmation. They take the same states as
  catalog rows.
- When more than one reason applies, the first in this order decides the subtitle and trailing
  edge: locked, not on this Mac, restarting, needs approval, not running.
- **Restarting** lasts from the moment a restart is requested until its result is known, so a
  row never reads "Not Running" because the app itself just stopped the process. `MenuModel`
  needs the set of services being restarted.
- **Not on this Mac** means no file exists at any of the service's catalog paths. This is a new
  availability case in Core.

- Disabled rows can still be selected with the arrow keys, so VoiceOver and keyboard users
  can find out why. When a disabled row is selected it shows the selection background but no
  restart symbol.
- "Needs approval" exists once the helper ships. Until then, the first plan's text "Not
  available yet" stays, with the same lock symbol, and the row is disabled.
- Locked rows only ever appear through Other Services search, because locked services are not
  in the catalog. The subtitle names the reason; for services that are locked for another
  reason than ending the session, use "Can't be restarted safely".
- A disruptive service looks like any ready row. The confirmation alert carries the warning.
- The process name stays in the tooltip for every state.

### Tile states

Ready uses `quaternarySystemFill`; selected uses `secondarySystemFill` and a 2-point
`controlAccentColor` outline, because the fill alone differs from its neighbors by only 1.4:1. The
category header's selection has the same outline. Tiles are never disabled: a category always opens.

### Keyboard

| Key | Does |
|---|---|
| Letters, Space | Always go to the search field, even after the pointer crossed a row |
| Up, Down | Move by row; Down after the last choice goes to Open at Login, About and Quit, Up comes back |
| Left, Right | Move between tiles; elsewhere they move the insertion point |
| Tab, Shift-Tab | Next and previous choice |
| Return | Activates the selection |
| Esc | One step back, then closes the menu |

### VoiceOver

Each row and tile is one button whose label is its name and whose help is its description and state.
The app announces the selection after an arrow key, the number of results after typing stops, the
category after it opens, and the start and result of a restart.

## Menu bar icon

The status item's image is a template image in every state.

| State | Image | Duration | Tooltip and VoiceOver |
|---|---|---|---|
| Idle | Cog-arrow glyph | — | "Restart Services" |
| Menu open | Same, with the system highlight | While open | — |
| Restarting | Glyph fades between full and half opacity | Until the result is known | "Restarting \(name)" |
| Restarted | `checkmark.circle` | 1.5 seconds | "\(name) Restarted" |
| Starts When Needed | `checkmark.circle` | 1.5 seconds | "\(name) Starts When Needed" |
| Failed | Returns to idle | — | The failure alert speaks for it |

With Reduce Motion on, "Restarting" holds the glyph at half opacity instead of fading.
When restarts overlap, the icon stays in "Restarting" until the last one ends, then shows the
last result. Restart All uses "Restarting N Services" and "N Services Restarted".
There is no red or error icon in the menu bar: a failure always arrives as an alert.

## Alerts

All four are standard `NSAlert`s with the app icon. The system decides their layout; only the
text and buttons below are specified. The default button is listed first.

| Alert | Title | Text | Buttons |
|---|---|---|---|
| Confirm a disruptive restart | "Restart \(name)?" | The service's `interruption` text | Restart, Cancel |
| One-time approval | "Allow Restarting System Services?" | "\(name) is a system service. Approve killall-macos once in System Settings and system services restart without a password." | Open System Settings, Not Now |
| Restart failed | "\(name) Couldn't Be Restarted" | One of the three reasons in Task 7 of the first plan | OK |
| Restart All with failures | "N Services Couldn't Be Restarted" (singular: "\(name) Couldn't Be Restarted") | The failed services, one per line, then "The other N services in \(category) restarted." | OK |

The backend added three texts:

- A fourth reason for "Restart failed": "The part of KillAll that restarts system services didn't respond. The service is still running."
- "\(name) Can't Be Restarted by This Copy", for a system service in a build that isn't signed by the developer.
- "Open at Login Couldn't Be Changed", with the system's own reason.

Added on December 30, 2026: "\(name) Has Stopped" with the service's `startHint`, for example "Open Messages to start it."
It follows the checkmark of "Starts When Needed" or Restart All, only for a service that has a hint. While that service isn't
running, its row shows the hint instead of the description. The hints are in `Scripts/make-catalog.py`.

- Confirmation is asked once per service and launch. Other Services ask every
  time.
- Restart All never asks: it only covers safe services. "Starts When Needed" counts as
  restarted. When exactly one service fails, the single "Restart failed" alert is shown, with
  its reason. The last sentence of the Restart All alert is left out when no other service
  restarted, and reads "The other service in \(category) restarted." when one did.
- Approval comes before confirmation. After "Open System Settings" the alert is done: the
  person approves the helper, comes back and chooses the service again. The app does not wait
  and restart on its own. A disruptive service then asks for its confirmation as usual.
- "Open System Settings" opens the Login Items pane where the helper is approved.
- No alert uses the word "fixed" or suggests restarting the Mac.

## Light mode and accessibility settings

Light mode is the same layout with system colors resolved for the light appearance; the board
draws home and results. Nothing is designed separately for Reduce Transparency or Increase
Contrast: standard components and system colors handle both, and the Liquid Glass checks in
AGENTS.md verify it.

Descriptions and headers use `labelColor` at 75%, because `secondaryLabelColor` measured 3.6:1 on a dark
menu. With Increase Contrast they use `labelColor`.

Category icon colors are the system colors listed in Task 6 of the first plan
(`NSColor.systemBlue` and so on), with white symbols.

## App icon

**Idea:** a gear whose ring is a clockwise restart arrow. Six teeth sit 45 degrees apart on
the outside of the ring; where the seventh and eighth would be, the ring opens and ends in an
arrowhead. A dot in the center is the hub.

**Document:** `App/Resources/AppIcon.icon`, an Icon Composer document.

| Part | Value |
|---|---|
| Canvas | 1024 × 1024 |
| Background | Linear gradient, top `#A3A6AC` to bottom `#5E6167`. It was orange until December 30, 2026; the owner found that not serious enough for a system tool |
| Group 1 (front) | `hub.svg`: the center dot, white |
| Group 2 | `cog.svg`: the gear-arrow, white |
| Both groups | Liquid Glass on, specular on, neutral shadow at 50%, translucency 35% |
| Platforms | macOS |

- Tinted and Clear come from Icon Composer's automatic appearances. Dark has one override: the
  drawing is a lighter gray, `#E4E6EA` to `#A3A6AC`, because the automatic one is too dim on black.
- `Scripts/make-icon.py` writes the whole document and the menu bar glyph. Change geometry or
  color there and rerun it; don't hand-edit the SVGs.
- In the Xcode project, add `AppIcon.icon` to the app target and set the app icon name to
  `AppIcon`. No `.icns` or PNG set is needed for macOS 26.

**Verified:** all six renditions (Default, Dark, Tinted and Clear, light and dark) export
without errors through Icon Composer's `ictool` from Xcode 27.2 on macOS 27.0. **Not
verified:** opening the document in the Icon Composer window, and the icon in a built app in
the Dock, Finder and the About panel.

## What each plan builds

- **First plan (menu and user services):** everything in this document except the items below.
  That includes the Restarting, Not running and Not on this Mac rows, the category header,
  Restart All, the menu bar icon states and the confirm, failure and Restart All alerts.
- **Next plan (helper and Other Services):** the Needs approval row, the approval alert, Other
  Services rows and the Locked row. Nothing is built against fakes before then; the first plan
  keeps "Not available yet" for system services.

## Changes to the first plan

| Plan | Change |
|---|---|
| Task 5, `MenuChoice` | Add a `back` choice for the category header, first in a category's choices. Selection still starts on the first service. |
| Task 3, `Availability` | Add a case for "not on this Mac": no file at any catalog path. |
| Task 5, `MenuModel` | Holds the set of services being restarted, so their rows show "Restarting…". |
| Task 5, `isEnabled` | Unchanged, but the view needs the reason a row is disabled: not running, needs approval, not on this Mac, or locked. Expose it from `MenuModel`. |
| Task 6, status item | Image is the cog-arrow template glyph instead of `arrow.clockwise`. |
| Task 6, rows | Add the trailing "Not Running" label and lock symbol, and the subtitles in the row state table. |
| Task 6, glyph | A step to make the menu bar glyph readable in a real menu bar, with the `arrow.clockwise` fallback. |
| Task 6, category header | A button with a back chevron instead of a plain header. |
| Task 6, Restart All | The subtitle with the count, and the disabled text. |
| Task 7, result | Add the "Restarting" state of the status item before the result. |
| Task 7, Restart All alert | The text in the alerts table. |
| Task 6, project | The app icon already exists; the target's app icon name is set to `AppIcon`. The last plan only checks it in a built, signed app. |

## Left to the builder

- **Menu bar glyph.** Redraw `menu-bar.svg` for 16–18 pt: fewer or larger teeth, a heavier
  ring, and decide whether the hub stays. Check it in a real menu bar at 1x and 2x, in light
  and dark, next to Apple's own status items. If it still doesn't read as clearly as its
  neighbors, ship `arrow.clockwise` and record that here.
- Exact spacing between a row's text and its trailing label or symbol.
- The fade timing of the "Restarting" state.
- Symbol choices for the lock, the back chevron and the Other Services gear, from SF Symbols.
- Accessibility labels for the new states: the label is the service name, the help text is
  the subtitle, and a disabled row's reason is part of what VoiceOver reads.

## Open

1. The app's public name (already open in the PRD).
2. Whether the menu bar glyph survives the check above. It was redrawn on December 29, 2026 with five
   larger teeth and a bigger arrowhead; compared at 18 and 36 pixels, not yet next to Apple's icons.
