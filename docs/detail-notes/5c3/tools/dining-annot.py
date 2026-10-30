"""annot.py RP.py SRC.svg OUT.svg x0 y0 x1 y1 [maxgap] [extra lines as x0,y0,x1,y1 ...]
Add magenta clearance lines (with their length in studs) to a sheet SVG: every gap below maxgap
between a dining item (or ledge, booth, bench, platform, station) inside the window and any other
main-floor obstacle (registered footprints, glass lines, the centre column, ring columns)."""
import importlib.util, io, contextlib, math, sys

rpf, src, out = sys.argv[1:4]
wx0, wy0, wx1, wy1 = map(float, sys.argv[4:8])
maxgap = float(sys.argv[8]) if len(sys.argv) > 8 else 7.0
extra = [tuple(map(float, a.split(","))) for a in sys.argv[9:]]

spec = importlib.util.spec_from_file_location("rpa", rpf)
rp = importlib.util.module_from_spec(spec)
argv = sys.argv
sys.argv = [rpf, "/dev/null"]
with contextlib.redirect_stdout(io.StringIO()):
    spec.loader.exec_module(rp)
    rp.build()
sys.argv = argv

OX, OY, SC = 150, 290, 4.5
X = lambda x: OX + x * SC
Y = lambda y: OY + (rp.PLATE - y) * SC

D = ("south dining table", "core-side table", "north dining table", "banquette table", "east wing table",
     "dining bench", "dining booth", "window ledge", "floor-seating platform", "soban + floor cushions",
     "service station")
items = [(o[1], o[3:]) for o in rp.OBST if o[0] == "main" and o[2] != "room"]
import os
only = os.environ.get("ONLY")
mine = [(n, r) for (n, r) in items if n in D and (not only or n == only) and r[2] >= wx0 and r[0] <= wx1 and r[3] >= wy0 and r[1] <= wy1]
rects, circles = rp.walk_obstacles("main")
others = [("o", tuple(r)) for r in rects]


def clamp(v, a, b):
    return max(a, min(b, v))


def rr(a, b):
    """Nearest points between rects a and b and the gap."""
    if a[2] < b[0]:
        xa, xb = a[2], b[0]
    elif b[2] < a[0]:
        xa, xb = a[0], b[2]
    else:
        lo, hi = max(a[0], b[0]), min(a[2], b[2]); xa = xb = (lo + hi) / 2
    if a[3] < b[1]:
        ya, yb = a[3], b[1]
    elif b[3] < a[1]:
        ya, yb = a[1], b[3]
    else:
        lo, hi = max(a[1], b[1]), min(a[3], b[3]); ya = yb = (lo + hi) / 2
    return (xa, ya, xb, yb), math.hypot(xb - xa, yb - ya)


def rc(a, c):
    cx, cy, r = c
    px, py = clamp(cx, a[0], a[2]), clamp(cy, a[1], a[3])
    d = math.hypot(px - cx, py - cy)
    if d == 0:
        return None, 0
    qx, qy = cx + (px - cx) * r / d, cy + (py - cy) * r / d
    return (px, py, qx, qy), d - r


def side(r):
    return 0 if r[2] <= rp.INT_X + 0.5 else (1 if r[2] <= rp.PORTAL_X1 + 0.5 else 2)


def blocked(seg, a, b):
    mx, my = (seg[0] + seg[2]) / 2, (seg[1] + seg[3]) / 2
    for (_, r) in items + others:
        if r in (a, b):
            continue
        if r[0] < mx < r[2] and r[1] < my < r[3]:
            return True
    return False


lines = []
seen = set()
for i, (n, a) in enumerate(mine):
    cands = []
    for (m, b) in [(nn, rr_) for (nn, rr_) in items] + others:
        if b == a:
            continue
        seg, g = rr(a, b)
        if side(a) != side(b) and b[2] - b[0] > 2 * rp.PLATE:
            pass
        if 0.05 < g < maxgap and not blocked(seg, a, b) and (b[0] < -rp.PLATE or side(a) == side(b) or
                                                            b[2] - b[0] < 2):
            if n == "dining booth" and m == "dining booth":
                continue
            cands.append((g, seg))
    for c in circles:
        seg, g = rc(a, c)
        if seg and 0.05 < g < maxgap and not blocked(seg, a, a):
            cands.append((g, seg))
    for (g, seg) in cands:
        key = tuple(round(v, 1) for v in seg)
        rkey = (key[2], key[3], key[0], key[1])
        if key in seen or rkey in seen:
            continue
        seen.add(key)
        lines.append((seg, g))
for (x0, y0, x1, y1) in extra:
    lines.append(((x0, y0, x1, y1), math.hypot(x1 - x0, y1 - y0)))

svg = open(src).read()
fs = 5.2
add = []
for (x0, y0, x1, y1), g in lines:
    add.append(f'<line x1="{X(x0):.2f}" y1="{Y(y0):.2f}" x2="{X(x1):.2f}" y2="{Y(y1):.2f}" stroke="#e0249a" '
               f'stroke-width="0.9"/>')
    for (x, y) in ((x0, y0), (x1, y1)):
        add.append(f'<circle cx="{X(x):.2f}" cy="{Y(y):.2f}" r="0.9" fill="#e0249a"/>')
    mx, my = (X(x0) + X(x1)) / 2, (Y(y0) + Y(y1)) / 2
    lab = f"{g:.1f}"
    add.append(f'<text x="{mx + 1.2:.2f}" y="{my - 1.2:.2f}" font-family="Helvetica,Arial,sans-serif" font-size="{fs}" '
               f'font-weight="700" fill="#e0249a" stroke="#ffffff" stroke-width="0.7" paint-order="stroke">{lab}</text>')
svg = svg.replace("</svg>", "\n".join(add) + "</svg>")
open(out, "w").write(svg)
print(out, len(lines), "lines")
