#!/usr/bin/env python3
"""Brief 56 item 33's survey renders (w1's survey; offline, no Studio): plan, elevation and section drawings of the
proposed stadium wall, drawn from the survey JSON as SVG and rasterised to PNG with headless Chrome
(docs/ops/plan.md's route; matplotlib is not installed).

Usage: python3 render_wall.py [survey.json] [--svg-dir DIR]
  survey.json  default DEFAULT_SURVEY (w1's scratchpad). A file with "stub": true names its PNGs with a -stub suffix.
  --svg-dir    where the SVGs go (default: a new temporary folder). The captures folder ignores PNGs only, so the
               SVGs never go there.

Writes OUT_DIR/56-survey-<name>[-stub].png for each sheet in SHEETS:
  mouth-plan, mouth-elevation   the mouth whose edge beam is MOUTH (mouth 0, NEEDLE to GUST)
  sections                      radial sections at the mouth's crown pier and the forked pier nearest a spring
  joint-plan, joint-elevation   joint JOINT_KEY (GalleryA, NEEDLE) and a pier pitch either side: item 19b's proposal

Input: the survey schema in brief 56's survey (plan studs, z above the street, bearings in archive degrees, plan
bearing = archive - 90 about root). Every key is optional; what is missing is left out of the drawing. The drum's
radii and heights the survey doesn't carry come from seoul_stadium_dims (metres, through context_plan's M_PER_STUD)
and the roof's sections from seoul_roof_dims. "wells" (the concourse stair wells, [{name, poly}]) is read when
present, else from seoul_below.stadium_heads through the plan's ctx (slow: the archive loads).

Orientation: plans are true top views (plan x right, plan y down, as Roblox X and Z seen from above), turned so the
stretch's middle radial points down: the plaza is at the bottom, and bearings grow to the left. Elevations are seen
from outside (from the plaza), so bearings grow to the left there too, under the plan.
"""
import json
import math
import os
import runpy
import subprocess
import sys
import tempfile
from html import escape
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
CONTEXT = REPO / "studio" / "context"
sys.path.insert(0, str(CONTEXT))
import seoul_roof_dims as RD  # noqa: E402
import seoul_stadium_dims as SD  # noqa: E402

M_PER_STUD = runpy.run_path(str(CONTEXT / "context_plan.py"), run_name="notmain")["M_PER_STUD"]
DEFAULT_SURVEY = ("/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/"
                  "4fbadce4-cb6e-4501-a934-045364608722/scratchpad/w1/survey.json")
OUT_DIR = REPO / "docs" / "stadium-walls-captures"
PREFIX = "56-survey-"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
DEVICE_SCALE = 1.5

MOUTH = 0                 # the mouth drawn: seat 0's (NEEDLE to GUST)
JOINT_KEY = "GalleryA"    # the joint drawn: NEEDLE's, which adjoins mouth 0's start
TOWER_NAMES = {"Needle": "NEEDLE", "Gust": "GUST", "SkyGate": "SKY GATE"}

# drawing scale and layout (pixels; one scale on every sheet so the mouth and the joint read as one stretch)
PX = 4.0                  # pixels per stud
SECTION_PX = 6.0          # the sections' pixels per stud
SECTION_LABEL_W = 170     # room right of each section for its labels
JOINT_RING_SHOWN = 60.0   # studs of the tower's base ring shown past the drum in the joint plan
MARGIN = 60
MIN_W = 1750              # the narrowest sheet: room for the title lines
TITLE_H = 70
LEGEND_ROW = 26
SCALE_BAR = 50            # studs
FONT = "Helvetica, Arial, sans-serif"
MIDDLE_DOT = "\u00b7"     # never in any text (the user's rule)

# colours
INK = "#222222"
OAK = "#c99a62"
OAK_DARK = "#8a6238"
BRONZE = "#5a3a1e"
LOUVRE = "#efe4cc"
GLASS = "#cfe6f5"
GLASS_LINE = "#6aa7d0"
ROOF_GREY = "#9a9a9a"
ROOF_FILL = "#d6d6d6"
STONE = "#d9d4cc"
CONCRETE = "#bdbdbd"
CHARCOAL = "#6b6b6b"
GLOW = "#f2b134"
OPENING = "#ffffff"
EXISTING = "#8c8c8c"
NOTE = "#555555"


def studs(m):
    return m / M_PER_STUD


R_GLAZE = studs(SD.GLAZING_R)
R_GLAZE_IN = studs(SD.GLAZING_R - SD.GLAZING_T / 2)
R_GLAZE_OUT = studs(SD.FIN_R0)
R_FIN1 = studs(SD.FIN_R1)
R_INNER = studs(SD.INNER_FASCIA_R)
Z_CLEAR = studs(SD.CONCOURSE_CLEAR)
Z_ROOF = studs(SD.CONCOURSE_ROOF_TOP)
Z_ARCH = studs(SD.ARCH_CROWN_Z)


# ------------------------------------------------------------------------------------------------- data helpers
def get(d, key, default=None):
    return d.get(key, default) if isinstance(d, dict) else default


def num(v, default=None):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def wrapd(d):
    return (d + 180.0) % 360.0 - 180.0


