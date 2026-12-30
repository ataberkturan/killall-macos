# killall-macos

A menu bar app that gets a stuck macOS service (the Dock, Notification Center, Bluetooth, Audio and about 80
more) running again without Terminal. Find it by name or by describing the problem, then press Return.

Needs macOS 15 or later.

Published versions appear on the [releases page](https://github.com/ataberkturan/killall-macos/releases).

A released copy looks for a new version once a day. When it finds one, **Check for Updates…** in the menu changes to
**Update to** and the version number; choosing it shows the release notes and installs the update. A build you made
yourself doesn't update.

To build it yourself:

```bash
swift test --package-path Core
xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build build
open build/Build/Products/Debug/KillAll.app
```

Without the team's certificate, add `CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=` to the `xcodebuild` command.

Your own services restart right away. System services, such as Audio and Bluetooth, need a signed build and a
one-time approval by an administrator in System Settings › General › Login Items & Extensions.

[Product requirements](docs/PRD.md) · [What has been tried on a real Mac](docs/COMPATIBILITY.md) ·
[Security](SECURITY.md)
