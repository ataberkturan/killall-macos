#!/usr/bin/env python3
"""Turns docs/SERVICES.md and this Mac's launchd property lists into Catalog.json.

Texts and risk come from SERVICES.md. For every service the script looks up the launchd jobs that run
its executable, so that the app can find the job again on any Mac by label. It stops when a service has
no job on this Mac: correct SERVICES.md or the tables below, never the JSON.
It also writes AllowedSystemJobs.swift, the catalog's system labels, which is all the helper agrees to stop.
Run from the repository root, on the newest macOS the app supports: python3 Scripts/make-catalog.py
"""
import json, os, pathlib, plistlib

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
# Services that stay stopped after a restart until someone does this. See docs/COMPATIBILITY.md.
START_HINTS = {"imagent": "Open Messages to start it"}
# The Root column of the PRD's catalog table: the daemon is restarted, through the helper.
SYSTEM = set("""coreaudiod audiomxd systemsoundserverd mediaremoted bluetoothd BTLEServer usbmuxd airportd mDNSResponder
    mDNSResponderHelper symptomsd nesessionmanager AirPlayXPCHelper wifip2pd appleh13camerad cameracaptured corebrightnessd
    mds apsd hidd modelmanagerd iconservicesd cfprefsd lsd locationd backupd softwareupdated""".split())
# These run once for the Mac and once for each user, and a stuck one can be either. Both are restarted.
BOTH = {"cfprefsd", "lsd"}
DIRECTORIES = [
    ("user", "/System/Library/LaunchAgents"), ("system", "/System/Library/LaunchDaemons"),
    ("user", "/Library/Apple/System/Library/LaunchAgents"), ("system", "/Library/Apple/System/Library/LaunchDaemons"),
]


def launchd_jobs():
    """Process name -> [(domain, label)], in directory order."""
    jobs = {}
    for domain, directory in DIRECTORIES:
        for path in sorted(pathlib.Path(directory).glob("*.plist")):
            try:
                plist = plistlib.loads(path.read_bytes())
            except Exception:
                continue  # com.apple.familycircled.plist is not well-formed on macOS 27.0.1
            program = plist.get("Program") or (plist.get("ProgramArguments") or [None])[0]
            label = plist.get("Label")
            if program and label and (domain, label) not in jobs.setdefault(os.path.basename(program), []):
                jobs[os.path.basename(program)].append((domain, label))
    return jobs


interruptions = {name: text for names, text in INTERRUPTIONS.items() for name in names.split()}
jobs, unused = launchd_jobs(), set(SYSTEM)
services, category = [], None
for line in (ROOT / "docs/SERVICES.md").read_text().splitlines():
    if line.startswith("## "):
        category = CATEGORIES[line[3:]]
    elif category and line.startswith("| ") and not line.startswith("| Name |"):
        name, process, summary, problems = (cell.strip() for cell in line.strip("|").split("|"))
        domains = {"user", "system"} if process in BOTH else {"system"} if process in SYSTEM else {"user"}
        own = [dict(label=label, domain=domain) for domain, label in jobs.get(process, []) if domain in domains]
        if {job["domain"] for job in own} != domains:
            raise SystemExit(f"{process}: no launchd job on this Mac for {sorted(domains)}")
        unused.discard(process)
        entry = dict(id=process, name=name, summary=summary.replace("'", "’"),
                     problems=[p.strip() for p in problems.split(",")], category=category,
                     risk="disruptive" if process in interruptions else "safe", jobs=own)
        if process in interruptions:
            entry["interruption"] = interruptions.pop(process)
        if process in START_HINTS:
            entry["startHint"] = START_HINTS[process]
        services.append(entry)
if interruptions or unused:
    raise SystemExit(f"Not in SERVICES.md: {', '.join(sorted(set(interruptions) | unused))}")
out = ROOT / "Core/Sources/RestartCore/Resources/Catalog.json"
out.write_text(json.dumps(services, indent=1, ensure_ascii=False) + "\n")
allowed = sorted({job["label"] for s in services for job in s["jobs"] if job["domain"] == "system"})
(ROOT / "Core/Sources/ServiceControl/Rules/AllowedSystemJobs.swift").write_text(
    "// Generated by Scripts/make-catalog.py from docs/SERVICES.md. Don't edit it by hand.\n\n"
    "/// The only system jobs the helper stops: the ones the catalog names. The helper compiles this list in, so\n"
    "/// nothing a client sends can add to it, and a daemon Apple ships later is refused until it is added here.\n"
    "public enum AllowedSystemJobs {\n    // MARK: - Properties\n    public static let labels: Set<String> = [\n"
    + "".join(f'        "{label}",\n' for label in allowed) + "    ]\n}\n")
print(len(services), "services,", sum(len(s["jobs"]) for s in services), "jobs,", len(allowed), "allowed system jobs")
