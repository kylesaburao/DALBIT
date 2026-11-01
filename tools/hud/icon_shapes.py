#!/usr/bin/env python3
"""Generates studio/player/client/HudIconShapes.luau, the HUD icons as GUI shapes (brief 36, answer 4: icons are drawn
from frames and strokes, no image uploads), from the spec's ICONS in docs/ui-spec/moonlight-hud/source/generator/kit.py.

kit.py is parsed, never imported (it makes a directory when it loads): the ICONS assignment alone is evaluated with
`range` as its only builtin, which runs the gear's generated teeth. The grid comes from kit.py's own `viewBox`.

Each glyph's SVG elements become shapes on that grid:
  - <circle cx cy r>                           -> a ring {cx, cy, r};
  - <rect x y width height rx transform?>      -> a ring rect {x, y, w, h, rx, rot}: x, y the top-left of the rect
    before its rotation, which turns it about its own centre by rot degrees (a rotate(a cx cy) about another point
    moves the rect's centre first);
  - <path d>, <ellipse>                        -> line segments {x1, y1, x2, y2}: M L H V C S Q T A Z, absolute and
    relative, curves and arcs flattened to within FLATNESS grid units of the true curve;
  - a subpath shorter than DOT_LENGTH (the spec's "h.01" dots)  -> a dot {x, y}.
Numbers are rounded to DECIMALS places. The output is deterministic (kit.py's glyph order).

Run from the repo root:
    python3 tools/hud/icon_shapes.py           writes studio/player/client/HudIconShapes.luau
    python3 tools/hud/icon_shapes.py --check   fails if the committed file differs from a fresh generation
    python3 tools/hud/icon_shapes.py --stats   prints each glyph's segment count, the max and the total
Python standard library only.
"""
import argparse
import ast
import math
import os
import re
import sys
import xml.etree.ElementTree as ET

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
KIT_PY = os.path.join(REPO, "docs", "ui-spec", "moonlight-hud", "source", "generator", "kit.py")
OUT = os.path.join(REPO, "studio", "player", "client", "HudIconShapes.luau")
SELF = "tools/hud/icon_shapes.py"
SPEC = "docs/ui-spec/moonlight-hud/source/generator/kit.py"

FLATNESS = 0.1  # grid units: a flattened curve stays this close to the true one (0.14 px at the 34 px icon)
DOT_LENGTH = 0.05  # grid units: a subpath shorter than this is a dot
DECIMALS = 3
COLUMN_WIDTH = 120  # stylua.toml's column_width
TAB_WIDTH = 4  # stylua.toml's indent_width

NUMBER = re.compile(r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")
TOKEN = re.compile(r"[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")
FLAG = re.compile(r"\s*,?\s*([01])")
ARITY = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0}


# ---------------------------------------------------------------- kit.py, parsed
def load_kit():
    with open(KIT_PY, encoding="utf-8") as f:
        source = f.read()
    tree = ast.parse(source, KIT_PY)
    icons_node = None
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "ICONS" for t in node.targets):
            icons_node = node
    if icons_node is None:
        sys.exit(f"{SELF}: no ICONS assignment in {SPEC}")
    scope = {"__builtins__": {"range": range}}
    exec(compile(ast.Module(body=[icons_node], type_ignores=[]), KIT_PY, "exec"), scope)
    view = re.search(r'viewBox="0 0 (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)"', source)
    if view is None or view.group(1) != view.group(2):
        sys.exit(f"{SELF}: no square viewBox in {SPEC}")
    return scope["ICONS"], float(view.group(1))


# ---------------------------------------------------------------- geometry
def flatten_cubic(p0, p1, p2, p3, out, depth=0):
    """Appends points after p0 up to p3 along the cubic, subdivided until flat."""
    ux, uy = p3[0] - p0[0], p3[1] - p0[1]
    chord = math.hypot(ux, uy)

    def dist(p):
        if chord < 1e-12:
            return math.hypot(p[0] - p0[0], p[1] - p0[1])
        return abs((p[0] - p0[0]) * uy - (p[1] - p0[1]) * ux) / chord

    if depth >= 12 or max(dist(p1), dist(p2)) * 0.75 <= FLATNESS:
        out.append(p3)
        return

    def mid(a, b):
        return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)

    a, b, c = mid(p0, p1), mid(p1, p2), mid(p2, p3)
    d, e = mid(a, b), mid(b, c)
    m = mid(d, e)
    flatten_cubic(p0, a, d, m, out, depth + 1)
    flatten_cubic(m, e, c, p3, out, depth + 1)


def arc_steps(radius, sweep):
    if radius <= FLATNESS:
        return 1
    step = 2 * math.acos(1 - FLATNESS / radius)
    return max(1, math.ceil(abs(sweep) / step))


