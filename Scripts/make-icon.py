#!/usr/bin/env python3
"""Draws the app icon: a gear whose ring is a restart arrow.

Writes the Icon Composer document (App/Resources/AppIcon.icon) and the menu bar template glyph.
Run from the repository root: python3 Scripts/make-icon.py
"""
import json, math, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOP, BOTTOM = "#A3A6AC", "#5E6167"
DARK_TOP, DARK_BOTTOM = "#E4E6EA", "#A3A6AC"


def polar(cx, cy, deg, rad):
    return cx + rad * math.cos(math.radians(deg)), cy + rad * math.sin(math.radians(deg))


def clockwise(points):
    """Every outline runs the same way, so overlapping shapes never punch holes in each other."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    return points if area > 0 else points[::-1]


def rounded(points, radius):
    out = []
    for i, p in enumerate(points):
        def toward(q):
            t = min(radius / math.dist(p, q), .5)
            return p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
        s, e = toward(points[i - 1]), toward(points[(i + 1) % len(points)])
        out.append(f"{'L' if i else 'M'}{s[0]:.1f} {s[1]:.1f}Q{p[0]:.1f} {p[1]:.1f} {e[0]:.1f} {e[1]:.1f}")
    return "".join(out) + "Z"


def dot(cx, cy, r):
    return f"M{cx+r} {cy}A{r} {r} 0 1 1 {cx-r} {cy}A{r} {r} 0 1 1 {cx+r} {cy}Z"


def cog(cx, cy, r, w, start, end, teeth, tooth_height, base, top, head, length):
    """A clockwise arrow band from `start` to `end` degrees with gear teeth on its outside."""
    o, i = r + w / 2, r - w / 2
    a, b, c, d = polar(cx, cy, start, o), polar(cx, cy, end, o), polar(cx, cy, end, i), polar(cx, cy, start, i)
    path = (f"M{a[0]:.1f} {a[1]:.1f}A{o} {o} 0 1 1 {b[0]:.1f} {b[1]:.1f}L{c[0]:.1f} {c[1]:.1f}"
            f"A{i} {i} 0 1 0 {d[0]:.1f} {d[1]:.1f}A{w/2} {w/2} 0 0 1 {a[0]:.1f} {a[1]:.1f}Z")
    t = math.radians(end + 90 + 12)
    m = polar(cx, cy, end - 3, r)
    tip = (m[0] + math.cos(t) * w * length, m[1] + math.sin(t) * w * length)
    n = (math.cos(t - math.pi / 2), math.sin(t - math.pi / 2))
    side = lambda s: (m[0] + n[0] * w * head * s, m[1] + n[1] * w * head * s)
    path += rounded(clockwise([side(1), tip, side(-1)]), w * .24)
    for deg in teeth:
        pts = [polar(cx, cy, deg - base, o - w * .2), polar(cx, cy, deg - top, o + tooth_height),
               polar(cx, cy, deg + top, o + tooth_height), polar(cx, cy, deg + base, o - w * .2)]
        path += rounded(clockwise(pts), tooth_height * .26)
    return path


def svg(body, size=1024):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">{body}</svg>\n'


def rgb(h):
    return "srgb:" + ",".join(f"{int(h[i:i+2], 16) / 255:.5f}" for i in (1, 3, 5)) + ",1.00000"


# App icon, on Icon Composer's 1024 canvas. Six teeth 45 degrees apart; the last two positions are the arrow.
COG = cog(512, 526, 246, 106, 8, 283, [30, 75, 120, 165, 210, 255], 66, 11, 7, 1.12, 1.62)
HUB = dot(512, 526, 69)

icon = ROOT / "App/Resources/AppIcon.icon"
(icon / "Assets").mkdir(parents=True, exist_ok=True)
(icon / "Assets" / "cog.svg").write_text(svg(f'<path fill="#FFFFFF" d="{COG}"/>'))
(icon / "Assets" / "hub.svg").write_text(svg(f'<path fill="#FFFFFF" d="{HUB}"/>'))
# In Dark the system colors the drawing with the background, and this gray is too dim on black.
dark_fill = [{"appearance": "dark", "value": {"linear-gradient": [rgb(DARK_TOP), rgb(DARK_BOTTOM)]}}]
group = lambda name: {"layers": [{"image-name": f"{name}.svg", "name": name, "glass": True,
                                  "fill-specializations": dark_fill}],
                      "shadow": {"kind": "neutral", "opacity": .5}, "specular": True,
                      "translucency": {"enabled": True, "value": .35}}
(icon / "icon.json").write_text(json.dumps({
    "fill": {"linear-gradient": [rgb(TOP), rgb(BOTTOM)]},
    "groups": [group("hub"), group("cog")],
    "supported-platforms": {"squares": ["macOS"]},
}, indent=2) + "\n")

design = ROOT / "docs" / "design" / "icon"
design.mkdir(parents=True, exist_ok=True)
(design / "app-icon-flat.svg").write_text(svg(
    f'<defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="{TOP}"/><stop offset="1" stop-color="{BOTTOM}"/></linearGradient></defs>'
    f'<rect width="1024" height="1024" rx="230" fill="url(#b)"/><path fill="#FFFFFF" d="{COG}{HUB}"/>'))

# Menu bar glyph: same idea, heavier and with fewer details so it survives at 18 points. Black, used as a template.
GLYPH = cog(50, 52, 26, 10, 15, 280, [50, 100, 150, 200, 250], 11, 12, 9, 1.35, 1.9) + dot(50, 52, 7)
# The view box is cropped to the drawing and centered on it, so the glyph is about 17 of its 18 points tall,
# like the icons next to it.
SIDE, LEFT, UPPER = 86, 2, 9.5
for path in (design / "menu-bar.svg", ROOT / "App/Resources/Assets.xcassets/MenuBarIcon.imageset/menu-bar.svg"):
    path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIDE}" height="{SIDE}" '
                    f'viewBox="{LEFT} {UPPER} {SIDE} {SIDE}"><path d="{GLYPH}"/></svg>\n')
