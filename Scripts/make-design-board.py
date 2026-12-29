import json, re, pathlib, sys
OUT = pathlib.Path(sys.argv[1]) / "project"; REPO = pathlib.Path(sys.argv[2])
GLYPH = re.search(r'd="([^"]+)"', (REPO / "docs/design/icon/menu-bar.svg").read_text()).group(1)
IMG = dict(default="fc04dd37dda14d4bded91d2cc862c05e", dark="8a42660290be299c42357dff18d0a181",
           tinted="85977c9c00336394220e39f995cdbc3f", clear="115359259b4a2ca523156e396819045e")
FONT = "-apple-system, 'SF Pro Text', system-ui, sans-serif"
BTN = "border: 0; margin: 0; font: inherit; color: inherit; text-align: left; cursor: default; "
P = {
 "window": '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M6.5 8.5h.01M9.5 8.5h.01"/>',
 "bell": '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
 "speaker": '<path d="M4 9.5h3l4-3.5v12l-4-3.5H4z"/><path d="M15 9a4 4 0 0 1 0 6M17.5 6.5a7.5 7.5 0 0 1 0 11"/>',
 "headphones": '<path d="M4 15v-3a8 8 0 0 1 16 0v3"/><rect x="3" y="14" width="4.5" height="6" rx="2"/><rect x="16.5" y="14" width="4.5" height="6" rx="2"/>',
 "wifi": '<path d="M3 9.5a13 13 0 0 1 18 0M6 13a8.5 8.5 0 0 1 12 0M9 16.5a4.2 4.2 0 0 1 6 0"/><path d="M12 19.5h.01"/>',
 "radio": '<circle cx="12" cy="12" r="1.5"/><path d="M8.5 8.5a5 5 0 0 0 0 7M15.5 8.5a5 5 0 0 1 0 7M5.5 5.5a9.2 9.2 0 0 0 0 13M18.5 5.5a9.2 9.2 0 0 1 0 13"/>',
 "camera": '<path d="M3 8.5a2 2 0 0 1 2-2h2.2l1.3-2h7l1.3 2H19a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><circle cx="12" cy="12.5" r="3.3"/>',
 "search": '<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5 5"/>',
 "cloud": '<path d="M7 18.5a4.5 4.5 0 0 1-.6-8.96 6 6 0 0 1 11.5 1.5A3.8 3.8 0 0 1 17.5 18.5z"/>',
 "photo": '<rect x="3" y="5" width="18" height="14" rx="3"/><circle cx="8.5" cy="10" r="1.5"/><path d="M4 17l5-4.5 3.5 3 3-2.5 4.5 4"/>',
 "message": '<path d="M12 4.5c-4.7 0-8.5 3.1-8.5 7 0 2.1 1.1 4 2.9 5.3L5.5 20l3.7-1.7c.9.2 1.8.3 2.8.3 4.7 0 8.5-3.1 8.5-7s-3.8-7.1-8.5-7.1z"/>',
 "keyboard": '<rect x="2.5" y="6" width="19" height="12" rx="3"/><path d="M6.5 10h.01M10 10h.01M14 10h.01M17.5 10h.01M8 14.5h8"/>',
 "sparkles": '<path d="M10 4l1.6 4.4L16 10l-4.4 1.6L10 16l-1.6-4.4L4 10l4.4-1.6zM17.5 14l.9 2.1 2.1.9-2.1.9-.9 2.1-.9-2.1-2.1-.9 2.1-.9z"/>',
 "eye": '<path d="M2.5 12s3.5-6.5 9.5-6.5 9.5 6.5 9.5 6.5-3.5 6.5-9.5 6.5S2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
 "location": '<path d="M20 4L4.5 10.8l6.3 2.4 2.4 6.3z"/>',
 "backup": '<path d="M4.5 12a7.5 7.5 0 1 1 2.2 5.3"/><path d="M4.5 7.5V12H9"/><path d="M12 8.5V12l2.5 1.5"/>',
 "restart": '<path d="M19 12a7 7 0 1 1-2.6-5.4"/><path d="M19.5 4v5H14.5"/>',
 "lock": '<rect x="5" y="11" width="14" height="9" rx="2.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
 "gear": '<circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="8" stroke-dasharray="3 3.3"/>',
 "check": '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
 "back": '<path d="M14.5 5.5L8 12l6.5 6.5"/>',
 "clear": '<path d="M8.5 8.5l7 7M15.5 8.5l-7 7"/>',
}
C = dict(blue="#0A84FF", red="#F0453A", pink="#F2385F", cyan="#3AA7E0", teal="#2FA8BE", gray="#7C7C84",
         orange="#F08A1A", green="#28B14C", purple="#A550E0", indigo="#5E5CE6")