class Survey:
    def __init__(self, data, path):
        self.d, self.path = data, path
        root = get(data, "root") or [0.0, 0.0]
        self.root = (float(root[0]), float(root[1]))
        self.drum_top = num(get(data, "drum_top"), studs(SD.DRUM_TOP))
        self.stub = bool(get(data, "stub"))

    def list(self, key):
        v = get(self.d, key)
        return v if isinstance(v, list) else []

    def bearing(self, p):
        """Archive degrees of a plan point about root."""
        return (math.degrees(math.atan2(p[1] - self.root[1], p[0] - self.root[0])) + 90.0) % 360.0

    def radius(self, p):
        return math.hypot(p[0] - self.root[0], p[1] - self.root[1])

    def at(self, b, r):
        a = math.radians(b - 90.0)
        return (self.root[0] + r * math.cos(a), self.root[1] + r * math.sin(a))

    def beam(self, k):
        for bm in self.list("edge_beams"):
            if str(get(bm, "mouth")) == str(k):
                return bm
        beams = self.list("edge_beams")
        return beams[k] if 0 <= k < len(beams) else None

    def beam_span(self, bm):
        ls = get(bm, "lengths") or []
        if not ls:
            return None
        return self.bearing(ls[0][0]), self.bearing(ls[-1][1])

    def beam_section(self, bm):
        s = get(bm, "section") or [RD.EDGE_W, RD.EDGE_H]
        return float(s[0]), float(s[1])

    def beam_at(self, bm, b):
        """(axis point, its radius) where the radial at archive bearing b crosses the beam's axis, else None."""
        a = math.radians(b - 90.0)
        u = (math.cos(a), math.sin(a))
        chain = [pt for ab in get(bm, "lengths") or [] for pt in ab]   # bridge the reveals between lengths
        for p, q in zip(chain, chain[1:]):
            cp = (p[0] - self.root[0]) * u[1] - (p[1] - self.root[1]) * u[0]
            cq = (q[0] - self.root[0]) * u[1] - (q[1] - self.root[1]) * u[0]
            if cp == cq or cp * cq > 0:
                continue
            t = cp / (cp - cq)
            pt = [p[i] + t * (q[i] - p[i]) for i in range(3)]
            if (pt[0] - self.root[0]) * u[0] + (pt[1] - self.root[1]) * u[1] > 0:
                return pt, self.radius(pt)
        return None

    def joint(self, key):
        js = self.list("joints")
        return next((j for j in js if get(j, "key") == key), None)

    def pitch(self):
        bs = sorted(num(get(p, "bearing"), 0.0) for p in self.list("piers"))
        diffs = sorted(b - a for a, b in zip(bs, bs[1:]) if b - a > 1e-6)
        return diffs[len(diffs) // 2] if diffs else 2 * SD.BAY_DEG

    def wells(self):
        w = get(self.d, "wells")
        if isinstance(w, list):
            return w
        try:
            plan = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
            objects, constants, _ = plan["load_archive"]()
            import seoul_below
            heads = seoul_below.stadium_heads(plan["Ctx"](objects, constants))
            return [{"name": r["name"], "poly": r["poly"]} for r in heads["concourse"]]
        except Exception as e:  # the well is context only: the sheet still draws without it
            print("render_wall: no wells (%s)" % e)
            return []


def in_range(b, lo, hi):
    return (b - lo) % 360.0 <= (hi - lo) % 360.0


# ---------------------------------------------------------------------------------------------------- the sheet
class Sheet:
    def __init__(self):
        self.items, self.defs = [], []

    def add(self, s):
        self.items.append(s)

    @staticmethod
    def _style(fill="none", stroke=INK, sw=1.0, dash=None, opacity=None, cap=None):
        s = 'fill="%s" stroke="%s" stroke-width="%.2f"' % (fill, stroke, sw)
        if dash:
            s += ' stroke-dasharray="%s"' % dash
        if opacity is not None:
            s += ' fill-opacity="%.2f"' % opacity
        if cap:
            s += ' stroke-linecap="%s"' % cap
        return s

    def poly(self, pts, closed=True, **kw):
        if len(pts) < 2:
            return
        tag = "polygon" if closed else "polyline"
        self.add('<%s points="%s" %s stroke-linejoin="round"/>' % (
            tag, " ".join("%.1f,%.1f" % p for p in pts), self._style(**kw)))

    def line(self, a, b, **kw):
        self.add('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" %s/>' % (a[0], a[1], b[0], b[1], self._style(**kw)))

    def circle(self, c, r, **kw):
        self.add('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/>' % (c[0], c[1], r, self._style(**kw)))

    def text(self, p, s, size=13, anchor="middle", fill=INK, weight="normal", rotate=None):
        assert MIDDLE_DOT not in s
        tr = ' transform="rotate(%.1f %.1f %.1f)"' % (rotate, p[0], p[1]) if rotate else ""
        self.add('<text x="%.1f" y="%.1f" font-family="%s" font-size="%d" text-anchor="%s" fill="%s" '
                 'font-weight="%s"%s>%s</text>' % (p[0], p[1], FONT, size, anchor, fill, weight, tr, escape(s)))

    def clip(self, name, x0, y0, x1, y1):
        self.defs.append('<clipPath id="%s"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f"/></clipPath>'
                         % (name, x0, y0, x1 - x0, y1 - y0))

    def group(self, clip=None):
        self.add('<g clip-path="url(#%s)">' % clip if clip else "<g>")

    def end(self):
        self.add("</g>")

    def svg(self, w, h):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
                '<defs>%s</defs>\n<rect x="0" y="0" width="%d" height="%d" fill="#ffffff"/>\n%s\n</svg>\n'
                % (w, h, w, h, "".join(self.defs), w, h, "\n".join(self.items)))


def legend(sh, entries, x0, y0, width):
    """Swatches in rows from (x0, y0); returns the height used."""
    x, y = x0, y0
    for kind, colour, label in entries:
        wlab = 7.2 * len(label) + 40
        if x + wlab > x0 + width:
            x, y = x0, y + LEGEND_ROW
        if kind == "fill":
            sh.poly([(x, y - 11), (x + 22, y - 11), (x + 22, y + 3), (x, y + 3)], fill=colour, stroke=INK, sw=0.8)
        elif kind == "dash":
            sh.poly([(x, y - 11), (x + 22, y - 11), (x + 22, y + 3), (x, y + 3)], fill=colour, stroke=INK, sw=1.0,
                    dash="5,3", opacity=0.4)
        elif kind == "line":
            sh.line((x, y - 4), (x + 22, y - 4), stroke=colour, sw=4)
        elif kind == "dot":
            sh.circle((x + 11, y - 4), 5, fill=colour, stroke=INK, sw=0.8)
        sh.text((x + 30, y), label, size=13, anchor="start")
        x += wlab
    return y - y0 + LEGEND_ROW


def scale_bar(sh, x, y, px_per_stud, length=SCALE_BAR):
    w = length * px_per_stud
    for i in range(5):
        a = x + w * i / 5
        sh.poly([(a, y), (a + w / 5, y), (a + w / 5, y + 6), (a, y + 6)], fill=INK if i % 2 == 0 else "#ffffff",
                stroke=INK, sw=0.8)
    sh.text((x, y + 22), "0", size=12)
    sh.text((x + w, y + 22), "%d studs (%g m)" % (length, length * M_PER_STUD), size=12, anchor="start")


def finish(sh, w, h, name, svg_dir, stub):
    w = max(w, MIN_W)   # drawings sit at the left; the width holds the title lines
    stem = PREFIX + name + ("-stub" if stub else "")
    svg = Path(svg_dir) / (stem + ".svg")
    png = OUT_DIR / (stem + ".png")
    svg.write_text(sh.svg(w, h))
    assert MIDDLE_DOT not in svg.read_text()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    before = png.stat().st_mtime if png.exists() else None
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=%g" % DEVICE_SCALE, "--window-size=%d,%d" % (w, h),
                    "--screenshot=%s" % png, "file://%s" % svg], check=True, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL)
    if not png.exists() or png.stat().st_size == 0 or png.stat().st_mtime == before:
        raise RuntimeError("render_wall: Chrome wrote no PNG for %s" % svg)
    print(png)
    return png