def ellipse_points(cx, cy, rx, ry, phi, theta1, sweep):
    """The points after the start along an elliptical arc (phi in radians)."""
    n = arc_steps(max(rx, ry), sweep)
    cp, sp = math.cos(phi), math.sin(phi)
    pts = []
    for i in range(1, n + 1):
        t = theta1 + sweep * i / n
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((cx + cp * x - sp * y, cy + sp * x + cp * y))
    return pts


def flatten_arc(p0, rx, ry, angle, large, sweep_flag, p1):
    """SVG's endpoint arc to centre form (SVG 1.1 appendix F.6.5), flattened: the points after p0."""
    rx, ry = abs(rx), abs(ry)
    if rx < 1e-12 or ry < 1e-12 or (p0[0] == p1[0] and p0[1] == p1[1]):
        return [p1]
    phi = math.radians(angle)
    cp, sp = math.cos(phi), math.sin(phi)
    dx, dy = (p0[0] - p1[0]) / 2, (p0[1] - p1[1]) / 2
    x1, y1 = cp * dx + sp * dy, -sp * dx + cp * dy
    lam = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
    den = rx * rx * y1 * y1 + ry * ry * x1 * x1
    coef = math.sqrt(max(0.0, num / den)) * (-1 if large == sweep_flag else 1)
    cxp, cyp = coef * rx * y1 / ry, -coef * ry * x1 / rx
    cx = cp * cxp - sp * cyp + (p0[0] + p1[0]) / 2
    cy = sp * cxp + cp * cyp + (p0[1] + p1[1]) / 2
    ux, uy = (x1 - cxp) / rx, (y1 - cyp) / ry
    vx, vy = (-x1 - cxp) / rx, (-y1 - cyp) / ry
    theta1 = math.atan2(uy, ux)
    sweep = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
    if not sweep_flag and sweep > 0:
        sweep -= 2 * math.pi
    elif sweep_flag and sweep < 0:
        sweep += 2 * math.pi
    pts = ellipse_points(cx, cy, rx, ry, phi, theta1, sweep)
    pts[-1] = p1
    return pts


# ---------------------------------------------------------------- paths
def tokenize(d):
    """[(command, [args])]: implicit repeats split out, arc flags read as single digits."""
    out, pos, cmd = [], 0, None
    while True:
        m = TOKEN.search(d, pos)
        if m is None:
            break
        tok = m.group(0)
        if tok.isalpha():
            cmd, pos = tok, m.end()
            if cmd in "Zz":
                out.append((cmd, []))
                cmd = None
            continue
        if cmd is None:
            sys.exit(f"{SELF}: a number with no command in path {d!r}")
        args = []
        for i in range(ARITY[cmd.upper()]):
            if cmd in "Aa" and i in (3, 4):
                f = FLAG.match(d, pos)
                if f is None:
                    sys.exit(f"{SELF}: a bad arc flag in path {d!r}")
                args.append(float(f.group(1)))
                pos = f.end()
                continue
            n = NUMBER.search(d, pos)
            if n is None:
                sys.exit(f"{SELF}: path {d!r} ends inside a {cmd}")
            args.append(float(n.group(0)))
            pos = n.end()
        out.append((cmd, args))
        if cmd == "M":
            cmd = "L"
        elif cmd == "m":
            cmd = "l"
    return out


def path_subpaths(d):
    """The path as polylines (lists of points), one per subpath."""
    subs, current = [], []
    cur, start = (0.0, 0.0), (0.0, 0.0)
    last_ctrl, last_cmd = None, None
    for cmd, a in tokenize(d):
        up, rel = cmd.upper(), cmd.islower()
        ox, oy = cur if rel else (0.0, 0.0)
        if up == "M":
            if len(current) > 1:
                subs.append(current)
            cur = (ox + a[0], oy + a[1])
            start, current = cur, [cur]
        elif up == "Z":
            current.append(start)
            subs.append(current)
            cur, current = start, [start]
        elif up == "L":
            cur = (ox + a[0], oy + a[1])
            current.append(cur)
        elif up == "H":
            cur = ((cur[0] if rel else 0.0) + a[0], cur[1])
            current.append(cur)
        elif up == "V":
            cur = (cur[0], (cur[1] if rel else 0.0) + a[0])
            current.append(cur)
        elif up in "CS":
            if up == "C":
                c1 = (ox + a[0], oy + a[1])
                c2, end = (ox + a[2], oy + a[3]), (ox + a[4], oy + a[5])
            else:
                c1 = cur if last_cmd not in ("C", "S") else (2 * cur[0] - last_ctrl[0], 2 * cur[1] - last_ctrl[1])
                c2, end = (ox + a[0], oy + a[1]), (ox + a[2], oy + a[3])
            flatten_cubic(cur, c1, c2, end, current)
            last_ctrl, cur = c2, end
        elif up in "QT":
            if up == "Q":
                q, end = (ox + a[0], oy + a[1]), (ox + a[2], oy + a[3])
            else:
                q = cur if last_cmd not in ("Q", "T") else (2 * cur[0] - last_ctrl[0], 2 * cur[1] - last_ctrl[1])
                end = (ox + a[0], oy + a[1])
            c1 = (cur[0] + 2 / 3 * (q[0] - cur[0]), cur[1] + 2 / 3 * (q[1] - cur[1]))
            c2 = (end[0] + 2 / 3 * (q[0] - end[0]), end[1] + 2 / 3 * (q[1] - end[1]))
            flatten_cubic(cur, c1, c2, end, current)
            last_ctrl, cur = q, end
        elif up == "A":
            end = (ox + a[5], oy + a[6])
            current.extend(flatten_arc(cur, a[0], a[1], a[2], a[3] != 0, a[4] != 0, end))
            cur = end
        last_cmd = up
    if len(current) > 1:
        subs.append(current)
    return subs


