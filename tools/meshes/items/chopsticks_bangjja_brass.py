"""chopsticks_bangjja_brass: a pair of flat bangjja (hand-forged Korean brass) chopsticks. Each stick is one lofted bar,
flat underside, softly rounded top, tapering to a fine tip, its section wandering a little along the length as a
forged bar does; two turned BrassShade collars with a cut line round their middle near the grip end, and three slanted
struck hammer marks on the grip's top, each a dished plate.

One textured mesh, BangjjaChopsticks:
- colour: the brass mottled in value (patina), darker in each hammer dimple, brighter where hands rub (edges, the
  grip); the BrassShade marks and collars darker and more mottled.
- normal: the overlapping hammer dimples of forged brass over the whole bar, a turned line on the collars.
- roughness: dull patina against the brighter rubbed edges and dimple rims.
Metalness is one value (uniform swatch)."""
import math

import bmesh
import bpy
import mathutils

from items import _chop_kit as K
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: marks and collars", (-0.32, 0.01, 0.0), 0.3, 25, 50),
    ("grip, top", (-0.32, 0.015, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH = "BangjjaChopsticks"
STATION = 0.013
CORNER, CORNER_SEGMENTS = 0.28, 4
FORGE = (0.012, 0.09, 0.037)  # section wander: (amount, period a, period b) item units
MARK_LIFT, MARK_DISH, MARK_SINK = 0.0011, 0.0008, 0.002  # a struck mark: rim above the grip's top, dish depth, base
MARK_GRID = 10
MARK_ROUND = 0.35  # the mark's corner rounding, as a fraction of its shorter side
COLLAR_LINE = (0.07, 0.07)  # the turned line: (depth fraction, half-width as a fraction of the collar's length)
BODY_SLOT, SHADE_SLOT = 0, 1
# surface (studs)
DIMPLE = 1 / 0.013  # hammer dimples per stud
DIMPLE_RELIEF = 0.0005
PATINA_SCALE = 22.0
TURN_RELIEF = 0.00015


def _forge(x):
    s = 1.0 + FORGE[0] * (0.6 * math.sin(2 * math.pi * x / FORGE[1]) + 0.4 * math.sin(2 * math.pi * x / FORGE[2] + 1.3))
    return s, 2.0 - s  # wider where thinner: the bar was spread by the hammer


def _brass(mat, rough, darker, mottle):
    """Forged brass: dimples, patina, rubbed edges. darker: value scale of this finish's mottle floor."""
    t = K.Tex(mat)
    pos = t.coords()
    d = t.voronoi(pos, DIMPLE)
    dimple = t.remap(d, 0.0, 0.55)  # 0 in a dimple's centre, 1 on its rim
    pat = t.noise(t.coords(offset=(3.1, 0.7, 1.9)), PATINA_SCALE, 6.0, 0.55)
    wear = t.wear()
    grip = t.remap(t.axis("X"), -0.42, -0.12, 1.0, 0.0)  # the grip end is handled most
    rub = t.add(wear, t.mul(grip, 0.35))
    value = t.mul(t.mul(t.remap(pat, 0.3, 0.7, darker, 1.0 + mottle * 0.3), t.remap(dimple, 0.0, 1.0, 0.93, 1.0)),
                  t.math("MULTIPLY_ADD", rub, 0.16, 1.0))
    t.colour(value, t.math("MULTIPLY_ADD", pat, 0.12, 0.94))
    r = t.add(t.remap(pat, 0.3, 0.7, rough + 0.06, rough - 0.03), t.remap(dimple, 0.0, 1.0, 0.04, -0.02),
              t.mul(rub, -0.1))
    t.roughness(r)
    return t, dimple


def _struck_mark(ctx, piece, top):
    """A hammer mark: a rounded-rectangle plate, its rim a hair above the grip's top, its face dished where the hammer
    struck, its base sunk into the bar. Built in the piece's own axes and placed by its cf (it keeps the slant)."""
    sx, _, sz = piece["size"]
    u = ctx.unit
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=MARK_GRID, y_segments=MARK_GRID, size=0.5)
    r = MARK_ROUND * min(sx, sz)
    for v in bm.verts:
        a, b = v.co.x * 2, v.co.y * 2  # -1..1
        # squeeze the square grid's corners in to round them
        px, pz = a * sx / 2, b * sz / 2
        ex, ez = max(abs(px) - (sx / 2 - r), 0.0), max(abs(pz) - (sz / 2 - r), 0.0)
        d = math.hypot(ex, ez)
        if d > r:
            k = r / d
            px = math.copysign(sx / 2 - r + ex * k, px)
            pz = math.copysign(sz / 2 - r + ez * k, pz)
        dish = 1.0 - max(abs(a), abs(b)) ** 2.5
        v.co = mathutils.Vector((px, MARK_LIFT - MARK_DISH * dish, pz))
    faces = list(bm.faces)
    ext = bmesh.ops.extrude_face_region(bm, geom=faces)
    down = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    for v in down:
        v.co.y = -MARK_SINK
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = v.co * u
    me = bpy.data.meshes.new("Mark")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("Mark", me)
    bpy.context.collection.objects.link(o)
    cf = dict(piece["cf"], pos=(piece["cf"]["pos"][0], top, piece["cf"]["pos"][2]))
    o.data.transform(ctx.piece_matrix(dict(piece, cf=cf)))
    return o


def build(ctx):
    grips = K.pieces(ctx, "Grip")
    band_p, mark_p = K.pieces(ctx, "Band"), K.pieces(ctx, "Mark")
    brass, shade = ctx.material(grips[0]["finish"]), ctx.material(band_p[0]["finish"])
    knots = K.stick_knots(ctx)
    top = knots[0][2]
    parts = []
    for i, g in enumerate(grips):
        parts.append(K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION, shape=_forge),
                            lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)))

    def line(t):
        return 1.0 - COLLAR_LINE[0] * math.exp(-((t - 0.5) / COLLAR_LINE[1]) ** 2)

    for p in band_p:
        parts.append(K.paint(K.collar(ctx, "Band", p, knots, CORNER, CORNER_SEGMENTS, steps=16, crown=line), SHADE_SLOT))
    for p in mark_p:
        parts.append(K.paint(_struck_mark(ctx, p, top), SHADE_SLOT))
    for o in parts:
        o.data.materials.append(brass)
        o.data.materials.append(shade)
    mesh = K.finish_mesh(MESH, parts, (brass, shade))
    rough, metal = K.surface(ctx, grips[0]["finish"])
    rs, _ = K.surface(ctx, band_p[0]["finish"])
    K.set_surface(brass, rough, metal)
    K.set_surface(shade, rs, metal)
    tb, dimple = _brass(brass, rough, 0.88, 0.25)
    tb.bump(dimple, DIMPLE_RELIEF)
    ts, sd = _brass(shade, rs + 0.06, 0.8, 0.4)
    turn = ts.math("SINE", ts.mul(ts.axis("X"), 2 * math.pi / 0.0016))  # fine turning lines round the collars
    xs = [(p["cf"]["pos"][0] - p["size"][0] / 2) * ctx.unit for p in band_p] + [
        (p["cf"]["pos"][0] + p["size"][0] / 2) * ctx.unit for p in band_p]
    turn = ts.mul(turn, ts.mul(ts.math("GREATER_THAN", ts.axis("X"), min(xs)), ts.math("LESS_THAN", ts.axis("X"), max(xs))))
    ts.bump(ts.add(sd, ts.mul(turn, TURN_RELIEF / DIMPLE_RELIEF * 0.5)), DIMPLE_RELIEF)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal})]