# --------------------------------------------------------------------------------------------------- plan views
class PlanView:
    """Plan studs to sheet pixels: turned so archive bearing mid points down (to the plaza), PX per stud."""

    def __init__(self, sv, mid):
        self.sv, self.rot = sv, math.radians(180.0 - mid)
        self.ox = self.oy = 0.0

    def local(self, p):
        x, y = p[0] - self.sv.root[0], p[1] - self.sv.root[1]
        c, s = math.cos(self.rot), math.sin(self.rot)
        return (x * c - y * s, x * s + y * c)

    def fit(self, pts, top):
        ls = [self.local(p) for p in pts]
        x0, y0 = min(q[0] for q in ls), min(q[1] for q in ls)
        x1, y1 = max(q[0] for q in ls), max(q[1] for q in ls)
        self.ox, self.oy = MARGIN - x0 * PX, top - y0 * PX
        return (x1 - x0) * PX, (y1 - y0) * PX

    def __call__(self, p):
        q = self.local(p)
        return (self.ox + q[0] * PX, self.oy + q[1] * PX)

    def radial_box(self, b, r0, r1, w):
        sv = self.sv
        a = math.radians(b - 90.0)
        u, t = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        out = []
        for r, s in ((r0, -1), (r1, -1), (r1, 1), (r0, 1)):
            out.append(self((sv.root[0] + u[0] * r + t[0] * s * w / 2, sv.root[1] + u[1] * r + t[1] * s * w / 2)))
        return out

    def arc(self, lo, hi, r, n=None):
        span = (hi - lo) % 360.0
        n = n or max(2, int(span * 2))
        return [self(self.sv.at(lo + span * i / n, r)) for i in range(n + 1)]

    def band(self, lo, hi, r0, r1):
        return self.arc(lo, hi, r1) + list(reversed(self.arc(lo, hi, r0)))


def beam_footprint(sv, bm):
    """The edge beam's plan band: its axis offset half its width either side, per length (mitre-free)."""
    w, _ = sv.beam_section(bm)
    left, right = [], []
    for p, q in get(bm, "lengths") or []:
        dx, dy = q[0] - p[0], q[1] - p[1]
        n = math.hypot(dx, dy) or 1.0
        ox, oy = -dy / n * w / 2, dx / n * w / 2
        left += [(p[0] + ox, p[1] + oy), (q[0] + ox, q[1] + oy)]
        right += [(p[0] - ox, p[1] - oy), (q[0] - ox, q[1] - oy)]
    return left + list(reversed(right))


def draw_plan_common(sh, v, sv, lo, hi, show_forks):
    """The wall's plan between archive bearings lo and hi (the parts both plan sheets share)."""
    # the roof's edge beams above (dashed)
    for bm in sv.list("edge_beams"):
        fp = [p for p in beam_footprint(sv, bm)]
        if any(in_range(sv.bearing(p), lo, hi) for p in fp):
            sh.poly([v(p) for p in fp], fill=ROOF_FILL, stroke=ROOF_GREY, sw=1.2, dash="8,5", opacity=0.45)
    # the concourse: the glazing line and the inner glass wall
    sh.poly(v.band(lo, hi, R_GLAZE_IN, R_GLAZE_OUT), fill=GLASS, stroke=GLASS_LINE, sw=0.8)
    sh.poly(v.arc(lo, hi, R_INNER), closed=False, stroke=GLASS_LINE, sw=2.5)
    for w in sv.wells():
        poly = get(w, "poly") or []
        if poly and any(in_range(sv.bearing(p), lo, hi) for p in poly):
            pts = [v(p) for p in poly]
            sh.poly(pts, fill="#eeeeee", stroke=INK, sw=1.0)
            c = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
            sh.text((c[0], c[1] + 4), "concourse well", size=12)
    for c in sv.list("columns"):
        b, xy, s = num(get(c, "bearing")), get(c, "xy"), num(get(c, "size"), 0.0)
        if xy is None or not s:
            continue
        b = sv.bearing(xy) if b is None else b
        if in_range(b, lo, hi):
            r = sv.radius(xy)
            sh.poly(v.radial_box(b, r - s / 2, r + s / 2, s), fill=CONCRETE, stroke=INK, sw=0.8)
    # openings in the glazing line
    for o in sv.list("openings"):
        b, h = num(get(o, "bearing")), num(get(o, "half_deg"), 0.0)
        if b is None or not (in_range(b - h, lo, hi) or in_range(b + h, lo, hi)):
            continue
        a0, a1 = b - h, b + h
        sh.poly(v.band(a0, a1, R_GLAZE_IN - 0.6, R_GLAZE_OUT + 0.6), fill=OPENING, stroke="none", sw=0)
        for a in (a0, a1):
            sh.line(v(sv.at(a, R_GLAZE_IN - 2.5)), v(sv.at(a, R_GLAZE_OUT + 2.5)), stroke=INK, sw=1.5)
    # the ring beam band at the wall's top (above: a light tint)
    rb = get(sv.d, "ring_beam")
    if rb:
        sh.poly(v.band(lo, hi, num(get(rb, "r0")), num(get(rb, "r1"))), fill=OAK, stroke=OAK_DARK, sw=0.8,
                dash="3,3", opacity=0.25)
    for lv in sv.list("louvres"):
        b = num(get(lv, "bearing"))
        if b is not None and in_range(b, lo, hi):
            sh.poly(v.radial_box(b, num(get(lv, "r0")), num(get(lv, "r1")), num(get(lv, "w"), 0.4)),
                    fill=LOUVRE, stroke=OAK_DARK, sw=0.5)
    for p in sv.list("piers"):
        b = num(get(p, "bearing"))
        if b is None or not in_range(b, lo, hi):
            continue
        for side in ("outer", "inner"):
            box = get(p, side)
            if box:
                sh.poly(v.radial_box(b, num(get(box, "r0")), num(get(box, "r1")), num(get(box, "w"))),
                        fill=OAK, stroke=INK, sw=1.0)
    if show_forks:
        for f in sv.list("forks"):
            a, c = get(f, "foot"), get(f, "land")
            if not a or not c or not (in_range(sv.bearing(a), lo, hi) or in_range(sv.bearing(c), lo, hi)):
                continue
            w = float((get(f, "section") or [2.0])[0])
            sh.line(v(a), v(c), stroke=INK, sw=w * PX + 2, cap="round")
            sh.line(v(a), v(c), stroke=OAK, sw=w * PX, cap="round")
        for n in sv.list("nodes"):
            pt = get(n, "point")
            if pt and in_range(sv.bearing(pt), lo, hi):
                sh.circle(v(pt), 5, fill=BRONZE, stroke=INK, sw=0.8)
        for s in sv.list("shoes"):
            pt = get(s, "point")
            if pt and in_range(sv.bearing(pt), lo, hi):
                q = v(pt)
                sh.poly([(q[0] - 6, q[1] - 6), (q[0] + 6, q[1] - 6), (q[0] + 6, q[1] + 6), (q[0] - 6, q[1] + 6)],
                        fill=BRONZE, stroke=INK, sw=0.8)


