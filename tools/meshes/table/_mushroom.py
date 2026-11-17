"""The king oyster mushroom slice (FoodSides.mushroom: cut lengthwise, the cap end at +x, scored on top) as a sheet
(table/_held.py), shared by the mushroom plate's Piece1..Piece6 and the held slice (mushroom_slice).

The slice is the parts version's Flesh and Cap: Kit.Food.Models.Mushroom L, W, T, CapL, CapW, CapT, read from the dump's
pieces. Its outline is a real lengthwise section: the stem a little narrower at its base, the cap's rim flaring past the
stem and curling under, the cap's crown a low dome. The top is scored in a diamond cross-hatch at ScoreYaw degrees
(today's crossed score marks), the cut faces cream and fibrous along the stem, the outer skin a beige rim, the cap's
skin a brown band over pale gill flesh. A bite takes the stem end (-x) first, so the cap still reads.

    outline(ctx, stage, variant)                plan outline (Blender x, y), slice frame
    slice_object(ctx, name, stage, variant, share, px)   -> object at the slice frame (the dump's mushroom_slice frame:
                                                the Flesh's bottom at y 0, the slice's pivot at the origin)
    damp_object(ctx, name, stage, px)           a damp mark the slice leaves on the stone (alpha), slice frame
    frame_of(ctx, stage, path)                  (flesh, cap) pieces of a stage, at a nested model's path
"""
import math

import numpy as np

from lib import frames

from . import _bite, _held

FLESH, CAP, SCORE = "Flesh", "Cap", "Score"
SKIN_RGB_SHIFT = (-22, -28, -36)  # the stem's outer skin over the flesh colour (0-255): a beige rim
GILL_RGB_SHIFT = (-34, -36, -38)  # the gill flesh under the cap's rim
BASE_NARROW = 0.84  # the stem's half-width at its base over its full half-width
NECK = 0.94  # the stem's half-width just under the cap
RIM_CURL = 0.012  # studs the cap's rim curls back over the stem
EDGE_ROUND = 0.006  # studs, the rounding of the slice's edges
EDGE_MIN = 0.4  # the thickness at the very edge, a share of the full
SKIN_W = 0.0035  # studs, the outer skin band
CAP_SKIN_W = 0.014  # studs, the cap's brown band at its crown
SCORE_SPACING = 0.03  # studs between score lines
SCORE_W = 0.0011  # studs, a score line's half-width
SCORE_MARGIN = 0.007  # studs the scoring stops short of the edge
RELIEF = 0.0012  # studs, the normal map's relief
ROUGHNESS = 0.42  # moist cut flesh
SPACING = 0.011  # studs, the sheet's interior point spacing
EDGE_STEP = 0.0045  # studs, the outline's point spacing
WOBBLE = 0.035  # the outline's wobble, a share of the half-width
STEM_FIBRE = (34.0, 420.0)  # per stud along and across: the stem's fibres run lengthwise
INSIDE = ((236, 228, 212), (212, 201, 182))  # a bite's torn flesh (0-255): a dump-free choice, the raw flesh's range


def frame_of(ctx, stage, path=()):
    return ctx.piece(FLESH, stage, list(path)), ctx.piece(CAP, stage, list(path))


def dims(ctx, stage, path=()):
    """Slice-frame sizes from the dump (the Flesh and Cap boxes, relative to the slice's pivot)."""
    flesh, cap = frame_of(ctx, stage, path)
    pivot = ctx.models()["/".join(path)]["pos"] if path else (0.0, 0.0, 0.0)
    fx = flesh["cf"]["pos"][0] - pivot[0]
    cx = cap["cf"]["pos"][0] - pivot[0]
    score = ctx.values["Models"]["Mushroom"]
    return {
        "x0": fx - flesh["size"][0] / 2, "neck": fx + flesh["size"][0] / 2, "x1": cx + cap["size"][0] / 2,
        "hw": flesh["size"][2] / 2, "cap_hw": cap["size"][2] / 2, "t": flesh["size"][1], "cap_t": cap["size"][1],
        "score_yaw": math.radians(score["ScoreYaw"]),
    }


