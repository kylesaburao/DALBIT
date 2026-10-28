#!/usr/bin/env python3
"""Offline renders of the skyline's signature towers from Snapshot lines.

Usage: render_elevations.py [--suffix=-v2] [--only NW,E] PARTS.txt OUT_DIR
       render_elevations.py --log [--suffix ...] [--only ...] TAG OUT_DIR
PARTS.txt holds one "<tower>|<Snapshot part line>" per line (Snapshot.lines of each tower model
under Skyline). With --log, the lines come from the newest Studio log in ~/Library/Logs/Roblox,
printed from an unparented build by execute_luau (wait every few hundred prints so Studio
stays responsive):

    local Snap = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
    local n = 0
    for _, m in root.Skyline:GetChildren() do
        for _, l in Snap.lines(m) do
            n += 1
            print("TAG|" .. m.Name .. "|" .. n .. "|" .. l .. "|END")
            if n % 250 == 0 then task.wait() end
        end
    end

For each design it writes an elevation as seen from
Dalbit (looking from the plate centre toward the tower, orthographic, z-buffered) with a
small plan view, and one lineup sheet of every design at one scale. Unparented parts do not
render in Studio, so this is how a build is looked at before it is written to the place.
Tower slots, designs and the haze come from context_plan.py. PNGs are rasterised with headless
Chrome.
"""
import base64
import glob
import math
import os
import re
import struct
import subprocess
import zlib
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import context_plan as CPL  # noqa: E402
import numpy as np  # noqa: E402

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
EYE = CPL.CENTRE                  # views start at the plate centre
Z_LOW = -400                      # elevation crop below the datum
SCALE = 1.0                       # px per stud, per-design sheets
LINEUP_SCALE = 0.42               # px per stud, the lineup
PLAN_SCALE = 0.9                  # px per stud, the plan insets
SKY = "#e9ecea"
DEPTH_EPS = 0.05                  # studs: a face must be this much nearer to cover another
# Sheets: one per design; the twins share one (file stem, towers, title).
SHEETS = [
    ("sig-NW-hanji-lantern", ["NW"], "Hanji Lantern (NW)"),
    ("sig-NE-dancheong-twins", ["NE-a", "NE-b"], "Dancheong Frame Twins (NE-a, NE-b)"),
    ("sig-E-jade-pagoda", ["E"], "Jade Pagoda (E)"),
    ("sig-SE-dragon-garden", ["SE"], "Dragon Garden (SE)"),
    ("sig-SW-lotus-star", ["SW"], "Lotus Star (SW)"),
    ("sig-ESE-bamboo-prism", ["ESE-mid"], "Bamboo Prism (ESE, mid)"),
    ("sig-WNW-ink-stone", ["WNW-mid"], "Ink Stone (WNW, mid)"),
    ("sig-WSW-garden-breaks", ["WSW-mid"], "Garden Breaks (WSW, mid)"),
    ("sig-N-sky-park", ["N-far"], "Sky Park (N, far)"),
    ("sig-S-conservatory-ring", ["S-far"], "Horizon Conservatory (S, far)"),
]


