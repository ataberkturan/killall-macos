# PRD: killall-macos

Status: approved on December 29, 2026

## Purpose

A native app that restarts macOS system services from the menu bar.

Services get stuck on recent macOS releases. Notification Center, for example, crashes and
won't close. Today's fix is to remember the right process name and type `sudo killall ...`
in Terminal, or to restart the Mac. This app makes it two clicks.

**Core rule:** Problems are fixed without restarting the Mac or ending the login session. The
app never restarts the Mac, and never suggests it as an option or a fix. Open apps and
unsaved work stay where they are.

**Target user:** A Mac user who knows or can guess which service is misbehaving,
but doesn't want to memorize process names.

## Goals

- Reach every macOS service that can be restarted from one place.
- Find a service in seconds by typing. Search is the app's main feature.
- Describe the problem instead of knowing the service: "notification won't close" finds
  Notification Center.
- One short line under every service that says what restarting it helps with.
- Clear names grouped by category: "Audio", with `coreaudiod` next to it.
- An AppKit interface that looks like Apple's own menus and fully supports Liquid Glass.
- Menu bar only. No Dock icon and no main window, except the onboarding window and the update window.
- Use unofficial methods where they are needed.

## Non-goals

- Restarting or shutting down the Mac, or logging out.
- Permanently disabling services or changing their settings.
- Anything that requires turning off SIP.
- Third-party apps and services (not in the first version).
- Automatic monitoring and automatic restarts (not in the first version).
- The Mac App Store. Its required sandbox prevents signalling other processes and installing
  a root helper.

## Interface

**Decision:** a standard `NSMenu` whose contents are our own larger views. Search looks like
the search field in the macOS Help menu. The rest is bigger and richer than a plain menu:
large rows with icons, and category tiles.

Screenshots (dark mode):

<img src="images/menu.png" width="400" alt="Menu with search, common services and category tiles">

- **Search** sits at the top: a rounded field inside the menu's glass.
- **Common** lists the services behind the most common problems, as large rows: a colored icon, the service name and its description.
- **Categories** are a grid of tiles with an icon and a short name. Icons follow the colors of System Settings where it has the same subject. Clicking one shows its
  services in the same menu instead of a submenu. Esc goes back.
- The selected row is highlighted and shows a restart symbol.
- The menu is 400 points wide and resizes to fit what it shows.

### Search

<img src="images/search.png" width="400" alt="Search results for no sound">

- The search field has focus when the menu opens. People can type without clicking.
- Typing replaces the common services and categories with one flat list of results from every category.
- Search matches the display name, the process name, the description and a list of problems
  people might type. "audio", `coreaudiod`, "no sound" and "my speakers are not working" all
  find Audio. Case and diacritics are ignored.
- **Problems in plain words.** Filler words ("my", "is", "the") are ignored, word forms count
  as the same word ("connect", "connecting") and small typos are tolerated. Not every word has
  to match; services that match more of the sentence come first.
- When a problem has more than one likely cause, all of them are shown, most likely first.
- Matching runs on the Mac, instantly and offline. The first version uses the written problem
  lists, not an AI model.
- Other Services are searched too, and listed below catalog results.
- Order: names that start with the query, then names that contain it, then problems and
  descriptions by how much of the query they match.
- ↑ and ↓ move through the results and Return restarts the selected service. Risk
  confirmations still apply.
- Esc clears the search first. If the search is empty, it closes the menu.
- When nothing matches, the menu shows "No Results".
- The query is not saved. Every time the menu opens, search starts empty.

### Menu

- Clicking a service restarts it.
- Every service has a one-line description as its subtitle, about four or five words that name
  the problem: "Fixes notifications that won't close". The process name is in the tooltip.
- Services in Other Services have no written description. They show "Background macOS service".
- A service that isn't running is dimmed but stays in the list.
- Restart All covers only the safe services in that category.
- The result appears briefly in the menu bar icon. If a restart fails, an alert explains why.
- Results never use system notifications, because Notification Center may be the service
  being restarted.
- The app's language is English. Strings stay localizable so languages can be added later.

### Onboarding

A small window on first launch, in the style of Apple's welcome windows. The menu works the whole time, and closing the
window counts as finishing.

1. **Welcome:** what the app does. A restart "often helps"; nothing promises more.
2. **Describe the Problem:** where the app is and that people can type what's wrong.
3. **Allow System Services:** why an administrator's approval is needed, three steps and whether it has worked.
4. **Ready:** the state of the approval, and Open at Login.

The approval page opens again when someone chooses a system service without the approval.

### Updates

- One menu item, between Open at Login and About: **Check for Updates…**, or **Update to 0.2…** when a newer version
  has been found. It is disabled in a copy that isn't signed with this project's Developer ID.
- The app looks once a day, without asking first. That is the one network request it makes on its own, and it sends no
  information about the Mac. Finding a version changes only the menu item: no window, sound, notification or badge.
