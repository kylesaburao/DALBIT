#!/usr/bin/env python3
"""Phase 5g Sky Garden ceiling art: the tile grid of the lit ink landscape on the soffit over floor 181.

Usage: skyceiling_plan.py [OUT_DIR]
Source of truth for the ceiling painting (brief 16; b2's design, docs/detail-notes/5g/ink-research.md). It paints
a Korean ink landscape in Jeong Seon's manner: Geumgang jeondo's medallion (the default, ANAMORPHIC False), its pale
granite fingers in vertical strokes against the dark earth half, where Birobong stands as Inwang jesaekdo's dark
rock with the moon (달빛) over it, a mist band at its foot, dotted hills and pine forest; the stream down the valley
between the halves past a pavilion and its pines before the mist; pale-indigo far peaks, a mist ring, empty paper
(여백) in the corners, a red seal. The painting is procedural but art-directed and deterministic (a fixed seed),
painted onto the 1-stud tile grid with the lift core and the eight junction columns cut out (null cells).
ANAMORPHIC True instead paints a horizontal scroll as one eye on the deck sees it and projects it from that eye (the
anamorphosis below; kept for comparison). It prints the checks (PASS or FAIL lines, like skygarden_plan.py), writes
the build's plan, studio/context/SkyCeilingPlan.luau (the tiles, the seams, the collars and the spill lights, which
SkyCeiling.build reads), and, given OUT_DIR, the grid's JSON, its day colours from below and day views from three eyes
on the deck.

Frames: plan x east, plan y north on Dalbit's plate (as plans/render_plan.py); the art covers the whole plate. The
painting's own axes (b2's ruling, so that it reads upright from the observation deck looking up and east): its up
runs along plan -x (west: the far peaks and the sky overhead the deck; its foreground and the stream's mouth are at
the east, low in that view), its right along plan -y (south); the painting's axes (u right, v up) are the eye's
picture plane's. The JSON cells are row-major: row 0 is plan y 0 (south), column 0 is plan x 0 (west).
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
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402
PLAN_TEXT = (HERE.parent / "build" / "Plan.luau").read_text()
KIT_TEXT = kit_text()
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
DECK_RISE = float(re.search(r"^\tDECK = \{.*?^\t\trise = ([0-9.]+),", SG_TEXT, re.M | re.S).group(1))
AVATAR_H = plan_num("AVATAR_H")          # the eye's height over the floor a player stands on
FRAME_W = kit_detail("BRASS_LINE")        # the thin brass frame line round the plate and each cut-out
SEAM_W = kit_detail("SEAM_W")             # the panel seams' width
STRUCTURE = kit_palette("Concrete")       # the core and the columns in the previews: raw concrete
ART = sky_art()
PANEL = ART["Panel"]
INKS = 6                                  # Kit.SkyArt's ink steps, Ink1 (darkest) to Ink6 (palest)
COVER = [ART[f"Ink{k}"] for k in range(1, INKS + 1)]

SEED = 2026103016
TILES = (1,)                              # the tile size: 1 stud (the user's choice between 1 and 2)
PNG_PX = 3                                # the day PNG's pixels per stud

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
# the composition
# ANAMORPHIC: False paints Geumgang jeondo's medallion straight onto the soffit (v4, the default: it reads from
# anywhere below); True paints a horizontal scroll as one eye on the deck sees it and projects it from that eye
# (the user's anamorphosis trial: from the real deck spots it smears and the core hides half of it).
ANAMORPHIC = False
CEN = PLATE / 2                           # the medallion's centre: the plate's
if ANAMORPHIC:
    # a horizontal scroll (Inwang jesaekdo's own format) in painting units, u right (south), v up (from the far east
    # low in the view to near overhead), as the eye sees it (see the anamorphosis below). Left: the north peak,
    # Inwang's dark rock, with the moon over its shoulder and a mist band at its foot, dotted hills and pine forest
    # below; the middle: the core standing in its cloud, the valley's stream coming down beside it; right: Geumgang
    # jeondo's pale granite fingers in rows, pale-indigo far peaks behind them, the pavilion and its pines before the
    # mist by the stream. From the eye the core hides most of the left half; the north deck sees it.
    # the stream (between the earth, left, and the granite, right): (v, u) points from its source under the cloud
    # down past the pavilion to its mouth, where the valley's mist takes it; below the mouth the line still parts them
    STREAM = [(188, 246), (166, 252), (142, 258), (118, 262), (94, 266), (72, 268), (52, 265), (32, 262), (10, 264)]
    STREAM_TOP = STREAM[0][0]
    STREAM_END = 40                           # its mouth (v)
    # the north peak (Birobong, in Inwang's dark rock dome): u, base v, half width, height, its profile exponents; its
    # crown lost in the core's cloud, its left shoulder low enough that the moon has its own sky over it
    NORTH_PEAK = (110, 104, 90, 96)
    NORTH_SHAPE = (2.0, 0.7)
    # the earthen hills below the mist band, far to near (u, base v, half width, height, ochre wash on the lit slope)
    HILLS = [(60, 64, 44, 30, True), (140, 70, 42, 26, False), (214, 62, 36, 26, True), (100, 36, 36, 24, False),
             (170, 30, 34, 22, True), (236, 22, 22, 18, False)]
    # the pine forest masses (union of ellipses: u, v, half width, half height)
    FORESTS = [
        [(44, 118, 22, 7), (70, 114, 16, 6)],                             # on the north peak's foot, over the band
        [(100, 60, 26, 8), (124, 54, 16, 6), (80, 54, 12, 6)],            # among the lower hills
        [(150, 26, 22, 7), (130, 30, 12, 6)],                             # the bottom
        [(386, 44, 16, 12), (370, 30, 10, 7)],                            # the bottom right, by the near peaks
    ]
    # the granite: Geumgang jeondo's fingers in rows, far to near: (u, base v, tip v, base width, lean in u per v); each
    # stands among two or three smaller shoulder spires
    PILLARS = [
        (298, 160, 218, 22, 0.0), (324, 152, 222, 28, -0.03), (352, 148, 216, 26, 0.02), (380, 142, 212, 24, 0.0),
        (408, 136, 204, 22, 0.02), (432, 130, 190, 18, 0.0),
        (288, 116, 188, 22, 0.04), (316, 110, 194, 30, 0.0), (346, 106, 184, 26, -0.02), (376, 100, 178, 28, 0.02),
        (406, 94, 162, 24, 0.0),
        (280, 72, 142, 22, 0.03), (308, 66, 142, 28, -0.01), (338, 60, 130, 26, 0.02), (368, 54, 120, 24, 0.0),
        (302, 22, 88, 26, 0.02), (334, 18, 82, 30, -0.02),
    ]
    ROW_ENDS = (6, 11, 15)                    # the pillars before each index form a row; a mist lens follows each row
    LENSES = [(154, 280, 446, 2.5), (110, 276, 440, 2.5), (66, 274, 420, 2.0)]   # v, u0, u1, half height
    FOOT = 12                                 # a spire's dark foot below its base: the cleft where trees grow
    # the far range in pale indigo: distant peaks behind the far row (u, base width, tip v, height)
    FAR = [(312, 16, 230, 22), (340, 18, 233, 24), (368, 18, 231, 24), (396, 16, 228, 22), (424, 14, 222, 18)]
    HAZE = (292, 204)                         # the palest wash in the sky round them: from u, above v
    CORE_MIST = 10                            # the cloud round the core (painting units, plus a wave)
    BAND = (98, 7, 240)                       # Inwang's horizontal mist band at the north peak's foot: v, half height,
                                              # u end
    BAY = 13                                  # the mist round a column standing in the painting
    EDGE = 8                                  # the painting dissolves into mist this far inside the frame and the plate
    MOON_C = (18, 168)                        # the moon's centre (u, v): over the north peak's left shoulder,
                                              # in sight of the eye past the core and about 66 degrees up from the
                                              # deck's north end
    MOON_R = 9                                # its radius
    HALO_W = 3                                # the halo ring's width
    SEAL_AT = (86, 22, 5)                     # the seal: its lower left corner (u, v) and side, in the bottom
                                              # left 여백
    CLEARING = (292, 64, 22, 11)              # the mist the pavilion stands against: centre (u, v), half width,
                                              # half height
    PAVILION_AT = (278, 52)                   # the pavilion's lower left corner (u, v): by the stream, before the mist,
                                              # just right of the core as the eye sees it
    FG_PINES = [(272, 48, 26, 1), (306, 50, 20, -1)]   # its pines: u, base v, height, lean side
else:
    # Geumgang jeondo's medallion, in the painting's axes on the plate: u = PLATE - plan y (right, south), v = PLATE -
    # plan x (up, west: overhead the deck), in studs. The earth half (left, north) dark: Birobong as Inwang's dark peak
    # with a lower shoulder, the moon in its own sky over them, the mist band at their foot, dotted hills and pine
    # forest; the granite half (right, south) pale fingers in rows with pale-indigo far peaks; the core in a cloud at
    # the summit; the stream down the valley between the halves past the pavilion and its pines before the mist.
    R_MED = 112                           # the medallion's mean radius: the mass inside, the mist band and the
                                          # corners outside (sized so paper is about 35-45 % of the art)
    # the stream: (v, u) points from its source under the summit's cloud down past the pavilion to its mouth
    STREAM = [(150, 132), (134, 124), (118, 114), (102, 108), (86, 106), (70, 110), (54, 112), (38, 110), (22, 112),
              (6, 114)]
    STREAM_TOP = STREAM[0][0]
    STREAM_END = 60                       # its mouth (v)
    # Birobong in Inwang's dark rock: a peak rising into the core's cloud (u, base v, half width, height; its profile
    # exponents: pointed, the flanks concave), a lower dark shoulder in front of it on the left
    NORTH_PEAK = (72, 112, 42, 94)
    NORTH_SHAPE = (1.4, 1.6)
    SHOULDER = (26, 100, 22, 36)
    # the earthen hills below the mist band, far to near (u, base v, half width, height, ochre wash on the lit slope)
    HILLS = [(84, 62, 24, 22, False), (46, 70, 34, 26, True), (22, 48, 20, 22, False), (62, 36, 30, 24, True),
             (94, 26, 16, 18, False)]
    # the pine forest masses (union of ellipses: u, v, half width, half height)
    FORESTS = [
        [(100, 118, 13, 6), (90, 114, 9, 5), (112, 122, 7, 5)],      # on the summit's foot, behind the pavilion
        [(30, 62, 16, 8), (46, 56, 14, 6), (18, 54, 8, 6)],          # lower left, below the mist band
        [(48, 28, 16, 8), (34, 36, 10, 6), (64, 24, 10, 5)],         # the bottom left
        [(206, 44, 12, 14), (192, 30, 10, 7)],                        # the bottom right, by the near peaks
    ]
    # the granite: about ten major pillars, far rows to near (u, base v, tip v, base width, lean in u per v); each
    # stands among two or three smaller shoulder spires
    PILLARS = [
        (152, 170, 226, 24, 0.0), (180, 158, 216, 28, -0.03), (205, 142, 196, 22, 0.03),
        (140, 128, 192, 22, 0.04), (166, 118, 196, 30, 0.0), (194, 106, 172, 26, -0.02),
        (130, 84, 150, 22, 0.03), (156, 76, 150, 28, -0.01), (184, 66, 130, 26, 0.02), (208, 60, 108, 18, 0.0),
        (142, 30, 98, 26, 0.02), (168, 22, 92, 30, -0.02), (194, 30, 80, 22, 0.0),
    ]
    ROW_ENDS = (3, 6)                     # the pillars before each index form a row; a mist lens follows each row
    LENSES = [(160, 136, 216, 2.5), (120, 126, 212, 2.5)]   # v, u0, u1, half height
    FOOT = 12                             # a spire's dark foot below its base: the cleft where trees grow
    # the far range in pale indigo: distant peaks behind the far row, out of the rim (u, width, height over the rim)
    FAR = [(140, 14, 7), (164, 16, 9), (192, 16, 9), (214, 14, 6)]
    HAZE = (12, 96, 10)                   # the palest wash behind them: from, to (degrees round from the painting's
                                          # right), depth past the rim
    CORE_MIST = 7                         # the core's cloud: its width round the core (plus a wave)
    SUMMIT = (92, 118)                    # the cloud's opening from the core up to the sky: u0, u1
    BAND = (100, 8, 84)                   # Inwang's horizontal mist band at the summit's foot: v, half height, u end
    BAY = 13                              # the mist bay round each column at the medallion's rim
    MOON_C = (42, 180)                    # the moon's centre (u, v): over the dark peak's shoulder, plan (60, 198),
                                          # in sight of the deck's north end
    MOON_SKY = 15                         # the empty paper round it; past that the summit's sky is washed in the
                                          # palest ink (홍운탁월, clouds washed in to set off the moon)
    MOON_R = 8                            # its radius (16 across)
    HALO_W = 3                            # the halo ring's width
    SEAL_AT = (44, 22, 4)                 # the seal: its lower left corner (u, v) and side, in the bottom left 여백
    CLEARING = (94, 94, 15, 9)            # the mist the pavilion stands against, joining the band: centre (u, v),
                                          # half width, half height
    PAVILION_AT = (84, 84)                # the pavilion's lower left corner (u, v): by the stream, before the mist,
                                          # at plan x about 150
    FG_PINES = [(102, 80, 22, -1), (78, 82, 16, 1)]   # its pines: u, base v, height, lean side


# ---------------------------------------------------------------- the anamorphosis (the user, via b2)
# The painting is authored as a flat picture seen from one eye on the observation deck and projected from that eye
# onto the soffit, so that from there it reads as an upright landscape (from directly below it is stretched toward
# the east). The eye: b2's, on the deck's centre line; it falls inside the (20, 120) column, so it is a virtual
# centre between the deck's two halves, which see it with mirror-image distortion. The picture plane faces east,
# pitched up to the middle of the frame's elevations (a flat picture: an azimuth-elevation map would pinch the
# painting toward the zenith). The frame: the elevations the far part of the ceiling spans, and an azimuth either
# side at its centre row; its corners past the plate's edges hold nothing, and the ceiling outside the frame
# (overhead and behind the eye, the deck's corners) is a calm continuation of the painting's mist.
EYE = (22.0, 120.0)                       # the eye (plan x, y)
EYE_Z = DECK_RISE + AVATAR_H              # its height over the garden floor: standing on the deck
ELEV = (15.0, 80.0)                       # the frame's bottom and top: degrees above the horizon
AZIM = 50.0                               # its half width at the centre row: degrees either side of east
PITCH = sum(ELEV) / 2
PIC_Y = (math.tan(math.radians(ELEV[0] - PITCH)), math.tan(math.radians(ELEV[1] - PITCH)))
PIC_X = math.tan(math.radians(AZIM))
NV = 240                                  # painting units up the frame
UNIT = (PIC_Y[1] - PIC_Y[0]) / NV         # picture-plane units per painting unit
NU = int(round(2 * PIC_X / UNIT))         # painting units across it
PAINT_T = 2                               # painting units per painting tile: over most of the ceiling a stud
                                          # covers 1.5 to 4 painting units, so finer strokes would alias
SUB = 3                                   # each ceiling cell samples the painting at SUB x SUB points


def eye_frame():
    """The picture plane's forward, right (south) and up vectors, in plan (east, north, up)."""
    p = math.radians(PITCH)
    return (np.array([math.cos(p), 0.0, math.sin(p)]), np.array([0.0, -1.0, 0.0]),
            np.array([-math.sin(p), 0.0, math.cos(p)]))


