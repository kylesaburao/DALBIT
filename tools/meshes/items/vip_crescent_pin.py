"""VIP CRESCENT PIN (PIN slot, VIP set; "gold crescent on black enamel"): a lapel pin facing the wearer's front (-Z).
A domed black glass enamel set in a gold cup: a closed gold back, a straight outer wall, a flat polished top band with
a row of milgrain beads and a bright-cut inner chamfer down to the enamel; on the enamel a raised gold lune cut to a
crisp ridge, and a faceted gold star in its hollow.

One mesh, two materials: the gold is metal and the enamel is not, and the gold is mirror-polished on its front and
spun (turned in fine rings) on its back, so it asks for colour, metalness and roughness maps (1 FBX + 3 PNG). The
colour map carries the enamel's depth (deep at the middle, lifting at the bezel's meniscus, a faint fired mottle) and
the gold's patina where the bezel meets the enamel.

Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs. Modelled in a
pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's x is -a.
"""
import math

import bmesh
import mathutils

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

from . import _pin_kit as K

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("front", (0.0, 0.0, -0.052), 0.14, 0, 0),
    ("bezel and milgrain, raking", (-0.035, 0.035, -0.054), 0.06, 35, 35),
    ("lune and star", (-0.005, 0.0, -0.056), 0.08, 25, 25),
    ("back", (0.0, 0.0, -0.045), 0.14, 180, 10),
)

ITEM_ID = "vip_crescent_pin"
MESH_NAME = "CrescentPin"
FINISH_ENAMEL = "Lacquer"
FINISH_GOLD = "Gold"
PIECE_DISC, PIECE_RIM, PIECE_CRESCENT, PIECE_STAR = "Disc", "Rim", "Crescent", "Star"
SLOT_ENAMEL, SLOT_GOLD = 0, 1

SEGMENTS = 72  # round parts
DOME_STEPS = 8
ENAMEL_DOME_RISE = 0.0018  # the enamel's centre stands this high above its edge (item units)
ENAMEL_SINK = 0.0022  # the enamel's edge sits this far below the bezel's top
BACK_ROUND = 0.0016  # the cup's back edge
TOP_BAND = 0.0034  # the bezel's flat polished top band, radial width
BRIGHT_CUT = 0.0030  # the inner chamfer's radial width
OUTER_ROUND = 0.0012  # the outer wall's rounded top edge
MILGRAIN = 84  # beads round the top band
BEAD_R = 0.00105
LUNE_WALL = 0.30  # the lune's straight wall, as a fraction of its height; above it, two facets to a ridge
STAR_INNER_RATIO = 0.42
STAR_WALL = 0.0012
STAR_RISE = 0.0034
BEVEL = 0.00025  # crisp edge softening (item units)
SPUN_SCALE = 5200.0  # studs^-1: the back's turned rings


class _Dims:
    def __init__(self, ctx):
        disc = K.piece(ctx, PIECE_DISC)[0]
        rims = K.piece(ctx, PIECE_RIM)
        self.enamel_r = disc["size"][1] / 2
        self.back = -disc["cf"]["pos"][2] - disc["size"][0] / 2
        ring = math.hypot(*rims[0]["cf"]["pos"][:2])
        self.ri, self.ro = ring - rims[0]["size"][0] / 2, ring + rims[0]["size"][0] / 2
        self.bezel_top = -rims[0]["cf"]["pos"][2] + rims[0]["size"][1] / 2
        self.enamel_edge = self.bezel_top - ENAMEL_SINK
        self.enamel_top = self.enamel_edge + ENAMEL_DOME_RISE
        self.cup_floor = self.back + 0.0016  # the enamel's underside inside the cup
        self.crescent = K.piece(ctx, PIECE_CRESCENT)
        self.star = K.piece(ctx, PIECE_STAR)[0]

    def enamel_c(self, r):
        t = min(r / self.ri, 1.0)
        return self.enamel_edge + ENAMEL_DOME_RISE * (1 - t * t)


def _enamel(ctx, d):
    prof = [(0.0, d.cup_floor), (d.ri + 0.0004, d.cup_floor), (d.ri + 0.0004, d.enamel_edge)]
    for i in range(1, DOME_STEPS + 1):
        r = d.ri * (1 - i / DOME_STEPS)
        prof.append((r, d.enamel_c(r)))
    s = ctx.studs
    return geometry.lathe("Enamel", [(s(r), s(c)) for r, c in prof], segments=SEGMENTS)


def _cup(ctx, d):
    """The gold cup: closed back, outer wall, flat top band, bright-cut chamfer into the enamel; a closed profile."""
    top, ro = d.bezel_top, d.ro
    prof = [(0.0, d.back)]
    for i in range(4):  # the back's rounded edge
        ang = math.pi / 2 * i / 3
        prof.append((ro - BACK_ROUND + BACK_ROUND * math.sin(ang), d.back + BACK_ROUND - BACK_ROUND * math.cos(ang)))
    for i in range(4):  # the outer wall's rounded top edge
        ang = math.pi / 2 * i / 3
        prof.append((ro - OUTER_ROUND + OUTER_ROUND * math.cos(ang), top - OUTER_ROUND + OUTER_ROUND * math.sin(ang)))
    band_in = ro - OUTER_ROUND - TOP_BAND
    prof += [(band_in, top), (band_in - BRIGHT_CUT, d.enamel_edge - 0.0002), (band_in - BRIGHT_CUT, d.cup_floor),
             (0.0, d.cup_floor)]
    s = ctx.studs
    return geometry.lathe("Cup", [(s(r), s(c)) for r, c in prof], segments=SEGMENTS, closed=True), band_in


