#!/usr/bin/env python3
"""Phase 5g Sky Garden ceiling art: the tile grid of the lit ink landscape on the soffit over floor 181.

Usage: skyceiling_plan.py [OUT_DIR]
Source of truth for the ceiling painting (brief 16; b2's design, docs/detail-notes/5g/ink-research.md). It paints
a Korean ink landscape in Jeong Seon's manner: the circular medallion of Geumgang jeondo (pale granite pillars in
vertical strokes against dark earthen hills and pine forest, a stream through the valley between them, a mist band
round it all, empty paper (여백) in the corners), with Inwang jesaekdo's tonal plan (near-black layered mass, mist
left as paper, small dark pines), and a few warm accents: the moon (달빛), a pavilion, a red seal. The painting is
procedural but art-directed and deterministic (a fixed seed). It is painted at each preview tile size (1 and
2 studs): the masses are the same shapes in studs at both; the strokes and dots are laid in tiles, sparser at 2.
The lift core and the eight junction columns are cut out (null cells). It prints the checks (PASS or FAIL lines,
like skygarden_plan.py) and, given OUT_DIR, writes grid_<tile>.json for each size and day-colour PNGs.

Frames: plan x east, plan y north on Dalbit's plate (as plans/render_plan.py); the art covers the whole plate. The
painting's own axes (b2's ruling, so that it reads upright from the observation deck looking up and east): its up
runs along plan -x (west: the far peaks and the sky overhead the deck; its foreground and the stream's mouth are at
the east, low in that view), its right along plan -y (south). The code paints in those axes: u = PLATE - plan y
(right), v = PLATE - plan x (up); to_plan() turns a painting into plan order. The JSON cells are row-major: row 0 is
plan y 0 (south), column 0 is plan x 0 (west).
Values come read-only from studio/build/Plan.luau, Kit.luau (Kit.SkyArt, the palette and the night parameters;
Kit.Detail.BRASS_LINE), SkyGardenPlan.luau (the soffit's height) and context_plan.py (the columns' brass rings).
Needs numpy.
"""
import json
import math
import random
import re
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()
KIT_TEXT = (HERE.parent / "build" / "Kit.luau").read_text()
SG_TEXT = (HERE / "SkyGardenPlan.luau").read_text()
CP_TEXT = (HERE / "context_plan.py").read_text()


def plan_num(name):
    return float(re.search(r"^\t" + name + r" = (-?[0-9.]+),$", PLAN_TEXT, re.M).group(1))


def plan_table(name):
    m = re.search(r"^\t" + name + r" = \{([^{}]*)\},$", PLAN_TEXT, re.M)
    return [float(v) for v in m.group(1).split(",")]


def plan_pairs(name):
    m = re.search(r"^\t" + name + r" = \{(.*)\},$", PLAN_TEXT, re.M)
    return [[float(v) for v in g.split(",")] for g in re.findall(r"\{([^{}]*)\}", m.group(1))]


def kit_detail(name):
    return float(re.search(r"^\t" + name + r" = (-?[0-9.]+),", KIT_TEXT, re.M).group(1))


def kit_palette(name):
    """A Kit.Palette entry's colour."""
    m = re.search(r"^\t" + name + r" = \{ M\.\w+, rgb\((\d+), (\d+), (\d+)\)", KIT_TEXT, re.M)
    return tuple(int(v) for v in m.groups())


def sky_art():
    """Kit.SkyArt: its colours (rgb) and numbers, by entry name."""
    body = re.search(r"^Kit\.SkyArt = \{\n(.*?)^\}", KIT_TEXT, re.M | re.S).group(1)
    out = {k: (int(r), int(g), int(b)) for k, r, g, b in
           re.findall(r"^\t(\w+) = rgb\((\d+), (\d+), (\d+)\),", body, re.M)}
    out.update({k: float(v) for k, v in re.findall(r"^\t(\w+) = (-?[0-9.]+),", body, re.M)})
    return out


# ---------------------------------------------------------------- sources (read-only)
PLATE = plan_num("PLATE")
COLS = plan_pairs("COLS")
CORE = plan_table("CORE")                 # x0, y0, x1, y1: the core's outer faces. Core.floor builds its walls
                                          # (CORE_WALL) inside this rect, so the rect is the whole cut-out
COL_R = plan_num("COL_R")
RING_OUT = float(re.search(r"junction=dict\(ring_h=[0-9.]+, ring_out=([0-9.]+)", CP_TEXT).group(1))
COL_CUT = COL_R + RING_OUT                # a junction column with its brass ring
CEIL = float(re.search(r"^\tCEIL = ([0-9.]+),", SG_TEXT, re.M).group(1))
FLOOR = float(re.search(r"^\tZ = ([0-9.]+),", SG_TEXT, re.M).group(1))
FRAME_W = kit_detail("BRASS_LINE")        # the thin brass frame line round the plate and each cut-out
STRUCTURE = kit_palette("Concrete")       # the core and the columns in the previews: raw concrete
ART = sky_art()
PANEL = ART["Panel"]
INKS = 6                                  # Kit.SkyArt's ink steps, Ink1 (darkest) to Ink6 (palest)
COVER = [ART[f"Ink{k}"] for k in range(1, INKS + 1)]

SEED = 2026103016
TILES = (1, 2)                            # the two preview tile sizes (studs per tile; b2's design)
PNG_PX = 3                                # the day PNG's pixels per stud
CEN = PLATE / 2                           # the medallion's centre: the plate's

# ---------------------------------------------------------------- palette
# Codes: 0 paper, 1..6 ink by darkness (1 the palest, Ink6; 6 the darkest, Ink1), then the colours.
NAMES = ["paper"] + [f"ink{INKS + 1 - k}" for k in range(1, INKS + 1)] + \
        ["indigo", "ochre", "moon", "halo", "seal", "pavilion"]
