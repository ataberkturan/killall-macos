#!/usr/bin/env python3
"""Turns docs/SERVICES.md into the texts the menu shows (Catalog.json).

Texts and risk only. Executable paths and launchd labels are added with the restart backend.
Run from the repository root: python3 Scripts/make-catalog.py
"""
import json, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATEGORIES = {
    "Interface": "interface", "Notifications & Widgets": "notifications", "Audio & Media": "audio",
    "Bluetooth & Devices": "bluetooth", "Network": "network", "AirDrop & Continuity": "airdrop",
    "Camera & Display": "camera", "Spotlight": "spotlight", "iCloud & Accounts": "icloud", "Photos": "photos",
    "Messages & Calls": "messages", "Keyboard, Clipboard & Fonts": "keyboard", "Siri & Intelligence": "siri",
    "Caches & Previews": "previews", "Location, Calendar & Home": "location", "Backup & Updates": "backup",
}
INTERRUPTIONS = {
    "Finder": "Finder windows will close and file copies in progress will stop.",
    "pboard": "The item you last copied will be lost.",
    "sharingd wifip2pd": "AirDrop transfers in progress will stop.",
    "replayd": "Screen recording and sharing in progress will stop.",
    "callservicesd": "Calls in progress may end.",
    "ContinuityCaptureAgent appleh13camerad cameracaptured": "Apps using the camera will lose video for a moment.",
    "coreaudiod audiomxd": "Sound will stop for a moment.",
    "bluetoothd": "Bluetooth devices will disconnect for a moment.",
    "airportd": "Wi-Fi will disconnect for a moment.",
    "nesessionmanager": "VPN connections will disconnect.",
    "AirPlayXPCHelper": "AirPlay will disconnect.",
    "hidd": "The keyboard and mouse will stop responding for a moment.",
    "backupd": "A backup in progress will stop.",
    "softwareupdated": "Update downloads in progress will stop.",
}
interruptions = {name: text for names, text in INTERRUPTIONS.items() for name in names.split()}

services, category = [], None
for line in (ROOT / "docs/SERVICES.md").read_text().splitlines():
    if line.startswith("## "):
        category = CATEGORIES[line[3:]]
    elif category and line.startswith("| ") and not line.startswith("| Name |"):
        name, process, summary, problems = (cell.strip() for cell in line.strip("|").split("|"))
        entry = dict(id=process, name=name, summary=summary.replace("'", "’"),
                     problems=[p.strip() for p in problems.split(",")], category=category,
                     risk="disruptive" if process in interruptions else "safe")
        if process in interruptions:
            entry["interruption"] = interruptions.pop(process)
        services.append(entry)
if interruptions:
    raise SystemExit(f"Not in SERVICES.md: {', '.join(interruptions)}")
out = ROOT / "Core/Sources/RestartCore/Resources/Catalog.json"
out.write_text(json.dumps(services, indent=1, ensure_ascii=False) + "\n")
print(len(services), "services")