CATS = [("Interface","window","blue"),("Notifications","bell","red"),("Audio","speaker","pink"),("Bluetooth","headphones","blue"),
        ("Network","wifi","cyan"),("AirDrop","radio","teal"),("Camera","camera","gray"),("Spotlight","search","gray"),
        ("iCloud","cloud","cyan"),("Photos","photo","orange"),("Messages","message","green"),("Keyboard","keyboard","gray"),
        ("Siri","sparkles","purple"),("Previews","eye","indigo"),("Location","location","blue"),("Backup","backup","green")]
T = {
 "dark": dict(desk="#1A1C2B", blob1="#5B3FD0", blob2="#C2572B", menu="rgba(52,52,58,0.78)", edge="rgba(255,255,255,0.16)",
              text="#FFFFFF", sub="rgba(255,255,255,0.68)", head="rgba(255,255,255,0.62)", fill="rgba(255,255,255,0.07)",
              fillsel="rgba(255,255,255,0.2)", field="rgba(255,255,255,0.09)", sep="rgba(255,255,255,0.16)", bar="rgba(20,20,26,0.55)",
              alert="rgba(48,48,54,0.92)", plain="rgba(255,255,255,0.14)"),
 "light": dict(desk="#C9D6EA", blob1="#F2B36B", blob2="#7FA8F0", menu="rgba(246,246,248,0.82)", edge="rgba(255,255,255,0.7)",
              text="#1D1D1F", sub="rgba(0,0,0,0.66)", head="rgba(0,0,0,0.6)", fill="rgba(0,0,0,0.05)",
              fillsel="rgba(0,0,0,0.14)", field="rgba(0,0,0,0.06)", sep="rgba(0,0,0,0.12)", bar="rgba(255,255,255,0.5)",
              alert="rgba(246,246,248,0.94)", plain="rgba(0,0,0,0.08)"),
}
SEL = "#0B62D6"

def ic(name, size=20, color="#FFFFFF", w=2):
    return (f'<svg aria-hidden="true" width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{color}" '
            f'stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" style="flex: none">{P[name]}</svg>')
def glyph(size, color):
    return f'<svg aria-hidden="true" width="{size}" height="{size}" viewBox="0 0 100 100" fill="{color}" style="flex: none"><path d="{GLYPH}"/></svg>'
def badge(icon, color, size=32):
    return (f'<span style="flex: none; width: {size}px; height: {size}px; border-radius: {round(size*.28)}px; background: {C[color]}; '
            f'display: flex; align-items: center; justify-content: center">{ic(icon, round(size*.62))}</span>')

def row(t, name, sub, icon, color, state="normal", trail=None):
    sel = state == "selected"; dim = state in ("dim", "locked")
    bg = SEL if sel else "transparent"; tc = "#FFFFFF" if sel else t["text"]; sc = "#FFFFFF" if sel else t["sub"]
    right = ""
    if sel: right = ic("restart", 20, "#FFFFFF")
    if trail == "lock": right = ic("lock", 17, "#FFFFFF" if sel else t["sub"])
    if trail and trail != "lock": right = f'<span style="flex: none; font-size: 12px; color: {sc}">{trail}</span>'
    return (f'<button type="button" style="{BTN}display: flex; align-items: center; gap: 12px; width: 100%; height: 50px; box-sizing: border-box; '
            f'padding: 0 14px 0 8px; border-radius: 12px; background: {bg}">'
            f'<span style="flex: none; display: flex; opacity: {0.45 if dim else 1}">{badge(icon, color)}</span>'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px">'
            f'<span style="font-size: 14px; font-weight: 600; color: {tc}; opacity: {0.6 if dim else 1}">{name}</span>'
            f'<span style="font-size: 12px; color: {sc}">{sub}</span></span>{right}</button>')