def _milgrain(ctx, d, band_in):
    """A row of small domed beads round the middle of the top band."""
    bm = bmesh.new()
    ring = (band_in + d.ro - OUTER_ROUND) / 2
    for k in range(MILGRAIN):
        ang = 2 * math.pi * (k + 0.5) / MILGRAIN
        geom = bmesh.ops.create_uvsphere(bm, u_segments=6, v_segments=4, radius=BEAD_R)
        vs = geom["verts"]
        bmesh.ops.scale(bm, vec=(1.0, 1.0, 0.75), verts=vs)
        bmesh.ops.translate(bm, vec=(ring * math.cos(ang), ring * math.sin(ang), d.bezel_top), verts=vs)
    return K.to_studs_object("Milgrain", bm, ctx.unit)


def _lune(ctx, d):
    """The gold lune: a short straight wall, then two facets that meet at a crisp ridge along its middle."""
    R, inner_near, half = K.lune_fit(d.crescent)
    blk = d.crescent[0]
    top = -blk["cf"]["pos"][2] + blk["size"][2] / 2
    base = d.enamel_edge - 0.0003  # sunk into the enamel all along
    h = top - base

    def section(t, w):
        if t <= 0.0 or t >= 1.0:
            return 0.0
        return h * (LUNE_WALL + (1 - LUNE_WALL) * (1 - abs(2 * t - 1)))

    bm = bmesh.new()
    K.lune_bm(bm, R, inner_near, half, base, section, length_steps=72, width_steps=10)
    return K.to_studs_object("Lune", bm, ctx.unit)


def _star(ctx, d):
    pos = d.star["cf"]["pos"]
    outer = d.star["size"][0] / 2
    centre = (-pos[0], pos[1])
    base = d.enamel_c(math.hypot(*centre)) - 0.0006
    bm = bmesh.new()
    K.star_bm(bm, centre, outer, STAR_INNER_RATIO, base, base + 0.0006 + STAR_WALL, base + 0.0006 + STAR_WALL + STAR_RISE)
    return K.to_studs_object("Star", bm, ctx.unit)


def _mask(d, band_in):
    def fn(co, centre, normal, slot):
        r = math.hypot(co.x, co.y)
        rc = math.hypot(centre.x, centre.y)
        if slot == SLOT_ENAMEL:
            deep = 1.0 - K.smoothstep(0.0, d.ri, r) ** 2  # deep at the middle, lifting toward the bezel
            cav = 0.5 * K.smoothstep(d.ri - 0.003, d.ri, r)  # the meniscus shadow under the bright cut
            return 0.0, cav, deep
        if normal.z < -0.5 or centre.z < d.back + BACK_ROUND * 0.5:
            return 0.0, 0.0, 1.0  # the back: spun
        if rc > d.ro - OUTER_ROUND * 0.5 and normal.z < 0.3:
            return 0.3, 0.0, 0.6  # the outer wall: satin
        if band_in - BRIGHT_CUT - 1e-4 < rc < band_in and normal.z < 0.95:
            cav = 0.6 * K.smoothstep(d.enamel_edge + 0.0008, d.enamel_edge, co.z)  # patina where it meets the enamel
            return 1.0, cav, 0.0  # the bright cut
        return 1.0, 0.0, 0.0  # polished: top band, beads, lune, star
    return fn


def build(ctx):
    d = _Dims(ctx)
    enamel, (cup, band_in) = _enamel(ctx, d), _cup(ctx, d)
    beads, lune, star = _milgrain(ctx, d, band_in), _lune(ctx, d), _star(ctx, d)
    enamel_mat, _ = K.enamel_finish(ctx, FINISH_ENAMEL, "CrescentPinEnamel", depth=0.35, edge_glow=0.15, mottle=0.05,
                                    gloss=0.05, cavity_dark=0.5)
    gold, _ = K.metal_finish(ctx, FINISH_GOLD, "CrescentPinGold", polish_rough=0.08, brushed_rough=0.32,
                             cavity_dark=0.5, polish_bright=1.06, mottle=0.04,
                             lines=lambda t: K.radial_lines(t, SPUN_SCALE))
    enamel.data.materials.append(enamel_mat)
    for o in (cup, beads, lune, star):
        o.data.materials.append(gold)
    for o in (cup, lune, star):
        geometry.bevel(o, ctx.studs(BEVEL), segments=2)
    parts = [enamel, cup, beads, lune, star]
    for o in parts:
        o.matrix_world = K.PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, parts)
    K.clean_mesh(mesh)
    geometry.smooth(mesh)
    K.sharpen(mesh, 35)
    K.write_mask(mesh, _mask(d, band_in), ctx.unit)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS))]