def picture_of(x, y):
    """Plan points on the soffit to painting units (u right, v up) through the eye; NaN where not ahead of it."""
    f, r, up = eye_frame()
    h = CEIL - FLOOR - EYE_Z
    px, py = np.asarray(x, float) - EYE[0], np.asarray(y, float) - EYE[1]
    pf = px * f[0] + h * f[2]
    pf = np.where(pf > 1e-6, pf, np.nan)
    X = (-py) / pf
    Y = (px * up[0] + h * up[2]) / pf
    return (X + PIC_X) / UNIT, (Y - PIC_Y[0]) / UNIT


def plan_of(u, v):
    """Painting units to the plan point on the soffit seen there from the eye."""
    f, r, up = eye_frame()
    h = CEIL - FLOOR - EYE_Z
    X = np.asarray(u, float) * UNIT - PIC_X
    Y = np.asarray(v, float) * UNIT + PIC_Y[0]
    d = f[None] * 1.0 + X[..., None] * r + Y[..., None] * up if np.ndim(X) else f + X * r + Y * up
    t = h / d[..., 2]
    return EYE[0] + t * d[..., 0], EYE[1] + t * d[..., 1]


def blocked(ex, ey, hx, hy, skip=None):
    """Whether the core or a junction column stands between an eye at plan (ex, ey) and soffit points (hx, hy):
    both run floor to ceiling, so the plan segment crossing one is enough. skip: a column the eye stands in."""
    hx, hy = np.asarray(hx, float), np.asarray(hy, float)
    dx, dy = hx - ex, hy - ey
    t0, t1 = np.zeros_like(hx), np.ones_like(hx)
    for d, lo, hi, e in ((dx, CORE[0], CORE[2], ex), (dy, CORE[1], CORE[3], ey)):
        with np.errstate(divide="ignore", invalid="ignore"):
            a, b = (lo - e) / d, (hi - e) / d
        near, far = np.minimum(a, b), np.maximum(a, b)
        flat = np.abs(d) < 1e-9
        inside = (e > lo) & (e < hi)
        near = np.where(flat, np.where(inside, -np.inf, np.inf), near)
        far = np.where(flat, np.where(inside, np.inf, -np.inf), far)
        t0, t1 = np.maximum(t0, near), np.minimum(t1, far)
    out = t0 < t1
    for c in COLS:
        if skip is not None and c == skip:
            continue
        L2 = dx * dx + dy * dy
        tc = np.clip(((c[0] - ex) * dx + (c[1] - ey) * dy) / np.maximum(L2, 1e-9), 0, 1)
        out |= np.hypot(ex + tc * dx - c[0], ey + tc * dy - c[1]) < COL_R
    return out