def plan_labels(sh, v, sv, lo, hi, r_in, r_out):
    for p in sv.list("piers"):
        b = num(get(p, "bearing"))
        if b is not None and in_range(b, lo, hi):
            q = v(sv.at(b, r_in - 6))
            sh.text((q[0], q[1] + 4), "%g" % b, size=12, fill=NOTE)
    for o in sv.list("openings"):
        b = num(get(o, "bearing"))
        if b is not None and in_range(b, lo, hi):
            q = v(sv.at(b, r_out))
            sh.text((q[0], q[1] + 4), str(get(o, "key", "")), size=13, weight="bold")


def plan_extent(sv, lo, hi, extra=()):
    pts = []
    radii = [R_INNER - 14, R_FIN1 + 14]
    for bm in sv.list("edge_beams"):
        for p in beam_footprint(sv, bm):
            if in_range(sv.bearing(p), lo, hi):
                radii.append(sv.radius(p) + 6)
    span = (hi - lo) % 360.0
    for i in range(41):
        b = lo + span * i / 40
        pts += [sv.at(b, r) for r in (min(radii), max(radii))]
    return pts + list(extra)


def ring_heights(sv):
    rb = get(sv.d, "ring_beam") or {}
    return "z %g to %g" % (num(get(rb, "z0"), 0.0), num(get(rb, "z1"), sv.drum_top))


def mouth_plan(sv, svg_dir):
    bm = sv.beam(MOUTH)
    span = sv.beam_span(bm) if bm else None
    if span is None:
        print("render_wall: no edge beam for mouth %s; mouth sheets skipped" % MOUTH)
        return None
    pitch = sv.pitch()
    lo, hi = span[0] - pitch / 2, span[1] + pitch / 2
    mid = lo + ((hi - lo) % 360.0) / 2
    sh, v = Sheet(), PlanView(sv, mid)
    w, h = v.fit(plan_extent(sv, lo, hi), MARGIN + TITLE_H)
    W = int(w + 2 * MARGIN)
    sh.clip("view", MARGIN - 20, MARGIN + TITLE_H - 20, W - MARGIN + 20, MARGIN + TITLE_H + h + 20)
    sh.group("view")
    draw_plan_common(sh, v, sv, lo, hi, show_forks=True)
    sh.end()
    plan_labels(sh, v, sv, lo, hi, R_INNER - 3, (R_INNER + R_GLAZE_IN) / 2)
    name = get(bm, "name", "mouth %s" % MOUTH)
    sh.text((MARGIN, 40), "Brief 56 survey: mouth %s (%s) wall, plan from above, archive %.1f to %.1f"
            % (MOUTH, name, span[0], span[1]), size=20, anchor="start", weight="bold")
    sh.text((MARGIN, 64), "Plaza at the bottom; bearings (archive degrees) at each pier, growing to the left. "
            "The roof's edge beam above is dashed.%s" % (" STUB DATA, not the survey." if sv.stub else ""),
            size=14, anchor="start", fill=NOTE)
    y = MARGIN + TITLE_H + h + 40
    scale_bar(sh, MARGIN, y, PX)
    lh = legend(sh, [("fill", OAK, "oak pier (outer 4 x 10, inner 3 x 6)"), ("fill", LOUVRE, "oak louvre"),
                     ("dash", OAK, "ring beam band (%s, above)" % ring_heights(sv)),
                     ("line", OAK, "fork branch (plan line)"),
                     ("dot", BRONZE, "bronze node / shoe"), ("dash", ROOF_FILL, "roof edge beam (above)"),
                     ("fill", GLASS, "glazing line / inner glass"), ("fill", CONCRETE, "perimeter column"),
                     ("fill", OPENING, "opening (exit)")], MARGIN, y + 60, W - 2 * MARGIN)
    H = int(y + 60 + lh + 10)
    return finish(sh, W, H, "mouth-plan", svg_dir, sv.stub)


# ---------------------------------------------------------------------------------------------- elevation views
class ElevView:
    """Unrolled from outside: x the arc at the glazing radius, growing as bearing falls (bearings grow to the left),
    z up, PX per stud both ways."""

    def __init__(self, sv, lo, hi, z0, z1, top):
        self.sv, self.lo, self.hi, self.z1 = sv, lo, hi, z1
        self.span = (hi - lo) % 360.0
        self.w = math.radians(self.span) * R_GLAZE * PX
        self.h = (z1 - z0) * PX
        self.top = top

    def x(self, b):
        return MARGIN + math.radians(self.span - wrapd(b - self.lo)) * R_GLAZE * PX

    def y(self, z):
        return self.top + (self.z1 - z) * PX

    def __call__(self, p):
        return (self.x(self.sv.bearing(p)), self.y(p[2]))

    def rect(self, b, w, z0, z1, r=R_GLAZE):
        """A member centred on bearing b, w studs wide at radius r, drawn at its true width."""
        half = w / 2 / r * R_GLAZE * PX
        x = self.x(b)
        return [(x - half, self.y(z0)), (x + half, self.y(z0)), (x + half, self.y(z1)), (x - half, self.y(z1))]

    def band(self, a0, a1, z0, z1):
        xs = sorted((self.x(a0), self.x(a1)))
        return [(xs[0], self.y(z0)), (xs[1], self.y(z0)), (xs[1], self.y(z1)), (xs[0], self.y(z1))]


def draw_beams_elev(sh, e, sv, lo, hi):
    for bm in sv.list("edge_beams"):
        w, hgt = sv.beam_section(bm)
        under = []
        for p, q in get(bm, "lengths") or []:
            if not (in_range(sv.bearing(p), lo, hi) or in_range(sv.bearing(q), lo, hi)):
                continue
            a, b = e(p), e(q)
            if abs(a[0] - b[0]) > e.w:   # a length wrapping round the view's back
                continue
            d = hgt / 2 * PX
            sh.poly([(a[0], a[1] - d), (b[0], b[1] - d), (b[0], b[1] + d), (a[0], a[1] + d)], fill=ROOF_FILL,
                    stroke=ROOF_GREY, sw=0.8)
            under.append(((a[0], a[1] + d), (b[0], b[1] + d)))
        for a, b in under:
            sh.line(a, b, stroke=GLOW, sw=2.5)


