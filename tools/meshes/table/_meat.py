"""The raw meat cuts as meshes (brief 72 item 2; the meshes builder's ruling of 2026-11-16 on the tint split).

A cut is the parts version's piece (FoodMeat.meat): Kit.Food.Models.Cuts[cut] sizes, the wave, the curled ends, the
ragged outline and, on the thick cut, the fat cap along one long side (plan +y, Roblox -Z, as FoodMeat lays it). Each
stage of a piece is six meshes:

- per side (1 the down side, Kit SideDown; 2 the up side, SideUp) a `tone` mesh (the lean) and a `fat` mesh (the fat
  cap, seams, streaks and flecks) that partition that side's surface exactly (one constrained triangulation, its faces
  split by region: no stacked or coplanar surfaces). Their colour maps are near-neutral detail with a mean near white,
  so the runtime's SurfaceAppearance.Color from FoodTone.part (role "tone" or "fat") gives today's ramp colour. The
  walls round the piece belong to the sides too, split at mid-depth (the top half side 2's, the bottom half side 1's),
  so a cooked piece browns all over: a cut wall's lean and fat by the cut's layers (the belly's Bands, wavering along
  the wall) or its fat cap, the rest lean;
- per side a `sear` overlay (grill-bar marks and browning in the colour map's alpha), standing off the surface as far
  as the parts' sear marks' top face (Sear.T x (Proud + 1/2)), faded in by the runtime's transparency (FoodTone "sear").

Pieces: the whole strip as laid or grilled (STRIP_STAGE) and the piece a diner holds, one stage per bite left
(HELD_STAGE: with k of Bites.Default bites left, (Bites.Default - k)/Bites.Default of its area is gone in a torn
arc, the jaw's tooth scallops filtered out; at none left it vanishes). Every strip is cut into bites on the grill
(brief 73), so a held piece of either cut is a bite: the strip's middle `share` of its length (the dump's
variant.share: three fixed lengths per cut, short, mid and long, from Kit.Food.Grill.Strip's MinPiece and BiteMax;
the runtime shows the nearest, never stretched), cut square at both ends, in the strip's own draw (the same seed: the
same marbling and outline). A bite is taken into the piece's longer side, from its -y end where that is the longer
(the thick cut's fat cap, on +y, is eaten last). A bite's plan is fitted to the parts bite's box (the dump's), its
lowest surface on that box's floor, and only the strip's own edges are rounded: its cut ends and the bitten edge stand
as flat walls.

Every size is read from the values the spec dump carries (Kit.Food.Models, Kit.Food.Eat): see `values(ctx)`. The
modelling choices below (marbling styles, mesh densities) are this module's own and named where they are set.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils.geometry import delaunay_2d_cdt

from . import _bite, _field, _meat_look

STRIP_STAGE = "raw"  # a laid or grilled piece's one stage (the dump's; the tint does the cooking)
HELD_STAGE = "b%d"  # a held piece's stage by bites left (the dump's b<k>); none at b0, where it vanishes
SIDE_DOWN_KEY, SIDE_UP_KEY = "SideDown", "SideUp"  # Kit.Food.Models' side numbers, by key
ROLE_TONE, ROLE_FAT, ROLE_SEAR, ROLE_SOLID = "tone", "fat", "sear", "solid"
PIECE_STRIP, PIECE_BITE = "strip", "bite"

# ---- modelling choices
EDGE_ROUND = 0.6  # the rounded rim's radius as a share of the crust depth SideT
RELIEF_SHARE = 0.4  # surface lumps' amplitude as a share of the crust left beside the rim (SideT - radius)
RING_SHARES = (0.3, 1.0, 2.2)  # rows of points inside the rim, as shares of its radius (the rounding's profile)
RING_THIN_AFTER = 1.0  # rings deeper than this share of the radius keep every RING_THIN-th point
RING_THIN = 3
CDT_EPS = 1e-7
WALL_STEP_SHARE = 0.03  # outline point spacing as a share of the piece's width
CORNER_PASSES = 2  # corner rounding passes on the outline
END_JAG = 0.012  # an end's raggedness as a share of L
JAW_STEP = 6  # a bite edge's points per tooth spacing (_bite.TOOTH_SPACING) once resampled
JAW_SMOOTH_PASSES = 2  # box-filter passes, each a tooth spacing wide, over the bite's edge (the teeth's regular
#                        scallops stand as a ribbed curtain down a flat wall)
JAW_TEAR = 0.7  # the torn edge's depth either way, as a share of _bite.TOOTH_DEPTH
JAW_TEAR_WAVE = 3.0  # the torn edge's wavelength, in tooth spacings
BITE_ACROSS = 0.08  # the jaw's centre off the piece's middle, as a share of its width (a bite is rarely square)
SEAR_GRID_SHARE = 0.15  # the sear overlay's point spacing as a share of the width
SURFACE_GRID_SHARE = 0.13  # the lean/fat surface's background point spacing as a share of the width
STREAK_STEP = 0.014  # studs, the longest step along a fat thread's centreline
BAND_VARY = 0.55  # a wall band's thickness swings this share either way along the wall (the layers waver)
BAND_WAVES = 14.0  # the bands' swings per stud along the wall
CAP_LUMP_WAVES = 45.0  # the cap wall's lumps per stud (style cap_wall_lumps)
LACE_SEED_UP, LACE_SEED_DOWN = 501, 503  # the strip lace's generators, off the cut's seed
SIDE_WANDER_WAVES = 5.0  # a wandering side's swings along the strip (style side_wander)
END_CUT_ROWS = 9  # points down a knife-cut end (style square_ends)
FLECK_WOBBLE = 0.5  # a fleck's outline wobble (an irregular blob, not an oval)
UV_PAD = 0.012  # atlas UV between islands (12 px at 1024: the bake's dilation stays inside it)
# the juice trace a raw strip leaves on its plate (see trace)
TRACE_NAME = "Trace"  # the trace mesh's token after the plate's NAME
JUICE_INSET = (0.0, 0.12)  # the trace's edge in from the strip's outline, as shares of its width
JUICE_INSET_WAVES = 9.0  # how many times the inset swings round the outline
JUICE_LIFT = 0.0008  # studs the trace stands off the plate (clear of the stone, under any strip)

# Marbling styles by (cut, class), the module's own modelling choices:
# ribbons: fat bands crossing the slice side to side, (spacing range along x, width range, sideways warp), studs;
# streaks: wandering fat threads, (count, width range, length range (studs), heading (radians; None = any), heading
# scatter, bend (radians per stud at full noise), branch chance); bottom_*: the down face's own (None = the up face's:
# a shaved slice's fat shows through both faces); flecks: the share of the Kit's fleck counts (Flecks.Top / Bottom)
# drawn at Flecks.R times fleck_scale; seams: the Kit's Seams drawn along the strip; grain: the muscle fibres' run.
# wall_bands: the cut walls show the Kit's Bands (the belly's layers), else lean; wave: the Kit Wave's amplitude
# share (a shaved slice lies flatter than its parts' wave). Optional keys (absent: not drawn): square_ends: the strip's
# ends knife-cut flat walls (only its long sides rounded); side_wander: each long side wanders on its own by this share
# of W (laid side by side, two slices' edges never recede together); ruffle: (share of Kit Wave.Amp, cycles per stud) a
# loose ruffle over the sheet; cap_fat_rows: the wall rows from the top that are fat through the cap (the rest lean:
# a cap over lean, not a fat slab); sear: the grill marks' own (bar_w: BAR_W's three shares, contact_floor:
# CONTACT_FLOOR); look: the maps' own (_meat_look.lean / fat: lean_tint, halo, lean_mottle, wall_grain, fat_tint,
# fat_edge); strip_look: look keys a whole strip (and the plates that lay it) takes over `look`, its bites keeping
# `look` (adds wall_fibre_value, wall_fibre_scale, wall_fat_value, wall_fat_layers, wall_bump, fat_soft); laid: a
# whole strip's width as laid, (share of W, irregular swing either way as a share of that, swings along the strip), in
# place of the Kit's swell: side by side on a plate, neighbours overlap or part in irregular slivers, never in the
# regular lens two identical swells leave; strip_lace: fine fat lace a whole strip adds over the draw it shares with its
# bites (its own generator, so their draw is untouched): {"streaks": a streaks spec, "flecks": count, "fleck_scale"};
# cap_wall_lumps: studs a whole strip's cap wall bulges out in soft lumps (a sculpted fat edge, not a ruled band).
STYLES = {
    ("thin", "Beef"): {  # chadolbaegi (brisket): irregular fat lacing across the slice, joined by branching threads
        "ribbons": ((0.05, 0.09), (0.012, 0.036), 0.02),
        "streaks": (14, (0.004, 0.009), (0.05, 0.14), math.pi / 2, 0.9, 10.0, 0.45),
        "bottom_ribbons": None,
        "bottom_streaks": None,
        "flecks": 0.5,
        "fleck_scale": 0.8,
        "seams": False,
        "grain": "across",
        "wall_bands": False,
        "wave": 0.6,
        "square_ends": True,
        "side_wander": 0.035,
        "ruffle": (0.8, 4.0),
        # crisp marks: a narrow scorch and an unbroken bar (the sheet is pressed flat on the grate)
        "sear": {"bar_w": (0.6, 0.85, 1.3), "contact_floor": 0.7},
        # shaved fat is thin and translucent: pinker, its edge sinking well into the lean; the lean mottled
        "look": {"fat_tint": (1.0, 0.86, 0.84), "fat_edge": (0.74, (0.2, 0.95)), "lean_mottle": (18.0, 0.8)},
        # the fat's edges blurred into the lean (fat_soft: blur studs, pull toward the lean), broader mottling
        # (a whole strip: the fat feathered into the lean both ways, broad mottling and a fibre grain, fine lace at
        # every heading over the draw's ribbons; narrow, uneven, broken grill marks)
        "strip_look": {"fat_soft": (0.008, 0.9), "lean_soft": 0.8, "lean_mottle": (7.0, 0.62),
                       "lean_grain": (35.0, 4.0, 0.72), "halo": 0.0,
                       "sear": {"bar_w": (0.3, 0.55, 1.1), "contact_floor": 0.2, "vary": 0.4, "breaks": 0.85}},
        "strip_lace": {"streaks": (18, (0.004, 0.009), (0.03, 0.1), None, math.pi, 14.0, 0.3), "flecks": 10,
                       "fleck_scale": 0.6},
        "laid": (1.02, 0.16, 14.0),
    },
    ("thick", "Beef"): {  # a marbled rib cut: fine branching lace through the lean, a fat cap
        "ribbons": None,
        "streaks": (16, (0.005, 0.011), (0.06, 0.2), None, math.pi, 10.0, 0.6),
        "bottom_ribbons": None,
        "bottom_streaks": (8, (0.005, 0.01), (0.05, 0.16), None, math.pi, 10.0, 0.5),
        "flecks": 0.6,
        "fleck_scale": 0.6,
        "seams": False,
        "grain": "along",
        "wall_bands": False,
        "wave": 1.0,
        "cap_fat_rows": 2,
        # a deeper red lean with a tighter halo, mottled; fibre on the lean walls, grain on the fat walls
        "look": {"lean_tint": (0.84, 0.68, 0.7), "halo": 0.1, "lean_mottle": (18.0, 0.85), "wall_grain": True},
        # the strip's walls: coarser, deeper fibre on the lean, deeper layered grain on the fat, both in the relief
        # (a whole strip: tonal mottling and a fibre grain over the lean, the fat feathered into it, fine marbling
        # lace; on the walls coarser fibre and layered fat grain in the relief, the cap wall lumpy)
        "strip_look": {"wall_fibre_value": 0.45, "wall_fibre_scale": (28.0, 4.0), "wall_fat_value": 0.4,
                       "wall_fat_layers": (8.0, 40.0), "wall_bump": 1.0, "lean_mottle": (6.0, 0.62),
                       "lean_grain": (30.0, 4.0, 0.7), "fat_soft": (0.006, 0.7), "lean_soft": 0.5},
        "strip_lace": {"streaks": (36, (0.0025, 0.005), (0.02, 0.07), None, math.pi, 14.0, 0.5), "flecks": 30,
                       "fleck_scale": 0.4},
        "cap_wall_lumps": 0.006,
    },
    ("thick", "Pork"): {  # samgyeopsal (belly): uneven fat seams along the strip, a few threads, the fat cap
        "ribbons": None,
        "streaks": (4, (0.003, 0.006), (0.08, 0.2), 0.0, 0.35, 8.0, 0.2),
        "bottom_ribbons": None,
        "bottom_streaks": (3, (0.003, 0.006), (0.08, 0.2), 0.0, 0.35, 8.0, 0.0),
        "flecks": 0.6,
        "fleck_scale": 1.0,
        "seams": True,
        "minor_seams": 2,  # thin extra seams between the Kit's, so lean and fat never alternate one for one
        "grain": "along",
        "wall_bands": True,
        "wave": 1.0,
    },
}

LABELS = ("TopLean", "TopFat", "BottomLean", "BottomFat")
TOP_LEAN, TOP_FAT, BOTTOM_LEAN, BOTTOM_FAT = range(len(LABELS))
FATNESS = _meat_look.FATNESS  # the per-corner attribute: a point's share of fat round it (see build_stage)
SEAR_NAMES = ("TopSear", "BottomSear")


def values(ctx):
    """The dump's Kit values (Models, Eat, ...)."""
    v = getattr(ctx, "values", None)
    return v if v is not None else ctx.specs["values"]