- Choosing the item opens Sparkle's window with the release notes and Install, Later and Skip. Later keeps **Update
  to…**; Skip brings back **Check for Updates…**, and so does a relaunch, until the next daily check.
- An installation waits until running restarts have finished and their results have been shown.
- A failed daily check is silent. A check the person asked for says what went wrong.

### Liquid Glass

The entire app must look right with Liquid Glass.

- The menu, controls and alerts adopt the material automatically when the app is built
  with the current SDK. That is the main reason to use standard components.
- No background behind the content, no `NSVisualEffectView` and no hard-coded colors. Tiles use
  system fill colors and icons use system colors.
- The search field is a standard `NSSearchField` with nothing drawn behind it, so the menu's
  own glass shows through.
- `NSGlassEffectView` is only for a custom surface that no standard component covers. The
  first version is not expected to need one. Glass is never layered on glass.
- `UIDesignRequiresCompatibility` is not used.
- The app icon is layered and made in Icon Composer, with default, dark, clear and tinted
  variants. The menu bar icon is a template image drawn from the app icon. If that
  drawing doesn't read at menu bar size, the SF Symbol `arrow.clockwise` is used instead.
- Every screen is checked in light and dark mode, over light and dark wallpapers, with each
  system Liquid Glass look, and with Reduce Transparency, Increase Contrast and Reduce Motion.

## Service catalog

Source: the launchd definitions on macOS 27.0.1 (26A434). The system defines 486 agents and
425 daemons, and 13 more under `/Library/Apple`. Not all of them run, and most have no name that means anything to a user. So
there are two layers:

1. **Curated catalog:** the services below, each with a clear name, category, risk level,
   description and problem list. The texts are in [SERVICES.md](SERVICES.md).
2. **Other Services:** running Apple services that are not in the catalog. They are found
   automatically, listed by process name, and always ask for confirmation. Only the person's own
   services can be restarted from here. A root service outside the catalog is shown as locked: the
   helper stops nothing the catalog doesn't name.

*User* services run as the person and restart without approval. *Root* services are launch daemons.
They run as root or as a system account such as `_coreaudiod`, and need the helper. `cfprefsd` and
`lsd` run both ways, and both copies are restarted.

| Category | User | Root |
|---|---|---|
| Interface | Dock, Finder, SystemUIServer, ControlCenter, MenuBarAgent, WindowManager, WallpaperAgent | |
| Notifications & Widgets | NotificationCenter, usernoted, usernotificationsd, donotdisturbd, chronod, liveactivitiesd | |
| Audio & Media | mediaremoteagent | coreaudiod, audiomxd, systemsoundserverd, mediaremoted |
| Bluetooth & Devices | bluetoothuserd, AMPDeviceDiscoveryAgent | bluetoothd, BTLEServer, usbmuxd |
| Network | WiFiAgent, networkserviceproxy, nsurlsessiond | airportd, mDNSResponder, mDNSResponderHelper, symptomsd, nesessionmanager |
| AirDrop & Continuity | sharingd, rapportd, useractivityd, ContinuityCaptureAgent, AirPlayUIAgent | AirPlayXPCHelper, wifip2pd |
| Camera & Display | replayd, screencaptureui | appleh13camerad, cameracaptured, corebrightnessd |
| Spotlight | Spotlight, corespotlightd | mds |
| iCloud & Accounts | bird, cloudd, fileproviderd, accountsd, akd | apsd |
| Photos | photolibraryd, photoanalysisd, mediaanalysisd, cloudphotod | |
| Messages & Calls | imagent, identityservicesd, callservicesd | |
| Keyboard, Clipboard & Fonts | pboard, TextInputMenuAgent, TextInputSwitcher, AppleSpell, fontd | hidd |
| Siri & Intelligence | Siri, assistantd, corespeechd, intelligenceplatformd | modelmanagerd |
| Caches & Previews | iconservicesagent, quicklookd | iconservicesd, cfprefsd, lsd |
| Location, Calendar & Home | routined, calaccessd, remindd, homed | locationd |
| Backup & Updates | appstoreagent | backupd, softwareupdated |

## Risk levels

| Level | Examples | Behavior |
|---|---|---|
| Safe | Dock, NotificationCenter | Restarts with one click |
| Disruptive | coreaudiod, bluetoothd, airportd, backupd | Says what will be interrupted and asks for confirmation the first time |
| Locked | WindowServer, loginwindow, launchd, watchdogd, logd, opendirectoryd, securityd, and everything else in `LockedServices` that the system depends on or that protects the Mac, its disks or its keys | Can't be restarted until it has been tried on purpose |

Restarting WindowServer or loginwindow closes the session and every open app, which breaks
the core rule. Any service that turns out to end the session or restart the Mac during
testing also becomes locked.

The level of each service and the locked list will be settled during testing.