def draw_wall_elev(sh, e, sv, lo, hi, show_forks):
    # the concourse at street level: glazing to its clear height, its roof to Z_ROOF
    sh.poly(e.band(lo, hi, 0, Z_CLEAR), fill=GLASS, stroke=GLASS_LINE, sw=0.8)
    sh.poly(e.band(lo, hi, Z_CLEAR, Z_ROOF), fill=CHARCOAL, stroke=INK, sw=0.8)
    for o in sv.list("openings"):
        b, h = num(get(o, "bearing")), num(get(o, "half_deg"), 0.0)
        if b is None or get(o, "kind") == "joint" or not (in_range(b - h, lo, hi) or in_range(b + h, lo, hi)):
            continue
        head = num(get(o, "head_z"), Z_CLEAR)
        sh.poly(e.band(b - h, b + h, 0, head), fill=OPENING, stroke=INK, sw=1.2)
    for lv in sv.list("louvres"):
        b = num(get(lv, "bearing"))
        if b is not None and in_range(b, lo, hi):
            sh.poly(e.rect(b, num(get(lv, "w"), 0.4), num(get(lv, "z0")), num(get(lv, "z1")),
                           num(get(lv, "r1"), R_GLAZE)), fill=LOUVRE, stroke=OAK_DARK, sw=0.5)
    rb = get(sv.d, "ring_beam")
    if rb:
        z0, z1 = num(get(rb, "z0")), num(get(rb, "z1"))
        sh.poly(e.band(lo, hi, z0, z1), fill=OAK, stroke=INK, sw=1.0)
        sh.poly(e.band(lo, hi, z1 - 0.6, z1), fill=ROOF_GREY, stroke="none", sw=0)
        sh.line((e.x(hi), e.y(z0) + 1.5), (e.x(lo), e.y(z0) + 1.5), stroke=GLOW, sw=3)
    for p in sv.list("piers"):
        b = num(get(p, "bearing"))
        box = get(p, "outer")
        if b is not None and box and in_range(b, lo, hi):
            sh.poly(e.rect(b, num(get(box, "w")), num(get(box, "z0")), num(get(box, "z1")), num(get(box, "r1"))),
                    fill=OAK, stroke=INK, sw=1.0)
    if show_forks:
        for f in sv.list("forks"):
            a, c = get(f, "foot"), get(f, "land")
            if not a or not c or not (in_range(sv.bearing(a), lo, hi) or in_range(sv.bearing(c), lo, hi)):
                continue
            w = float((get(f, "section") or [2.0])[0])
            sh.line(e(a), e(c), stroke=INK, sw=w * PX + 2)
            sh.line(e(a), e(c), stroke=OAK, sw=w * PX)
        for n in sv.list("nodes"):
            pt = get(n, "point")
            if pt and in_range(sv.bearing(pt), lo, hi):
                sh.circle(e(pt), 6, fill=BRONZE, stroke=INK, sw=0.8)
        for s in sv.list("shoes"):
            pt = get(s, "point")
            if pt and in_range(sv.bearing(pt), lo, hi):
                q = e(pt)
                sh.poly([(q[0] - 9, q[1] - 6), (q[0] + 9, q[1] - 6), (q[0] + 9, q[1] + 4), (q[0] - 9, q[1] + 4)],
                        fill=BRONZE, stroke=INK, sw=0.8)


def elev_axes(sh, e, sv, lo, hi, z_marks):
    sh.line((e.x(hi) - 10, e.y(0)), (e.x(lo) + 10, e.y(0)), stroke=INK, sw=2)
    for z, label in z_marks:
        y = e.y(z)
        sh.line((e.x(lo) + 4, y), (e.x(lo) + 14, y), stroke=INK, sw=1)
        sh.text((e.x(lo) + 18, y + 4), "%s %.0f" % (label, z), size=12, anchor="start", fill=NOTE)
    for p in sv.list("piers"):
        b = num(get(p, "bearing"))
        if b is not None and in_range(b, lo, hi):
            sh.text((e.x(b), e.y(0) + 18), "%g" % b, size=12, fill=NOTE)
    for o in sv.list("openings"):
        b = num(get(o, "bearing"))
        if b is not None and in_range(b, lo, hi):
            sh.text((e.x(b), e.y(0) + 36), str(get(o, "key", "")), size=13, weight="bold")


def max_beam_z(sv, lo, hi):
    zs = []
    for bm in sv.list("edge_beams"):
        _, hgt = sv.beam_section(bm)
        for p, q in get(bm, "lengths") or []:
            for pt in (p, q):
                if in_range(sv.bearing(pt), lo, hi):
                    zs.append(pt[2] + hgt / 2)
    for s in sv.list("springs"):
        pt = get(s, "point")
        if pt and in_range(sv.bearing(pt), lo, hi):
            zs.append(pt[2] + float((get(s, "section") or [0, 0])[1]) / 2)
    return max(zs + [sv.drum_top])


def mouth_elevation(sv, svg_dir):
    bm = sv.beam(MOUTH)
    span = sv.beam_span(bm) if bm else None
    if span is None:
        return None
    pitch = sv.pitch()
    lo, hi = span[0] - pitch / 2, span[1] + pitch / 2
    ztop = max_beam_z(sv, lo, hi) + 8
    sh = Sheet()
    e = ElevView(sv, lo, hi, -2, ztop, MARGIN + TITLE_H)
    W = int(e.w + 2 * MARGIN + 80)
    sh.clip("view", MARGIN - 5, MARGIN + TITLE_H - 5, MARGIN + e.w + 5, e.y(-2))
    sh.group("view")
    draw_beams_elev(sh, e, sv, lo, hi)
    draw_wall_elev(sh, e, sv, lo, hi, show_forks=True)
    sh.end()
    rb = get(sv.d, "ring_beam") or {}
    elev_axes(sh, e, sv, lo, hi, [(0, "street"), (Z_CLEAR, "concourse"), (Z_ROOF, "concourse roof"),
                                  (num(get(rb, "z0"), sv.drum_top), "ring beam under"), (sv.drum_top, "wall top")])
    sh.text((MARGIN, 40), "Brief 56 survey: mouth %s (%s) wall, unrolled elevation from outside, 1:1"
            % (MOUTH, get(bm, "name", "")), size=20, anchor="start", weight="bold")
    sh.text((MARGIN, 64), "x: arc length at the glazing radius (%.1f studs), bearings growing to the left; z up. "
            "Forks, nodes and the edge beam projected by bearing. No arch in this mouth.%s"
            % (R_GLAZE, " STUB DATA." if sv.stub else ""), size=14, anchor="start", fill=NOTE)
    y = e.y(0) + 60
    scale_bar(sh, MARGIN, y, PX)
    lh = legend(sh, [("fill", OAK, "oak pier / ring beam / branch"), ("fill", LOUVRE, "oak louvre"),
                     ("dot", BRONZE, "bronze node / shoe"), ("fill", ROOF_FILL, "roof edge beam (section 4 x 12)"),
                     ("line", GLOW, "warm light line"), ("fill", GLASS, "concourse glazing"),
                     ("fill", CHARCOAL, "concourse roof"), ("fill", OPENING, "exit opening")],
                MARGIN, y + 60, W - 2 * MARGIN)
    return finish(sh, W, int(y + 60 + lh + 10), "mouth-elevation", svg_dir, sv.stub)