def tile(t, name, icon, color, sel=False):
    return (f'<button type="button" style="{BTN}display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 6px; '
            f'height: 70px; border-radius: 14px; background: {t["fillsel"] if sel else t["fill"]}">{badge(icon, color, 30)}'
            f'<span style="font-size: 11px; font-weight: 500; color: {t["text"]}">{name}</span></button>')
def header(t, text):
    return f'<div style="padding: 10px 10px 4px; font-size: 12px; font-weight: 600; color: {t["head"]}">{text}</div>'
def field(t, query=None):
    txt = (f'<span style="flex: 1; font-size: 14px; color: {t["text"]}">{query}</span>'
           f'<span style="flex: none; width: 16px; height: 16px; border-radius: 8px; background: {t["sub"]}; display: flex; align-items: center; justify-content: center">{ic("clear", 12, "#2A2A2E" if t is T["dark"] else "#FFFFFF", 2.6)}</span>'
           ) if query else f'<span style="flex: 1; font-size: 14px; color: {t["sub"]}">Search or Describe a Problem</span>'
    return (f'<div style="display: flex; align-items: center; gap: 8px; height: 32px; padding: 0 10px; margin: 2px 2px 4px; border-radius: 16px; '
            f'background: {t["field"]}">{ic("search", 16, t["sub"])}{txt}</div>')
def item(t, text, key=""):
    return (f'<button type="button" style="{BTN}display: flex; justify-content: space-between; width: 100%; padding: 5px 10px; background: transparent; '
            f'font-size: 13px; color: {t["text"]}"><span>{text}</span><span style="color: {t["sub"]}">{key}</span></button>')
def footer(t):
    return (f'<div style="height: 1px; margin: 6px 10px; background: {t["sep"]}"></div>'
            + item(t, '<span style="display: inline-block; width: 18px">✓</span>Open at Login').replace("✓", ic("check", 12, t["text"], 2.6))
            + item(t, '<span style="display: inline-block; width: 18px"></span>About killall-macos')
            + item(t, '<span style="display: inline-block; width: 18px"></span>Quit killall-macos', "⌘Q"))
def menu(t, body, foot=True):
    return (f'<div style="position: absolute; top: 34px; right: 40px; width: 400px; box-sizing: border-box; padding: 8px; border-radius: 18px; '
            f'background: {t["menu"]}; border: 1px solid {t["edge"]}; box-shadow: 0 18px 50px rgba(0,0,0,0.35); '
            f'backdrop-filter: blur(40px) saturate(1.6); -webkit-backdrop-filter: blur(40px) saturate(1.6); display: flex; flex-direction: column">'
            f'{body}{footer(t) if foot else ""}</div>')
def desk(t, w, h, inner, bar=True):
    strip = (f'<div style="position: absolute; top: 0; left: 0; right: 0; height: 28px; background: {t["bar"]}; display: flex; justify-content: flex-end; '
             f'align-items: center; padding: 0 52px; box-sizing: border-box"><span style="display: flex; padding: 3px 9px; border-radius: 7px; '
             f'background: {t["plain"]}">{glyph(18, t["text"])}</span></div>') if bar else ""
    return (f'<div style="position: relative; width: {w}px; height: {h}px; overflow: hidden; background: {t["desk"]}; font-family: {FONT}">'
            f'<div aria-hidden="true" style="position: absolute; left: -80px; top: 120px; width: 380px; height: 380px; border-radius: 190px; background: {t["blob1"]}; filter: blur(90px); opacity: 0.7"></div>'
            f'<div aria-hidden="true" style="position: absolute; right: -100px; bottom: -60px; width: 360px; height: 360px; border-radius: 180px; background: {t["blob2"]}; filter: blur(100px); opacity: 0.6"></div>'
            f'{strip}{inner}</div>')

def page(title, w, h, body):
    return f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<style>
