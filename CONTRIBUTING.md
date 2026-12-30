# Contributing

Bug reports, fixes and better search phrases are welcome.

## Reporting a problem

Open an [issue](https://github.com/ataberkturan/killall-macos/issues/new/choose) and say which service, which macOS
version and what the app showed. Results from macOS 15 are especially useful, because nobody has tried KillAll there yet.

Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## Building

You don't need the project's certificate:

```bash
xcodebuild -project KillallMac.xcodeproj -scheme KillallMac -derivedDataPath build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build
open build/Build/Products/Debug/KillAll.app
```

This copy restarts your own services. It can't restart system services or update itself, because the helper and the
updater accept only a copy signed by this project.

## Before you open a pull request

- Read [AGENTS.md](AGENTS.md). It holds the rules for people too: AppKit only, how services are restarted, and what the
  helper must never do.
- For a new feature, open an issue first. [The product requirements](docs/PRD.md) say what the app is and isn't for.
- Run `swift test --package-path Core`. The tests never stop a real process.
- After a change to the menu, try it with the keyboard alone, in light and dark mode.
- If you restarted a service to test it, add a row to [COMPATIBILITY.md](docs/COMPATIBILITY.md) with your macOS version.

## Adding a service or a search phrase

Edit [docs/SERVICES.md](docs/SERVICES.md), then run `Scripts/make-catalog.py` on the newest macOS the app supports. It
writes `Catalog.json` and the list of system services the helper may stop.
