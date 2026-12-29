"""Draws the app icon concepts as SVG layers and wraps each one in an Icon Composer document."""
import json, math, pathlib
ROOT = pathlib.Path(__file__).parent

def rounded(points, radius):
    out = []
    n = len(points)
    for i, p in enumerate(points):
        a, b = points[i - 1], points[(i + 1) % n]
        def toward(q):
            d = math.dist(p, q); t = min(radius / d, .5)
            return p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
        s, e = toward(a), toward(b)
        out.append(f"{'L' if i else 'M'}{s[0]:.1f} {s[1]:.1f}Q{p[0]:.1f} {p[1]:.1f} {e[0]:.1f} {e[1]:.1f}")
    return "".join(out) + "Z"

def loop(cx, cy, r, w, start=8, end=292, head=1.25, length=1.75):
    """A clockwise restart arrow as filled outlines, no strokes."""
    at = lambda deg, rad: (cx + rad * math.cos(math.radians(deg)), cy + rad * math.sin(math.radians(deg)))
    o, i = r + w / 2, r - w / 2
    a, b, c, d = at(start, o), at(end, o), at(end, i), at(start, i)
    band = (f"M{a[0]:.1f} {a[1]:.1f}A{o} {o} 0 1 1 {b[0]:.1f} {b[1]:.1f}L{c[0]:.1f} {c[1]:.1f}"
            f"A{i} {i} 0 1 0 {d[0]:.1f} {d[1]:.1f}A{w/2} {w/2} 0 0 1 {a[0]:.1f} {a[1]:.1f}Z")
    t = math.radians(end + 90 + 14)
    m = at(end - 3, r)
    tip = (m[0] + math.cos(t) * w * length, m[1] + math.sin(t) * w * length)
    n = (math.cos(t - math.pi / 2), math.sin(t - math.pi / 2))
    p = lambda s: (m[0] + n[0] * w * head * s, m[1] + n[1] * w * head * s)
    return band + rounded(clockwise([p(1), tip, p(-1)]), w * .28)