## Technical approach

**Menu and search.** The menu has two custom views, set with `NSMenuItem.view`: the
`NSSearchField` and the content below it. The menu still provides the glass, the position and
closing on an outside click. We draw the rows and the selection ourselves, because AppKit has
no public way to highlight a menu item from code. The prototype confirmed on macOS 27.0.1 that
the field gets focus when the menu opens, the menu resizes while open, and the arrow keys,
Return and Esc work. Keys were simulated, so this still needs a check with a real keyboard.

**Restart method.** The app signals the process and launchd brings it back. It does not use
`launchctl kickstart -k`: since macOS 14.4 Apple doesn't permit it for critical system
processes and recommends `kill` instead
([release notes](https://developer.apple.com/documentation/macos-release-notes/macos-14_4-release-notes#Core-Audio)).

**Process matching.** Processes are matched by full path, not by name. On this Mac, iOS
Simulator runs processes with the same names as macOS ones, and `killall` by name could stop
those too.

**Checking the result.** A service that launchd keeps alive is expected back within 15 seconds.
Most services start on demand instead. If one hasn't returned after 3 seconds, that is normal and
is shown as "Starts When Needed".
Some services are kept alive only if they didn't exit cleanly. Messages (`imagent`) exits cleanly when it is stopped, so
it counts as one that starts on demand. It was seen to stay away until someone opened the Messages app, so an alert after
the restart and its Not Running row say so.

**Permissions.** Services such as Notification Center and Dock belong to the user, so they
don't need `sudo`. For root services the app includes a helper daemon (`SMAppService`), which
an administrator approves once in System Settings. The app asks during onboarding, and again when someone
chooses a root service without the approval. That approval is the only permission the app needs. Open at Login is
optional. Accessibility, Full Disk Access, Automation and Notifications are not used, so they are not requested.

**Helper security.** The helper accepts only the launchd label of a system service, never a PID, path or
command. It stops only the root services in the catalog, a list compiled into it, looks the label up in
Apple's own property lists and refuses locked services. It accepts connections only from the app we signed.
How to report a problem is in [SECURITY.md](../SECURITY.md).

**Minimum version:** macOS 15. Liquid Glass starts with macOS 26; on macOS 15 the same standard controls have the older look.

**Distribution:** outside the App Store, signed with Developer ID and notarized, as releases of this project's GitHub
repository. Each release holds the zipped app and an appcast, both signed for Sparkle, which installed copies update
from. How updates are protected is in [SECURITY.md](../SECURITY.md).

## Interface approaches considered

| Approach | Pros | Cons |
|---|---|---|
| **`NSMenu` with search and custom content**, chosen | Real menu glass and behavior; room for large rows and tiles | We provide keyboard navigation and VoiceOver support for the content ourselves |
| Panel like Control Center | Search is easy; allows status indicators and an icon grid | More work; the native feel and glass have to be built by hand |
| Menu plus a separate All Services window | Comfortable for a long list | Weakens the menu-bar-only rule |

## Risks

- **Custom rows don't get accessibility for free.** Keyboard and VoiceOver support must be
  built and tested for every row and tile.
- **Text contrast on glass.** Descriptions are secondary text and can be faint over busy
  backgrounds. Check them in every Liquid Glass configuration.
- **Signalling root processes is untested.** One user reported that `sudo killall coreaudiod`
  works on macOS 14.4.1. Each service must be verified on macOS 27.
- Process names and paths can change between macOS versions. The catalog shows a missing
  service as unavailable instead of silently removing it.
- A restart doesn't fix every problem. Descriptions name the problem a restart is meant to
  fix, but after a restart the app says "restarted", not "fixed".

## Definition of done for the first version

- Every service in the catalog has been tried on macOS 27, the result recorded and its
  description confirmed.
- Every phrase in SERVICES.md finds its service among the first three results, checked by a
  unit test.
- A service can be restarted by opening the menu, typing and pressing Return.
- Notification Center restarts with one click once the menu is open.
- Root services work without a password after the one-time approval.
- The helper rejects a client whose signature doesn't match.
- The whole menu works with the keyboard and VoiceOver.
- The app passes every Liquid Glass check above.
- The app is notarized and opens on a clean Mac.

## Phases

1. **Prototype:** search inside the menu (done, pending a real keyboard check), then the
   restart method with one user service and one root service.
2. **Menu and user services:** catalog, search, categories, results (built; most restarts still to be tried, see [COMPATIBILITY.md](COMPATIBILITY.md)).
3. **Helper daemon:** root services, approval flow, security review (built; approved and used with a development build, not yet
   with the notarized release, see [COMPATIBILITY.md](COMPATIBILITY.md)).
4. **Finish:** Other Services (built), accessibility, Liquid Glass checks, app icon.
5. **Release:** signing, notarization, distribution.

## Open decisions

1. The app's public name. "killall-macos" is a working title.