CODE = {n: i for i, n in enumerate(NAMES)}
PAPER, INDIGO, OCHRE, MOON, HALO, SEAL, PAVIL = (CODE[n] for n in ("paper", "indigo", "ochre", "moon", "halo",
                                                                   "seal", "pavilion"))
NULL = -1


def mix(a, b, s):
    return tuple(int(round(a[i] + (b[i] - a[i]) * s)) for i in range(3))


def day_colours():
    p = ART["Paper"]
    out = {"paper": p}
    for k in range(1, INKS + 1):
        out[f"ink{k}"] = mix(p, ART["K"], ART[f"Ink{k}"])
    out.update(indigo=ART["Indigo"], ochre=ART["Ochre"], moon=ART["Moon"], halo=mix(p, ART["Moon"], ART["Halo"]),
               seal=ART["Seal"], pavilion=ART["Pavilion"])
    return out


DAY = day_colours()


def luma(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


# ======================================================================================
# the composition, in the painting's axes: u (right, plan south), v (up, plan west); studs
R_MED = 112                               # the medallion's mean radius: the mass inside, the mist band and the
                                          # corners outside (sized so paper is about 35-45 % of the art)
# the stream (the valley's S-curve between the earth half, left, and the granite half, right): (v, u) points,
# from its source under the summit's cloud down to its mouth in the mist at the bottom (the foreground)
STREAM = [(150, 132), (134, 125), (118, 115), (102, 107), (86, 106), (70, 111), (54, 110), (38, 104), (22, 106),
          (6, 110)]
STREAM_TOP = STREAM[0][0]
# Birobong: the summit, Inwang's dark rock dome at the upper left, its right flank lost in the cloud the core
# rises through, the moon over its crown (u, base v, half width, height)
BIROBONG = (50, 122, 36, 80)
# the earthen hills, far to near (u, base v, half width, height, ochre wash on the lit slope)
HILLS = [(102, 110, 30, 32, False), (84, 86, 26, 24, False), (44, 80, 36, 28, True), (22, 58, 22, 24, False),
         (64, 46, 30, 24, True), (94, 30, 16, 18, False)]
# the pine forest masses (union of ellipses: u, v, half width, half height)
FORESTS = [
    [(104, 128, 14, 7), (92, 124, 10, 6), (118, 124, 8, 5)],         # under the summit's cloud, by the stream's source
    [(36, 90, 20, 9), (56, 84, 16, 7), (22, 80, 10, 8)],             # mid left, below the mist band
    [(44, 34, 18, 9), (30, 42, 10, 7), (62, 28, 12, 6)],             # the foreground, by the pavilion
    [(206, 44, 12, 14), (192, 30, 10, 7)],                            # the bottom right, by the near peaks
]
# the granite: about ten major pillars (Geumgang jeondo's fingers, simplified), far rows to near: (u, base v, tip v,
# base width, lean in u per v); each stands among two or three smaller shoulder spires
PILLARS = [
    (152, 170, 226, 24, 0.0), (180, 158, 216, 28, -0.03), (205, 142, 196, 22, 0.03),
    (140, 128, 192, 22, 0.04), (166, 118, 196, 30, 0.0), (194, 106, 172, 26, -0.02),
    (130, 84, 150, 22, 0.03), (156, 76, 150, 28, -0.01), (184, 66, 130, 26, 0.02), (208, 60, 108, 18, 0.0),
    (142, 30, 98, 26, 0.02), (168, 22, 92, 30, -0.02), (194, 30, 80, 22, 0.0),
]
ROW_ENDS = (3, 6)                         # the pillars before each index form a row; a mist lens follows each row
LENSES = [(160, 136, 216, 2.5), (120, 126, 212, 2.5)]   # mists between the rows: v, u0, u1, half height
FOOT = 12                                 # a spire's dark foot below its base: the cleft where trees grow
CORE_MIST = 7                             # the core's cloud: its width round the core (plus a wave)
SUMMIT = (92, 118)                        # the cloud's opening from the core up to the sky: u0, u1
BAND = (114, 9, 66)                       # Inwang's horizontal mist band across the earth half: v, half height, u end
VALLEY = 70                               # the valley's mist widens along the stream below this v to its mouth
BAY = 13                                  # the mist bay round each column at the medallion's rim
# the far range in pale indigo: distant peaks behind the granite's far row, standing out of the rim (u, width,
# height above the rim)
FAR = [(140, 14, 7), (164, 16, 9), (192, 16, 9), (214, 14, 6)]
HAZE = (12, 96, 10)                       # the palest wash behind them, Geumgang's haze over the medallion's far rim:
                                          # from, to (degrees round from the painting's right), depth past the rim
MOON_C = (50, 224)                        # the moon's centre (u, v): in the top 여백 over the deck, upper left
MOON_R = 8                                # its radius (16 across)
HALO_W = 3                                # the halo ring's width
SEAL_AT = (44, 22, 4)                     # the seal: its lower left corner (u, v) and side, in the bottom left 여백
CLEARING = (90, 46, 17, 11)               # the mist the pavilion stands against: centre (u, v), half width, half height
PAVILION_AT = (80, 34)                    # the pavilion's lower left corner (u, v): by the stream, in the foreground
FG_PINES = [(100, 30, 22, -1), (74, 34, 15, 1)]   # foreground pines: u, base v, height, lean side


def wave(rng, x, terms):
    """A smooth wave of x: a sum of sines (amplitude, period) with random phases."""
    return sum(a * np.sin(2 * math.pi * np.asarray(x) / p + rng.uniform(0, 2 * math.pi)) for a, p in terms)


def ring_wave(rng, th, terms):
    """A smooth wave round the circle (theta in radians): a sum of sines (amplitude, whole cycles)."""
    return sum(a * np.sin(k * th + rng.uniform(0, 2 * math.pi)) for a, k in terms)


def stream_u(v):
    vs = [p[0] for p in STREAM][::-1]
    us = [p[1] for p in STREAM][::-1]
    return np.interp(v, vs, us)


class Canvas:
    """One painting at tile size t: L holds each cell's ink (0 paper .. 6 darkest), C a colour code over it (0 none)."""

    def __init__(self, t):
        self.t = t
        self.n = int(round(PLATE / t))
        c = (np.arange(self.n) + 0.5) * t
        self.U, self.V = np.meshgrid(c, c, indexing="ij")       # [iu, iv] = [plan y, plan x]
        self.L = np.zeros((self.n, self.n), np.int8)
        self.C = np.zeros((self.n, self.n), np.int8)
        self.DU, self.DV = self.U - CEN, self.V - CEN
        self.R = np.hypot(self.DU, self.DV)
        self.TH = np.arctan2(self.DV, self.DU)
        self.keep = np.zeros((self.n, self.n), bool)            # rock that rises out of the medallion's rim

    def rng(self, name):
        return random.Random(f"{SEED}:{name}:{self.t}")

    def shape_rng(self, name):
        """Shapes are the same at every tile size; textures (rng) are not."""
        return random.Random(f"{SEED}:{name}")

    def iu(self, u):
        return int(math.floor(u / self.t))

    def put(self, iu, iv, level):
        if 0 <= iu < self.n and 0 <= iv < self.n:
            self.L[iu, iv] = level
            self.C[iu, iv] = 0

    def colour(self, iu, iv, code):
        if 0 <= iu < self.n and 0 <= iv < self.n:
            self.C[iu, iv] = code

    def codes(self):
        return np.where(self.C > 0, self.C, self.L).astype(np.int16)


# ---------------------------------------------------------------- zones
def medallion_r(cv):
    return R_MED + ring_wave(cv.shape_rng("rim"), cv.TH, [(2.5, 3), (1.6, 7), (0.8, 13)])


def earth_zone(cv):
    """The earth half: left of the stream, and everything left of its source above it (Birobong, the summit)."""
    s = stream_u(np.minimum(cv.V, STREAM_TOP))
    return cv.U < s


# ---------------------------------------------------------------- earth: hills, Mi dots, forest
def paint_hill(cv, name, uc, vb, a, b, ochre, zone, ochre_mask, strokes=False):
    """A soft earthen hill (토산) in Inwang's tones: a pale ridge line over a lit crest, a mid body thick with dark Mi
    dots (미점) in staggered rows under the ridge, darkening to a hollow at its foot; moss dots (태점) on the ridge;
    ochre: its lit slope (left) washed pale for the ochre. strokes: the summit's near-black dome instead, its face
    swept again and again by vertical strokes of the darkest ink (Inwang's 쇄찰), with a waterfall of bare paper."""
    t = cv.t
    rng = cv.rng(name)
    srng = cv.shape_rng(name)
    wob = wave(srng, cv.U, [(1.4, 29), (0.7, 11)])
    x = np.clip((cv.U - uc) / a, -1, 1)
    top = vb + b * np.clip(1 - x * x, 0, 1) ** 0.6 + wob
    inside = (np.abs(cv.U - uc) < a) & (cv.V <= top) & (cv.V >= vb - 24) & zone
    depth = top - cv.V                                    # studs under the ridge
    e = depth / b
    crest = (0.07 if strokes else 0.16) + 0.05 * wave(srng, cv.U, [(1, 17)])
    lvl = np.select([depth < t, e < crest, e < 0.55, e < 0.85], [1, 2, 3, 4], 5)
    if ochre:
        # the lit slope (left) washed pale, for the ochre: a broad patch under the crest
        lit = (cv.U < uc - 0.15 * a + wave(srng, cv.V, [(3, 13)])) & (e < 0.5 + 0.1 * wave(srng, cv.U, [(1, 11)]))
        lvl = np.where(lit & (depth >= t), 2, lvl)
        ochre_mask |= inside & lit & (depth >= t)
    cv.L[inside] = lvl[inside]
    cv.C[inside] = 0
    # Mi dots in staggered rows following the ridge
    dot_w = 2 if t == 1 else 1
    gap = 2 if t == 1 else 1
    iu0, iu1 = max(cv.iu(uc - a), 0), min(cv.iu(uc + a), cv.n - dot_w)
    for r in range(1, 80):
        dep = (r * gap + 0.5) * t
        if dep > b + 20:
            break
        step = rng.choice([3, 3, 3, 4]) if t == 1 else rng.choice([2, 2, 3])
        iu = iu0 + rng.randrange(step)
        while iu < iu1:
            u = (iu + 0.5) * t
            xx = min(1.0, abs(u - uc) / a)
            v = vb + b * max(0.0, 1 - xx * xx) ** 0.6 - dep + rng.choice([0, 0, t, -t])
            iv = int(math.floor(v / t))
            ee = dep / b
            dens = 0.35 if ee < 0.18 else (0.8 if ee < 0.85 else 0.35)
            if ochre and iv >= 0 and iv < cv.n and ochre_mask[iu, iv]:
                dens = 0.18
            if t == 2:
                dens *= 0.35
            if 0 <= iv < cv.n and inside[iu, iv] and rng.random() < dens:
                tone = 4 if ee < 0.18 else (6 if ee > 0.85 or rng.random() < 0.55 else 5)
                for k in range(dot_w):
                    if inside[iu + k, iv]:
                        cv.L[iu + k, iv] = tone
            iu += step + (1 if rng.random() < 0.3 else 0)
    if strokes:
        # the summit's face: the darkest ink swept down it over and over (적묵), a few streaks of wet light left
        # between, and thin waterfalls of bare paper after the rain (Inwang jesaekdo)
        body = inside & (e > crest)
        cv.L[body] = 5
        fall = cv.iu(uc + 0.22 * a)
        for iu in range(iu0, iu1):
            col = np.nonzero(body[iu])[0]
            if len(col) < 4:
                continue
            hi = col[-1]
            while hi > col[0]:
                ln = rng.randint(5, 16) if t == 1 else rng.randint(3, 8)
                tone = 6 if rng.random() < 0.75 else 4
                cv.L[iu, max(col[0], hi - ln):hi + 1] = tone
                hi -= ln + 1
            if iu == fall:
                n = len(col)
                cv.L[iu, col[0] + n // 4:col[0] + (3 * n) // 5] = 0
    # moss dots on the ridge
    ridge = inside & (depth < t)
    for iu in range(iu0, iu1):
        if rng.random() < (0.1 if t == 1 else 0.07):
            col = np.nonzero(ridge[iu])[0]
            if len(col):
                cv.L[iu, col[-1]] = 6


def forest_mask(cv, ellipses, name):
    srng = cv.shape_rng(name)
    m = np.zeros((cv.n, cv.n), bool)
    for (u, v, a, b) in ellipses:
        wob = 1 + 0.12 * wave(srng, np.arctan2(cv.V - v, cv.U - u) * 6, [(1, 2 * math.pi)])
        m |= ((cv.U - u) / a) ** 2 + ((cv.V - v) / b) ** 2 <= wob
    return m


def paint_forest(cv, name, ellipses):
    """A dark pine forest mass (Inwang's layered near-black): a charred core, needle layers as horizontal runs,
    and pine crowns standing out of its upper edge."""
    t = cv.t
    rng = cv.rng(name)
    m = forest_mask(cv, ellipses, name)
    edge = m & dilate(~m, 1)
    cv.L[m] = 6
    cv.C[m] = 0
    cv.L[edge] = 5
    # needle layers: short horizontal streaks (along u) of the lighter dark ink through the charred mass
    for iu in range(cv.n):
        col = np.nonzero(m[iu])[0]
        for iv in col:
            if rng.random() < (0.07 if t == 1 else 0.04):
                ln = rng.randint(2, 5) if t == 1 else rng.randint(1, 2)
                for k in range(ln):
                    if iu + k < cv.n and m[iu + k, iv]:
                        cv.L[iu + k, iv] = 5
    # crowns: flat, layered pine tops (Inwang's pines) standing out of the upper edge, each a little umbrella of
    # needle pads narrowing upward
    tops = {}
    for iu in range(cv.n):
        col = np.nonzero(m[iu])[0]
        if len(col):
            tops[iu] = col[-1]
    ius = sorted(tops)
    i = 0
    while i < len(ius):
        iu = ius[i]
        w = rng.randint(5, 9) if t == 1 else rng.randint(3, 4)
        h = rng.randint(2, 4) if t == 1 else rng.randint(1, 2)
        top = tops[iu] - (rng.randint(0, 2) if t == 1 else 0)
        mid = iu + w // 2
        for k in range(h):
            half = max(1, w // 2 - k)
            for du in range(-half, half + 1):
                cv.put(mid + du, top + 1 + k, 6 if k % 2 == 0 else 5)
        if t == 1:
            for k in range(1, 3):
                cv.put(mid, top + 1 - k, 6)
        i += w + (rng.randint(0, 2) if t == 1 else rng.randint(0, 1))


def paint_pine(cv, name, u, vb, h, side):
    """A foreground pine (Sehando, Inwang's pines): a dark trunk leaning a little, flat needle pads along it."""
    t = cv.t
    rng = cv.rng(name)
    iu = cv.iu(u)
    ivb = int(vb / t)
    n = max(3, int(h / t))
    lean_every = 6 if t == 1 else 4
    trunk = []
    cu = iu
    for k in range(n):
        if k and k % lean_every == 0:
            cu += side
        trunk.append((cu, ivb + k))
        cv.put(cu, ivb + k, 5)
    pads = 4 if t == 1 else 3
    for p in range(pads):
        k = n - 1 - int(p * n / (pads + 0.5))
        cu, iv = trunk[min(k, n - 1)]
        w = (rng.randint(4, 7) if t == 1 else rng.randint(2, 3)) - p // 2
        hh = 2 if t == 1 else 1
        shift = side * (p % 2) * (2 if t == 1 else 1) * (1 if p % 2 else -1)
        for dv in range(hh):
            ww = w - dv
            for du in range(-ww, ww + 1):
                cv.put(cu + du + shift, iv + dv, 6)


# ---------------------------------------------------------------- granite
def paint_spire(cv, name, uc, vb, vt, w, lean, zone, scale=1.0):
    """A granite spire (Geumgang jeondo): a pale pointed face of paper and the palest inks, cut by vertical stroke
    runs (수직준) drawn down from its top, denser and darker on the shadow side (right), outlined in the cleft
    inks, darkening down to a dark foot where the trees of the cleft grow."""
    t = cv.t
    rng = cv.rng(name)
    srng = cv.shape_rng(name)
    f = (cv.V - vb) / (vt - vb)
    centre = uc + lean * (cv.V - vb)
    half = w / 2 * np.clip(1 - np.clip(f, 0, 1) ** 2, 0, 1) ** 0.6 * (1 + wave(srng, cv.V, [(0.06, 19), (0.04, 7)]))
    half = np.where(f < 0, w / 2, half)
    inside = (np.abs(cv.U - centre) <= half) & (cv.V <= vt) & (cv.V >= vb - FOOT * scale) & zone
    if not inside.any():
        return
    s = (cv.U - centre) / np.maximum(half, 0.5)
    grain = wave(cv.shape_rng(name + "g"), cv.V, [(0.12, 11), (0.08, 5)])
    face = np.select([s + grain < -0.45, s + grain < 0.45], [0, 1], 2)
    face = np.where(f < 0, 5, face)
    cv.L[inside] = face[inside]
    cv.C[inside] = 0
    cv.keep |= inside & (f >= 0)
    foot = inside & (f < 0)
    dab = 2 if t == 1 else 1
    for iu, iv in zip(*np.nonzero(foot)):
        if rng.random() < 0.08:
            cv.L[iu:iu + dab, iv] = np.where(foot[iu:iu + dab, iv], 6, cv.L[iu:iu + dab, iv])
    # vertical strokes down the face, column by column
    face_in = inside & (f >= 0)
    for iu in range(cv.n):
        col = np.nonzero(face_in[iu])[0]
        if len(col) < 3:
            continue
        top, bot = col[-1] - 1, col[0]
        sm = float(np.mean(s[iu, col]))
        if sm < -0.3:
            prob, tone, frac = 0.3, 3, (0.2, 0.5)
        elif sm < 0.4:
            prob, tone, frac = 0.5, rng.choice([3, 4]), (0.3, 0.7)
        else:
            prob, tone, frac = 0.75, 4, (0.4, 0.9)
        if t == 2:
            prob *= 0.55
        height = top - bot + 1
        start = top - rng.randint(0, 2)
        while start > bot and rng.random() < prob:
            ln = max(2, int(height * rng.uniform(*frac)))
            end = max(bot, start - ln)
            for iv in range(end, start + 1):
                if cv.L[iu, iv] < tone:
                    cv.L[iu, iv] = tone
            start = end - rng.randint(3, 8)
            prob *= 0.5
        # the foot: strokes up from the base, ragged, so the face darkens into the cleft
        reach = int(height * rng.uniform(0.12, 0.42) * (1.2 if sm > 0 else 0.8) * (0.8 if t == 2 else 1))
        for iv in range(bot, min(top, bot + reach) + 1):
            k = (iv - bot) / max(1, reach)
            cv.L[iu, iv] = max(int(cv.L[iu, iv]), 5 if k < 0.35 else 4)
    # the outline: the shadow edge in the cleft ink, the lit edge and the top in the thinner one
    for iu in range(cv.n):
        col = np.nonzero(face_in[iu])[0]
        if len(col):
            cv.L[iu, col[-1]] = max(int(cv.L[iu, col[-1]]), 3 if s[iu, col[-1]] < 0 else 4)
    edge_r = face_in & (s > 1 - 1.2 * t / np.maximum(half, t))
    edge_l = face_in & (s < -1 + 1.0 * t / np.maximum(half, t))
    cv.L[edge_r] = 5
    cv.L[edge_l] = np.maximum(cv.L[edge_l], 4)


def paint_pillar(cv, name, p, zone):
    """A major pillar: two or three shoulder spires behind it, then the pillar itself."""
    uc, vb, vt, w, lean = p
    srng = cv.shape_rng(name + "s")
    n = srng.choice([2, 3])
    sides = [-1, 1] + [srng.choice([-1, 1])]
    for k in range(n):
        side = sides[k]
        sw = w * srng.uniform(0.45, 0.6)
        sh = (vt - vb) * srng.uniform(0.4, 0.6)
        su = uc + side * w * srng.uniform(0.35, 0.55)
        sb = vb + srng.uniform(-4, 6)
        paint_spire(cv, f"{name}s{k}", su, sb, sb + sh, sw, lean + side * 0.04, zone, 0.6)
    paint_spire(cv, name, uc, vb, vt, w, lean, zone)


def paint_lens(cv, name, v, u0, u1, hh):
    """A thin horizontal mist between rows of peaks: paper, tapering at its ends, fringed in the palest ink."""
    srng = cv.shape_rng(name)
    x = np.clip((cv.U - u0) / (u1 - u0), 0, 1)
    taper = np.sin(math.pi * x) ** 0.5
    mid = v + wave(srng, cv.U, [(1.5, 37), (0.8, 13)])
    m = (cv.U > u0) & (cv.U < u1) & (np.abs(cv.V - mid) < hh * taper + 0.3)
    fringe = dilate(m, 1) & ~m & cv.keep
    cv.L[m] = 0
    cv.C[m] = 0
    cv.L[fringe] = np.minimum(cv.L[fringe], 1)


# ---------------------------------------------------------------- mist
def dilate(m, k):
    out = m.copy()
    for _ in range(k):
        d = out.copy()
        d[1:, :] |= out[:-1, :]
        d[:-1, :] |= out[1:, :]
        d[:, 1:] |= out[:, :-1]
        d[:, :-1] |= out[:, 1:]
        d[1:, 1:] |= out[:-1, :-1]
        d[:-1, :-1] |= out[1:, 1:]
        d[1:, :-1] |= out[:-1, 1:]
        d[:-1, 1:] |= out[1:, :-1]
        out = d
    return out


def rect_dist(cv, r):
    """Distance in studs from each cell centre to the rect (u0, v0, u1, v1), 0 inside."""
    du = np.maximum(np.maximum(r[0] - cv.U, 0), cv.U - r[2])
    dv = np.maximum(np.maximum(r[1] - cv.V, 0), cv.V - r[3])
    return np.hypot(du, dv)


def core_uv():
    """The core in the painting's axes (u0, v0, u1, v1)."""
    return (PLATE - CORE[3], PLATE - CORE[2], PLATE - CORE[1], PLATE - CORE[0])


def col_uv(c):
    """A column's centre in the painting's axes."""
    return (PLATE - c[1], PLATE - c[0])


def to_plan(a):
    """A painting array [iu, iv] in plan order [y, x]: u and v both run against plan y and x."""
    return a[::-1, ::-1]


def mist_mask(cv, rim):
    """Where the painting is left as paper: the encircling band outside the medallion, the cloud the core rises
    through (the summit lost in it, opening up to the sky), the valley's mist widening down the stream to its mouth,
    Inwang's horizontal band across the earth half, and a bay round each column at the rim."""
    srng = cv.shape_rng("mist")
    outer = (cv.R > rim) & ~cv.keep
    cu = core_uv()
    ca = np.arctan2(cv.V - (cu[1] + cu[3]) / 2, cv.U - (cu[0] + cu[2]) / 2)
    lobes = 5 * np.clip(np.sin(ca * 7 + srng.uniform(0, 6.3)), 0, None) ** 0.7 + \
        3 * np.clip(np.sin(ca * 11 + srng.uniform(0, 6.3)), 0, None)
    cloud = rect_dist(cv, cu) < CORE_MIST + lobes
    s0, s1 = SUMMIT
    opening = (cv.V > cu[3] - 4) & (cv.U > s0 + wave(srng, cv.V, [(2, 13)])) & \
        (cv.U < s1 + wave(srng, cv.V, [(2, 11)]))
    s = stream_u(cv.V)
    valley = (cv.V < STREAM_TOP) & (np.abs(cv.U - s) < 1.5 + np.clip(VALLEY - cv.V, 0, None) * 0.12 +
                                    wave(srng, cv.V, [(0.8, 9)]))
    bv, bh, bu = BAND
    bmid = bv + wave(srng, cv.U, [(2.5, 47), (1.0, 17)])
    btaper = np.clip((bu - cv.U) / 26, 0, 1) ** 0.6
    band = (np.abs(cv.V - bmid) < bh * btaper) & (cv.U < bu)
    bays = np.zeros_like(outer)
    for c in COLS:
        if abs(math.hypot(c[0] - CEN, c[1] - CEN) - R_MED) < BAY:
            u, v = col_uv(c)
            bays |= np.hypot(cv.U - u, cv.V - v) < BAY + wave(srng, np.arctan2(cv.V - v, cv.U - u) * 4,
                                                                 [(1.5, 2 * math.pi)])
    pu, pv = PAVILION_AT
    cu_, cv_, ca_, cb_ = CLEARING
    clearing = ((cv.U - cu_) / ca_) ** 2 + ((cv.V - cv_) / cb_) ** 2 < 1 + 0.15 * wave(srng, cv.U, [(1, 7)])
    uc, vb, a, b = BIROBONG
    sky = (cv.U < SUMMIT[1]) & (cv.V > vb + b * 0.6) & ~cv.keep & \
        (cv.V > vb + b * np.clip(1 - ((cv.U - uc) / a) ** 2, 0, 1) ** 0.6 + 1)
    return outer | cloud | opening | valley | band | bays | clearing | sky


def apply_mist(cv, m):
    """Mist is paper; at its edge the painting steps down through a fringe of the palest inks (발묵's soft edge),
    its width wandering: one to three tiles at 1 stud, one or two at 2."""
    cv.L[m] = 0
    cv.C[m] = 0
    rings = [m]
    for k in range(4):
        rings.append(dilate(rings[-1], 1))
    srng = cv.shape_rng("fringe")
    wide = (wave(srng, cv.U, [(1, 23), (0.6, 9)]) + wave(srng, cv.V, [(1, 19), (0.6, 7)])) > 0.2
    caps = [1, 2, 4] if cv.t == 1 else [1, 3]
    for k, cap in enumerate(caps):
        ring = rings[k + 1] & ~rings[k]
        sel = ring & (cv.L > cap)
        cv.L[sel] = cap
        if k + 1 < len(caps):
            nxt = rings[k + 2] & ~rings[k + 1] & wide & (cv.L > cap)
            cv.L[nxt] = cap


# ---------------------------------------------------------------- the stream
def paint_stream(cv):
    """The stream down the valley: a thread of bare paper, its earth bank in the darkest ink, its rock bank lighter."""
    t = cv.t
    s = stream_u(cv.V)
    w = 1.0 if t == 1 else 1.0
    on = (cv.V <= STREAM_TOP) & (np.abs(cv.U - s) < w)
    bank_l = (cv.V <= STREAM_TOP) & (cv.U - s <= -w) & (cv.U - s > -w - t)
    bank_r = (cv.V <= STREAM_TOP) & (cv.U - s >= w) & (cv.U - s < w + t)
    cv.L[bank_l] = 6
    cv.L[bank_r] = np.maximum(cv.L[bank_r], 4)
    cv.L[on] = 0
    cv.C[on | bank_l | bank_r] = 0


# ---------------------------------------------------------------- accents
def paint_far_range(cv, zone):
    """The far range in pale indigo (담채; Geumgang's blue haze over its farthest peaks): flat distant peaks with no
    texture (R3: far planes palest, untextured), behind the granite's far row and standing out of the rim."""
    srng = cv.shape_rng("far")
    for k, (u, w, h) in enumerate(FAR):
        vr = CEN + math.sqrt(max(0.0, R_MED ** 2 - (u - CEN) ** 2))
        vt = vr + h
        vb = vt - 3 * h - 16
        f = (cv.V - vb) / (vt - vb)
        half = w / 2 * np.clip(1 - np.clip(f, 0, 1) ** 2, 0, 1) ** 0.6 * (1 + wave(srng, cv.V, [(0.08, 13)]))
        m = (np.abs(cv.U - u) <= half) & (cv.V <= vt) & (cv.V >= vb) & zone
        cv.C[m] = INDIGO
        cv.L[m] = 0
        cv.keep |= m


def paint_haze(cv, rim):
    """The palest ink washed into the sky behind the far peaks (Geumgang jeondo's grey-blue halo at its top), its
    outer edge a soft, cloud-like line; it leaves the mist band's paper between it and the near rock."""
    a0, a1, depth = HAZE
    srng = cv.shape_rng("haze")
    th = np.degrees(cv.TH) % 360
    x = np.clip((th - a0) / (a1 - a0), 0, 1)
    reach = depth * np.sin(math.pi * x) ** 0.5 + wave(srng, th, [(2.5, 23), (1.2, 9)])
    m = (th > a0) & (th < a1) & (cv.R > rim + 2) & (cv.R < rim + reach) & (cv.C == 0) & (cv.L == 0)
    cv.L[m] = 1


def paint_moon(cv):
    u, v = MOON_C
    d = np.hypot(cv.U - u, cv.V - v)
    cv.C[d <= MOON_R] = MOON
    cv.C[(d > MOON_R) & (d <= MOON_R + HALO_W)] = HALO


def paint_seal(cv):
    u, v, side = SEAL_AT
    m = (cv.U > u) & (cv.U < u + side) & (cv.V > v) & (cv.V < v + side)
    cv.C[m] = SEAL


PAVILION_1 = [  # rows bottom (v) to top; '.' leaves the cell, 'p' paper, 'P' umber posts, digits ink level
    "..33333333333..",
    "...P.pppppp.P..",
    "...P.pppppp.P..",
    "...P.pppppp.P..",
    ".6666666666666.",
    "666666666666666",
    "..66666666666..",
    "....5555555....",
]
PAVILION_2 = [
    ".3333333.",
    ".P.ppp.P.",
    "666666666",
    "..66666..",
    "...555...",
]


def paint_pavilion(cv):
    """The small temple pavilion by the stream (Inwang's tile-roofed house, Geumgang's temples): a dark roof with
    lifted eaves, a pale body between two umber posts, on a stone base."""
    rows = PAVILION_1 if cv.t == 1 else PAVILION_2
    iu0, iv0 = cv.iu(PAVILION_AT[0]), int(PAVILION_AT[1] / cv.t)
    for k, row in enumerate(rows):
        for j, ch in enumerate(row):
            if ch == ".":
                continue
            if ch == "P":
                cv.L[iu0 + j, iv0 + k] = 0
                cv.colour(iu0 + j, iv0 + k, PAVIL)
            elif ch == "p":
                cv.put(iu0 + j, iv0 + k, 0)
            else:
                cv.put(iu0 + j, iv0 + k, int(ch))


# ---------------------------------------------------------------- cut-outs
def cutouts():
    out = [dict(kind="core", rect=[CORE[0], CORE[1], CORE[2], CORE[3]])]
    out += [dict(kind="column", c=[c[0], c[1]], r=COL_CUT) for c in COLS]
    return out


def cut_mask(t):
    """Cells (in the JSON's [y, x] order) whose square overlaps a cut-out's footprint."""
    n = int(round(PLATE / t))
    lo = np.arange(n) * t
    x0 = lo[None, :]
    y0 = lo[:, None]
    x1, y1 = x0 + t, y0 + t
    m = (x0 < CORE[2]) & (x1 > CORE[0]) & (y0 < CORE[3]) & (y1 > CORE[1])
    for c in COLS:
        dx = np.maximum(np.maximum(x0 - c[0], 0), c[0] - x1)
        dy = np.maximum(np.maximum(y0 - c[1], 0), c[1] - y1)
        m = m | (np.hypot(dx, dy) < COL_CUT - 1e-9)
    return m


# ---------------------------------------------------------------- the painting
def paint(t):
    """The painting at tile size t, in plan order [y, x], cut-outs null."""
    cv = Canvas(t)
    rim = medallion_r(cv)
    inside = cv.R <= rim + 6
    earth = earth_zone(cv) & inside
    granite = ~earth & inside
    # the granite half's ground: deep clefts, dark, with trees in them
    cv.L[granite] = 5
    gr = cv.rng("clefts")
    dab = 2 if t == 1 else 1
    for iu, iv in zip(*np.nonzero(granite)):
        if gr.random() < 0.05 and iu + dab <= cv.n:
            cv.L[iu:iu + dab, iv] = 6
    # the earth half: its dark ground, Birobong (the dark summit dome), the hills far to near, the forests
    cv.L[earth] = 4
    ochre = np.zeros_like(earth)
    uc, vb, a, b = BIROBONG
    paint_hill(cv, "birobong", uc, vb, a, b, False, earth, ochre, strokes=True)
    for k, h in enumerate(HILLS):
        paint_hill(cv, f"hill{k}", h[0], h[1], h[2], h[3], h[4], earth, ochre)
    for k, f in enumerate(FORESTS[:3]):
        paint_forest(cv, f"forest{k}", f)
    # the granite: the pillars far to near, a mist lens after each far row
    rock = granite | ~inside
    paint_far_range(cv, rock)
    for k, p in enumerate(PILLARS):
        paint_pillar(cv, f"pillar{k}", p, rock)
        if k + 1 in ROW_ENDS:
            v, u0, u1, hh = LENSES[ROW_ENDS.index(k + 1)]
            paint_lens(cv, f"lens{k}", v, u0, u1, hh)
    paint_forest(cv, "forest3", FORESTS[3])
    paint_stream(cv)
    # mist over all of it; then the foreground in front of it (Inwang: the house and pines before the mist), the
    # washes and the accents outside the medallion
    m = mist_mask(cv, rim)
    apply_mist(cv, m)
    for k, (u, v, h, side) in enumerate(FG_PINES):
        paint_pine(cv, f"pine{k}", u, v, h, side)
    paint_pavilion(cv)
    paint_haze(cv, rim)
    near_mist = dilate(m, 2)
    sel = ochre & ~near_mist & (cv.L <= 2) & (cv.L >= 1) & (cv.C == 0)
    cv.C[sel] = OCHRE
    paint_moon(cv)
    paint_seal(cv)
    codes = to_plan(cv.codes()).copy()
    codes[cut_mask(t)] = NULL
    return codes


# ======================================================================================
# parts: greedy maximal rectangles of one colour
def merge_count(codes, t, seams):
    """Greedy rectangles of one code, grown along plan x (the strokes' direction) then along plan y; with seams no
    rectangle crosses the panel grid. codes is [y, x]."""
    ny, nx = codes.shape
    pc = int(round(PANEL / t)) if seams else max(nx, ny)
    used = np.zeros(codes.shape, bool)
    count = 0
    for y in range(ny):
        row = codes[y]
        for x in range(nx):
            if used[y, x] or row[x] == NULL:
                continue
            c = row[x]
            x1 = x
            xe = min(nx, (x // pc + 1) * pc)
            while x1 + 1 < xe and codes[y, x1 + 1] == c and not used[y, x1 + 1]:
                x1 += 1
            y1 = y
            ye = min(ny, (y // pc + 1) * pc)
            while y1 + 1 < ye and np.all(codes[y1 + 1, x:x1 + 1] == c) and not used[y1 + 1, x:x1 + 1].any():
                y1 += 1
            used[y:y1 + 1, x:x1 + 1] = True
            count += 1
    return count


# ======================================================================================
# checks
def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def check_tones():
    print("\n1. tone steps: neighbouring tones at least Kit.SkyArt.Step apart in Rec.601 luma ratio to the paper")
    ok = True
    keys = [("day", ART["Paper"]), ("dusk", ART["Dusk"]), ("deep", ART["Deep"]), ("predawn", ART["Predawn"])]
    for key, paper in keys:
        ramp = [paper] + [mix(paper, ART["K"], c) for c in reversed(COVER)]
        ratios = [luma(c) / luma(paper) for c in ramp]
        steps = [ratios[i] - ratios[i + 1] for i in range(len(ratios) - 1)]
        ok &= report(min(steps) >= ART["Step"] - 1e-9,
                     f"{key:8} ratios " + " ".join(f"{r:.3f}" for r in ratios) +
                     f"; least step {min(steps):.3f}")
    return ok


def check_grid(t, codes):
    print(f"\n{t}-stud tiles ({codes.shape[1]} x {codes.shape[0]}):")
    ok = True
    cm = cut_mask(t)
    ok &= report(bool(np.all(codes[cm] == NULL)) and bool(np.all(codes[~cm] != NULL)),
                 f"cut-outs: {int(cm.sum())} cells null, every one overlapping the core or a column's ring "
                 f"(r {COL_CUT:g}); no painted cell inside one")
    painted = codes != NULL
    n = int(painted.sum())
    paper = int((codes == PAPER).sum())
    share = paper / n
    ok &= report(0.35 <= share <= 0.45, f"paper share {share:.1%} of the {n} painted cells (target 35-45 %)")
    counts = {NAMES[c]: int((codes == c).sum()) for c in range(len(NAMES))}
    print("    tiles per colour: " + ", ".join(f"{k} {v}" for k, v in counts.items()))
    free = merge_count(codes, t, False)
    seamed = merge_count(codes, t, True)
    print(f"    merged parts: {free} as greedy rectangles; {seamed} split at the {PANEL:g}-stud seam grid")
    return ok, dict(paper_share=round(share, 4), counts=counts, parts=free, parts_seamed=seamed)


# ======================================================================================
# output
def to_json(t, codes, stats):
    pal = {name: dict(day=list(DAY[name]), role=name) for name in NAMES}
    night = dict(
        K=list(ART["K"]),
        coverage={f"ink{k}": ART[f"Ink{k}"] for k in range(1, INKS + 1)},
        drift=dict(dusk=list(ART["Dusk"]), deep=list(ART["Deep"]), predawn=list(ART["Predawn"])),
        moon=list(ART["MoonNight"]), seal=list(ART["SealNight"]),
        fixed=dict(ochre=list(ART["Ochre"]), pavilion=list(ART["Pavilion"])),
        paper_ratio=dict(indigo=[round(1 + (ART["Indigo"][i] / ART["Paper"][i] - 1) * ART["IndigoNight"], 4)
                                 for i in range(3)]),
        halo_mix=ART["Halo"])
    cells = [[None if c == NULL else NAMES[c] for c in row] for row in codes.tolist()]
    return dict(tile=t, nx=codes.shape[1], ny=codes.shape[0], origin=[0, 0], panel=PANEL, palette=pal, night=night,
                cells=cells, cutouts=cutouts(), frame=dict(plate=[0, 0, PLATE, PLATE], line_w=FRAME_W),
                stats=stats)


def png(path, rgb):
    """Write an RGB uint8 array (rows top to bottom) as a PNG, with the standard library only."""
    h, w, _ = rgb.shape
    raw = b"".join(b"\x00" + rgb[i].tobytes() for i in range(h))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) +
                           chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def day_image(codes, scale):
    """Day colours, nearest neighbour, `scale` pixels per stud, as seen from the deck looking up and east (the
    painting upright): west (overhead) at the top, north at the left, south at the right; the cut-outs in the
    structure's concrete."""
    lut = np.array([DAY[n] for n in NAMES] + [STRUCTURE], np.uint8)
    idx = np.where(codes == NULL, len(NAMES), codes)
    img = lut[idx]                                # [y, x, 3]
    img = img.transpose(1, 0, 2)                  # [x, y]
    img = img[:, ::-1]
    k = scale
    return np.repeat(np.repeat(img, k, axis=0), k, axis=1)


def main():
    print(f"sky ceiling: the soffit at z {CEIL:g}, {CEIL - FLOOR:g} over the garden floor; plate {PLATE:g}; "
          f"cut-outs: the core {CORE}, {len(COLS)} columns r {COL_CUT:g}; seams every {PANEL:g}")
    ok = check_tones()
    out = sys.argv[1] if len(sys.argv) > 1 else None
    for t in TILES:
        codes = paint(t)
        good, stats = check_grid(t, codes)
        ok &= good
        if out:
            d = Path(out)
            (d / f"grid_{t}.json").write_text(json.dumps(to_json(t, codes, stats), separators=(",", ":")))
            png(d / f"sky_day_{t}.png", day_image(codes, PNG_PX * t))
            print(f"    wrote grid_{t}.json and sky_day_{t}.png (seen from the deck looking up and east) in {d}")
    print("\nchecks", "PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