# ---------------------------------------------------------------- the strip's outline and marbling (plan, studs)

class Cut:
    """A cut's sizes and its seeded draw, in the strip's frame: x along (centred), y across, z up from the board."""

    def __init__(self, models, cut_kind, cls, seed):
        c = models["Cuts"][cut_kind]
        self.kind, self.cls, self.c = cut_kind, cls, c
        self.L, self.W = c["L"], c["W"]
        # the parts' end segments overhang L by half their Overlap (FoodMeat: segLen = L / Segments * Overlap)
        self.reach = self.L * (1 + (c["Overlap"] - 1) / c["Segments"])
        self.side_t = c["SideT"]
        self.T = 2 * c["SideT"] + sum(b[1] for b in c["Bands"])
        self.cap = c.get("FatCap", 0.0)
        self.lean_w = self.W - self.cap
        self.radius = EDGE_ROUND * self.side_t
        self.relief = RELIEF_SHARE * (self.side_t - self.radius)
        self.seed = seed
        self.noise = _field.Noise(seed)
        self.rng = np.random.default_rng(seed)
        self.phase = float(self.rng.random() * 2 * math.pi)
        self.style = STYLES[(cut_kind, cls)]

    # the long sides: width swells as the parts' outline does (WidthJitter, OutlineSwell, OutlineWaves, AcrossJitter)
    def sides(self, x):
        c, n = self.c, self.noise
        u = np.asarray(x) / self.L + 0.5
        swell = c["OutlineSwell"] * np.sin(2 * math.pi * u * c["OutlineWaves"] + self.phase) + (
            1 - c["OutlineSwell"]) * n.signed(u * 6, 1.5)
        w = self.W + self.lean_w * c["WidthJitter"] * swell
        centre = c["AcrossJitter"] * self.W * n.signed(u * 3, 7.5)
        lo, hi = centre - w / 2, centre + w / 2
        wander = self.style.get("side_wander")
        if wander:
            lo = lo + wander * self.W * n.signed(u * SIDE_WANDER_WAVES, 41.7)
            hi = hi + wander * self.W * n.signed(u * SIDE_WANDER_WAVES, 57.3)
        return lo, hi

    def outline(self, extend=0.0, laid=False):
        """The ragged outline; `extend` (studs) carries the long sides on past each end (a knife cut crops them);
        `laid`: a whole strip's, at the style's laid width when it has one."""
        step = WALL_STEP_SHARE * self.W
        half = self.reach / 2 + extend
        xs = np.linspace(-half, half, max(int(2 * half / step), 8) + 1)
        lo, hi = self.sides(xs)
        if laid and self.style.get("laid"):
            share, swing, waves = self.style["laid"]
            u = xs / self.L + 0.5
            w = share * self.W * (1 + swing * self.noise.signed(u * waves, 71.3))
            centre = (lo + hi) / 2
            lo, hi = centre - w / 2, centre + w / 2
        jag = END_JAG * self.L
        right = [(half + jag * float(self.noise.signed(9.1, t * 4)), float(y))
                 for t, y in zip(np.linspace(0, 1, 7)[1:-1], np.linspace(lo[-1], hi[-1], 7)[1:-1])]
        left = [(-half + jag * float(self.noise.signed(2.3, t * 4)), float(y))
                for t, y in zip(np.linspace(0, 1, 7)[1:-1], np.linspace(hi[0], lo[0], 7)[1:-1])]
        loop = [(float(x), float(y)) for x, y in zip(xs, lo)] + right + [
            (float(x), float(y)) for x, y in zip(xs[::-1], hi[::-1])] + left
        return _field.ccw(_field.resample(_field.chaikin(loop, CORNER_PASSES), step))

    def end_cut(self):
        """The knife cut at both ends (style square_ends) as a crop polygon: the ends where the outline's are, as
        ragged, straight across the strip."""
        half, jag, big = self.reach / 2, END_JAG * self.L, self.W * 3
        t = np.linspace(0, 1, END_CUT_ROWS)
        ys = np.linspace(-big, big, END_CUT_ROWS)
        right = [(half + jag * float(self.noise.signed(9.1, a * 4)), float(y)) for a, y in zip(t, ys)]
        left = [(-half + jag * float(self.noise.signed(2.3, a * 4)), float(y)) for a, y in zip(t, ys[::-1])]
        return _field.ccw(right + left)

    def cap_polygon(self):
        """The fat cap: from its jittered inner line out past the +y side (the outline clips it)."""
        if self.cap <= 0:
            return None
        step = WALL_STEP_SHARE * self.W
        xs = np.linspace(-self.L / 2 - self.W, self.L / 2 + self.W, int((self.L + 2 * self.W) / step) + 1)
        _, hi = self.sides(xs)
        inner = hi - self.cap * (1 + self.c["CapJitter"] * self.noise.signed(xs * 9, 4.4))
        far = float(np.max(hi)) + self.W
        pts = [(float(x), float(y)) for x, y in zip(xs, inner)] + [(float(xs[-1]), far), (float(xs[0]), far)]
        return _field.ccw(pts)

    # heights
    def mid(self, x, y):
        """The underside's height before the rim rounds it: the parts' wave, and the end segments' curl."""
        c = self.c
        u = x / self.L + 0.5
        amp = c["Wave"]["Amp"] * self.style["wave"]
        z = amp * (1 + np.sin(2 * math.pi * c["Wave"]["Cycles"] * u + self.phase))
        z = z + amp * self.noise.fbm(x * 5, y * 5, 2.0, octaves=2)  # a soft billow over the sheet
        ruffle = self.style.get("ruffle")
        if ruffle:
            share, cycles = ruffle
            # up only (0..1 noise): the sheet never dips under the board
            z = z + c["Wave"]["Amp"] * share * self.noise(x * cycles, y * cycles * 0.5, 13.0)
        end = self.L / 2 - self.L / c["Segments"]
        return z + math.tan(math.radians(c["Curl"])) * np.maximum(np.abs(x) - end, 0)

    def heights(self, x, y, d):
        """(top, bottom, mid) at plan points with their distance d to the piece's outline."""
        r = self.radius
        e = r - np.sqrt(np.maximum(r * r - (r - np.minimum(d, r)) ** 2, 0))
        mid = self.mid(x, y)
        lump_t = self.relief * (self.noise.fbm(x * 40, y * 40, 5.0) - 0.5) * 2
        lump_b = self.relief * np.abs(self.noise.fbm(x * 30, y * 30, 9.0) - 0.5)
        return mid + self.T + lump_t - e, mid + lump_b + e, mid

    # marbling
    def _streaks(self, spec, xr, yr, rng=None):
        count, width, length, heading, scatter, bend, branch = spec
        rng, n = rng or self.rng, self.noise
        polys = []
        for _ in range(count):
            start = (rng.uniform(*xr), rng.uniform(*yr))
            a = rng.uniform(0, 2 * math.pi) if heading is None else heading + rng.uniform(-scatter, scatter)
            ln = rng.uniform(*length)
            w = rng.uniform(*width)
            centre = _field.flow(start, a, ln, max(ln / 16, STREAK_STEP), n, bend, 18.0)
            centre = [p - (centre[len(centre) // 2] - centre[0]) for p in centre]  # centred on its start
            t = np.linspace(0, 1, len(centre))
            half = w / 2 * np.sin(math.pi * t) ** 0.6 * (0.6 + 0.8 * n(t * 3 + start[0] * 20, start[1] * 20, 1.1))
            polys.append(_field.stroke(centre, half))
            if rng.random() < branch:
                k = int(rng.integers(len(centre) // 4, 3 * len(centre) // 4))
                b = _field.flow(centre[k], a + rng.choice((-1, 1)) * rng.uniform(0.4, 0.9), ln * 0.45, ln / 30, n,
                                bend, 18.0)
                tb = np.linspace(0, 1, len(b))
                polys.append(_field.stroke(b, w * 0.3 * np.sin(math.pi * (0.5 + tb / 2)) ** 0.7))
        return polys

    def _ribbons(self, spec):
        spacing, width, warp = spec
        rng, n = self.rng, self.noise
        xs_probe = np.linspace(-self.L / 2, self.L / 2, 16)
        lo, hi = self.sides(xs_probe)
        y0, y1 = float(lo.min()) - self.W * 0.1, float(hi.max()) + self.W * 0.1
        x = -self.L / 2 - spacing[1] / 2 + rng.uniform(0, spacing[1])
        polys, k = [], 0
        while x < self.L / 2 + spacing[1] / 2:
            ys = np.linspace(y0, y1, 40)
            slope = rng.uniform(-0.2, 0.2)
            # a slow sideways drift and a ragged width that pinches thin in places: lacing, not brush strokes
            xc = x + slope * (ys - ys.mean()) + warp * n.signed(x * 3 + k * 1.7, ys * 2.5)
            w = rng.uniform(*width)
            half = w / 2 * np.clip(1.6 * n(ys * 9 + k * 3.1, x * 5 + 0.5) - 0.3, 0.2, 1.4) ** 1.3
            polys.append(_field.stroke(list(zip(xc, ys)), half))
            x += rng.uniform(*spacing)
            k += 1
        return polys

    def _flecks(self, count, xr, yr, rng=None, scale=None):
        fl, rng = self.c["Flecks"], rng or self.rng
        scale = self.style["fleck_scale"] if scale is None else scale
        out = []
        for _ in range(count):
            r = rng.uniform(*fl["R"]) * scale
            out.append(_field.blob(rng.uniform(*xr), rng.uniform(*yr), r, self.noise, FLECK_WOBBLE,
                                   n=11, stretch=rng.uniform(1.0, 1.8), angle=rng.uniform(0, math.pi)))
        return out

    def _seams(self):
        """The parts' pale seams through the top (Seams: Count lines over Spread of the lean width, W widths), drawn
        as wandering bands along the strip."""
        sm, rng = self.c["Seams"], self.rng
        lo, hi = self.sides(np.array([0.0]))
        lean_mid = float(lo[0]) + self.lean_w / 2
        polys = []
        for s in range(sm["Count"]):
            # uneven spacing and widths: a belly's seams are never ruled stripes
            line = ((s + 0.5 + rng.uniform(-0.35, 0.35)) / sm["Count"] - 0.5) * sm["Spread"] * self.lean_w + lean_mid
            start = (-self.L / 2 - self.W * 0.2, line + rng.uniform(-1, 1) * sm["Drift"])
            centre = _field.flow(start, math.radians(rng.uniform(-sm["Yaw"], sm["Yaw"]) / 2), self.L + self.W * 0.4,
                                 self.L / 40, self.noise, math.radians(sm["Yaw"]) * 12, 6.0)
            t = np.linspace(0, 1, len(centre))
            w = rng.uniform(*sm["W"]) * rng.uniform(0.6, 1.5)
            half = w / 2 * (0.35 + 1.1 * self.noise(t * 6 + s * 3.3, 2.2, 6.6))
            polys.append(_field.stroke(centre, half))
        for s in range(self.style.get("minor_seams", 0)):  # thin seams that run part of the way and fade out
            line = lean_mid + rng.uniform(-0.5, 0.5) * sm["Spread"] * self.lean_w
            run = self.L * rng.uniform(0.4, 0.8)
            start = (rng.uniform(-self.L / 2, self.L / 2 - run), line)
            centre = _field.flow(start, math.radians(rng.uniform(-sm["Yaw"], sm["Yaw"])), run, self.L / 40,
                                 self.noise, math.radians(sm["Yaw"]) * 12, 6.0)
            t = np.linspace(0, 1, len(centre))
            w = sm["W"][0] * rng.uniform(0.25, 0.5)
            polys.append(_field.stroke(centre, w / 2 * np.sin(math.pi * t) ** 0.5))
        return polys

    def lace(self, side_up):
        """A whole strip's extra fine fat lace on one face (style strip_lace; [] without it), from its own generator."""
        spec = self.style.get("strip_lace")
        if not spec:
            return []
        rng = np.random.default_rng(self.seed + (LACE_SEED_UP if side_up else LACE_SEED_DOWN))
        lo, hi = self.sides(np.array([0.0]))
        xr, yr = (-self.L / 2, self.L / 2), (float(lo[0]), float(hi[0]) - self.cap)
        return self._streaks(spec["streaks"], xr, yr, rng) + self._flecks(spec["flecks"], xr, yr, rng,
                                                                         spec["fleck_scale"])

    def marbling(self, side_up):
        """The fat polygons of one face (plan, strip frame; the cap is cap_polygon's and the seams _seams'), or None
        for the down face of a cut whose fat shows through both faces."""
        st, fl = self.style, self.c["Flecks"]
        xr = (-self.L / 2, self.L / 2)
        lo, hi = self.sides(np.array([0.0]))
        yr = (float(lo[0]), float(hi[0]) - self.cap)
        if not side_up and st["bottom_streaks"] is None and st["bottom_ribbons"] is None:
            return None  # the up face's fat shows through the slice
        ribbons = st["ribbons"] if side_up else st["bottom_ribbons"]
        spec = st["streaks"] if side_up else st["bottom_streaks"]
        polys = self._ribbons(ribbons) if ribbons else []
        polys += self._streaks(spec, xr, yr) if spec else []
        count = fl["Top"] if side_up else fl["Bottom"]
        polys += self._flecks(int(round(count * st["flecks"])), xr, yr)
        return polys


# ---------------------------------------------------------------- triangulation

def _cdt(points, faces):
    co, _, tris, _, _, orig = delaunay_2d_cdt([tuple(p) for p in points], [], faces, 0, CDT_EPS, True)
    return np.array([(v.x, v.y) for v in co]), tris, orig


def _boundary_loop(tris):
    """The kept triangles' outer boundary as an ordered loop of vertex indices (counter-clockwise when the triangles
    are)."""
    count = {}
    for t in tris:
        for i in range(3):
            a, b = t[i], t[(i + 1) % 3]
            count[(a, b)] = count.get((a, b), 0) + 1
    nxt = {a: b for (a, b) in count if (b, a) not in count}
    start = min(nxt)
    loop, v = [start], nxt[start]
    while v != start:
        loop.append(v)
        v = nxt[v]
    assert len(loop) == len(nxt), "the piece's surface has more than one boundary"
    return loop


def domain(outline, keep=None, cut_away=None, crossing=()):
    """The piece's outline: `outline` intersected with `keep` (a crop polygon) and less `cut_away` (a bite), with a
    point wherever one of the `crossing` polygons crosses it (so both faces' triangulations share the rim's points)."""
    polys = [outline] + [p for p in (keep, cut_away) if p is not None] + list(crossing)
    pts, faces, at = [], [], 0
    for p in polys:
        pts += list(p)
        faces.append(list(range(at, at + len(p))))
        at += len(p)
    co, tris, orig = _cdt(pts, faces)
    ik = 1 if keep is not None else None
    ic = (2 if keep is not None else 1) if cut_away is not None else None
    kept = [t for t, o in zip(tris, orig) if 0 in o and (ik is None or ik in o) and (ic is None or ic not in o)]
    loop = [tuple(co[i]) for i in _boundary_loop(kept)]
    return _field.ccw(loop)


def _subdivide(loop, step):
    """A closed loop with points added along every edge longer than `step` (its own points kept)."""
    a = np.asarray(loop)
    out = []
    for p, q in zip(a, np.roll(a, -1, axis=0)):
        n = max(int(math.ceil(float(np.linalg.norm(q - p)) / step)), 1)
        out += [tuple(p + (q - p) * i / n) for i in range(n)]
    return out


def _fill_points(loop, spacing, radius):
    """Points inside the loop: rows just inside the rim (RING_SHARES of the radius) and a jittered grid beyond."""
    a = np.asarray(loop)
    lo, hi = a.min(axis=0), a.max(axis=0)
    gx = np.arange(lo[0], hi[0], spacing)
    gy = np.arange(lo[1], hi[1], spacing * math.sqrt(3) / 2)
    grid = np.array([(x + (spacing / 2 if j % 2 else 0), y) for j, y in enumerate(gy) for x in gx])
    pts = []
    if len(grid):
        ok = _field.inside(grid, loop)
        d, _ = _field.distance(grid[ok], loop)
        pts.append(grid[ok][d > radius * (RING_SHARES[-1] + 0.5)])
    # rings: each outline point moved inward along the angle bisector's normal
    prev, nxt = np.roll(a, 1, axis=0), np.roll(a, -1, axis=0)
    tang = nxt - prev
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    inward = np.stack([-tang[:, 1], tang[:, 0]], axis=1)  # left of a counter-clockwise loop
    for s in RING_SHARES:
        ring = a + inward * radius * s
        ok = _field.inside(ring, loop)
        d, _ = _field.distance(ring, loop)
        ring = ring[ok & (d > radius * s * 0.6)]
        pts.append(ring[::RING_THIN] if s > RING_THIN_AFTER else ring)
    return np.concatenate(pts) if pts else np.zeros((0, 2))


class Surface:
    """A piece's plan triangulation: points, kept triangles, each triangle's side labels, and the outline loop (indices
    into the points, counter-clockwise)."""

    def __init__(self, loop, polys_by_tag, spacing, radius):
        fill = _fill_points(loop, spacing, radius)
        pts = list(loop) + [tuple(p) for p in fill]
        faces = [list(range(len(loop)))]
        tags = [None]
        at = len(pts)
        for tag, polys in polys_by_tag.items():
            for p in polys:
                pts += list(p)
                faces.append(list(range(at, at + len(p))))
                tags.append(tag)
                at += len(p)
        co, tris, orig = _cdt(pts, faces)
        self.co = co
        self.tris, self.tags = [], []
        for t, o in zip(tris, orig):
            if 0 in o:
                if _field.area(co[list(t)]) < 0:
                    t = t[::-1]
                self.tris.append(t)
                self.tags.append({tags[i] for i in o if i})
        self.loop = _boundary_loop(self.tris)


# ---------------------------------------------------------------- a piece's stages

class PieceStage:
    """One stage's plan: its outline, surface, sear surface and heights, in the piece's frame (x recentred)."""

    def __init__(self, cut, outline, crop, bite, polys, shift):
        self.cut, self.shift = cut, shift
        self.natural = outline  # the strip's own edges: only these are rounded (a cut end or a bite is a flat wall)
        # no rim edge longer than the wall's step (a cut end is one straight run): each wall quad fits its UV cell
        self.loop2d = _subdivide(domain(outline, crop, bite, [p for ps in polys.values() for p in ps]),
                                 WALL_STEP_SHARE * cut.W)
        r = cut.radius
        spacing = SURFACE_GRID_SHARE * cut.W
        # each face triangulated with its own fat only; the rim's points are shared, so the wall stitches them
        own = {face: {t: ps for t, ps in polys.items() if t in (face, "both", "cap")} for face in ("top", "bottom")}
        self.top = Surface(self.loop2d, own["top"], spacing, r)
        self.bottom = self.top if own["top"] == own["bottom"] else Surface(self.loop2d, own["bottom"], spacing, r)
        self.sear = Surface(self.loop2d, {}, SEAR_GRID_SHARE * cut.W, r)
        self.bite = bite
        self.polys = polys  # the fat polygons by face tag (the looks soften the fat's edge from them)
        self.dz = 0.0  # studs the stage stands raised (a bite seated on its parts box's floor: meshes)

    def lift(self, co):
        """(top, bottom, mid) for an array of plan points of this stage (strip frame): rounded only near the strip's
        own edges, flat-walled at a cut end and a bite."""
        d, _ = _field.distance(co, self.natural)
        return tuple(z + self.dz for z in self.cut.heights(co[:, 0], co[:, 1], d))


def bite_half(cut, share):
    """Half a bite's length: as long as FoodMeat.meat draws a cut bite (its `shared` cut): the share of L in max(1,
    round(Segments x share)) segments, each overhanging by Overlap as the whole strip's do (Cut.reach)."""
    return cut.L * share * (1 + (cut.c["Overlap"] - 1) / _meat_look.bite_segments(cut.c, share)) / 2


def _jaw(loop, share, seed):
    """The bite taking `share` of the piece's area into its longer side: from +x along a strip, from -y across a cut
    bite wider than it is long (solved in the plan turned a quarter, -y to +x, and turned back)."""
    a = np.asarray(loop)
    ext = a.max(axis=0) - a.min(axis=0)
    if ext[0] >= ext[1]:
        j = np.asarray(_bite.solve(loop, share, seed, across=BITE_ACROSS))
    else:
        turned = np.stack([-a[:, 1], a[:, 0]], axis=1)  # (x, y) -> (-y, x): -y comes to +x, still counter-clockwise
        j = np.asarray(_bite.solve(turned, share, seed, across=BITE_ACROSS))
        j = np.stack([j[:, 1], -j[:, 0]], axis=1)
    return _soft_jaw(j, seed)


def _soft_jaw(jaw, seed):
    """The jaw's edge with its regular tooth scallops filtered out (each a cusp that stands as a rib down the flat
    bitten wall, the row of them a curtain) and a torn, irregular wander laid on instead."""
    sp = _bite.TOOTH_SPACING
    a = np.asarray(_field.resample(jaw, sp / JAW_STEP))
    for _ in range(JAW_SMOOTH_PASSES):
        a = sum(np.roll(a, k, axis=0) for k in range(-(JAW_STEP // 2), JAW_STEP // 2 + 1)) / (2 * (JAW_STEP // 2) + 1)
    tang = np.roll(a, -1, axis=0) - np.roll(a, 1, axis=0)
    tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-12)
    normal = np.stack([-tang[:, 1], tang[:, 0]], axis=1)
    arc = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))])
    tear = JAW_TEAR * _bite.TOOTH_DEPTH * (_field.Noise(seed).fbm(arc / (JAW_TEAR_WAVE * sp), 0.5, 2.0, octaves=3)
                                           * 2 - 1)
    return [tuple(p) for p in a + normal * tear[:, None]]


def _fit(outline, crop, polys, box):
    """The bite's plan moved and scaled so the cropped piece's plan box is `box` (lo, hi: the parts bite's, plan
    axes): FoodMeat's cut bite is one segment of its own width, turn and curl, so its box, not the strip's middle,
    is the size to match."""
    a = np.asarray(domain(outline, crop))
    lo, hi = a.min(axis=0), a.max(axis=0)
    t_lo, t_hi = np.asarray(box[0]), np.asarray(box[1])
    k = (t_hi - t_lo) / (hi - lo)
    c0, c1 = (lo + hi) / 2, (t_lo + t_hi) / 2

    def f(pts):
        return [tuple((np.asarray(q) - c0) * k + c1) for q in pts]

    return f(outline), f(crop), {t: [f(q) for q in ps] for t, ps in polys.items()}


def plan_piece(cut, piece, bites, bitten, share=None, box=None):
    """The plans of a whole strip or a bite piece (`share` of the strip's length, fitted to the plan box `box` when
    given) by bites left: Bites.Default (whole) and, when `bitten`, each fewer down to 1."""
    outline = cut.outline()
    top = cut.marbling(True)
    bottom = cut.marbling(False)
    polys = {"both": top} if bottom is None else {"top": top, "bottom": bottom, "both": []}
    if cut.style["seams"]:
        polys["both"] = polys["both"] + cut._seams()  # the belly's layers run through the slice: both faces show them
    cap = cut.cap_polygon()
    if cap is not None:
        polys["cap"] = [cap]
    crop, shift = None, 0.0
    if piece == PIECE_STRIP:
        # a whole strip at its laid width; knife-cut ends: the long sides carried past them (so only they are rounded)
        # and cropped straight across
        square = cut.style.get("square_ends")
        outline = cut.outline(extend=cut.W if square else 0.0, laid=True)
        crop = cut.end_cut() if square else None
        if "top" in polys:
            polys = dict(polys, top=polys["top"] + cut.lace(True), bottom=polys["bottom"] + cut.lace(False))
        else:  # one draw shows through both faces
            polys = dict(polys, both=polys["both"] + cut.lace(True))
    if piece == PIECE_BITE:
        half = bite_half(cut, share)
        big = cut.W * 3
        crop = [(-half, -big), (half, -big), (half, big), (-half, big)]
        if box is not None:
            outline, crop, polys = _fit(outline, crop, polys, box)
    plans = {bites: PieceStage(cut, outline, crop, None, polys, shift)}
    for left in range(bites - 1, 0, -1) if bitten else ():
        bite = _jaw(plans[bites].loop2d, _bite.left_of(left, bites), cut.seed + left)
        plans[left] = PieceStage(cut, outline, crop, bite, polys, shift)
    for left, p in plans.items():
        p.key = left
        p.whole = piece == PIECE_STRIP
    return plans


# ---------------------------------------------------------------- meshes

class _MeshData:
    """A mesh being assembled: positions, faces with a label, per-corner uv and attributes."""

    def __init__(self):
        self.pos, self.faces = [], []

    def vert(self, p):
        self.pos.append(p)
        return len(self.pos) - 1

    def face(self, idx, label, uvs, attrs=None):
        self.faces.append((tuple(idx), label, tuple(uvs), attrs or {}))


def _wall_bands(cut):
    """The wall's interior rows, bottom up: [(kind "lean"|"fat", nominal thickness, side up?)]: the Kit's Bands when
    the style shows them (each band on the side its middle is in), else lean split at mid-depth."""
    inner = cut.T - 2 * cut.side_t
    if not cut.style["wall_bands"]:
        return [("lean", inner / 2, False), ("lean", inner / 2, True)]
    out, h = [], 0.0
    for kind, t in cut.c["Bands"]:
        out.append((kind, t, h + t / 2 > inner / 2))
        h += t
    return out


def _wall_levels(cut, bands, top_e, bot_e, mid, x, y):
    """A rim point's (x, y) wall levels from the top edge down: the top crust's foot, each band boundary (each band's
    thickness wavering BAND_VARY over the plan, smooth along any wall, the stack keeping its depth), the bottom crust's
    top, the bottom edge."""
    zt = mid + cut.T - cut.side_t
    zb = mid + cut.side_t
    t = np.array([b[1] * (1 + BAND_VARY * float(cut.noise.signed(x * BAND_WAVES + 3.1 * i, y * BAND_WAVES + 1.7 * i,
                                                                 9.2))) for i, b in enumerate(bands)])
    t *= (zt - zb) / t.sum()
    hi, lo = min(zt, top_e), max(zb, bot_e)
    inner = [min(max(zb + h, lo), hi) for h in np.cumsum(t)[:-1][::-1]]
    return [top_e, hi] + inner + [lo, bot_e]


class Atlas:
    """Item-made atlas UVs: one rect per surface island (studs), packed once for every stage."""

    def __init__(self, rects):
        self.scale, self.at = _field.shelf_pack(rects, UV_PAD)
        self.origin = {}

    def uv(self, rect, du, dv):
        u0, v0 = self.at[rect]
        return (u0 + du * self.scale, v0 + dv * self.scale)


def _bite_rect(left, k):
    return "bite%d_%d" % (left, k)


def _surface_rects(plans):
    """Rects for every island: the plan faces and sear overlays (the full stage's box) and the wall chunks."""
    full = plans[max(plans)]
    a = np.asarray(full.loop2d)
    lo, hi = a.min(axis=0), a.max(axis=0)
    size = hi - lo
    cut = full.cut
    wall_h = cut.T + 2 * cut.relief
    per = _field.perimeter(full.loop2d)
    chunk = size[0]
    rects = [(n, size[0], size[1]) for n in ("top", "bottom", "sear_top", "sear_bottom")]
    cell = chunk + 2 * WALL_STEP_SHARE * cut.W  # a chunk and room for an edge running past it either way (_wall)
    rects += [("wall%d" % k, cell, wall_h) for k in range(int(math.ceil(per / chunk)))]
    for left, p in plans.items():
        if p.bite is not None:
            bite_len = _field.perimeter(p.loop2d)
            rects += [(_bite_rect(left, k), cell, wall_h) for k in range(int(math.ceil(bite_len / chunk)))]
    return rects, lo, chunk


def build_stage(cut, plan, atlas, lo, chunk, ref_loop):
    """The stage's surfaces, wall and cut face as one _MeshData, each face labelled (LABELS)."""
    md = _MeshData()
    faces = {}
    for name, surf, fat_tags, lean_l, fat_l in (("top", plan.top, {"top", "both", "cap"}, TOP_LEAN, TOP_FAT),
                                                 ("bottom", plan.bottom, {"bottom", "both", "cap"}, BOTTOM_LEAN,
                                                  BOTTOM_FAT)):
        co = surf.co
        top, bot, mid = plan.lift(co)
        z = top if name == "top" else bot
        idx = [md.vert((co[i, 0] - plan.shift, co[i, 1], z[i])) for i in range(len(co))]
        edge = {}
        is_fat = [bool(tags & fat_tags) for tags in surf.tags]
        # each point's share of fat round it (0 inside the lean, 1 inside the fat, about a half on a boundary): the
        # looks soften the lean-fat edge with it
        fat_sum, all_sum = np.zeros(len(co)), np.zeros(len(co))
        for t, fat in zip(surf.tris, is_fat):
            for v in t:
                fat_sum[v] += fat
                all_sum[v] += 1
        fatness = fat_sum / np.maximum(all_sum, 1)
        for t, tags, fat in zip(surf.tris, surf.tags, is_fat):
            tt = t if name == "top" else t[::-1]
            md.face([idx[v] for v in tt], fat_l if fat else lean_l,
                    [atlas.uv(name, co[v, 0] - lo[0], co[v, 1] - lo[1]) for v in tt],
                    {FATNESS: tuple(float(fatness[v]) for v in tt)})
            for k in range(3):
                edge[(t[k], t[(k + 1) % 3])] = (fat, "cap" in tags)
        faces[name] = (surf, idx, edge, top, bot, mid)
    _wall(md, cut, plan, faces, atlas, chunk, ref_loop)
    return md


def _key(p):
    return (round(float(p[0]), 6), round(float(p[1]), 6))


def _wall(md, cut, plan, faces, atlas, chunk, ref_loop):
    """The rim's wall between the two faces' outlines (the same points), in rows: the top crust (the top face's
    label at that edge), the interior (_wall_bands: each row lean or fat of the side its half is in; through the fat
    cap all fat), the bottom crust; the crusts take the layer beside them."""
    s, top_i, top_edge, top, bot, mid = faces["top"]
    sb, bot_i = faces["bottom"][:2]
    co, loop = s.co, s.loop
    n = len(loop)
    at_bottom = {_key(sb.co[v]): v for v in sb.loop}
    pair = [at_bottom[_key(co[v])] for v in loop]
    assert len(sb.loop) == n, "the faces' rims differ: %d and %d points" % (n, len(sb.loop))
    _, arc = _field.distance(co[loop], ref_loop)
    near, _ = _field.distance(co[loop], ref_loop)
    per = _field.perimeter(ref_loop)
    rows = {}
    _, bot_z, _ = plan.lift(sb.co)
    bands = _wall_bands(cut)
    lumps = cut.style.get("cap_wall_lumps") if getattr(plan, "whole", False) else None
    cap_rows = cut.style.get("cap_fat_rows")
    for k, (v, w) in enumerate(zip(loop, pair)):
        lv = _wall_levels(cut, bands, top[v], bot_z[w], mid[v], float(co[v, 0]), float(co[v, 1]))
        out = np.zeros(len(lv))  # each level's bulge out of the wall (studs)
        if lumps and top_edge[(v, loop[(k + 1) % n])][1]:
            # the cap's wall bulges in soft lumps over its fat rows (half at the fat's foot), never in
            tang = co[loop[(k + 1) % n]] - co[loop[k - 1]]
            normal = np.array([tang[1], -tang[0]]) / max(float(np.linalg.norm(tang)), 1e-12)
            for j in range(1, len(lv) - 1):
                weight = 1.0 if cap_rows is None or j < cap_rows else (0.5 if j == cap_rows else 0.0)
                out[j] = lumps * weight * float(cut.noise(co[v, 0] * CAP_LUMP_WAVES, co[v, 1] * CAP_LUMP_WAVES,
                                                          lv[j] * CAP_LUMP_WAVES * 2))
        else:
            normal = np.zeros(2)
        idx = [top_i[v]] + [md.vert((co[v, 0] + normal[0] * out[j] - plan.shift, co[v, 1] + normal[1] * out[j],
                                     lv[j])) for j in range(1, len(lv) - 1)] + [bot_i[w]]
        rows[v] = (lv, idx)
    bite_arc = 0.0
    on_ref_eps = 1e-5
    pad = WALL_STEP_SHARE * cut.W  # a cell's room either side for an edge that runs past its chunk (_surface_rects)
    for k in range(n):
        a, b = loop[k], loop[(k + 1) % n]
        in_cap = top_edge[(a, b)][1]
        la, ia = rows[a]
        lb, ib = rows[b]
        seg = float(np.linalg.norm(co[b] - co[a]))
        if near[k] < on_ref_eps and near[(k + 1) % n] < on_ref_eps:
            ua, ub = arc[k], arc[(k + 1) % n]
            if ub < ua - per / 2:  # the edge crosses the reference loop's start
                ub += per
            m = (ua + ub) / 2
            wraps = math.floor(m / per)
            ck = int((m - wraps * per) // chunk)
            base = wraps * per + ck * chunk
            rect = "wall%d" % ck
            ua, ub = ua - base, ub - base
        else:
            ck = int(bite_arc // chunk)
            rect = _bite_rect(plan.key, ck)
            ua, ub = bite_arc - ck * chunk, bite_arc + seg - ck * chunk
            bite_arc += seg
        # every row by the layers (a crust row as the band beside it), so a wall shows whole layers, not the faces'
        # seams poking down it; through the cap (its outer face and a cut end across it) all fat, or its top
        # cap_fat_rows rows (the style's)
        kinds = [bands[-1][0]] + [b[0] for b in bands[::-1]] + [bands[0][0]]
        ups = [True] + [b[2] for b in bands[::-1]] + [False]
        labels = []
        cap_rows = cut.style.get("cap_fat_rows")
        for r, (kind, up) in enumerate(zip(kinds, ups)):
            fat = (in_cap and (cap_rows is None or r < cap_rows)) or kind == "fat"
            labels.append((TOP_FAT if fat else TOP_LEAN) if up else (BOTTOM_FAT if fat else BOTTOM_LEAN))
        floor_a, floor_b = la[-1], lb[-1]
        for r in range(len(labels)):
            q = (ia[r], ia[r + 1], ib[r + 1], ib[r])  # outward: a counter-clockwise loop's outside is on its right
            zs = (la[r] - floor_a, la[r + 1] - floor_a, lb[r + 1] - floor_b, lb[r] - floor_b)
            us = (ua + pad, ua + pad, ub + pad, ub + pad)
            uvs = [atlas.uv(rect, u, z + cut.relief) for u, z in zip(us, zs)]
            fat = labels[r] in (TOP_FAT, BOTTOM_FAT)
            md.face(q, labels[r], uvs, {FATNESS: (1.0 if fat else 0.0,) * 4})


def sear_data(cut, plan, atlas, lo, side_up):
    """A side's sear overlay: the stage's coarse surface at the face's height, moved off it along its normals."""
    s = plan.sear
    co = s.co
    top, bot, _ = plan.lift(co)
    z = top if side_up else bot
    md = _MeshData()
    idx = [md.vert((co[i, 0] - plan.shift, co[i, 1], z[i])) for i in range(len(co))]
    rect = "sear_top" if side_up else "sear_bottom"
    for t in s.tris:
        tt = t if side_up else t[::-1]
        md.face([idx[v] for v in tt], 0, [atlas.uv(rect, co[v, 0] - lo[0], co[v, 1] - lo[1]) for v in tt])
    return md


def to_object(name, md, label=None, offset=0.0):
    """A Blender object from the faces of `md` with `label` (all when None), its normals the smooth normals of the
    whole of `md` (so the partition's meshes shade as one surface); `offset` moves it along those normals."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in md.pos]
    bm.verts.ensure_lookup_table()
    full_faces = []
    for idx, _, _, _ in md.faces:
        try:
            full_faces.append(bm.faces.new([vs[i] for i in idx]))
        except ValueError:
            full_faces.append(None)
    bm.normal_update()
    normals = np.array([tuple(v.normal) for v in vs])
    bm.free()
    keep = [k for k, f in enumerate(md.faces) if label is None or f[1] == label]
    used = sorted({i for k in keep for i in md.faces[k][0]})
    remap = {i: j for j, i in enumerate(used)}
    pos = np.array([md.pos[i] for i in used]) + normals[used] * offset
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(len(used))
    mesh.vertices.foreach_set("co", pos.ravel())
    loops = [remap[i] for k in keep for i in md.faces[k][0]]
    sizes = [len(md.faces[k][0]) for k in keep]
    mesh.loops.add(len(loops))
    mesh.loops.foreach_set("vertex_index", loops)
    mesh.polygons.add(len(keep))
    mesh.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(sizes)[:-1]]).astype(np.int32))
    mesh.polygons.foreach_set("loop_total", sizes)
    uv = mesh.uv_layers.new(name="UVMap")
    uv.data.foreach_set("uv", np.array([c for k in keep for c in md.faces[k][2]]).ravel())
    names = sorted({a for k in keep for a in md.faces[k][3]})
    for a in names:
        layer = mesh.attributes.new(a, "FLOAT", "CORNER")
        layer.data.foreach_set("value", [x for k, sz in zip(keep, sizes) for x in md.faces[k][3].get(a, (0.0,) * sz)])
    mesh.update()
    mesh.validate()
    mesh.polygons.foreach_set("use_smooth", [True] * len(keep))
    mesh.normals_split_custom_set_from_vertices([tuple(n) for n in normals[used]])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------- the item

def meshes(ctx, mesh_prefix, cut_kind, cls, piece, seed, bitten, sear=True):
    """A piece's meshes by bites left: {left: [(obj, role, side or None)]}, each dressed. mesh_prefix: the meshes'
    upload names' prefix (an item sharing another's meshes passes that item's). bitten: whether the bitten stages are
    planned (a strip sharing its meshes with its held piece plans them too, so both lay the same atlas UVs). sear: the
    sear overlays (a raw plate's pieces have none, as FoodRecipes lays them with sear off)."""
    v = values(ctx)
    models = v["Models"]
    cut = Cut(models, cut_kind, cls, seed)
    bites = v["Eat"]["Bites"]["Default"]
    share = None
    if piece == PIECE_BITE:
        share = ctx.item["variant"]["share"]  # the dump's: one of three fixed lengths, never stretched at run time
        gs = v["GrillStrip"]
        assert gs["MinPiece"] <= share <= gs["BiteMax"], "%s: a bite's share %r outside Kit.Food.Grill.Strip's" % (
            ctx.id, share)
    box = None
    if piece == PIECE_BITE:
        b = ctx.item["stages"][0]["box"]  # the parts bite's (Roblox axes; plan x is Roblox x, plan y is -z)
        box = ((b["min"][0], -b["max"][2]), (b["max"][0], -b["min"][2]))
    plans = plan_piece(cut, piece, bites, bitten, share, box)
    rects, lo, chunk = _surface_rects(plans)
    atlas = Atlas(rects)
    ref = plans[bites].loop2d
    side_down, side_up = models[SIDE_DOWN_KEY], models[SIDE_UP_KEY]
    sv = models["Sear"]
    sear_off = sv["T"] * (sv["Proud"] + 0.5)
    if box is not None:
        # seated on the parts bite's floor: its lowest surface (the down side's sear, when drawn) on the box's min y
        full = plans[bites]
        _, bot, _ = full.lift(np.concatenate([full.top.co, full.bottom.co]))
        dz = b["min"][1] - (float(bot.min()) - (sear_off if sear else 0.0))
        for p in plans.values():
            p.dz = dz
    look = dict(cut.style.get("look") or {})
    if piece == PIECE_STRIP:
        look.update(cut.style.get("strip_look") or {})
    polys = plans[bites].polys
    fat_polys = {up: [q for t in (face, "both", "cap") for q in polys.get(t, [])]
                 for up, face in ((True, "top"), (False, "bottom"))}
    looks = _meat_look.Looks(models, cut, cls, seed, ref, look, fat_polys)
    out = {}
    for left, p in plans.items():
        prefix = mesh_prefix + ("" if left == bites else "Bitten%d" % (bites - left))
        md = build_stage(cut, p, atlas, lo, chunk, ref)
        row = []
        for label, lname in enumerate(LABELS):
            if not any(f[1] == label for f in md.faces):
                continue  # a piece with no fat on a side (a short bite between seams)
            obj = to_object(prefix + lname, md, label)
            looks.dress(obj, lname)
            side = side_up if lname.startswith("Top") else side_down
            row.append((obj, ROLE_FAT if lname.endswith("Fat") else ROLE_TONE, side))
        for up, sname in ((True, SEAR_NAMES[0]), (False, SEAR_NAMES[1])):
            if sear:
                obj = to_object(prefix + sname, sear_data(cut, p, atlas, lo, up), None, sear_off)
                looks.dress(obj, sname)
                row.append((obj, ROLE_SEAR, side_up if up else side_down))
        out[left] = row
    return out, bites


# one roughness over each mesh (a shared swatch): its look's
ROUGHNESS = {ROLE_TONE: _meat_look.LEAN_ROUGHNESS, ROLE_FAT: _meat_look.FAT_ROUGHNESS,
             ROLE_SEAR: _meat_look.SEAR_ROUGHNESS}


def tag(ctx, row, stages, model=None):
    """Tags a stage's meshes for the pipeline."""
    out = []
    for obj, role, side in row:
        maps = ["color"] if role == ROLE_SEAR else ["color", "normal"]
        kw = {} if side is None else {"side": side}
        out.append(ctx.tag(obj, role, stages=stages, maps=maps, model=model, uniform={"roughness": ROUGHNESS[role]},
                           **kw))
    return out


def piece_name(strip, length):
    """A held bite's upload prefix from its strip module and length: MeatThickBeef, "short" -> PieceThickBeefShort."""
    return "Piece" + strip.NAME[len("Meat"):] + length.capitalize()


def held(ctx, name, strip, length):
    """A held bite of the strip module `strip`'s cut (the dump's piece_<cut>_<length>: its variant names the cut, class
    and share), a stage HELD_STAGE per bite left, in the strip's draw."""
    variant = ctx.item["variant"]
    assert variant["length"] == length, "%s: the dump's length %r, the module's %r" % (
        ctx.id, variant["length"], length)
    return build(ctx, name, variant["cut"], variant["class"], PIECE_BITE, strip.SEED, held=True, bitten=True)


def build(ctx, mesh_prefix, cut_kind, cls, piece, seed, held, bitten):
    """A strip (held False: its one stage STRIP_STAGE) or a held piece (a stage HELD_STAGE per bite left)."""
    by_left, bites = meshes(ctx, mesh_prefix, cut_kind, cls, piece, seed, bitten)
    out = []
    for left, row in by_left.items():
        if held:
            out += tag(ctx, row, [HELD_STAGE % left])
        elif left == bites:
            out += tag(ctx, row, [STRIP_STAGE])
        else:
            for obj, _, _ in row:  # planned for the shared atlas only
                bpy.data.objects.remove(obj)
    return out


def trace(cut, name):
    """The juice a raw strip leaves on its plate where it lay (an alpha overlay just off the plate, in the strip's
    frame): inside the strip's outline, drawn in toward its middle by up to JUICE_INSET of the width at the long
    sides (the meat's edge sits a little proud). Its UVs are its plan box in 0..1 (its own texture set)."""
    a = np.asarray(cut.outline(laid=True))
    t = np.linspace(0, 2 * math.pi, len(a), endpoint=False)
    k = JUICE_INSET_WAVES / (2 * math.pi)  # round a circle in the noise, so the inset closes on itself
    share = JUICE_INSET[0] + (JUICE_INSET[1] - JUICE_INSET[0]) * cut.noise(np.cos(t) * k, np.sin(t) * k, 3.1)
    # drawn in toward the middle (the strip's outline is star-shaped about it), so the trace never crosses itself
    centre = (a.min(axis=0) + a.max(axis=0)) / 2
    half_w = np.abs(a[:, 1] - centre[1]).max()
    pulled = centre + (a - centre) * (1 - share * cut.W / half_w)[:, None]
    step = WALL_STEP_SHARE * cut.W
    loop = _field.ccw(_field.resample(_field.chaikin(pulled, CORNER_PASSES), step))
    co = np.concatenate([np.asarray(loop), _fill_points(loop, SURFACE_GRID_SHARE * cut.W, step)])
    pts, tris, orig = _cdt(co, [list(range(len(loop)))])
    lo, hi = np.min(loop, axis=0), np.max(loop, axis=0)
    md = _MeshData()
    idx = [md.vert((x, y, JUICE_LIFT)) for x, y in pts]
    for tr, o in zip(tris, orig):
        if 0 not in o:
            continue
        if _field.area(pts[list(tr)]) < 0:
            tr = tr[::-1]
        md.face([idx[v] for v in tr], 0, [tuple((pts[v] - lo) / (hi - lo)) for v in tr])
    return to_object(name, md), loop, lo, hi


def plate(ctx, strip, stone_name):
    """A raw meat plate (FoodDishes.meatPlate): the stone slab, and the strip item `strip`'s meshes (its module: the
    same uploads, no sear, as FoodRecipes lays a plate's pieces) shown at each Piece<i> pivot in the stages that still
    have that piece (the dump's n<k>); in the stages after a piece has gone, the juice trace it left at its pivot
    (`trace`), so the emptied plate (n0) is a used one."""
    from lib import frames
    from lib.table_ctx import MAP_COLOR, MAP_ROUGHNESS

    from . import _stone

    first = ctx.stages[0]
    slab = [ctx.piece(n, first) for n in ("Slab", "Inset")] + ctx.find("LipLong", first) + ctx.find("LipShort", first)
    stone = _stone.stone_plate(ctx, stone_name, slab)
    out = [ctx.tag(stone, ROLE_SOLID, maps=_stone.MAPS, uniform={MAP_ROUGHNESS: _stone.ROUGHNESS}, own_maps=True)]
    v = ctx.values
    variant = ctx.item["variant"]
    cls = variant.get("class") or v["Models"]["Cuts"][variant["cut"]]["Class"]
    by_left, bites = meshes(ctx, strip.NAME, variant["cut"], cls, strip.PIECE, strip.SEED, strip.BITTEN, sear=False)
    for left, row in by_left.items():
        if left != bites:
            for obj, _, _ in row:  # planned for the strip's atlas only
                bpy.data.objects.remove(obj)
    base = tag(ctx, by_left[bites], [])
    trace_obj, loop, lo, hi = trace(Cut(v["Models"], variant["cut"], cls, strip.SEED), ctx.mesh_name(TRACE_NAME))
    trace_obj.data.materials.append(_meat_look.juice(trace_obj.name, _meat_look.juice_mask(
        loop, lo, hi, _field.rgb(v["Models"]["Lean"][cls]), strip.SEED), lo, hi))
    trace_base = ctx.tag(trace_obj, ROLE_SOLID, stages=[], maps=[MAP_COLOR], alpha=True, own_maps=True,
                         uniform={MAP_ROUGHNESS: _meat_look.JUICE_ROUGHNESS})
    for path, cf in sorted(ctx.models().items()):
        shown = [s["name"] for s in ctx.item["stages"] if any(p["path"] and p["path"][0] == path for p in s["pieces"])]
        for obj in base:
            ctx.copy(obj, frames.cf_matrix(cf), stages=shown, model=path)
        gone = [s for s in ctx.stages if s not in shown]
        if gone:
            ctx.copy(trace_base, frames.cf_matrix(cf), stages=gone)
    return out + base + [trace_base]