body{{margin:0}}
button:focus-visible{{outline:2px solid #0A84FF;outline-offset:2px}}
</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
'''

boards, order, notes = {}, [], {}
BODIES = []
def add(path, title, x, y, w, h, body):
    BODIES.append((title, body)); (OUT / path).write_text(page(title, w, h, body)); boards[path] = dict(x=x, y=y, w=w, h=h, title=title); order.append(path)

def home(t, selected=None):
    fav = [("Notification Center","Fixes notifications that won’t close","bell","red"),("Audio","Fixes missing or crackling sound","speaker","pink"),
           ("Bluetooth","Fixes Bluetooth connection problems","headphones","blue"),("Dock","Fixes a frozen Dock","window","blue")]
    rows = "".join(row(t, *f) for f in fav)
    tiles = "".join(tile(t, *c) for c in CATS)
    return menu(t, field(t) + header(t, "Favorites") + rows + header(t, "Categories")
                + f'<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; padding: 2px">{tiles}</div>')
def results(t):
    return menu(t, field(t, "no sound") + row(t, "Audio", "Fixes missing or crackling sound", "speaker", "pink", "selected")
                + row(t, "System Sounds", "Fixes missing alert sounds", "speaker", "pink")
                + row(t, "Audio Routing", "Fixes sound on wrong device", "speaker", "pink"))

D, L = T["dark"], T["light"]
add("Main.dc.html", "Home", 0, 0, 480, 800, desk(D, 480, 800, home(D)))
add("Search.dc.html", "Search results", 560, 0, 480, 340, desk(D, 480, 340, results(D)))
cat = (field(D) + f'<button type="button" style="{BTN}display: flex; align-items: center; gap: 4px; padding: 8px 6px 4px; background: transparent; font-size: 12px; font-weight: 600; color: {D["head"]}">{ic("back", 13, D["head"], 2.6)}Audio &amp; Media</button>'
       + row(D, "Audio", "Fixes missing or crackling sound", "speaker", "pink", "selected")
       + row(D, "Audio Routing", "Fixes sound on wrong device", "speaker", "pink")
       + row(D, "System Sounds", "Fixes missing alert sounds", "speaker", "pink")
       + row(D, "Media Controls", "Fixes unresponsive play and pause", "speaker", "pink")
       + row(D, "Now Playing", "Fixes stuck Now Playing info", "speaker", "pink", "dim", "Not Running")
       + f'<div style="height: 1px; margin: 6px 10px; background: {D["sep"]}"></div>'
       + row(D, "Restart All", "Restarts 3 safe services in this category", "restart", "gray"))
add("Category.dc.html", "Inside a category", 1120, 0, 480, 570, desk(D, 480, 570, menu(D, cat)))
add("NoResults.dc.html", "No results", 1680, 0, 480, 300, desk(D, 480, 300, menu(D, field(D, "printer jam")
    + f'<div style="padding: 26px 0 22px; text-align: center; font-size: 13px; color: {D["sub"]}">No Results</div>')))
other = (field(D, "window") + row(D, "Window Manager", "Fixes Stage Manager and tiling", "window", "blue", "selected")
         + row(D, "Finder", "Fixes frozen Finder windows", "window", "blue") + header(D, "Other Services")
         + row(D, "WindowManagerHelper", "Background macOS service", "gear", "gray")
         + row(D, "WindowServer", "Can’t be restarted: ends your session", "gear", "gray", "locked", "lock"))
add("OtherServices.dc.html", "Search with Other Services", 2240, 0, 480, 440, desk(D, 480, 440, menu(D, other)))

def label(text, t=D):
    return f'<div style="padding: 14px 10px 2px; font-size: 11px; font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase; color: {t["head"]}">{text}</div>'
states = (label("Ready") + row(D, "Dock", "Fixes a frozen Dock", "window", "blue")
          + label("Selected by pointer or arrow keys") + row(D, "Dock", "Fixes a frozen Dock", "window", "blue", "selected")
          + label("Not running: dimmed, stays in the list") + row(D, "Siri", "Fixes a stuck Siri window", "sparkles", "purple", "dim", "Not Running")
          + label("System service before the one-time approval") + row(D, "Audio", "Needs one-time approval", "speaker", "pink", "normal", "lock")
          + label("Missing on this macOS version") + row(D, "Live Activities", "Not available on this Mac", "bell", "red", "dim")
          + label("Locked: can never be restarted") + row(D, "WindowServer", "Can’t be restarted: ends your session", "gear", "gray", "locked", "lock")
          + label("Other Services: no written description") + row(D, "syncdefaultsd", "Background macOS service", "gear", "gray")
          + label("Category tile: ready and selected")
          + f'<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; padding: 6px 2px 2px">{tile(D,"Network","wifi","cyan")}{tile(D,"AirDrop","radio","teal",True)}{tile(D,"Camera","camera","gray")}{tile(D,"Spotlight","search","gray")}</div>')
add("RowStates.dc.html", "Row and tile states", 0, 1300, 480, 770, desk(D, 480, 770, menu(D, states, False).replace("top: 34px", "top: 24px"), False))

def strip(t, content, cap, note):
    return (f'<div style="display: flex; align-items: center; gap: 18px"><div style="flex: none; width: 132px; height: 28px; border-radius: 8px; background: {t["bar"]}; '
            f'border: 1px solid {t["edge"]}; display: flex; align-items: center; justify-content: center">{content}</div>'
            f'<div style="display: flex; flex-direction: column; gap: 2px"><span style="font-size: 14px; font-weight: 600; color: {t["text"]}">{cap}</span>'
            f'<span style="font-size: 12px; color: {t["sub"]}">{note}</span></div></div>')
okc = (f'<svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
       f'<circle cx="12" cy="12" r="9"/><path d="M7.5 12.5l3 3 6-6.5"/></svg>')
status = (f'<div style="position: absolute; inset: 0; padding: 36px 40px; box-sizing: border-box; display: flex; flex-direction: column; gap: 26px">'
          + strip(D, glyph(18, "#FFFFFF"), "Idle", "Template image; tints with the menu bar")
          + strip(D, f'<span style="display: flex; padding: 3px 9px; border-radius: 7px; background: {D["plain"]}">{glyph(18, "#FFFFFF")}</span>', "Menu Open", "Standard highlighted status item")
          + strip(D, f'<span style="display: flex; opacity: 0.5">{glyph(18, "#FFFFFF")}</span>', "Restarting", "Fades in and out; holds dimmed with Reduce Motion")
          + strip(D, okc, "Restarted", "Checkmark for 1.5 seconds, tooltip “Audio Restarted”")
          + strip(D, okc, "Starts When Needed", "Same checkmark, tooltip “Siri Starts When Needed”")
          + strip(D, glyph(18, "#FFFFFF"), "Failed", "Icon returns to idle; an alert explains why")
          + '</div>')
add("StatusItem.dc.html", "Menu bar icon states", 560, 1300, 520, 420, desk(D, 520, 420, status, False))

def alert(t, title, text, primary, secondary=None, stacked=False):
    b2 = (f'<button type="button" style="{BTN}flex: 1 0 32px; height: 32px; border-radius: 16px; background: {t["plain"]}; text-align: center; font-size: 13px; color: {t["text"]}">{secondary}</button>') if secondary else ""
    return (f'<div style="position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); width: 280px; box-sizing: border-box; padding: 22px 18px 18px; border-radius: 26px; '
            f'background: {t["alert"]}; border: 1px solid {t["edge"]}; box-shadow: 0 20px 60px rgba(0,0,0,0.4); display: flex; flex-direction: column; align-items: center; gap: 10px">'
            f'<img src="/_blob/{IMG["default"]}" alt="killall-macos app icon" style="width: 64px; height: 64px">'
            f'<div style="font-size: 14px; font-weight: 700; text-align: center; color: {t["text"]}">{title}</div>'
            f'<div style="font-size: 12px; line-height: 1.4; text-align: center; color: {t["sub"]}; white-space: pre-line">{text}</div>'
            f'<div style="display: flex; flex-direction: {"column-reverse" if stacked else "row"}; gap: 8px; width: 100%; margin-top: 8px">{b2}'
            f'<button type="button" style="{BTN}flex: 1 0 32px; height: 32px; border-radius: 16px; background: {SEL}; text-align: center; font-size: 13px; font-weight: 500; color: #FFFFFF">{primary}</button></div></div>')
for k, (path, title, a) in enumerate([
    ("AlertConfirm.dc.html", "Alert: confirm a disruptive restart", alert(D, "Restart Finder?", "Finder windows will close and file copies in progress will stop.", "Restart", "Cancel")),
    ("AlertHelper.dc.html", "Alert: one-time approval", alert(D, "Allow Restarting System Services?", "Audio is a system service. Approve killall-macos once in System Settings and system services restart without a password.", "Open System Settings", "Not Now", True)),
    ("AlertFailure.dc.html", "Alert: restart failed", alert(D, "Audio Couldn’t Be Restarted", "The service is still running and didn’t respond to the request.", "OK")),
    ("AlertRestartAll.dc.html", "Alert: Restart All with failures", alert(D, "2 Services Couldn’t Be Restarted", "Wallpaper\nMenu Bar\n\nThe other 4 services in Interface restarted.", "OK"))]):
    add(path, title, k * 460, 2500, 380, 380, desk(D, 380, 380, a, False))

add("HomeLight.dc.html", "Home, light mode", 0, 3300, 480, 800, desk(L, 480, 800, home(L)))
add("SearchLight.dc.html", "Search results, light mode", 560, 3300, 480, 340, desk(L, 480, 340, results(L)))

def shot(key, name):
    return (f'<div style="display: flex; flex-direction: column; align-items: center; gap: 10px"><img src="/_blob/{IMG[key]}" alt="App icon, {name} appearance" style="width: 180px; height: 180px">'
            f'<span style="font-size: 13px; font-weight: 600; color: #1D1D1F">{name}</span></div>')
sizes = "".join(f'<span style="display: flex; flex-direction: column; align-items: center; gap: 6px">{glyph(s, "#1D1D1F")}<span style="font-size: 11px; color: #4A4A4F">{s} pt</span></span>' for s in (16, 18, 22, 36))
iconb = (f'<div style="width: 1180px; height: 400px; box-sizing: border-box; padding: 40px; background: #E4E5EA; font-family: {FONT}; display: flex; flex-direction: column; gap: 28px">'
         f'<div style="display: flex; gap: 36px">{shot("default","Default")}{shot("dark","Dark")}{shot("tinted","Tinted")}{shot("clear","Clear")}'
         f'<div style="flex: 1; display: flex; flex-direction: column; justify-content: center; gap: 16px; padding-left: 20px"><span style="font-size: 13px; font-weight: 600; color: #1D1D1F">Menu bar template</span>'
         f'<div style="display: flex; align-items: flex-end; gap: 22px">{sizes}</div></div></div>'
         f'<div style="font-size: 13px; line-height: 1.5; color: #3A3A3F; max-width: 760px">A gear whose ring is a restart arrow: the service and the restart are one shape. Two layers in Icon Composer, the cog and its hub, on an orange gradient.</div></div>')
add("AppIcon.dc.html", "App icon", 0, 4400, 1180, 400, iconb)

for i, (y, text) in enumerate([(-300, "Menu"), (1000, "States"), (2200, "Alerts"), (3000, "Light mode"), (4100, "App icon")]):
    notes[f"t{i}"] = dict(x=0, y=y, text=text, kind="title1", maxW=1800)
(OUT / "canvas.json").write_text(json.dumps(dict(v=3, createdOnFiles=dict(v=1, at="2026-12-29T11:10:00Z"), title="Menu bar app screens and states",
    launch=dict(view="canvas"), pages=[], boards=boards, order=order, notes=notes, designSystems=[]), indent=1))
print(len(order), "artboards")

import base64
html = "".join(f'<figure style="margin: 0"><figcaption style="font: 600 13px {FONT}; color: #ddd; padding: 0 0 8px">{t}</figcaption>{b}</figure>' for t, b in BODIES)
for k, v in IMG.items():
    f = {"default":"Default","dark":"Dark","tinted":"TintedDark","clear":"ClearLight"}[k]
    html = html.replace(f"/_blob/{v}", f"icon/app-icon-{k}.png")
(REPO / "docs/design/screens.html").write_text(f'<!doctype html><html lang="en"><meta charset="utf-8"><title>Screens and states</title><body style="margin: 0; padding: 32px; background: #101014; display: flex; flex-wrap: wrap; gap: 40px; align-items: flex-start">{html}</body></html>\n')