def ellipse_subpath(cx, cy, rx, ry):
    pts = ellipse_points(cx, cy, rx, ry, 0.0, 0.0, 2 * math.pi)
    return [pts[-1]] + pts


# ---------------------------------------------------------------- glyphs
def num(el, name, default=None):
    v = el.get(name)
    if v is None:
        if default is None:
            sys.exit(f"{SELF}: <{el.tag}> without {name}")
        return default
    return float(v)


def rect_shape(el):
    x, y, w, h = num(el, "x"), num(el, "y"), num(el, "width"), num(el, "height")
    rx = num(el, "rx", 0.0)
    rot = 0.0
    transform = el.get("transform")
    if transform is not None:
        m = re.fullmatch(r"\s*rotate\(([^)]*)\)\s*", transform)
        if m is None:
            sys.exit(f"{SELF}: a rect transform other than rotate: {transform!r}")
        args = [float(v) for v in NUMBER.findall(m.group(1))]
        rot = args[0]
        if len(args) == 3:
            px, py = args[1], args[2]
            cx, cy = x + w / 2, y + h / 2
            t = math.radians(rot)
            ncx = px + (cx - px) * math.cos(t) - (cy - py) * math.sin(t)
            ncy = py + (cx - px) * math.sin(t) + (cy - py) * math.cos(t)
            x, y = ncx - w / 2, ncy - h / 2
    return (x, y, w, h, rx, rot)


def add_polyline(pts, shapes):
    length = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts, pts[1:]))
    if length < DOT_LENGTH:
        shapes["dots"].append(pts[0])
        return
    for a, b in zip(pts, pts[1:]):
        if math.hypot(b[0] - a[0], b[1] - a[1]) > 1e-9:
            shapes["lines"].append((a[0], a[1], b[0], b[1]))


def glyph_shapes(name, svg):
    shapes = {"rings": [], "rects": [], "lines": [], "dots": []}
    for el in ET.fromstring(f"<g>{svg}</g>"):
        if el.tag == "circle":
            shapes["rings"].append((num(el, "cx"), num(el, "cy"), num(el, "r")))
        elif el.tag == "rect":
            shapes["rects"].append(rect_shape(el))
        elif el.tag == "ellipse":
            add_polyline(ellipse_subpath(num(el, "cx"), num(el, "cy"), num(el, "rx"), num(el, "ry")), shapes)
        elif el.tag == "path":
            for sub in path_subpaths(el.get("d", "")):
                add_polyline(sub, shapes)
        else:
            sys.exit(f"{SELF}: glyph {name} has an element this tool doesn't draw: <{el.tag}>")
    return shapes


# ---------------------------------------------------------------- Luau
def fmt(v):
    s = f"{round(v, DECIMALS):.{DECIMALS}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def width(line):
    return sum(TAB_WIDTH if ch == "\t" else 1 for ch in line)


def table_lines(indent, head, items, tail):
    """A table StyLua's way: on one line when it fits, else one item per line with trailing commas."""
    tabs = "\t" * indent
    if len(items) == 0:
        return [f"{tabs}{head}{{}}{tail}"]
    one = f"{tabs}{head}{{ {', '.join(items)} }}{tail}"
    if width(one) <= COLUMN_WIDTH and "\n" not in one:
        return [one]
    out = [f"{tabs}{head}{{"]
    for item in items:
        out.extend(f"{tabs}\t{part}" for part in (item + ",").split("\n"))
    out.append(f"{tabs}}}{tail}")
    return out


def tuple_item(values):
    return "{ " + ", ".join(fmt(v) for v in values) + " }"


