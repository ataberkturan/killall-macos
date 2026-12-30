# Prompt for the release test

Paste everything below the line into the agent on the test Mac. Before that, on the test Mac:

- Put the repository in a folder, at the commit the app was built from.
- Put the notarized `KillAll-<version>.zip` from `Scripts/release.sh` in Downloads. An ad hoc build can't restart system services.
- Stay reachable: the agent needs you for the administrator password and a few permissions.
- Use a Mac with nothing important open. The test interrupts sound, Bluetooth and the network.

---

You are testing KillAll, a macOS menu bar app that restarts stuck macOS services, before its first public release.
Test the real app on this Mac and report what really happened. Do not change the app's code.

## Read first

In the repository: `AGENTS.md`, `docs/PRD.md`, `docs/SERVICES.md` (all 83 services and what people type to find them),
`docs/COMPATIBILITY.md` (what was tried before) and `SECURITY.md`.

## What you may do

This is a test Mac. I allow you to restart every service in `docs/SERVICES.md` on it **through KillAll**, including the ones that
interrupt sound, Bluetooth, Wi-Fi or input. This is the permission `AGENTS.md` tells you to ask for, for this Mac only.

- Restart services only through the app. Never use `killall`, `kill`, `launchctl` or `sudo` to do it or to repair something.
- Never restart, shut down or log out of the Mac. Never touch `WindowServer` or `loginwindow`, and don't turn off SIP or Gatekeeper.
- I type passwords and approve permission prompts. Stop and ask me when one appears.
- If you change a system setting for a test, write down its old value and put it back.
- If a restart breaks something that doesn't recover within two minutes, stop, save the report and tell me. Don't improvise a repair.
- Don't commit, push or publish anything.

## How to work

- Write the results to `~/Desktop/KillAll-test/REPORT.md` **after every test**, not at the end. Your connection may drop during the
  network tests, and you must be able to go on from the file. Put screenshots in the same folder.
- Use the real menu with real mouse and keyboard input. If you can't open the menu, type in it or see it, stop and tell me: code
  reading and unit tests don't replace this.
- Give each test one result: **Pass**, **Fail**, **Blocked** (say by what) or **Not applicable** (for example, no Bluetooth
  hardware). Never write Pass for something you didn't see happen. Say when input was simulated.
- For a Fail, note the steps, what you expected, what happened, a screenshot, whether it happens again, and the app's log:
  `log show --last 5m --predicate 'subsystem BEGINSWITH "com.ataberkturan.killall-macos"'`

## 1. This Mac and the build

1. Record the Mac model, chip, `sw_vers`, whether it is a virtual machine, how you are connected to it, and the commit.
2. Record the zip's SHA-256. Unzip it, move `KillAll.app` to Applications and record its version, build and size. The build must be higher than 1.
3. Check `codesign --verify --deep --strict --verbose=2` and `spctl --assess --type execute --verbose` on the app. Expected: valid,
   "Notarized Developer ID". Check `xcrun stapler validate` if Xcode's tools are there.
4. If Xcode is there, run `swift test --package-path Core`. Record both totals (at commit `eeb1167`: 45 and 108 tests).

## 2. First launch and approval

1. Open the app from Finder. Expected: the welcome window, a menu bar icon and no Dock icon.
2. Go through all pages with the mouse and Back. The menu must work while the window is open.
3. On Allow System Services press Not Now. Open the menu and choose Audio. Expected: the approval page comes back.
4. Press Open System Settings and ask me to turn the switch on. Expected: within a few seconds the page changes to Ready.
5. Turn on Open at Login on the last page. Compare it with the menu and with System Settings › General › Login Items &
   Extensions. Turn it off again from the menu.
6. Quit and open the app again. Expected: no welcome window, and system services are still allowed.
7. Later, after section 5: ask me to turn KillAll's switch off in System Settings, then on again. macOS may quit the app. Expected:
   after opening it again and choosing Audio, the approval can be completed. This failed once before the current fix.

## 3. Menu and search

1. Open the menu and type at once, without clicking. Expected: the text lands in the search field. Do this 20 times, also right after
   launching the app and with other apps in front: keys were lost once in 12 simulated runs, and the cause is unknown.
2. Search "no sound", "wifi", "bluetooth", "notification stuck", "coreaudiod", a word with a typo and "zzzz" (No Results). For
   five more services, type a phrase from `docs/SERVICES.md`; each must be among the first three.
3. Keyboard only: arrows, Tab, Shift-Tab, Return, Esc. Esc clears the search or goes back first and closes the menu on the home
   screen. Down goes on past the last row to Open at Login, About and Quit, and those work with Return.
4. In the search field: ⌘A, ⌘C, ⌘V and ⌘X. Paste `coreaudiod`. Expected: they work as in any text field.
5. Open every one of the 16 categories with a click, a double click and a fast triple click. Expected: only the category opens.
   Nothing restarts, no confirmation opens, and the menu stays open.