def eye_column():
    """The column the anamorphosis' eye stands in, if any."""
    for c in COLS:
        if math.hypot(c[0] - EYE[0], c[1] - EYE[1]) < COL_CUT:
            return c
    return None


def wave(rng, x, terms):
    """A smooth wave of x: a sum of sines (amplitude, period) with random phases."""
    return sum(a * np.sin(2 * math.pi * np.asarray(x) / p + rng.uniform(0, 2 * math.pi)) for a, p in terms)


def stream_u(v):
    vs = [p[0] for p in STREAM][::-1]
    us = [p[1] for p in STREAM][::-1]
    return np.interp(v, vs, us)


class Canvas:
    """One painting at tile size t: L holds each cell's ink (0 paper .. 6 darkest), C a colour code over it (0 none)."""

    def __init__(self, t):
        self.t = t
        if ANAMORPHIC:
            self.nu, self.nv = int(math.ceil(NU / t)), int(math.ceil(NV / t))
        else:
            self.nu = self.nv = int(round(PLATE / t))
        self.U, self.V = np.meshgrid((np.arange(self.nu) + 0.5) * t, (np.arange(self.nv) + 0.5) * t, indexing="ij")
        self.L = np.zeros((self.nu, self.nv), np.int8)
        self.C = np.zeros((self.nu, self.nv), np.int8)
        self.keep = np.zeros((self.nu, self.nv), bool)          # rock: the mists between rows fringe only onto it
        x, y = plan_of(self.U, self.V) if ANAMORPHIC else (PLATE - self.V, PLATE - self.U)
        self.X, self.Y = x, y                                    # each tile's point on the soffit
        self.R = np.hypot(self.U - CEN, self.V - CEN)           # polar about the medallion's centre
        self.TH = np.arctan2(self.V - CEN, self.U - CEN)
        self.plate = (x >= 0) & (x <= PLATE) & (y >= 0) & (y <= PLATE)
        self.core = (x >= CORE[0]) & (x <= CORE[2]) & (y >= CORE[1]) & (y <= CORE[3])

    def rng(self, name):
        return random.Random(f"{SEED}:{name}:{self.t}")

    def shape_rng(self, name):
        """Shapes are the same at every tile size; textures (rng) are not."""
        return random.Random(f"{SEED}:{name}")

    def iu(self, u):
        return int(math.floor(u / self.t))

    def put(self, iu, iv, level):
        if 0 <= iu < self.nu and 0 <= iv < self.nv:
            self.L[iu, iv] = level
            self.C[iu, iv] = 0

    def colour(self, iu, iv, code):
        if 0 <= iu < self.nu and 0 <= iv < self.nv:
            self.C[iu, iv] = code

    def codes(self):
        return np.where(self.C > 0, self.C, self.L).astype(np.int16)


# ---------------------------------------------------------------- zones
def earth_zone(cv):
    """The earth half: left of the stream, and everything left of its source above it (Birobong, the summit)."""
    s = stream_u(np.minimum(cv.V, STREAM_TOP))
    return cv.U < s