def outline(ctx, stage, variant, path=()):
    d = dims(ctx, stage, path)
    noise = _held.Noise(17 + variant)
    x0, neck, x1, hw, chw = d["x0"], d["neck"], d["x1"], d["hw"], d["cap_hw"]
    rim = neck - RIM_CURL
    half = []
    n_base = 10
    for i in range(n_base + 1):  # the base end: a rounded stub
        a = math.pi / 2 * i / n_base
        half.append((x0 + hw * BASE_NARROW * 0.35 * (1 - math.cos(a)), hw * BASE_NARROW * math.sin(a)))
    n_stem = 24
    for i in range(1, n_stem + 1):
        s = i / n_stem
        x = x0 + hw * BASE_NARROW * 0.35 + (rim - x0 - hw * BASE_NARROW * 0.35) * s
        w = hw * (BASE_NARROW + (1 - BASE_NARROW) * math.sin(math.pi * min(s * 1.4, 1) / 2))
        w *= 1 - (1 - NECK) * max(s - 0.75, 0) / 0.25
        half.append((x, w))
    half.append((rim + RIM_CURL * 0.2, chw * 0.97))  # the rim's lip, curled back over the stem
    n_cap = 18
    for i in range(n_cap + 1):  # the crown: a low dome to the tip
        a = math.pi / 2 * i / n_cap
        half.append((neck + (x1 - neck) * math.sin(a), chw * math.cos(a) ** 0.8))
    top = [(x, y * (1 + WOBBLE * float(noise.signed(x * 40, 3.3)))) for x, y in half]
    bottom = [(x, -y * (1 + WOBBLE * float(noise.signed(x * 40, 7.7)))) for x, y in half[::-1]]
    loop = top[:-1] + bottom[:-1]
    return np.array(loop)


def _paint(ctx, d, sh_outline, variant):
    flesh_rgb = _held.srgb(_rgb(ctx, FLESH))
    cap_rgb = _held.srgb(_rgb(ctx, CAP))
    score_rgb = _held.srgb(_rgb(ctx, SCORE))
    skin = flesh_rgb + np.asarray(SKIN_RGB_SHIFT) / 255.0
    gill = flesh_rgb + np.asarray(GILL_RGB_SHIFT) / 255.0
    noise = _held.Noise(41 + variant)
    edge = _held.EdgeField(sh_outline)
    neck, x1 = d["neck"], d["x1"]
    cos_y, sin_y = math.cos(d["score_yaw"]), math.sin(d["score_yaw"])

    def fn(x, y, side):
        e = edge(x, y)
        fib = noise.fbm(x * STEM_FIBRE[0], y * STEM_FIBRE[1], 4)
        speck = noise(x * 900, y * 900)
        rgb = flesh_rgb[None, :] * (0.95 + 0.09 * fib[:, None]) - 0.03 * (speck[:, None] > 0.82)
        h = 0.5 + 0.18 * (fib - 0.5)
        cap = _held.smooth01(neck - RIM_CURL, neck + 0.004, x)
        # the gills: fine lines fanning from the rim, under the cap's flare
        gill_zone = cap * _held.smooth01(d["hw"] * 0.7, d["hw"] * 0.95, np.abs(y)) * (1 - _held.smooth01(
            neck + 0.01, neck + 0.03, x))
        lines = 0.5 + 0.5 * np.sin(np.arctan2(y, x - neck + 0.02) * 90 + 3 * noise(x * 60, y * 60))
        rgb = _held.mix(rgb, gill * (0.92 + 0.12 * lines[:, None]), gill_zone * 0.85)
        # the skins: beige round the stem, brown over the cap's crown
        skin_t = 1 - _held.smooth01(SKIN_W * 0.3, SKIN_W, e)
        rgb = _held.mix(rgb, skin * (0.95 + 0.1 * fib[:, None]), skin_t * (1 - cap))
        crown = cap * (1 - _held.smooth01(CAP_SKIN_W * 0.4, CAP_SKIN_W, e))
        crown = np.maximum(crown, cap * _held.smooth01(x1 - 0.03, x1 - 0.008, x))
        brown = cap_rgb * (0.85 + 0.3 * noise.fbm(x * 300, y * 300, 3))[:, None]
        rgb = _held.mix(rgb, brown, np.clip(crown, 0, 1))
        h = h - 0.25 * skin_t * (1 - cap) + 0.15 * crown
        if side == _held.TOP:
            # the scoring: two sets of parallel cuts crossing in diamonds, stopping short of the edge and the cap
            g = np.zeros_like(x)
            for u in (x * cos_y + y * sin_y, x * cos_y - y * sin_y):
                f = (u / SCORE_SPACING) % 1.0
                dist = np.minimum(f, 1 - f) * SCORE_SPACING
                g = np.maximum(g, np.exp(-(dist / SCORE_W) ** 2))
            g *= _held.smooth01(SCORE_MARGIN * 0.6, SCORE_MARGIN, e) * (1 - _held.smooth01(neck - 0.03, neck - 0.012,
                                                                                          x))
            rgb = _held.mix(rgb, score_rgb * 0.92, g * 0.85)
            h = h - 0.45 * g
        return rgb, h

    return fn