def glyph_lines(name, shapes):
    fields = []
    for key in ("rings", "rects", "lines", "dots"):
        inner = table_lines(0, f"{key} = ", [tuple_item(t) for t in shapes[key]], "")
        fields.append("\n".join(inner))
    one = f"\t{name} = {{ {', '.join(fields)} }},"
    if "\n" not in one and width(one) <= COLUMN_WIDTH:
        return [one]
    out = [f"\t{name} = {{"]
    for key in ("rings", "rects", "lines", "dots"):
        out.extend(table_lines(2, f"{key} = ", [tuple_item(t) for t in shapes[key]], ","))
    out.append("\t},")
    return out


HEADER = """--!strict
-- GENERATED by {self} from the spec's ICONS ({spec}); never hand-edited: change the spec or the
-- generator, then run `python3 {self}` (and `--check` to compare). Brief 36, answer 4: the HUD icons are drawn from
-- GUI shapes (frames and strokes), no images. Data only; studio/player/client/HudIcons.luau draws it.
-- Every glyph is on the Grid (the spec's viewBox), stroke-only, drawn at Kit.Display.IconStroke with round caps:
--   rings: {{ cx, cy, r }}            circles, a stroked ring of radius r;
--   rects: {{ x, y, w, h, rx, rot }}  rounded ring rects: top-left before rotation, corner radius rx, turned rot degrees
--                                      about their own centre;
--   lines: {{ x1, y1, x2, y2 }}       straight segments (paths, curves and arcs flattened);
--   dots:  {{ x, y }}                 round points one stroke wide.
-- API: HudIconShapes.Grid (grid units across), HudIconShapes.Name.<glyph> (the glyph names),
-- HudIconShapes.Glyphs[name] -> Glyph. Everything is frozen.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudIconShapes. Mirror of studio/player/client/HudIconShapes.luau in
-- the project folder.

export type Ring = {{ number }}
export type Rect = {{ number }}
export type Line = {{ number }}
export type Dot = {{ number }}
export type Glyph = {{ rings: {{ Ring }}, rects: {{ Rect }}, lines: {{ Line }}, dots: {{ Dot }} }}

local function freezeAll(list: {{ {{ number }} }}): {{ {{ number }} }}
\tfor _, item in list do
\t\ttable.freeze(item)
\tend
\treturn table.freeze(list)
end
"""

FOOTER = """
for _, glyph in GLYPHS do
\tfreezeAll(glyph.rings)
\tfreezeAll(glyph.rects)
\tfreezeAll(glyph.lines)
\tfreezeAll(glyph.dots)
\ttable.freeze(glyph)
end

return table.freeze({
\tGrid = GRID,
\tName = NAME,
\tGlyphs = table.freeze(GLYPHS),
})
"""


def generate():
    icons, grid = load_kit()
    all_shapes = {name: glyph_shapes(name, svg) for name, svg in icons.items()}
    lines = HEADER.format(self=SELF, spec=SPEC).split("\n")
    lines.append(f"local GRID = {fmt(grid)}")
    lines.append("")
    lines.extend(table_lines(0, "local NAME = table.freeze(", [f'{n} = "{n}"' for n in icons], ")"))
    lines.append("")
    lines.append("local GLYPHS: { [string]: Glyph } = {")
    for name, shapes in all_shapes.items():
        lines.extend(glyph_lines(name, shapes))
    lines.append("}")
    text = "\n".join(lines) + "\n" + FOOTER
    return text, all_shapes


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="fail if the committed file differs from a fresh generation")
    ap.add_argument("--stats", action="store_true", help="print the segment counts")
    args = ap.parse_args()
    text, shapes = generate()
    if args.stats:
        counts = {n: len(s["lines"]) for n, s in shapes.items()}
        for n, c in counts.items():
            print(f"{n:<12}{c:>5} segments  {len(shapes[n]['rings'])} rings  {len(shapes[n]['rects'])} rects  "
                  f"{len(shapes[n]['dots'])} dots")
        print(f"max {max(counts.values())}, total {sum(counts.values())}")
    if args.check:
        try:
            with open(OUT, encoding="utf-8") as f:
                committed = f.read()
        except FileNotFoundError:
            sys.exit(f"FAIL {SELF} --check: {os.path.relpath(OUT, REPO)} is missing")
        if committed != text:
            sys.exit(f"FAIL {SELF} --check: {os.path.relpath(OUT, REPO)} differs from a fresh generation; "
                     f"run python3 {SELF}")
        print(f"PASS {SELF} --check: {os.path.relpath(OUT, REPO)} matches the spec")
        return
    if not args.stats:
        with open(OUT, "w", encoding="utf-8") as f:
            f.write(text)
        print(f"wrote {os.path.relpath(OUT, REPO)}")


if __name__ == "__main__":
    main()
