# Security

killall-macos installs a helper that runs as root, so reports about it are taken seriously.

## Reporting a vulnerability

Report it privately through this repository's **Security › Report a vulnerability** page on GitHub. Please
don't open a public issue for it. Say which version or commit you tested, on which macOS, and how to
reproduce it. You will get an answer within a week.

Only the latest release is supported.

## What the helper will and won't do

The helper is a launch daemon that an administrator approves once in System Settings. After that, anyone
using the Mac can ask it, through the app, to restart a system service. These are the limits it keeps:

- It takes one input, a launchd label. It never takes a PID, a path, a signal or a command, and it never
  starts a process or runs a shell.
- It stops only the system services in the app's catalog. The list is compiled into the helper
  (`AllowedSystemJobs`), and anything on `LockedServices` is refused as well.
- It finds the executable for a label in Apple's own property lists, and signals a process only if its path,
  owner, parent and start time match and the code is signed by Apple.
- It sends `SIGTERM` and then `SIGKILL`, nothing else. launchd starts the service again.
- It accepts connections only from the app signed with this project's Developer ID, built with the hardened
  runtime and without entitlements that let other code run inside it.
- It exits when it has been idle for ten seconds.

A way around any of these is a vulnerability. So is a way to make the app report a restart that didn't happen.

## Updates

The app installs new versions of itself, and with them the helper, using [Sparkle](https://sparkle-project.org).
Whoever can publish an update can run code as root on every Mac that has approved the helper. Therefore:

- The app is signed with this project's Developer ID and notarized by Apple.
- The update archive and the list of versions (the appcast) are signed with an EdDSA key that belongs to this project
  only. The archive is checked before it is unpacked. A list that is unsigned or made for another app is refused. If
  the list's signature keeps failing for 20 days, Sparkle offers updates without release notes, and the archive still
  has to be signed. Sparkle also accepts a disk image that fails the EdDSA check if it is signed with the same team's
  Developer ID, so that a lost key can be replaced. The Developer ID key therefore matters too.
- The private EdDSA key belongs only in the owner's login keychain and a backup the owner keeps; it is never put in the
  repository, on GitHub or in CI. Taking over the GitHub account is not enough to ship an update.
- Only a copy signed with this project's Developer ID starts the updater. The helper doesn't link Sparkle and takes no
  part in updates.

A way to install an update that is unsigned, or that this project didn't sign, is a vulnerability.

## Out of scope

- An attacker who is already root or an administrator, or a Mac with System Integrity Protection turned off.
- Restarting a service in the catalog: that is what the app is for. If a service should not be there, open
  an ordinary issue.
- A build you signed yourself. An ad hoc build never registers the helper, and a debug build accepts
  development-signed clients, so don't leave a debug helper registered on a Mac you care about.