def from_log(tag):
    """'<tower>|<line>' rows printed as TAG|<tower>|<n>|<line>|END to the newest Studio log, in
    print order; a gap or a conflicting repeat is an error."""
    log = max(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*.log")), key=os.path.getmtime)
    pat = re.compile(r"\] " + re.escape(tag) + r"\|([^|]+)\|(\d+)\|(.*)\|END$")
    rows = {}
    for raw in Path(log).read_text(errors="replace").splitlines():
        m = pat.search(raw.rstrip("\r"))
        if m:
            row = f"{m.group(1)}|{m.group(3)}"
            i = int(m.group(2))
            if rows.get(i, row) != row:
                sys.exit(f"{log}: row {i} printed twice with different text")
            rows[i] = row
    missing = [i for i in range(1, max(rows, default=0) + 1) if i not in rows]
    if not rows or missing:
        sys.exit(f"{log}: {len(rows)} rows for {tag}, missing {missing[:5]}")
    print(f"{log}: {len(rows)} rows")
    return [rows[i] for i in range(1, len(rows) + 1)]


def parse(rows):
    towers = defaultdict(list)
    for raw in rows:
        name, line = raw.split("|", 1)
        w = line.split()
        if w[0] != "part":
            continue
        f = {w[i]: w[i + 1] for i in range(3, len(w) - 1, 2)}
        vec = lambda k: tuple(float(v) for v in f[k].split(","))  # noqa: E731
        towers[name].append(dict(cls=w[1], mat=w[2], rgb=tuple(int(v) for v in f["rgb"].split(",")),
                                 t=float(f["t"]), pos=vec("pos"), size=vec("size"), ori=vec("ori")))
    return towers


def rot(ori):
    """Roblox Orientation (degrees, applied Y, then X, then Z): R = Ry * Rx * Rz."""
    x, y, z = (math.radians(a) for a in ori)
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    mul = lambda a, b: [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]  # noqa: E731
    return mul(mul(ry, rx), rz)


def solid(p):
    """Vertices (plan x, y, z) and faces (vertex index lists) of a part. A WedgePart fills the
    half of its box under the face from its front-bottom edge (-Z, -Y) to its back-top edge
    (+Z, +Y); cylinders and balls are drawn as their boxes."""
    X, Y, Z = (v / 2 for v in p["size"])
    if p["cls"] == "WedgePart":
        local = [(-X, -Y, -Z), (X, -Y, -Z), (X, -Y, Z), (-X, -Y, Z), (-X, Y, Z), (X, Y, Z)]
        faces = [[0, 1, 2, 3], [3, 2, 5, 4], [0, 4, 5, 1], [0, 3, 4], [1, 5, 2]]
    else:
        local = [(sx * X, sy * Y, sz * Z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        faces = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
    R = rot(p["ori"])
    px, py, pz = p["pos"]
    verts = []
    for lx, ly, lz in local:
        wx = R[0][0] * lx + R[0][1] * ly + R[0][2] * lz + px
        wy = R[1][0] * lx + R[1][1] * ly + R[1][2] * lz + py
        wz = R[2][0] * lx + R[2][1] * ly + R[2][2] * lz + pz
        verts.append((wx, -wz, wy))           # world -> plan (x east, y north, z up)
    return verts, faces


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def norm(a):
    m = math.sqrt(dot(a, a)) or 1
    return tuple(x / m for x in a)


def colour(p, shade):
    if p["mat"] == "Neon":
        return "rgb(%d,%d,%d)" % p["rgb"]
    return "rgb(%d,%d,%d)" % tuple(min(255, int(c * shade)) for c in p["rgb"])


def shaded(p, shade):
    if p["mat"] == "Neon":
        return p["rgb"]
    return tuple(min(255, int(c * shade)) for c in p["rgb"])


def view(parts, centre):
    """Front faces of the parts seen from EYE toward centre: (vertices as (u, z, depth), rgb,
    opacity), with u to the right of the view and depth away from the eye."""
    d = norm((centre[0] - EYE[0], centre[1] - EYE[1], 0))
    r = (d[1], -d[0], 0)
    light = norm((-0.55 * d[0] - 0.5 * r[0], -0.55 * d[1] - 0.5 * r[1], 0.65))
    o = (centre[0], centre[1], 0)
    polys = []
    for p in parts:
        verts, faces = solid(p)
        mid = tuple(sum(v[i] for v in verts) / len(verts) for i in range(3))
        for f in faces:
            pts = [verts[i] for i in f]
            n = norm(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
            if dot(n, sub(pts[0], mid)) < 0:
                n = tuple(-x for x in n)
            if dot(n, d) >= -1e-6:
                continue
            shade = 0.62 + 0.45 * max(0.0, dot(n, light))
            polys.append(([(dot(sub(q, o), r), q[2], dot(sub(q, o), d)) for q in pts], shaded(p, shade), 1 - p["t"]))
    return polys


class Canvas:
    """A z-buffered RGBA raster of the sheet, supersampled SS times each way; opaque faces write
    depth, transparent ones blend over what is nearer than them, far to near."""
    SS = 2

    def __init__(self, w, h):
        self.w, self.h = w, h
        n = self.SS
        self.col = np.zeros((h * n, w * n, 3), np.float32)      # premultiplied
        self.alpha = np.zeros((h * n, w * n), np.float32)

    def draw(self, parts, centre, scale, ox, oy, ztop):
        n = self.SS
        zb = np.full(self.alpha.shape, np.inf, np.float32)
        later = []
        for pts, rgb, op in view(parts, centre):
            px = [((ox + u * scale) * n, (oy + (ztop - z) * scale) * n, dp) for u, z, dp in pts]
            if op < 0.999:
                later.append((sum(q[2] for q in px) / len(px), px, rgb, op))
                continue
            for i in range(1, len(px) - 1):
                self.tri(zb, px[0], px[i], px[i + 1], rgb, 1.0)
        later.sort(key=lambda q: -q[0])
        for _, px, rgb, op in later:
            for i in range(1, len(px) - 1):
                self.tri(zb, px[0], px[i], px[i + 1], rgb, op)

    def tri(self, zb, a, b, c, rgb, op):
        H, W = zb.shape
        xs, ys = (a[0], b[0], c[0]), (a[1], b[1], c[1])
        x0, x1 = max(int(math.floor(min(xs))), 0), min(int(math.ceil(max(xs))), W - 1)
        y0, y1 = max(int(math.floor(min(ys))), 0), min(int(math.ceil(max(ys))), H - 1)
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if x0 > x1 or y0 > y1 or abs(den) < 1e-9:
            return
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        la = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
        lb = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
        lc = 1 - la - lb
        depth = la * a[2] + lb * b[2] + lc * c[2]
        z = zb[y0:y1 + 1, x0:x1 + 1]
        m = (la >= -1e-4) & (lb >= -1e-4) & (lc >= -1e-4) & (depth < z - DEPTH_EPS)
        col = np.array(rgb, np.float32) / 255
        cv, av = self.col[y0:y1 + 1, x0:x1 + 1], self.alpha[y0:y1 + 1, x0:x1 + 1]
        if op >= 0.999:
            z[m] = depth[m]
            cv[m] = col
            av[m] = 1
        else:
            cv[m] = col * op + cv[m] * (1 - op)
            av[m] = op + av[m] * (1 - op)

    def image(self, x=0, y=0):
        n = self.SS
        h, w = self.h, self.w
        c = self.col.reshape(h, n, w, n, 3).mean(axis=(1, 3))
        a = self.alpha.reshape(h, n, w, n).mean(axis=(1, 3))
        rgb = np.where(a[..., None] > 0, c / np.maximum(a[..., None], 1e-6), 0)
        px = np.dstack([rgb, a[..., None]])
        px = (np.clip(px, 0, 1) * 255 + 0.5).astype(np.uint8)
        raw = b"".join(b"\x00" + row.tobytes() for row in px)
        def chunk(t, data):
            return struct.pack(">I", len(data)) + t + data + struct.pack(">I", zlib.crc32(t + data) & 0xFFFFFFFF)
        png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
        return (f'<image x="{x}" y="{y}" width="{w}" height="{h}" '
                f'href="data:image/png;base64,{base64.b64encode(png).decode()}"/>')


def hull(pts):
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts
    def half(seq):
        out = []
        for q in seq:
            while len(out) >= 2 and (out[-1][0] - out[-2][0]) * (q[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (q[0] - out[-2][0]) <= 0:
                out.pop()
            out.append(q)
        return out
    lo, hi = half(pts), half(reversed(pts))
    return lo[:-1] + hi[:-1]


def poly_svg(pts, fill, op, stroke=False):
    s = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    extra = ' stroke="rgba(0,0,0,0.18)" stroke-width="0.3"' if stroke else ""
    return f'<polygon points="{s}" fill="{fill}" fill-opacity="{op:.2f}"{extra}/>'


def plan_svg(parts, towers, scale, ox, oy, cx, cy):
    out = []
    for t in towers:
        x0, y0, x1, y1 = CPL.rect(t)
        out.append(f'<rect x="{ox + (x0 - cx) * scale:.1f}" y="{oy - (y1 - cy) * scale:.1f}" '
                   f'width="{(x1 - x0) * scale:.1f}" height="{(y1 - y0) * scale:.1f}" fill="none" '
                   f'stroke="#888" stroke-dasharray="4 3"/>')
    items = []
    for p in parts:
        verts, _ = solid(p)
        top = max(v[2] for v in verts)
        h = hull([(round(v[0], 2), round(v[1], 2)) for v in verts])
        items.append((top, [(ox + (x - cx) * scale, oy - (y - cy) * scale) for x, y in h], colour(p, 1.0), 1 - p["t"]))
    items.sort(key=lambda q: q[0])
    out += [poly_svg(pts, fill, op, stroke=True) for _, pts, fill, op in items]
    # arrow toward Dalbit
    d = norm((EYE[0] - cx, EYE[1] - cy, 0))
    out.append(f'<line x1="{ox:.1f}" y1="{oy:.1f}" x2="{ox + d[0] * 150 * scale:.1f}" '
               f'y2="{oy - d[1] * 150 * scale:.1f}" stroke="#c0504d" stroke-width="2"/>')
    out.append(f'<text x="{ox + d[0] * 160 * scale:.1f}" y="{oy - d[1] * 160 * scale:.1f}" font-size="13" '
               f'fill="#c0504d" text-anchor="middle">to Dalbit</text>')
    return out


def bounds(parts, centre):
    pts = [q for poly, _, _ in view(parts, centre) for q in poly]
    return min(q[0] for q in pts), max(q[0] for q in pts), max(q[1] for q in pts)


def svg_doc(w, h, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
            f'font-family="Helvetica, Arial"><rect width="{w}" height="{h}" fill="{SKY}"/>' + "".join(body) + "</svg>")


def raster(svg_path, png_path, w, h):
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                    f"--window-size={w},{h}", f"--screenshot={png_path}", f"file://{svg_path}"],
                   check=True, capture_output=True)


def datum(body, x0, x1, y, label=True):
    body.append(f'<line x1="{x0}" y1="{y:.1f}" x2="{x1}" y2="{y:.1f}" stroke="#2e86c1" stroke-width="1.5" '
                f'stroke-dasharray="8 5"/>')
    if label:
        body.append(f'<text x="{x0 + 6}" y="{y - 6:.1f}" font-size="15" fill="#2e86c1">z 0: the datum '
                    f'(Dalbit lower floor)</text>')


def main(rows, out_dir, suffix="", only=None):
    """Sheets into out_dir, each file stem + suffix; with `only` (a set of tower names), just the
    sheets showing one of them, and always the lineup."""
    out = Path(out_dir).resolve()
    out.mkdir(parents=True, exist_ok=True)
    data = parse(rows)
    lineup = []
    for stem, names, title in SHEETS:
        parts = [p for n in names for p in data[n]]
        towers = [CPL.BY[n] for n in names]
        cx = sum(t["c"][0] for t in towers) / len(towers)
        cy = sum(t["c"][1] for t in towers) / len(towers)
        umin, umax, zmax = bounds(parts, (cx, cy))
        clip = [p for p in parts if p["pos"][1] + max(p["size"]) > Z_LOW]
        ztop = zmax + 40
        pw = 420
        W = int((umax - umin) * SCALE + 160 + pw)
        H = int((ztop - Z_LOW) * SCALE + 120)
        ox = pw + 80 - umin * SCALE
        lineup.append((title, parts, (cx, cy), umin, umax, zmax))
        if only and not only & set(names):
            continue
        canvas = Canvas(W, H)
        canvas.draw(clip, (cx, cy), SCALE, ox, 90, ztop)
        body = [canvas.image(),
                f'<text x="20" y="34" font-size="26" fill="#333">{title}</text>',
                f'<text x="20" y="58" font-size="15" fill="#555">Elevation as seen from Dalbit (plate centre '
                f'toward the tower), orthographic; {len(parts)} parts; z {Z_LOW}..{ztop:.0f} at {SCALE} px/stud</text>']
        datum(body, pw + 20, W - 10, 90 + ztop * SCALE)
        body.append(f'<rect x="0" y="{H - 30}" width="{W}" height="30" fill="{SKY}"/>')
        body.append(f'<text x="{pw + 20}" y="{H - 10}" font-size="13" fill="#777">cropped at z {Z_LOW}; '
                    f'towers rise from z {CPL.GROUND_Z:.0f}</text>')
        body.append('<text x="20" y="100" font-size="15" fill="#555">Plan (north up), slot dashed</text>')
        body += plan_svg(parts, towers, PLAN_SCALE * (0.55 if len(towers) > 1 else 1), pw / 2, 330, cx, cy)
        svg_path = out / f"{stem}{suffix}.svg"
        svg_path.write_text(svg_doc(W, H, body))
        raster(svg_path, out / f"{stem}{suffix}.png", W, H)
        svg_path.unlink()
        print(f"{stem}{suffix}.png  {W}x{H}  {len(parts)} parts")
    # lineup at one scale
    ztop = max(q[5] for q in lineup) + 40
    gap = 40
    W = int(sum((q[4] - q[3]) * LINEUP_SCALE + gap for q in lineup) + gap)
    H = int((ztop - Z_LOW) * LINEUP_SCALE + 150)
    canvas = Canvas(W, H)
    x = gap
    for title, parts, centre, umin, umax, _ in lineup:
        clip = [p for p in parts if p["pos"][1] + max(p["size"]) > Z_LOW]
        canvas.draw(clip, centre, LINEUP_SCALE, x - umin * LINEUP_SCALE, 60, ztop)
        x += (umax - umin) * LINEUP_SCALE + gap
    body = [canvas.image(), f'<text x="20" y="32" font-size="24" fill="#333">Signature towers, as seen from '
            f'Dalbit, one scale ({LINEUP_SCALE} px/stud)</text>']
    datum(body, 10, W - 10, 60 + ztop * LINEUP_SCALE)
    # the band below the crop carries the labels
    body.append(f'<rect x="0" y="{H - 90}" width="{W}" height="90" fill="{SKY}"/>')
    svg_path = out / f"sig-lineup{suffix}.svg"
    x = gap
    for title, _, _, umin, umax, _ in lineup:
        mid = x + (umax - umin) * LINEUP_SCALE / 2
        name, slot = title.split(" (")
        body.append(f'<text x="{mid:.0f}" y="{H - 36}" font-size="15" fill="#333" text-anchor="middle">{name}</text>')
        body.append(f'<text x="{mid:.0f}" y="{H - 16}" font-size="13" fill="#777" text-anchor="middle">'
                    f'{slot.rstrip(")")}</text>')
        x += (umax - umin) * LINEUP_SCALE + gap
    svg_path.write_text(svg_doc(W, H, body))
    raster(svg_path, out / f"sig-lineup{suffix}.png", W, H)
    svg_path.unlink()
    print(f"sig-lineup{suffix}.png  {W}x{H}")


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser(description="Render the signature towers from Snapshot lines.")
    ap.add_argument("source", help="PARTS.txt, or with --log the print tag")
    ap.add_argument("out_dir")
    ap.add_argument("--log", action="store_true", help="read TAG rows from the newest Studio log")
    ap.add_argument("--suffix", default="", help="added to every file stem, e.g. --suffix=-v2")
    ap.add_argument("--only", default="", help="comma-separated tower names: just their sheets (and the lineup)")
    a = ap.parse_args()
    rows = from_log(a.source) if a.log else Path(a.source).read_text().splitlines()
    main(rows, a.out_dir, a.suffix, set(a.only.split(",")) if a.only else None)