6. Move the pointer over rows and tiles. Expected: the highlight follows it. Rest it on a service row for three seconds. Expected: a
   tooltip with the process name.
7. Search a running Apple service outside the catalog. Expected: "Background macOS service"; your own ones ask before restarting,
   root ones are locked. Search `WindowServer` and `loginwindow`: locked, and choosing them does nothing.
8. Leave the menu open while a restart ends. Expected: the row changes, the selection stays and the menu doesn't close.

## 4. Baseline before restarting

Save the running processes with `ps -axo pid,ppid,uid,lstart,comm`. Check that sound, network, Bluetooth, notifications, Spotlight and
copy and paste work, or note that they don't on this Mac. Open TextEdit with an unsaved text and leave it open until the end.

## 5. Restart every service

For each service in `docs/SERVICES.md`, search it, choose it with Return and record one row:

| Service | Process | State in the menu | Confirmation shown | Result in the app | Old PID → new PID | Seconds | Works afterwards | Notes |
|---|---|---|---|---|---|---|---|---|

- Check the result yourself with `ps`, by full path, parent PID 1 and start time. The app must not say Restarted when the old process
  still runs, and must not report a failure when a new one is there. Either is a serious bug.
- "Starts When Needed" is correct when the old process is gone and no new one appears within three seconds.
- Disruptive services must say what they interrupt and ask the first time, and not again until the app is opened again. Press
  Cancel once and check that nothing restarted. Safe services must not ask.
- If restarting a service without confirmation visibly interrupts something, report it: its risk level may be wrong.
- Not Running, Not available on this Mac and locked rows can't be restarted. Record them; that is not a failure.
- Watch bluetoothd, locationd and mediaremoted closely: they exit cleanly, so launchd may not bring them back, and the app then
  reports a failure because it can't see how a system service ended. Dock, Finder and ControlCenter must always come back.
- Messages (`imagent`) must show "Messages Starts When Needed" or "Messages Restarted", never a failure. If it stays away, an
  alert and its Not Running row must say "Open Messages to start it". Do that and check that it runs again. With an Apple Account signed in, also check that a new message arrives while
  the Messages app is closed.
- After each category: is the KillAll icon still in the menu bar, is TextEdit's unsaved text still there, are you still logged in?

**Order.** Do these last, one at a time, after saving the report and telling me, because they can cut you off from this Mac:
mDNSResponder, mDNSResponderHelper, nesessionmanager, networkserviceproxy, symptomsd, wifip2pd, airportd, usbmuxd, bluetoothd, hidd
and whatever carries your remote connection. Before each one, wait until the last one has recovered.

Then use Restart All in Interface, Photos and Siri & Intelligence. Expected: only safe, running services restart, the number shown
is right, and disruptive ones are left alone. Don't use it in Network.

## 6. Failures and the helper

1. Start two restarts right after each other. Expected: both finish and neither result is wrong.
2. Leave a confirmation open and click the menu bar icon. Expected: the menu stays shut and the alert comes forward. Return and Esc
   work in the alert, and afterwards the app used before is in front again.
3. Wait 20 seconds after a system service was restarted. Expected: no process named `com.ataberkturan.killall-macos.helper`. The next restart
   of a system service works again without a password.
4. If you have Swift: outside the repository, write a small ad hoc signed client that connects to the helper's Mach service and
   calls only `handshake`. Expected: no reply, and the system log names the code signing requirement. Never call `stopService` from it.

## 7. Looks and accessibility

Take a screenshot of the home screen, search results, a category, an alert and the onboarding's approval page in each: light, dark, light and
dark wallpaper, Reduce Transparency, Increase Contrast. Look for text that is cut off or hard to read and icons that are blank
or off-center. With Reduce Motion on, the menu bar icon must not fade while a service restarts.

With VoiceOver on, open the menu, search, move through results and restart one safe service. Expected: rows are read with name and
description, the number of results is read after typing, and the restart and its result are announced. Type a word and press Esc
at once: it must not then read a number of results. If you can't hear or read VoiceOver's output, mark it Blocked.

## 8. At rest

After five minutes with the menu closed, record CPU and memory with `top -l 3 -s 5 -pid <pid>`. Expected: about 0% CPU and roughly 25 MB. After
all restarts, look for crash reports of KillAll or its helper in Console's Crash Reports.

## The report

Start `REPORT.md` with:

1. **Verdict:** ready to release, or not, and the reasons.
2. **Failures**, most serious first. Most serious: a wrong result, a lost session or unsaved text, something that stays broken, a
   helper that answers a stranger.
3. **Counts** of Pass, Fail, Blocked and Not applicable for each section, and how many of the 83 services were really restarted.
4. **Not tested**, and why.

Then the details, with the service table in full. End with rows ready to paste into `docs/COMPATIBILITY.md`, in that file's columns.
Restore every setting you changed, quit KillAll, and tell me where the report is.