# ------------------------------------------------------------------------------------------------------ sections
def section_panel(sh, sv, b, bm, x0, top, title, z1):
    """One radial section at archive bearing b (r to the right, outward; z up) at (x0, top); returns (w, h)."""
    rb = get(sv.d, "ring_beam") or {}
    pier = next((p for p in sv.list("piers") if abs(wrapd(num(get(p, "bearing"), 1e9) - b)) < 1e-6), None)
    forks = [f for f in sv.list("forks") if abs(wrapd(num(get(f, "pier"), 1e9) - b)) < 1e-6]
    arriving = [f for f in sv.list("forks") if abs(wrapd(num(get(f, "to"), 1e9) - b)) < 1e-6]
    hit = sv.beam_at(bm, b) if bm else None
    bw, bh = sv.beam_section(bm) if bm else (RD.EDGE_W, RD.EDGE_H)
    rs = [R_INNER - 8, R_FIN1 + 8] + [sv.radius(get(f, "land")) + 6 for f in forks + arriving if get(f, "land")]
    if hit:
        rs.append(hit[1] + bw + 6)
    r0, r1 = min(rs), max(rs)
    s = SECTION_PX

    def P(r, z):
        return (x0 + (r - r0) * s, top + (z1 - z) * s)

    def box(ra, rb_, za, zb, **kw):
        sh.poly([P(ra, za), P(rb_, za), P(rb_, zb), P(ra, zb)], **kw)

    w, h = (r1 - r0) * s, (z1 + 4) * s
    # the concourse: inner glass, roof slab, glazing line
    box(R_INNER - 0.3, R_INNER + 0.3, 0, Z_CLEAR, fill=GLASS, stroke=GLASS_LINE, sw=1)
    box(R_INNER, R_GLAZE_OUT, Z_CLEAR, Z_ROOF, fill=CHARCOAL, stroke=INK, sw=0.8)
    box(R_GLAZE_IN, R_GLAZE_OUT, 0, Z_CLEAR, fill=GLASS, stroke=GLASS_LINE, sw=1)
    lv = min(sv.list("louvres"), key=lambda q: abs(wrapd(num(get(q, "bearing"), 1e9) - b)), default=None)
    if lv:
        box(num(get(lv, "r0")), num(get(lv, "r1")), num(get(lv, "z0")), num(get(lv, "z1")), fill=LOUVRE,
            stroke=OAK_DARK, sw=0.8, dash="4,3")
    if pier:
        for side in ("outer", "inner"):
            bx = get(pier, side)
            if bx:
                box(num(get(bx, "r0")), num(get(bx, "r1")), num(get(bx, "z0")), num(get(bx, "z1")), fill=OAK,
                    stroke=INK, sw=1.2, opacity=0.75)
    if rb:
        box(num(get(rb, "r0")), num(get(rb, "r1")), num(get(rb, "z0")), num(get(rb, "z1")), fill=OAK, stroke=INK,
            sw=1.2)
        box(num(get(rb, "r0")), num(get(rb, "r1")), num(get(rb, "z1")) - 0.6, num(get(rb, "z1")), fill=ROOF_GREY,
            stroke="none", sw=0)
        sh.line(P(num(get(rb, "r0")), num(get(rb, "z0")) - 0.3), P(num(get(rb, "r1")), num(get(rb, "z0")) - 0.3),
                stroke=GLOW, sw=3)
    # the cut pier hides the glass and the louvre band behind it: their outlines over it
    box(R_INNER - 0.3, R_INNER + 0.3, 0, Z_CLEAR, stroke=GLASS_LINE, sw=1.5)
    box(R_GLAZE_IN, R_GLAZE_OUT, 0, Z_CLEAR, stroke=GLASS_LINE, sw=1.5)
    if lv:
        box(num(get(lv, "r0")), num(get(lv, "r1")), num(get(lv, "z0")), num(get(lv, "z1")), stroke=OAK_DARK, sw=1.2,
            dash="4,3")
    if hit:
        (_, _, za), ra = hit
        box(ra - bw / 2, ra + bw / 2, za - bh / 2, za + bh / 2, fill=ROOF_FILL, stroke=ROOF_GREY, sw=1.2)
        sh.line(P(ra - bw / 2, za - bh / 2 - 0.3), P(ra + bw / 2, za - bh / 2 - 0.3), stroke=GLOW, sw=3)
        sh.text(P(ra + bw / 2 + 1.5, za + 2), "roof edge beam %g x %g" % (bw, bh), size=12, anchor="start")
    notes = []
    for f in arriving:
        a, c = get(f, "foot"), get(f, "land")
        if a and c:
            sh.line(P(sv.radius(a), a[2]), P(sv.radius(c), c[2]), stroke=OAK_DARK, sw=2, dash="6,4")
    for i, f in enumerate(forks[:1]):
        a, c = get(f, "foot"), get(f, "land")
        if not a or not c:
            continue
        fw = float((get(f, "section") or [2.0])[0])
        pa, pc = P(sv.radius(a), a[2]), P(sv.radius(c), c[2])
        sh.line(pa, pc, stroke=INK, sw=fw * s + 2)
        sh.line(pa, pc, stroke=OAK, sw=fw * s)
        length = num(get(f, "length")) or math.dist(a, c)
        dz = c[2] - a[2]
        ang = math.acos(max(-1.0, min(1.0, dz / length))) if length else 0.0
        true_end = P(sv.radius(a) + length * math.sin(ang), a[2] + length * math.cos(ang))
        sh.line(pa, true_end, stroke=BRONZE, sw=1.5, dash="3,3")
        notes.append("branch to %g: length %.1f, lean %.1f radial, %.1f tangential, section %s"
                     % (num(get(f, "to"), 0), length, num(get(f, "lean_radial_deg"), 0.0),
                        num(get(f, "lean_tangential_deg"), 0.0),
                        " x ".join("%g" % q for q in (get(f, "section") or []))))
    for sh_ in sv.list("shoes"):
        pt = get(sh_, "point")
        if pt and abs(wrapd(sv.bearing(pt) - b)) < 0.5:
            q = P(sv.radius(pt), pt[2])
            sh.poly([(q[0] - 9, q[1] - 6), (q[0] + 9, q[1] - 6), (q[0] + 9, q[1] + 4), (q[0] - 9, q[1] + 4)],
                    fill=BRONZE, stroke=INK, sw=0.8)
    sh.line(P(r0, 0), P(r1, 0), stroke=INK, sw=2)
    for z in (0, Z_CLEAR, Z_ROOF, sv.drum_top):
        sh.text(P(r0, z + 0.6), "%.0f" % z, size=11, anchor="start", fill=NOTE)
    for r, lab in ((R_INNER, "inner glass"), (R_GLAZE, "glazing")):
        sh.text((P(r, 0)[0], P(r, 0)[1] + 16), lab, size=11, fill=NOTE)
    sh.text((x0, top - 12), title, size=15, anchor="start", weight="bold")
    for i, n in enumerate(notes or ["no fork at this pier"]):
        sh.text((x0, top + h + 16 + 16 * i), n, size=12, anchor="start", fill=NOTE)
    return w, h + 16 * (len(notes) + 1)


