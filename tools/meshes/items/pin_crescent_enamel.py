"""CRESCENT ENAMEL (PIN slot; "an ivory enamel crescent, its outline in brass, two brass stars in its hollow").

One mesh, two materials: the brass is metal and the ivory enamel is not, and the brass is polished on its rim and
satin on its back and sides, so it asks for colour, metalness and roughness maps (1 FBX + 3 PNG).

A cloisonne cell: a brass lune whose outline rises into a polished, round-topped wall of even width all round (solid
brass at the tips), with the ivory enamel filling the cell as a low cabochon whose edge meets the wall a little below
its crown; two faceted brass stars float in the hollow as in the parts version. The colour map carries the enamel's
depth (a faint warm shade at the wall's meniscus, a lighter crown, a fired mottle) and the brass's patina where the
wall meets the enamel.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

import bmesh

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

from . import _pin_kit as K

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crescent and stars", (-0.005, 0.0, -0.05), 0.15, 0, 0),
    ("crescent, raking", (-0.03, 0.02, -0.05), 0.09, 35, 35),
    ("stars", (0.02, 0.01, -0.05), 0.06, 25, 30),
    ("tip, raking", (-0.012, 0.055, -0.05), 0.045, -30, 40),
)

ITEM_ID = "pin_crescent_enamel"
MESH_NAME = "CrescentEnamelPin"
FINISH_ENAMEL, FINISH_BRASS = "Enamel", "Brass"
PIECE_ENAMEL, PIECE_OUTLINE, PIECE_STAR = "Crescent", "Outline", "Star"
SLOT_ENAMEL, SLOT_BRASS = 0, 1

LENGTH_STEPS = 96
RIM = 0.0050  # the brass wall's width all round the cell
# the wall's cross-section from its outside edge: (distance in, depth below the wall's crown), item units
RIM_PROFILE = ((0.0004, 0.0013), (0.0010, 0.0005), (0.0018, 0.00012), (0.0025, 0.0), (0.0032, 0.00012),
               (0.0040, 0.0005), (0.0046, 0.0013))
FLOOR_DEPTH = 0.0060  # the cell's floor, under the enamel, below the wall's crown
TUCK = 0.0004  # the enamel's edge runs this far under the wall's inner slope
ENAMEL_EDGE_DROP = 0.0011  # the enamel's edge sits this far below the wall's crown
ENAMEL_CROWN = 0.0002  # and its crown this far above it
STAR_INNER_RATIO = 0.44
STAR_WALL = 0.0025
STAR_RISE = 0.0040
BEVEL = 0.0003  # star edge softening (item units)


class _Dims:
    def __init__(self, ctx):
        self.enamel_blocks, self.outline_blocks = K.piece(ctx, PIECE_ENAMEL), K.piece(ctx, PIECE_OUTLINE)
        e, o = self.enamel_blocks[0], self.outline_blocks[0]
        self.back = -o["cf"]["pos"][2] - o["size"][2] / 2  # the brass's back
        self.crown = -e["cf"]["pos"][2] + e["size"][2] / 2  # the enamel blocks' top: the wall's crown
        self.stars = K.piece(ctx, PIECE_STAR)


def _wall_cols(w):
    """Across fractions for one row of the brass lune: the wall profile's points from each edge (compressed smoothly
    where the lune narrows, so the count stays fixed), and three across the floor."""
    left = [0.0] + [0.5 * math.tanh(2 * e / w) for e, _ in RIM_PROFILE] + [0.5 * math.tanh(2 * RIM / w)]
    mid = [left[-1] + (0.5 - left[-1]) * k / 2 for k in (1,)]
    return left + mid + [0.5] + [1 - t for t in reversed(mid)] + [1 - t for t in reversed(left)]


def _brass(ctx, d):
    R, inner_near, half = K.lune_fit(d.outline_blocks)
    h = d.crown - d.back
    depth = dict(RIM_PROFILE)

    def section(t, w):
        e = min(t, 1 - t) * w
        if e <= 0.0:
            return 0.0
        if e >= RIM:
            return h - FLOOR_DEPTH
        # the wall's crown height less its profile's depth at e (linear between the profile's points)
        pts = [(0.0, 0.0025)] + list(RIM_PROFILE) + [(RIM, 0.0025)]
        for (e0, d0), (e1, d1) in zip(pts, pts[1:]):
            if e0 <= e <= e1:
                return h - (d0 + (d1 - d0) * (e - e0) / (e1 - e0))
        return h - FLOOR_DEPTH

    bm = bmesh.new()
    K.lune_bm(bm, R, inner_near, half, d.back, section, length_steps=LENGTH_STEPS, cols=_wall_cols)
    return K.to_studs_object("Brass", bm, ctx.unit), (R, inner_near, half)


def _enamel(ctx, d, fit):
    R, inner_near, half = fit
    base = d.crown - FLOOR_DEPTH
    edge = d.crown - ENAMEL_EDGE_DROP - base
    top = d.crown + ENAMEL_CROWN - base

    def section(t, w):
        if t <= 0.0 or t >= 1.0:
            return 0.0
        return edge + (top - edge) * math.sqrt(4 * t * (1 - t))

    bm = bmesh.new()
    K.lune_bm(bm, R, inner_near, half, base, section, length_steps=LENGTH_STEPS, width_steps=12, grow=-(RIM - TUCK))
    return K.to_studs_object("Enamel", bm, ctx.unit)


def _stars(ctx, d):
    bm = bmesh.new()
    for st in d.stars:
        pos = st["cf"]["pos"]
        outer = st["size"][0] / 2
        back = -pos[2] - (STAR_WALL + STAR_RISE) / 2
        K.star_bm(bm, (-pos[0], pos[1]), outer, STAR_INNER_RATIO, back, back + STAR_WALL, back + STAR_WALL + STAR_RISE)
    obj = K.to_studs_object("Stars", bm, ctx.unit)
    geometry.bevel(obj, ctx.studs(BEVEL), segments=2)
    return obj


def _mask(d, fit):
    R, inner_near, half = fit
    tx, ty = R * math.cos(half), R * math.sin(half)
    m = (tx * tx + ty * ty - inner_near * inner_near) / (2 * (inner_near - tx))
    r_in = inner_near + m

    def edge_dist(p):
        """Distance in from the lune's outline: the nearer of its outer and inner arcs."""
        return min(R - math.hypot(p.x, p.y), math.hypot(p.x + m, p.y) - r_in)

    def fn(co, centre, normal, slot):
        if slot == SLOT_ENAMEL:
            e = edge_dist(co) - (RIM - TUCK)
            deep = 1.0 - K.smoothstep(0.0, 0.006, e)  # a warm shade toward the wall
            return 0.0, 0.0, deep
        if centre.x < -0.002:
            return 1.0, 0.0, 0.0  # the stars: polished facets
        if normal.z < -0.5:
            return 0.0, 0.0, 1.0  # the back: satin
        e = edge_dist(centre)
        if normal.z < 0.35:
            return 0.4, 0.0, 0.6  # the outer walls
        if e > RIM * 0.62 and centre.z < d.crown - 0.0004:
            return 0.6, 0.55, 0.0  # the wall's inner slope, down to the enamel: patina
        return 1.0, 0.0, 0.0  # the wall's crown
    return fn


def build(ctx):
    d = _Dims(ctx)
    brass, fit = _brass(ctx, d)
    enamel = _enamel(ctx, d, fit)
    stars = _stars(ctx, d)
    enamel_mat, _ = K.enamel_finish(ctx, FINISH_ENAMEL, "CrescentEnamelIvory", depth=0.10, edge_glow=0.02,
                                    mottle=0.025, gloss=0.07, cavity_dark=0.85, polish_bright=1.0)
    brass_mat, _ = K.metal_finish(ctx, FINISH_BRASS, "CrescentEnamelBrass", polish_rough=0.10, brushed_rough=0.36,
                                  cavity_dark=0.6, polish_bright=1.07, mottle=0.05, brush_axis=(1.0, 1.0, 0.02),
                                  brush_scale=3000.0)
    enamel.data.materials.append(enamel_mat)
    for o in (brass, stars):
        o.data.materials.append(brass_mat)
    parts = [enamel, brass, stars]
    for o in parts:
        o.matrix_world = K.PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, parts)
    K.clean_mesh(mesh)
    geometry.smooth(mesh)
    K.sharpen(mesh, 50)
    K.write_mask(mesh, _mask(d, fit), ctx.unit)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS))]