# ---------------------------------------------------------------- earth: hills, Mi dots, forest
def paint_hill(cv, name, uc, vb, a, b, ochre, zone, ochre_mask, strokes=False, shape=(2.0, 0.6)):
    """A soft earthen hill (토산) in Inwang's tones: a pale ridge line over a lit crest, a mid body thick with dark Mi
    dots (미점) in staggered rows under the ridge, darkening to a hollow at its foot; moss dots (태점) on the ridge;
    ochre: its lit slope (left) washed pale for the ochre. strokes: the summit's near-black dome instead, its face
    swept again and again by vertical strokes of the darkest ink (Inwang's 쇄찰), with a waterfall of bare paper.
    shape: the profile's exponents (m, n): top = base + height (1 - |x|^m)^n. Returns the hill's cells."""
    t = cv.t
    rng = cv.rng(name)
    srng = cv.shape_rng(name)
    wob = wave(srng, cv.U, [(1.4, 29), (0.7, 11)])
    pm, pn = shape
    x = np.clip((cv.U - uc) / a, -1, 1)
    top = vb + b * np.clip(1 - np.abs(x) ** pm, 0, 1) ** pn + wob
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
    iu0, iu1 = max(cv.iu(uc - a), 0), min(cv.iu(uc + a), cv.nu - dot_w)
    for r in range(1, 80):
        dep = (r * gap + 0.5) * t
        if dep > b + 20:
            break
        step = rng.choice([3, 3, 3, 4]) if t == 1 else rng.choice([2, 2, 3])
        iu = iu0 + rng.randrange(step)
        while iu < iu1:
            u = (iu + 0.5) * t
            xx = min(1.0, abs(u - uc) / a)
            v = vb + b * max(0.0, 1 - xx ** pm) ** pn - dep + rng.choice([0, 0, t, -t])
            iv = int(math.floor(v / t))
            ee = dep / b
            dens = 0.35 if ee < 0.18 else (0.8 if ee < 0.85 else 0.35)
            if ochre and 0 <= iv < cv.nv and ochre_mask[iu, iv]:
                dens = 0.18
            if t == 2:
                dens *= 0.35
            if 0 <= iv < cv.nv and inside[iu, iv] and rng.random() < dens:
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
    return inside


def forest_mask(cv, ellipses, name):
    srng = cv.shape_rng(name)
    m = np.zeros((cv.nu, cv.nv), bool)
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
    for iu in range(cv.nu):
        col = np.nonzero(m[iu])[0]
        for iv in col:
            if rng.random() < (0.07 if t == 1 else 0.04):
                ln = rng.randint(2, 5) if t == 1 else rng.randint(1, 2)
                for k in range(ln):
                    if iu + k < cv.nu and m[iu + k, iv]:
                        cv.L[iu + k, iv] = 5
    # crowns: flat, layered pine tops (Inwang's pines) standing out of the upper edge, each a little umbrella of
    # needle pads narrowing upward
    tops = {}
    for iu in range(cv.nu):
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
    for iu in range(cv.nu):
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
    for iu in range(cv.nu):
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


def mist_mask(cv):
    """Where the painting is left as paper: the cloud round the core (as the eye sees its footprint), Inwang's band
    at the north peak's foot, the valley's mist widening down the stream to its mouth, the clearing behind the
    pavilion, a bay round each column standing in the painting, and the frame's and the plate's edges, where the
    painting dissolves into the calm paper outside it."""
    t = cv.t
    srng = cv.shape_rng("mist")
    k = max(1, int(round(CORE_MIST / t)))
    rings = [cv.core]
    for _ in range(k + 3):
        rings.append(dilate(rings[-1], 1))
    lobes = wave(srng, cv.U, [(1, 23)]) + wave(srng, cv.V, [(1, 17)])
    cloud = rings[k] | (rings[k + 3] & (lobes > 0.6)) | (rings[max(1, k - 2)])
    s = stream_u(cv.V)
    valley = (cv.V < STREAM_TOP) & (np.abs(cv.U - s) < 2 + np.clip(STREAM_END + 10 - cv.V, 0, None) * 0.25 +
                                    wave(srng, cv.V, [(1, 9)]))
    bv, bh, bu = BAND
    bmid = bv + wave(srng, cv.U, [(2.5, 47), (1.0, 17)])
    btaper = np.clip((bu - cv.U) / 30, 0, 1) ** 0.6
    band = (np.abs(cv.V - bmid) < bh * btaper) & (cv.U < bu)
    cu_, cv_, ca_, cb_ = CLEARING
    clearing = ((cv.U - cu_) / ca_) ** 2 + ((cv.V - cv_) / cb_) ** 2 < 1 + 0.15 * wave(srng, cv.U, [(1, 7)])
    bays = np.zeros_like(band)
    for c in COLS:
        u, v = (float(a) for a in picture_of(c[0], c[1]))
        if 0 <= u <= NU and 0 <= v <= NV:
            bays |= np.hypot(cv.U - u, cv.V - v) < BAY + wave(srng, np.arctan2(cv.V - v, cv.U - u) * 4,
                                                                 [(1.5, 2 * math.pi)])
    out = ~cv.plate
    out[0, :] = out[-1, :] = True
    out[:, -1] = True
    edge = [out]
    for _ in range(int(EDGE / t) + 2):
        edge.append(dilate(edge[-1], 1))
    ew = wave(srng, cv.U, [(1, 31)]) + wave(srng, cv.V, [(1, 23)])
    margin = edge[int(EDGE / t)] | (edge[int(EDGE / t) + 2] & (ew > 0.5))
    return cloud | valley | band | clearing | bays | margin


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
    reach = (cv.V <= STREAM_TOP) & (cv.V >= STREAM_END)
    on = reach & (np.abs(cv.U - s) < w)
    bank_l = reach & (cv.U - s <= -w) & (cv.U - s > -w - t)
    bank_r = reach & (cv.U - s >= w) & (cv.U - s < w + t)
    cv.L[bank_l] = 6
    cv.L[bank_r] = np.maximum(cv.L[bank_r], 4)
    cv.L[on] = 0
    cv.C[on | bank_l | bank_r] = 0


# ---------------------------------------------------------------- accents
def paint_far_range(cv, zone):
    """The far range in pale indigo (담채; Geumgang jeondo's blue haze over its farthest peaks): flat distant peaks
    with no texture (R3: far planes palest, untextured), behind the granite's far row."""
    srng = cv.shape_rng("far")
    for u, w, vt, h in FAR:
        vb = vt - h
        f = (cv.V - vb) / (vt - vb)
        half = w / 2 * np.clip(1 - np.clip(f, 0, 1) ** 2, 0, 1) ** 0.6 * (1 + wave(srng, cv.V, [(0.08, 13)]))
        m = (np.abs(cv.U - u) <= half) & (cv.V <= vt) & (cv.V >= vb - 20) & zone
        cv.C[m] = INDIGO
        cv.L[m] = 0
        cv.keep |= m