def sections(sv, svg_dir):
    bm = sv.beam(MOUTH)
    span = sv.beam_span(bm) if bm else None
    if span is None:
        return None
    lo, hi = span
    mid = lo + ((hi - lo) % 360.0) / 2
    piers = [num(get(p, "bearing")) for p in sv.list("piers") if num(get(p, "bearing")) is not None]
    crown = min(piers, key=lambda q: abs(wrapd(q - mid)))
    forked = sorted({num(get(f, "pier")) for f in sv.list("forks")
                     if num(get(f, "pier")) is not None and in_range(num(get(f, "pier")), lo, hi)})
    end = min(forked, key=lambda q: min(abs(wrapd(q - lo)), abs(wrapd(q - hi))), default=None)
    sh = Sheet()
    top = MARGIN + TITLE_H + 30
    x = MARGIN
    hs = []
    z1 = max_beam_z(sv, lo, hi) + 8
    for b, label in ((crown, "mouth crown"), (end, "mouth end, the forked pier nearest a spring")):
        if b is None:
            continue
        w, h = section_panel(sh, sv, b, bm, x, top, "Archive %g: %s" % (b, label), z1)
        x += w + MARGIN + SECTION_LABEL_W
        hs.append(h)
    W = int(max(x, 1400))
    sh.text((MARGIN, 40), "Brief 56 survey: radial sections, mouth %s (%s), 1:1" % (MOUTH, get(bm, "name", "")),
            size=20, anchor="start", weight="bold")
    sh.text((MARGIN, 64), "r across (outward to the right), z up. The branch is drawn in the section's plane; the "
            "dotted bronze line is its true length and lean turned into the plane.%s"
            % (" STUB DATA." if sv.stub else ""), size=14, anchor="start", fill=NOTE)
    y = top + max(hs + [0]) + 40
    scale_bar(sh, MARGIN, y, SECTION_PX, 20)
    lh = legend(sh, [("fill", OAK, "oak pier / ring beam / branch"), ("fill", LOUVRE, "louvre band (nearest louvre)"),
                     ("line", OAK_DARK, "arriving branches (dashed)"), ("dot", BRONZE, "bronze shoe"),
                     ("fill", ROOF_FILL, "roof edge beam"), ("line", GLOW, "warm light line"),
                     ("fill", GLASS, "glass"), ("fill", CHARCOAL, "concourse roof")], MARGIN, y + 60,
                W - 2 * MARGIN)
    return finish(sh, W, int(y + 60 + lh + 10), "sections", svg_dir, sv.stub)


# --------------------------------------------------------------------------------------------------------- joint
def joint_range(sv):
    j = sv.joint(JOINT_KEY)
    if not j:
        print("render_wall: no joint %s; joint sheets skipped" % JOINT_KEY)
        return None
    b, h = num(get(j, "bearing")), num(get(j, "half_deg"), SD.JOINT_HALF_DEG)
    pitch = sv.pitch()
    return j, b, h, b - h - pitch, b + h + pitch


def springs_in(sv, lo, hi):
    return [s for s in sv.list("springs") if get(s, "point") and in_range(sv.bearing(get(s, "point")), lo, hi)]


def joint_plan(sv, svg_dir):
    jr = joint_range(sv)
    if not jr:
        return None
    j, b, half, lo, hi = jr
    sh, v = Sheet(), PlanView(sv, b)
    ring = [tuple(p) for p in get(j, "ring_outline") or []]
    # the view stops JOINT_RING_SHOWN past the drum's outer line: the ring's drum side, cropped
    extra = [tuple(get(s, "point")[:2]) for s in springs_in(sv, lo, hi)] + [sv.at(b, R_FIN1 + JOINT_RING_SHOWN)]
    w, h = v.fit(plan_extent(sv, lo, hi, extra), MARGIN + TITLE_H)
    W = int(w + 2 * MARGIN)
    sh.clip("view", MARGIN - 20, MARGIN + TITLE_H - 20, W - MARGIN + 20, MARGIN + TITLE_H + h + 20)
    sh.group("view")
    if ring:
        sh.poly([v(p) for p in ring], fill=STONE, stroke=EXISTING, sw=1.5)
    draw_plan_common(sh, v, sv, lo, hi, show_forks=True)
    for s in springs_in(sv, lo, hi):
        pt, d = get(s, "point"), get(s, "dir") or [0.0, 0.0]
        sw_, _ = (get(s, "section") or [RD.EDGE_W, RD.EDGE_H])[:2]
        q0, q1 = v(pt), v((pt[0] + d[0] * 14, pt[1] + d[1] * 14))
        sh.line(q0, q1, stroke=ROOF_GREY, sw=float(sw_) * PX, cap="butt")
        sh.circle(q0, 4, fill=INK, stroke=INK, sw=0.5)
        sh.text((q0[0], q0[1] + 18), "%s %s spring" % (get(s, "tower", ""), get(s, "role", "")), size=12)
    sh.end()
    plan_labels(sh, v, sv, lo, hi, R_INNER - 3, (R_INNER + R_GLAZE_IN) / 2)
    if ring:
        c = v(sv.at(b, R_FIN1 + JOINT_RING_SHOWN * 0.75))
        sh.text((c[0], c[1]), "%s base ring at grade, to %g (existing; item 8 reclads it)"
                % (TOWER_NAMES.get(get(j, "tower"), get(j, "tower", "")), num(get(j, "ring_top_z"), 0)), size=13)
    sh.text((MARGIN, 40), "Brief 56 survey: item 19b's proposal at %s (%s), plan from above, archive %.2f to %.2f "
            "and a pier pitch either side" % (JOINT_KEY, TOWER_NAMES.get(get(j, "tower"), get(j, "tower", "")),
                                              b - half, b + half), size=20, anchor="start", weight="bold")
    sh.text((MARGIN, 64), "Proposed in oak and bronze: piers over the joint stand on the tower ring's beam from its "
            "top to the wall's top, louvres between, no forks. Existing in grey.%s"
            % (" STUB DATA." if sv.stub else ""), size=14, anchor="start", fill=NOTE)
    y = MARGIN + TITLE_H + h + 40
    scale_bar(sh, MARGIN, y, PX)
    lh = legend(sh, [("fill", OAK, "oak pier (proposed)"), ("fill", LOUVRE, "oak louvre"),
                     ("dash", OAK, "ring beam band (above)"), ("fill", STONE, "tower base ring (existing)"),
                     ("line", ROOF_GREY, "roof spring (point and direction)"),
                     ("dash", ROOF_FILL, "roof edge beam (above)"), ("fill", GLASS, "glazing / inner glass"),
                     ("fill", OPENING, "opening")], MARGIN, y + 60, W - 2 * MARGIN)
    return finish(sh, W, int(y + 60 + lh + 10), "joint-plan", svg_dir, sv.stub)


