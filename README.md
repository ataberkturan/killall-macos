<div align="center">

<img src="docs/design/icon/app-icon-default.png" width="128" alt="KillAll app icon">

# KillAll

**Restart a stuck macOS service from the menu bar, without Terminal and without restarting your Mac.**

[![Release](https://img.shields.io/github/v/release/ataberkturan/killall-macos?label=release)](https://github.com/ataberkturan/killall-macos/releases/latest)
[![macOS 15 or later](https://img.shields.io/badge/macOS-15%20or%20later-black?logo=apple)](#compatibility)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://www.swift.org)
[![Homebrew](https://img.shields.io/badge/Homebrew-cask-FBB040?logo=homebrew&logoColor=white)](#install)
[![MIT license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<img src="docs/images/menu.png" width="360" alt="The KillAll menu with a search field, common services and categories">

</div>

> [!NOTE]
> Version 0.1 isn't out yet. Until it is, the Homebrew command and the download below don't work, and you can
> [build KillAll yourself](#build-it-yourself).

Sound stops working, a notification won't close, Bluetooth loses your headphones. Usually one background service is stuck,
and restarting it often helps. KillAll finds the right one and restarts it, so you don't have to remember
`sudo killall coreaudiod`.

## What it does

- **Search by problem.** Type "no sound" or "notification stuck" and press Return. Service names such as `coreaudiod` work too.
- **83 services in 16 categories,** including the Dock, Finder, Audio, Bluetooth, Wi-Fi, Spotlight, iCloud and AirDrop.
- **Checks the result.** KillAll looks for the new process before it says a service restarted.
- **Asks before it interrupts you.** The first time, it says what will stop, such as a call or a backup.
- **Keeps your session.** It never restarts the Mac or logs you out. Services that would do that are locked.
- **Native.** An AppKit menu that works with the keyboard alone and uses Liquid Glass on macOS 26 and later.

<div align="center">
<img src="docs/images/search.png" width="360" alt="Searching for no sound finds Audio and System Sounds">
</div>

## Install

With [Homebrew](https://brew.sh):

```bash
brew install --cask ataberkturan/tap/killall
```

Or by hand:

1. Download `KillAll-<version>.zip` from the [latest release](https://github.com/ataberkturan/killall-macos/releases/latest).
2. Open the zip and move **KillAll** to your Applications folder.
3. Open it. The gear appears in the menu bar.

Releases are signed with Developer ID and notarized by Apple.

### Allow system services

The Dock, Finder and other services that belong to you restart right away. System services, such as Audio and Bluetooth,
need an administrator's approval once:

1. Choose **Open System Settings** in KillAll's welcome window, or choose a system service in the menu.
2. Under **General › Login Items & Extensions**, turn on **KillAll**.

This turns on a small helper that runs as root and can only restart the system services in KillAll's list.
[SECURITY.md](SECURITY.md) explains its limits.

### Updates

KillAll looks for a new version once a day. When there is one, **Check for Updates…** in the menu becomes **Update to** and
the version number. That check is the only network request the app makes by itself, and it sends nothing about your Mac.

### Uninstall

Turn off **Open at Login** in the menu first. Then run the command below, or quit KillAll and move it to the Trash.

```bash
brew uninstall --cask --zap killall
```

## Compatibility

| macOS | Status |
|---|---|
| 27 | Tested |
| 26 | Tested |
| 15 | Supported, but not tested yet |

Built for Apple silicon and Intel. Not every service has been tried on every version;
[COMPATIBILITY.md](docs/COMPATIBILITY.md) lists what has. If you use macOS 15, please
[say how it went](https://github.com/ataberkturan/killall-macos/issues).

## Build it yourself

You need a current Xcode; the project is built with 27.2.

```bash
git clone https://github.com/ataberkturan/killall-macos.git
cd killall-macos
xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build
open build/Build/Products/Debug/KillAll.app
```

A copy you build this way restarts your own services. System services and updates need a copy signed by this project.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as described in [SECURITY.md](SECURITY.md).

More about the project: [product requirements](docs/PRD.md) and [the service list](docs/SERVICES.md).

## License

[MIT](LICENSE). Updates use [Sparkle](https://sparkle-project.org);
[its license](App/Resources/ThirdPartyLicenses.txt) ships inside the app. KillAll is not affiliated with Apple.
