# killall-macos

A menu bar app that gets a stuck macOS service (the Dock, Notification Center, Bluetooth, Audio and about 80
more) running again without Terminal. Find it by name or by describing the problem, then press Return.

Needs macOS 26 or later.

```bash
swift test --package-path Core
xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build build
open build/Build/Products/Debug/KillallMac.app
```

Your own services restart right away. System services, such as Audio and Bluetooth, need a signed build and a
one-time approval by an administrator in System Settings › General › Login Items & Extensions.

[Product requirements](docs/PRD.md) · [What has been tried on a real Mac](docs/COMPATIBILITY.md) ·
[Security](SECURITY.md)