def _rgb(ctx, part):
    """A slice part's dumped colour (0-255), from the first stage that has it."""
    for s in ctx.stages:
        found = ctx.find(part, s)
        if found:
            return found[0]["resolved"]["rgb"]
    raise KeyError(part)


def slice_object(ctx, name, stage, variant=0, share=0.0, px=1024, path=(), bite_seed=5):
    """The slice in its own frame (pivot at the origin, bottom at y 0), bitten by `share` from its stem end."""
    d = dims(ctx, stage, path)
    loop = outline(ctx, stage, variant, path)
    bites = [_bite.solve(loop, share, bite_seed, across=0.1, end=-1)] if share > 0 else []
    sh = _held.Sheet(loop, bites, SPACING, edge_step=EDGE_STEP, seed=variant)
    neck = d["neck"]

    def thick(x, y, e):
        full = d["t"] + (d["cap_t"] - d["t"]) * _held.smooth01(neck - RIM_CURL, neck, x)
        return full * (EDGE_MIN + (1 - EDGE_MIN) * np.sqrt(np.clip(e / EDGE_ROUND, 0, 1)))

    def mid(x, y):
        full = d["t"] + (d["cap_t"] - d["t"]) * _held.smooth01(neck - RIM_CURL, neck, x)
        return full / 2

    full_box = (tuple(loop.min(axis=0)), tuple(loop.max(axis=0)))
    me = _held.sheet_mesh(name, sh, mid, thick, box=full_box)
    skin = _held.paint_material(name + "Skin", _paint(ctx, d, sh.outline, variant), full_box, px, RELIEF, ROUGHNESS)
    cut = _held.flat_material(name + "Inside", INSIDE[0], INSIDE[1], 160.0, ROUGHNESS, RELIEF * 0.5)
    return _held.to_object(me, [skin, cut])


DAMP_GROW = 0.004  # studs the damp mark spreads past the slice
DAMP_T = 0.0006  # studs, the film's thickness
DAMP_DARK = 0.8  # the wet stone's brightness over the dry
DAMP_ALPHA = 0.5  # the mark's opacity at its middle


def damp_object(ctx, name, stage, stone_rgb, px=256, path=()):
    """The damp print a raw slice leaves on the stone when it is lifted: darker wet stone in the slice's shape, fading
    at its edge (the colour map's alpha), a hair above the stone."""
    loop = outline(ctx, stage, 0, path)
    c = loop.mean(axis=0)
    grown = c + (loop - c) * (1 + DAMP_GROW / max(np.abs(loop - c).max(), 1e-6))
    sh = _held.Sheet(grown, (), SPACING * 2)
    noise = _held.Noise(77)
    edge = _held.EdgeField(sh.outline)
    wet = _held.srgb(stone_rgb) * DAMP_DARK

    def fn(x, y, side):
        e = edge(x, y)
        a = DAMP_ALPHA * _held.smooth01(0.0, 0.012, e) * (0.7 + 0.3 * noise.fbm(x * 60, y * 60, 3))
        rgb = np.repeat(wet[None, :], len(x), axis=0) * (0.95 + 0.1 * noise(x * 200, y * 200))[:, None]
        return rgb, np.zeros_like(x), a

    box = (tuple(sh.lo), tuple(sh.hi))
    me = _held.sheet_mesh(name, sh, lambda x, y: np.full_like(x, DAMP_T / 2), lambda x, y, e: np.full_like(x, DAMP_T),
                          box=box)
    mat = _held.paint_material(name + "Wet", fn, box, px, 0.0, 0.2, alpha=True)
    return _held.to_object(me, [mat, mat])


def place(obj, offset):
    """Moves an object built in the slice frame by a Roblox offset (studs)."""
    import mathutils
    obj.matrix_world = mathutils.Matrix.Translation(frames.to_blender(offset)) @ obj.matrix_world
    return obj