def joint_elevation(sv, svg_dir):
    jr = joint_range(sv)
    if not jr:
        return None
    j, b, half, lo, hi = jr
    ring_top = num(get(j, "ring_top_z"), 0.0)
    ztop = max_beam_z(sv, lo, hi) + 8
    sh = Sheet()
    e = ElevView(sv, lo, hi, -2, ztop, MARGIN + TITLE_H)
    W = int(e.w + 2 * MARGIN + 110)
    sh.clip("view", MARGIN - 5, MARGIN + TITLE_H - 5, MARGIN + e.w + 5, e.y(-2))
    sh.group("view")
    draw_beams_elev(sh, e, sv, lo, hi)
    draw_wall_elev(sh, e, sv, lo, hi, show_forks=True)
    # existing: the tower's base ring at grade over the joint's span (drawn over the concourse there)
    sh.poly(e.band(b - half, b + half, 0, ring_top), fill=STONE, stroke=EXISTING, sw=1.5)
    for o in sv.list("openings"):
        ob, oh = num(get(o, "bearing")), num(get(o, "half_deg"), 0.0)
        if ob is not None and get(o, "kind") == "exit" and in_range(ob, b - half, b + half):
            sh.poly(e.band(ob - oh, ob + oh, 0, num(get(o, "head_z"), Z_CLEAR)), fill=OPENING, stroke=EXISTING,
                    sw=1.2, dash="4,3")
    # proposed: the tower ring's beam (the roof's tower-edge section) under the piers, and the piers over the joint
    sh.poly(e.band(b - half, b + half, ring_top - RD.TOWER_EDGE_H, ring_top), fill=OAK, stroke=INK, sw=1.2)
    sh.line((e.x(b + half), e.y(ring_top - RD.TOWER_EDGE_H) + 1.5),
            (e.x(b - half), e.y(ring_top - RD.TOWER_EDGE_H) + 1.5), stroke=GLOW, sw=3)
    for p in sv.list("piers"):
        pb, box = num(get(p, "bearing")), get(p, "outer")
        if pb is not None and box and in_range(pb, lo, hi):
            sh.poly(e.rect(pb, num(get(box, "w")), num(get(box, "z0")), num(get(box, "z1")), num(get(box, "r1"))),
                    fill=OAK, stroke=INK, sw=1.0)
    for s in springs_in(sv, lo, hi):
        pt = get(s, "point")
        sw_, sh_h = [float(q) for q in (get(s, "section") or [RD.EDGE_W, RD.EDGE_H])[:2]]
        sh.poly(e.rect(sv.bearing(pt), sw_, pt[2] - sh_h / 2, pt[2] + sh_h / 2, sv.radius(pt)), fill=ROOF_GREY,
                stroke=INK, sw=1.0)
        q = e(pt)
        sh.text((q[0], q[1] - sh_h / 2 * PX - 8), "%s %s" % (get(s, "tower", ""), get(s, "role", "")), size=12)
    sh.end()
    sh.text(((e.x(b - half) + e.x(b + half)) / 2, e.y(ring_top / 2)),
            "%s base ring at grade (existing; item 8 reclads it)"
            % TOWER_NAMES.get(get(j, "tower"), get(j, "tower", "")), size=14, fill=INK)
    rb = get(sv.d, "ring_beam") or {}
    elev_axes(sh, e, sv, lo, hi, [(0, "street"), (ring_top - RD.TOWER_EDGE_H, "ring beam under"),
                                  (ring_top, "ring top"), (num(get(rb, "z0"), sv.drum_top), "drum beam under"),
                                  (sv.drum_top, "wall top")])
    sh.text((MARGIN, 40), "Brief 56 survey: item 19b's proposal at %s (%s), unrolled elevation from outside, 1:1"
            % (JOINT_KEY, TOWER_NAMES.get(get(j, "tower"), get(j, "tower", ""))), size=20, anchor="start",
            weight="bold")
    sh.text((MARGIN, 64), "Over the joint: piers at the drum's rhythm from the ring top (%g) to the wall's top (%g) on "
            "the tower ring's beam (%g x %g), louvres between, no forks. Roof springs above for context.%s"
            % (ring_top, sv.drum_top, RD.TOWER_EDGE_W, RD.TOWER_EDGE_H, " STUB DATA." if sv.stub else ""),
            size=14, anchor="start", fill=NOTE)
    y = e.y(0) + 60
    scale_bar(sh, MARGIN, y, PX)
    lh = legend(sh, [("fill", OAK, "oak pier / beams (proposed)"), ("fill", LOUVRE, "oak louvre"),
                     ("fill", STONE, "tower base ring (existing)"), ("fill", ROOF_GREY, "roof spring (end section)"),
                     ("fill", ROOF_FILL, "roof edge beam"), ("line", GLOW, "warm light line"),
                     ("fill", GLASS, "concourse glazing"), ("dot", BRONZE, "bronze node / shoe")],
                MARGIN, y + 60, W - 2 * MARGIN)
    return finish(sh, W, int(y + 60 + lh + 10), "joint-elevation", svg_dir, sv.stub)


SHEETS = (mouth_plan, mouth_elevation, sections, joint_plan, joint_elevation)


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    svg_dir = None
    if "--svg-dir" in argv:
        svg_dir = argv[argv.index("--svg-dir") + 1]
        args = [a for a in args if a != svg_dir]
    path = Path(args[0] if args else DEFAULT_SURVEY)
    if not path.exists():
        print("render_wall: %s does not exist" % path)
        return 1
    sv = Survey(json.loads(path.read_text()), path)
    svg_dir = svg_dir or tempfile.mkdtemp(prefix="render_wall_")
    os.makedirs(svg_dir, exist_ok=True)
    print("render_wall: %s%s; SVGs in %s" % (path, " (stub)" if sv.stub else "", svg_dir))
    for sheet in SHEETS:
        sheet(sv, svg_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
