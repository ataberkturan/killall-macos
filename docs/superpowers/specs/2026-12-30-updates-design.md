# Updates design

Date: December 30, 2026. Status: approved by the owner, built, not released. Open: a backup of the updates
key, the public repository, an update tried for real and the first release.

## Why

People get KillAll outside the App Store, so nothing brings them a fix. They would have to come back and download it
again. That matters more here than in most apps: process names change between macOS versions, and the app installs a
helper that runs as root.

No version has been published yet. A copy without an updater can never update itself, so this goes into the first release.

**Goals**

- A person with an older copy learns about a new version and installs it from the menu, without a browser.
- Only an update made by this project can be installed.
- System services keep working after an update.

**Non-goals:** silent installation, beta channels, delta updates, usage statistics, notifications, settings.

**It has failed if** an update window interrupts someone, if a restart is cut off by an update, or if the path to a
restart gets longer.

## Approaches

| Approach | Trade-off |
|---|---|
| **Sparkle 2**, chosen | Download, verification, installation and relaunch are done and maintained. It is the project's first dependency. |
| Tell people and open the download page | Small and without a dependency, but everyone replaces the app by hand. |
| Homebrew cask | Little work, but reaches only people who use Homebrew. Can be added later next to Sparkle. |

Where updates come from, also the owner's choice: **the releases of this repository**, which the owner makes public.
A separate public repository would keep the code private; an own site would have to be run.

## What people see

One menu item, between Open at Login and About:

| State | Item |
|---|---|
| Nothing known | **Check for Updates…** |
| A newer version was found | **Update to 0.2…** |
| This copy can't be updated (not signed with Developer ID) | **Check for Updates…**, disabled |

- The app looks once a day. When it finds something, only the menu item changes. No window, sound, notification or badge.
- Choosing the item opens Sparkle's window in front, with the release notes and Install, Later and Skip. It is the second
  exception to "no windows", next to the onboarding, and appears only after that click.
- "Later" keeps **Update to 0.2…**. "Skip" returns the item to **Check for Updates…**.
- The found version is kept only while the app runs. After a relaunch the item says **Check for Updates…** until the next
  daily check.
- If the person installs while a service is being restarted, the app finishes that and shows its result, then relaunches.
- A failed daily check is silent. A check the person asked for says what went wrong.
- When the window closes, the keyboard goes back to the app used before.
- Checks are on without asking. They send no information about the Mac; GitHub sees an ordinary download request.

## Security

An update replaces the app and its root helper, so whoever can publish one can run code as root on every Mac that has
approved the helper. Therefore:

- Archives **and** the list of versions (the appcast) are signed with an EdDSA key that belongs to this project only.
  The signature is checked before the archive is unpacked. A list that is unsigned or made for another app is refused.
- The private key is in the owner's login keychain, with a backup the owner keeps. It is never in the repository, on GitHub or in CI.
- Taking over the GitHub account is not enough to ship an update.
- The app stays signed with Developer ID and notarized. No signature check or hardened runtime setting is relaxed.
- Only a copy signed with this project's Developer ID starts the updater.
- The helper does not link Sparkle and takes no part in updates. The XPC interface does not change.

Limits: Sparkle falls back to showing updates without release notes when the list's signature has been failing for 20
days, but the archive must still be signed. If the EdDSA key is lost, the next version needs a disk image signed with
Developer ID instead of a zip; if both keys are lost, people have to download the app again.

## The helper after an update

`HelperClient` already compares build numbers with the helper and registers it again when they differ. This has never been
tried with a real update. It must be, before the first release, because registering again might cost the administrator's approval.

## Publishing

- The list's address is `https://github.com/ataberkturan/killall-macos/releases/latest/download/appcast.xml`. It is compiled
  into every copy. GitHub leaves drafts and prereleases out of `latest`, so neither reaches people.
- Each release `v<version>` holds `KillAll-<version>.zip` and `appcast.xml`, which lists only that version.
- Release notes are in `docs/releases/<version>.md` and are embedded in the signed list.
- `Scripts/release.sh` builds, notarizes and signs, and publishes nothing. The owner publishes a draft release by hand.
- Build numbers keep coming from the number of commits, so releases are made only from an up-to-date `main`.

## Before the repository becomes public

The owner does this. Checked on December 30, 2026, over the whole history and all branches:

- No private keys, tokens or passwords found, by searching for known patterns. No dedicated scanner was used.
- 28 commits, 11 of them on `main`, carry the owner's own email address as author instead of GitHub's no-reply address. It
  becomes public and can't be removed without rewriting history.
- The `test/macos-26-*` branches hold about 370 screenshots from a virtual machine without a personal account. Harmless
  in the ones looked at, but large. They can be deleted from GitHub first.
- Settle the repository's name first, because its address is compiled into the app. GitHub redirects after a rename only while nobody
  takes the old name.
- Turn on private vulnerability reporting, which [SECURITY.md](../../../SECURITY.md) relies on.

## Left to the builder

Names, tests and the order of work: [the plan](../plans/2026-12-30-updates.md).