def clockwise(points):
    """Every outline runs the same way, so overlapping shapes never punch holes in each other."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    return points if area > 0 else points[::-1]

def polar(cx, cy, deg, rad):
    return cx + rad * math.cos(math.radians(deg)), cy + rad * math.sin(math.radians(deg))

def hole(cx, cy, r):
    return f"M{cx+r} {cy}A{r} {r} 0 1 0 {cx-r} {cy}A{r} {r} 0 1 0 {cx+r} {cy}Z"

def dot(cx, cy, r):
    return f"M{cx+r} {cy}A{r} {r} 0 1 1 {cx-r} {cy}A{r} {r} 0 1 1 {cx+r} {cy}Z"

def tooth(cx, cy, deg, inner, outer, base, top, radius):
    pts = [polar(cx, cy, deg - base, inner), polar(cx, cy, deg - top, outer),
           polar(cx, cy, deg + top, outer), polar(cx, cy, deg + base, inner)]
    return rounded(clockwise(pts), radius)

def gear(cx, cy, body, outer, bore, teeth=8):
    path = dot(cx, cy, body)
    for k in range(teeth):
        path += tooth(cx, cy, k * 360 / teeth + 360 / teeth / 2, body - 14, outer, 15, 9, 12)
    return path + hole(cx, cy, bore)

def geared_loop(cx, cy, r, w, start, end, teeth):
    """The restart arrow itself is the gear: teeth sit on the outside of the band."""
    path = loop(cx, cy, r, w, start, end)
    for deg in teeth:
        path += tooth(cx, cy, deg, r + w / 2 - 14, r + w / 2 + 62, 10, 6.5, 14)
    return path

def pulse(points, w):
    """A heartbeat line as filled outlines: one capsule per segment."""
    path = ""
    for a, b in zip(points, points[1:]):
        d = math.dist(a, b); nx, ny = -(b[1] - a[1]) / d * w / 2, (b[0] - a[0]) / d * w / 2
        ux, uy = (b[0] - a[0]) / d * w / 2, (b[1] - a[1]) / d * w / 2
        pts = [(a[0] + nx - ux, a[1] + ny - uy), (b[0] + nx + ux, b[1] + ny + uy),
               (b[0] - nx + ux, b[1] - ny + uy), (a[0] - nx - ux, a[1] - ny - uy)]
        path += rounded(clockwise(pts), w / 2)
    return path

def rect(x, y, w, h, r):
    return (f"M{x+r} {y}H{x+w-r}A{r} {r} 0 0 1 {x+w} {y+r}V{y+h-r}A{r} {r} 0 0 1 {x+w-r} {y+h}"
            f"H{x+r}A{r} {r} 0 0 1 {x} {y+h-r}V{y+r}A{r} {r} 0 0 1 {x+r} {y}Z")

# name: (background top, bottom, groups front to back; each layer is (name, path, colour, opacity))
CONCEPTS = {
    "loop": ("#4DA3FF", "#0A4FE0", [
        [("tile", rect(412, 412, 200, 200, 58), "#FFFFFF", 1)],
        [("arrow", loop(512, 512, 262, 92), "#FFFFFF", 1)]]),
    "tiles": ("#3C4458", "#141824", [
        [("arrow", loop(655, 369, 100, 50), "#FFB02E", 1)],
        [("tiles", rect(236, 236, 252, 252, 74) + rect(236, 536, 252, 252, 74) + rect(536, 536, 252, 252, 74), "#FFFFFF", .85)]]),
    "row": ("#5B6BFF", "#2A1FB8", [
        [("arrow", loop(690, 512, 58, 30), "#3A34D6", 1)],
        [("selected", rect(172, 392, 680, 240, 84), "#FFFFFF", 1)],
        [("rows", rect(242, 206, 540, 136, 54) + rect(242, 682, 540, 136, 54), "#FFFFFF", .45)]]),
    "gear": ("#4DA3FF", "#0A4FE0", [
        [("gear", gear(512, 512, 104, 150, 44), "#FFFFFF", 1)],
        [("arrow", loop(512, 512, 272, 80), "#FFFFFF", 1)]]),
    "cog": ("#FFB23E", "#F0600A", [
        [("hub", dot(512, 512, 62), "#FFFFFF", 1)],
        [("cog", geared_loop(512, 512, 218, 92, 20, 285, [50, 95, 140, 185, 230]), "#FFFFFF", 1)]]),
    "power": ("#3BDC8C", "#0B8F5A", [
        [("bar", rect(467, 196, 90, 300, 45), "#FFFFFF", 1)],
        [("arrow", loop(512, 540, 236, 90, 318, 212, 1.1, 1.5), "#FFFFFF", 1)]]),
    "pulse": ("#7A6CFF", "#3A20C8", [
        [("pulse", pulse([(350, 512), (436, 512), (484, 404), (542, 620), (588, 512), (674, 512)], 44), "#FFFFFF", 1)],
        [("arrow", loop(512, 512, 272, 76), "#FFFFFF", 1)]]),
}

def rgb(h, a=1):
    return "srgb:" + ",".join(f"{int(h[i:i+2],16)/255:.5f}" for i in (1, 3, 5)) + f",{a:.5f}"

for name, (top, bottom, groups) in CONCEPTS.items():
    doc = ROOT / f"{name}.icon"; (doc / "Assets").mkdir(parents=True, exist_ok=True)
    flat, js = "", []
    for g in groups:
        layers = []
        for ln, d, col, op in g:
            path = f'<path fill="{col}" fill-opacity="{op}" d="{d}"/>'
            (doc / "Assets" / f"{ln}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{path}</svg>\n')
            layers.append({"image-name": f"{ln}.svg", "name": ln, "glass": True})
            flat = path + flat
        js.append({"layers": layers, "shadow": {"kind": "neutral", "opacity": .5}, "specular": True,
                   "translucency": {"enabled": True, "value": .35}})
    (doc / "icon.json").write_text(json.dumps({"fill": {"linear-gradient": [rgb(top), rgb(bottom)]}, "groups": js,
        "supported-platforms": {"squares": ["macOS"]}}, indent=2) + "\n")
    (ROOT / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient></defs>'
        f'<rect width="1024" height="1024" rx="230" fill="url(#b)"/>{flat}</svg>\n')