def paint_haze(cv):
    """The palest ink washed into the sky round the far peaks (Geumgang jeondo's grey-blue halo over its top),
    its edges soft; it stops short of the frame, leaving the edge's paper."""
    srng = cv.shape_rng("haze")
    u0, v0 = HAZE
    m = (cv.U > u0 + wave(srng, cv.V, [(6, 23)])) & (cv.V > v0 + wave(srng, cv.U, [(4, 29), (2, 11)])) & \
        (cv.C == 0) & (cv.L == 0)
    cv.L[m & ~dilate(~cv.plate | (cv.V > NV - EDGE), int(EDGE / cv.t))] = 1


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
# ---------------------------------------------------------------- the medallion (ANAMORPHIC False)
def ring_wave(rng, th, terms):
    """A smooth wave round the circle (theta in radians): a sum of sines (amplitude, whole cycles)."""
    return sum(a * np.sin(k * th + rng.uniform(0, 2 * math.pi)) for a, k in terms)


def medallion_r(cv):
    return R_MED + ring_wave(cv.shape_rng("rim"), cv.TH, [(2.5, 3), (1.6, 7), (0.8, 13)])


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


def medallion_mist(cv, rim, sky):
    """Where the medallion is left as paper: the encircling band outside it, the cloud the core rises through (the
    summit lost in it, opening up to the sky), the valley's mist widening down the stream to its mouth, Inwang's
    horizontal band at the summit's foot, the clearing behind the pavilion, a bay round each column at the rim, and
    the sky over the summit (sky)."""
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
    valley = (cv.V < STREAM_TOP) & (np.abs(cv.U - s) < 1.5 + np.clip(STREAM_END + 6 - cv.V, 0, None) * 0.1 +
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
    cu_, cv_, ca_, cb_ = CLEARING
    clearing = ((cv.U - cu_) / ca_) ** 2 + ((cv.V - cv_) / cb_) ** 2 < 1 + 0.15 * wave(srng, cv.U, [(1, 7)])
    return outer | cloud | opening | valley | band | bays | clearing | sky


def medallion_far(cv, zone):
    """The far range in pale indigo (담채; Geumgang's blue haze over its farthest peaks): flat distant peaks with no
    texture (R3: far planes palest, untextured), behind the granite's far row and standing out of the rim."""
    srng = cv.shape_rng("far")
    for u, w, h in FAR:
        vr = CEN + math.sqrt(max(0.0, R_MED ** 2 - (u - CEN) ** 2))
        vt = vr + h
        vb = vt - 3 * h - 16
        f = (cv.V - vb) / (vt - vb)
        half = w / 2 * np.clip(1 - np.clip(f, 0, 1) ** 2, 0, 1) ** 0.6 * (1 + wave(srng, cv.V, [(0.08, 13)]))
        m = (np.abs(cv.U - u) <= half) & (cv.V <= vt) & (cv.V >= vb) & zone
        cv.C[m] = INDIGO
        cv.L[m] = 0
        cv.keep |= m


def medallion_haze(cv, rim):
    """The palest ink washed into the sky behind the far peaks (Geumgang jeondo's grey-blue halo at its top), its
    outer edge a soft, cloud-like line; it leaves the mist band's paper between it and the near rock."""
    a0, a1, depth = HAZE
    srng = cv.shape_rng("haze")
    th = np.degrees(cv.TH) % 360
    x = np.clip((th - a0) / (a1 - a0), 0, 1)
    reach = depth * np.sin(math.pi * x) ** 0.5 + wave(srng, th, [(2.5, 23), (1.2, 9)])
    m = (th > a0) & (th < a1) & (cv.R > rim + 2) & (cv.R < rim + reach) & (cv.C == 0) & (cv.L == 0)
    cv.L[m] = 1


def paint_moon_sky(cv, rim, sky):
    """The summit's sky washed in the palest ink round an empty pocket of paper for the moon (홍운탁월: clouds
    washed in to set off the moon), its edges soft, stopping short of the medallion's rim."""
    srng = cv.shape_rng("moonsky")
    u, v = MOON_C
    d = np.hypot(cv.U - u, cv.V - v) + wave(srng, np.arctan2(cv.V - v, cv.U - u) * 5, [(1.5, 2 * math.pi)])
    m = sky & (d > MOON_SKY) & (cv.R < rim - 2 + wave(srng, cv.TH * 40, [(1.5, 2 * math.pi)])) & (cv.L == 0)
    cv.L[m] = 1


def paint_medallion(t):
    """The medallion at tile size t, painted straight onto the plate, in plan order [y, x], cut-outs null."""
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
        if gr.random() < 0.05 and iu + dab <= cv.nu:
            cv.L[iu:iu + dab, iv] = 6
    # the earth half: its ground below the band, Birobong and its shoulder, the hills far to near, the forests
    cv.L[earth & (cv.V < BAND[0])] = 4
    ochre = np.zeros_like(earth)
    uc, vb, a, b = NORTH_PEAK
    summit = paint_hill(cv, "birobong", uc, vb, a, b, False, earth, ochre, strokes=True, shape=NORTH_SHAPE)
    uc, vb, a, b = SHOULDER
    summit |= paint_hill(cv, "shoulder", uc, vb, a, b, False, earth, ochre, strokes=True)
    for k, h in enumerate(HILLS):
        paint_hill(cv, f"hill{k}", h[0], h[1], h[2], h[3], h[4], earth, ochre)
    for k, f in enumerate(FORESTS[:3]):
        paint_forest(cv, f"forest{k}", f)
    sky = earth & (cv.V > BAND[0]) & ~summit & ~forest_mask(cv, FORESTS[0], "forest0") & (cv.U < SUMMIT[1])
    # the granite: the far range, then the pillars far to near, a mist lens after each far row
    rock = granite | ~inside
    medallion_far(cv, rock)
    for k, p in enumerate(PILLARS):
        paint_pillar(cv, f"pillar{k}", p, rock)
        if k + 1 in ROW_ENDS:
            v, u0, u1, hh = LENSES[ROW_ENDS.index(k + 1)]
            paint_lens(cv, f"lens{k}", v, u0, u1, hh)
    paint_forest(cv, "forest3", FORESTS[3])
    paint_stream(cv)
    # mist over all of it; then the foreground in front of it (Inwang: the house and pines before the mist), the
    # washes and the accents
    m = medallion_mist(cv, rim, sky)
    apply_mist(cv, m)
    paint_moon_sky(cv, rim, sky)
    for k, (u, v, h, side) in enumerate(FG_PINES):
        paint_pine(cv, f"pine{k}", u, v, h, side)
    paint_pavilion(cv)
    medallion_haze(cv, rim)
    sel = ochre & ~dilate(m, 2) & (cv.L <= 2) & (cv.L >= 1) & (cv.C == 0)
    cv.C[sel] = OCHRE
    paint_moon(cv)
    paint_seal(cv)
    codes = to_plan(cv.codes()).copy()
    codes[cut_mask(t)] = NULL
    return codes


def paint_picture(t):
    """The painting itself, in painting units at tile size t: codes [iu, iv]."""
    cv = Canvas(t)
    earth = earth_zone(cv)
    granite = ~earth
    # the granite half's ground below its far row: deep clefts, dark, with trees in them
    ground = granite & (cv.V < max(p[1] for p in PILLARS) + FOOT)
    cv.L[ground] = 5
    gr = cv.rng("clefts")
    dab = 2 if t == 1 else 1
    for iu, iv in zip(*np.nonzero(ground)):
        if gr.random() < 0.05 and iu + dab <= cv.nu:
            cv.L[iu:iu + dab, iv] = 6
    # the earth: its ground below the band, the north peak, the hills far to near, the forests
    cv.L[earth & (cv.V < BAND[0])] = 4
    ochre = np.zeros_like(earth)
    uc, vb, a, b = NORTH_PEAK
    paint_hill(cv, "northpeak", uc, vb, a, b, False, earth, ochre, strokes=True, shape=NORTH_SHAPE)
    for k, h in enumerate(HILLS):
        paint_hill(cv, f"hill{k}", h[0], h[1], h[2], h[3], h[4], earth, ochre)
    for k, f in enumerate(FORESTS[:3]):
        paint_forest(cv, f"forest{k}", f)
    # the granite: the far range, then the pillars far to near, a mist lens after each row
    paint_far_range(cv, granite)
    for k, p in enumerate(PILLARS):
        paint_pillar(cv, f"pillar{k}", p, granite)
        if k + 1 in ROW_ENDS:
            v, u0, u1, hh = LENSES[ROW_ENDS.index(k + 1)]
            paint_lens(cv, f"lens{k}", v, u0, u1, hh)
    paint_forest(cv, "forest3", FORESTS[3])
    paint_stream(cv)
    # mist over all of it; then the foreground in front of it (Inwang: the house and pines before the mist), the
    # washes and the accents
    m = mist_mask(cv)
    apply_mist(cv, m)
    for k, (u, v, h, side) in enumerate(FG_PINES):
        paint_pine(cv, f"pine{k}", u, v, h, side)
    paint_pavilion(cv)
    paint_haze(cv)
    sel = ochre & ~dilate(m, 2) & (cv.L <= 2) & (cv.L >= 1) & (cv.C == 0)
    cv.C[sel] = OCHRE
    paint_moon(cv)
    paint_seal(cv)
    return cv.codes()


# the codes from the darkest to the palest, for ties: ink by darkness, then the colours by their day luma
DARK_ORDER = sorted(range(len(NAMES)), key=lambda c: luma(DAY[NAMES[c]]))


def project(pic, t):
    """The ceiling's 1-stud grid [y, x] from the painting: each cell's SUB x SUB points traced to the eye's picture,
    the commonest code winning (the darkest on a tie); cells whose points all fall outside the frame are paper (OUT
    marks them), and lone cells are merged into their neighbours."""
    n = int(round(PLATE))
    off = (np.arange(SUB) + 0.5) / SUB
    xs = (np.arange(n)[:, None] + off[None, :]).reshape(-1)
    X, Y = np.meshgrid(xs, xs, indexing="xy")             # [y-sample, x-sample]
    u, v = picture_of(X, Y)
    iu, iv = np.floor(u / t), np.floor(v / t)
    ok = np.isfinite(iu) & (iu >= 0) & (iu < pic.shape[0]) & (iv >= 0) & (iv < pic.shape[1])
    OUT = len(NAMES)
    code = np.full(X.shape, OUT, np.int16)
    code[ok] = pic[iu[ok].astype(int), iv[ok].astype(int)]
    code = code.reshape(n, SUB, n, SUB).transpose(0, 2, 1, 3).reshape(n, n, SUB * SUB)
    rank = np.array(DARK_ORDER[::-1] + [OUT])            # rank 0 = darkest
    pos = np.empty(OUT + 1, int)
    pos[rank] = np.arange(OUT + 1)
    counts = np.stack([(code == c).sum(axis=2) for c in range(OUT + 1)], axis=2)
    score = counts * (OUT + 2) + (OUT + 1 - pos[np.arange(OUT + 1)])[None, None, :]
    best = np.argmax(score, axis=2).astype(np.int16)
    out = best == OUT
    best[out] = PAPER
    # lone cells: all four neighbours one other code
    keep = {SEAL, MOON, PAVIL}
    nb = [np.roll(best, 1, 0), np.roll(best, -1, 0), np.roll(best, 1, 1), np.roll(best, -1, 1)]
    same = (nb[0] == nb[1]) & (nb[0] == nb[2]) & (nb[0] == nb[3]) & (nb[0] != best)
    same[0, :] = same[-1, :] = same[:, 0] = same[:, -1] = False
    for c in keep:
        same &= best != c
    best[same] = nb[0][same]
    return best, out


def paint(t):
    """The ceiling at tile size t (1 stud: the grid the user chose), in plan order [y, x], cut-outs null; the cells
    outside the eye's frame (none for the medallion); and the anamorphic painting itself (None for the medallion)."""
    if not ANAMORPHIC:
        codes = paint_medallion(t)
        return codes, np.zeros(codes.shape, bool), None
    pic = paint_picture(PAINT_T)
    codes, out = project(pic, PAINT_T)
    if t != 1:
        n = int(round(PLATE / t))
        codes = codes.reshape(n, t, n, t)[:, 0, :, 0].copy()
        out = out.reshape(n, t, n, t)[:, 0, :, 0].copy()
    codes[cut_mask(t)] = NULL
    return codes, out, pic


# ======================================================================================
# parts: greedy maximal rectangles of one colour
def merge_rects(codes, t, seams):
    """Greedy rectangles of one code, grown along plan x (the strokes' direction) then along plan y; with seams no
    rectangle crosses the panel grid. codes is [y, x]. Returns (x0, y0, x1, y1, code) in cells, x1 and y1 inclusive."""
    ny, nx = codes.shape
    pc = int(round(PANEL / t)) if seams else max(nx, ny)
    used = np.zeros(codes.shape, bool)
    out = []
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
            out.append((x, y, x1, y1, int(c)))
    return out


def merge_count(codes, t, seams):
    return len(merge_rects(codes, t, seams))


# ======================================================================================
# checks
def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def night_paper(key):
    """A night drift key as the client shows it: times Kit.SkyArt.NightGain, each channel clamped at 255."""
    return tuple(min(255, int(round(v * ART["NightGain"]))) for v in key)


def check_tones():
    print("\n1. tone steps: neighbouring tones at least Kit.SkyArt.Step apart in Rec.601 luma ratio to the paper (the "
          f"night keys times NightGain {ART['NightGain']:g})")
    ok = True
    keys = [("day", ART["Paper"])] + [(k.lower(), night_paper(ART[k])) for k in ("Dusk", "Deep", "Predawn")]
    for key, paper in keys:
        ramp = [paper] + [mix(paper, ART["K"], c) for c in reversed(COVER)]
        ratios = [luma(c) / luma(paper) for c in ramp]
        steps = [ratios[i] - ratios[i + 1] for i in range(len(ratios) - 1)]
        ok &= report(min(steps) >= ART["Step"] - 1e-9,
                     f"{key:8} ratios " + " ".join(f"{r:.3f}" for r in ratios) +
                     f"; least step {min(steps):.3f}")
    # NightGain must not clip a key's tint: its brightest channel times NightGain stays at or under 255
    for k in ("Dusk", "Deep", "Predawn"):
        top = max(ART[k]) * ART["NightGain"]
        ok &= report(top <= 255, f"{k.lower():8} unclipped: brightest channel times NightGain {top:.0f} <= 255")
    # the moon stays the brightest tile at every key (Rec.601 luma, before the night scales)
    moon = luma(ART["MoonNight"])
    for key, paper in keys[1:]:
        ok &= report(moon > luma(paper), f"{key:8} MoonNight luma {moon:.0f} over the paper's {luma(paper):.0f}")
    return ok


def check_grid(t, codes, out):
    print(f"\n{t}-stud tiles ({codes.shape[1]} x {codes.shape[0]}):")
    ok = True
    cm = cut_mask(t)
    ok &= report(bool(np.all(codes[cm] == NULL)) and bool(np.all(codes[~cm] != NULL)),
                 f"cut-outs: {int(cm.sum())} cells null, every one overlapping the core or a column's ring "
                 f"(r {COL_CUT:g}); no painted cell inside one")
    painted = codes != NULL
    framed = painted & ~out
    n = int(framed.sum())
    share = int(((codes == PAPER) & framed).sum()) / n
    where = (f"cells inside the eye's frame (target 35-45 %); outside it {int((painted & out).sum())} cells of calm "
             f"paper") if ANAMORPHIC else "painted cells (target 35-45 %)"
    ok &= report(0.35 <= share <= 0.45, f"paper share {share:.1%} of the {n} {where}")
    counts = {NAMES[c]: int((codes == c).sum()) for c in range(len(NAMES))}
    print("    tiles per colour: " + ", ".join(f"{k} {v}" for k, v in counts.items()))
    free = merge_count(codes, t, False)
    seamed = merge_count(codes, t, True)
    print(f"    merged parts: {free} as greedy rectangles; {seamed} split at the {PANEL:g}-stud seam grid")
    return ok, dict(paper_share=round(share, 4), outside=int((painted & out).sum()), counts=counts, parts=free,
                    parts_seamed=seamed)


def to_json(t, codes, stats):
    pal = {name: dict(day=list(DAY[name]), role=name) for name in NAMES}
    night = dict(
        K=list(ART["K"]),
        coverage={f"ink{k}": ART[f"Ink{k}"] for k in range(1, INKS + 1)},
        drift=dict(dusk=list(ART["Dusk"]), deep=list(ART["Deep"]), predawn=list(ART["Predawn"])),
        moon=list(ART["MoonNight"]), seal=list(ART["SealNight"]),
        fixed=dict(ochre=list(ART["Ochre"]), pavilion=list(ART["Pavilion"])),
        paper_ratio=dict(indigo=[round(ART["Indigo"][i] / ART["Paper"][i], 4) for i in range(3)]),
        halo_mix=ART["Halo"])
    cells = [[None if c == NULL else NAMES[c] for c in row] for row in codes.tolist()]
    seam = dict(share=ART["Seam"], width=SEAM_W, day=list(mix(ART["Paper"], (0, 0, 0), ART["Seam"])))
    return dict(tile=t, nx=codes.shape[1], ny=codes.shape[0], origin=[0, 0], panel=PANEL, seam=seam, palette=pal,
                night=night,
                cells=cells, cutouts=cutouts(), frame=dict(plate=[0, 0, PLATE, PLATE], line_w=FRAME_W),
                stats=stats)


# ======================================================================================
# the build's plan: studio/context/SkyCeilingPlan.luau (SkyCeiling.build reads it)
PLAN_OUT = HERE / "SkyCeilingPlan.luau"
ROLES = [n[0].upper() + n[1:] for n in NAMES]   # the tiles' names: Kit.SkyArt's keys (Paper, Ink1..Ink6, Indigo, ...)
PLAN_ROW = 10                                    # RECTS rows per line in the export: compact, under Studio's
                                                 # 200,000-character Script.Source limit for a load without Rojo
SPILL_N = 3                                      # the spill lights: an n x n grid over the plate, at its cells' centres


def seam_runs(codes, t):
    """The panel seams as runs along each interior panel line, where the cells either side are both painted: (axis,
    line, a0, a1) in studs, axis 0 along plan x at y = line, 1 along plan y at x = line. A run stops at a cut-out or
    the plate's edge, under the brass frame or a column's collar."""
    painted = codes != NULL
    n = codes.shape[0]
    pc = int(round(PANEL / t))
    out = []
    for axis in (0, 1):
        for k in range(pc, n, pc):
            both = (painted[k - 1, :] & painted[k, :]) if axis == 0 else (painted[:, k - 1] & painted[:, k])
            a = 0
            while a < n:
                if not both[a]:
                    a += 1
                    continue
                b = a
                while b < n and both[b]:
                    b += 1
                out.append((axis, k * t, a * t, b * t))
                a = b
    return out


def collar_reach():
    """Per column: (x, y, the farthest corner of its null cells from its centre), the extent its collar covers."""
    t = TILES[0]
    n = int(round(PLATE / t))
    lo = np.arange(n) * t
    x0, y0 = lo[None, :], lo[:, None]
    x1, y1 = x0 + t, y0 + t
    out = []
    for c in COLS:
        dx = np.maximum(np.maximum(x0 - c[0], 0), c[0] - x1)
        dy = np.maximum(np.maximum(y0 - c[1], 0), c[1] - y1)
        cut = np.hypot(dx, dy) < COL_CUT - 1e-9
        fx = np.maximum(np.abs(x0 - c[0]), np.abs(x1 - c[0]))
        fy = np.maximum(np.abs(y0 - c[1]), np.abs(y1 - c[1]))
        out.append((c[0], c[1], float(np.hypot(fx, fy)[cut].max())))
    return out


def spill_points():
    """The spill lights' plan points: the centres of an SPILL_N x SPILL_N grid over the plate, leaving out any in the
    core or a column's collar."""
    reach = collar_reach()
    pts = []
    for i in range(SPILL_N):
        for j in range(SPILL_N):
            x, y = PLATE * (2 * i + 1) / (2 * SPILL_N), PLATE * (2 * j + 1) / (2 * SPILL_N)
            in_core = CORE[0] <= x <= CORE[2] and CORE[1] <= y <= CORE[3]
            if not in_core and all(math.hypot(x - cx, y - cy) > r for cx, cy, r in reach):
                pts.append((x, y))
    return pts


def lnum(v):
    return f"{v:g}" if v == int(v) else f"{v:.4f}".rstrip("0")


def write_plan(t, codes):
    """SkyCeilingPlan.luau: the tiles (greedy rectangles split at the seam grid, as the part count), the seams, the
    cut-outs, the collars and the spill lights. Returns (rectangles, seams)."""
    rects = merge_rects(codes, t, True)
    seams = seam_runs(codes, t)
    lines = [
        "--!strict",
        "-- Generated by studio/context/skyceiling_plan.py (phase 5g: the Sky Garden's lit ceiling art). Never hand-edit:",
        "-- change the script and re-run it. Units: studs; plan x east, y north on Dalbit's plate (Plan.PLATE).",
        "-- RECTS rows, PLAN_ROW to a line: x0, y0, x1, y1, role (an index into ROLES): one tile each, the painting's",
        "-- greedy rectangles of one colour split at the PANEL seam grid; their union is every painted cell, and no",
        "-- rectangle meets a cut-out. SEAMS rows: axis (0 along plan x at y = line, 1 along plan y at x = line), line,",
        "-- a0, a1: the seam strips, where the cells either side are both painted. COLLARS rows: x, y, reach: a column's",
        "-- centre and the farthest corner of its cut cells. SPILL rows: x, y: the spill lights.",
        "return {",
        f'\tMODE = "{"anamorphic" if ANAMORPHIC else "medallion"}",',
        f"\tCEIL = {lnum(CEIL)},",
        f"\tPLATE = {lnum(PLATE)},",
        f"\tTILE = {t},",
        f"\tPANEL = {lnum(PANEL)},",
        "\tCORE = {" + ", ".join(lnum(v) for v in CORE) + "},",
        "\tROLES = {" + ", ".join(f'"{r}"' for r in ROLES) + "},",
        "\tCOLLARS = {" + ", ".join("{%s, %s, %s}" % (lnum(x), lnum(y), lnum(round(r, 4)))
                                    for x, y, r in collar_reach()) + "},",
        "\tSPILL = {" + ", ".join("{%s, %s}" % (lnum(x), lnum(y)) for x, y in spill_points()) + "},",
        "\tSEAMS = {",
    ]
    lines += ["\t\t{%d, %s, %s, %s}," % (a, lnum(l), lnum(a0), lnum(a1)) for a, l, a0, a1 in seams]
    lines += ["\t},", "\tRECTS = {"]
    rows = ["{%d,%d,%d,%d,%d}," % (x0 * t, y0 * t, (x1 + 1) * t, (y1 + 1) * t, c + 1) for x0, y0, x1, y1, c in rects]
    lines += ["\t\t" + "".join(rows[k:k + PLAN_ROW]) for k in range(0, len(rows), PLAN_ROW)]
    lines += ["\t},", "}", ""]
    PLAN_OUT.write_text("\n".join(lines))
    return rects, seams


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


VIEWS = {  # name: eye (plan x, y), skipping the column it stands in; yaw (degrees north of east), pitch, vertical FOV
    "eye": (EYE, 0.0, 40.0, 76.0),
    "south": ((30.0, 56.0), 0.0, 40.0, 76.0),
    "north": ((30.0, 184.0), 0.0, 40.0, 76.0),
}


def eye_view(codes, cam, yaw, pitch, vfov, w=960, h=640):
    """The ceiling in day colours from an eye standing on the deck (EYE_Z over the floor), ray-cast: the core and the
    columns occlude it in their concrete; past the plate, or below the soffit's horizon, a flat sky."""
    lut = np.array([DAY[n] for n in NAMES] + [STRUCTURE], np.uint8)
    sky = np.array(mix(ART["Paper"], STRUCTURE, 0.5), np.uint8)
    yr, pr = math.radians(yaw), math.radians(pitch)
    f = np.array([math.cos(pr) * math.cos(yr), math.cos(pr) * math.sin(yr), math.sin(pr)])
    r = np.cross(f, [0, 0, 1.0])
    r /= np.linalg.norm(r)
    up = np.cross(r, f)
    tv = math.tan(math.radians(vfov) / 2)
    a = ((np.arange(w) + 0.5) / w * 2 - 1) * tv * w / h
    b = (1 - (np.arange(h) + 0.5) / h * 2) * tv
    A, B = np.meshgrid(a, b)
    D = f + A[..., None] * r + B[..., None] * up
    hz = CEIL - FLOOR - EYE_Z
    with np.errstate(divide="ignore", invalid="ignore"):
        tt = np.where(D[..., 2] > 1e-6, hz / D[..., 2], np.nan)
    hx, hy = cam[0] + tt * D[..., 0], cam[1] + tt * D[..., 1]
    on = np.isfinite(tt) & (hx >= 0) & (hx < PLATE) & (hy >= 0) & (hy < PLATE)
    skip = next((c for c in COLS if math.hypot(c[0] - cam[0], c[1] - cam[1]) < COL_CUT), None)
    occ = on & blocked(cam[0], cam[1], np.where(on, hx, cam[0]), np.where(on, hy, cam[1]), skip)
    idx = np.full(hx.shape, len(NAMES), int)
    ix, iy = np.clip(np.nan_to_num(hx).astype(int), 0, PLATE - 1), np.clip(np.nan_to_num(hy).astype(int), 0, PLATE - 1)
    c = codes[iy.astype(int), ix.astype(int)]
    idx = np.where(on & ~occ, np.where(c == NULL, len(NAMES), c), idx)
    img = lut[idx]
    img[~on & ~occ] = sky
    return img


def main():
    print(f"sky ceiling: the soffit at z {CEIL:g}, {CEIL - FLOOR:g} over the garden floor; plate {PLATE:g}; "
          f"cut-outs: the core {CORE}, {len(COLS)} columns r {COL_CUT:g}; seams every {PANEL:g}")
    if ANAMORPHIC:
        print(f"anamorphosis: eye at plan {EYE} ({EYE_Z:g} over the floor, {CEIL - FLOOR - EYE_Z:g} under the soffit; "
              f"in the column at {eye_column()}: a virtual centre); picture plane facing east, pitched {PITCH:g} "
              f"deg; frame {ELEV[0]:g}-{ELEV[1]:g} deg up, +-{AZIM:g} deg; painting {NU} x {NV} units in {PAINT_T}-unit "
              f"tiles")
    ok = check_tones()
    out_dir = sys.argv[1] if len(sys.argv) > 1 else None
    if out_dir:
        Path(out_dir).mkdir(parents=True, exist_ok=True)
    for t in TILES:
        codes, out, pic = paint(t)
        good, stats = check_grid(t, codes, out)
        ok &= good
        if t == TILES[0]:
            rects, seams = write_plan(t, codes)
            cover = np.zeros(codes.shape, int)
            for x0, y0, x1, y1, _ in rects:
                cover[y0:y1 + 1, x0:x1 + 1] += 1
            ok &= report(bool(np.all(cover[codes != NULL] == 1)) and bool(np.all(cover[codes == NULL] == 0)),
                         f"plan export: {len(rects)} tiles cover every painted cell once and no cut-out cell; "
                         f"{len(seams)} seam strips; {len(spill_points())} spill lights; wrote {PLAN_OUT.name}")
        if out_dir:
            d = Path(out_dir)
            tag = "_ana" if ANAMORPHIC else ""
            (d / f"grid_{t}{tag}.json").write_text(json.dumps(to_json(t, codes, stats), separators=(",", ":")))
            png(d / f"sky_day_{t}{tag}.png", day_image(codes, PNG_PX * t))
            if pic is not None:
                lut = np.array([DAY[n] for n in NAMES] + [STRUCTURE], np.uint8)
                png(d / f"sky_picture{tag}.png", np.repeat(np.repeat(lut[pic.T[::-1]], PNG_PX, 0), PNG_PX, 1))
            for name, (cam, yaw, pitch, vfov) in VIEWS.items():
                png(d / f"sky_view_{name}{tag}.png", eye_view(codes, cam, yaw, pitch, vfov))
            print(f"    wrote grid_{t}{tag}.json, sky_day_{t}{tag}.png (from below, west at the top, north at the left)"
                  f", sky_view_<eye|south|north>{tag}.png and, for the anamorphosis, sky_picture{tag}.png in {d}")
    print("\nchecks", "PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
