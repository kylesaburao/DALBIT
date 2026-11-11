"""NORIGAE CHARM (POCKET): a Korean norigae hung from the breast pocket: a looped Moonstone cord through a Moonstone
bead into a maedeup knot (a trefoil of cord), over a SignalRed silk tassel: a wrapped head and a fanned skirt of soft
strands. One textured mesh with two materials, colour map only (the stone cord and the silk are both glossy non-metal,
so roughness and metalness are uniform swatches).

Frame and unit come from pocket_umbra_square (FRAME_FROM): the anchor is the breast pocket on UpperTorso, 1 unit = 2
studs, the chest is z = 0 and out from it is -z; the pocket square's welt is at y = 0, z = -0.036. The charm hangs
straight down from the welt's top edge, its centre line at z = CHARM_Z, so every strand stays off the chest."""
import math

import bmesh
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _batch3_common as C

ITEM_ID = "pocket_norigae_charm"
FRAME_FROM = "pocket_umbra_square"
MESH_NAME = "NorigaeCharm"
STONE_FINISH, SILK_FINISH = "Moonstone", "SignalRed"
STONE_SLOT, SILK_SLOT = 0, 1
WELT_PIECE = "Welt"

DETAILS = (
    ("knot and bead", (0, -0.1, -0.07), 0.2, 0, 15),
    ("tassel head", (0, -0.2, -0.07), 0.22, 30, 20),
    ("whole charm, side", (0, -0.15, -0.07), 0.5, 90, 5),
)

CHARM_Z = -0.075  # the centre line's distance out from the chest (item units); the welt is at -0.036
TOP_Y = 0.02  # the loop's top, just over the welt's upper edge
CORD_R = 0.0042  # cord radius
LOOP_W = 0.02  # half width of the hanging loop
LOOP_BOTTOM = -0.045
BEAD = (-0.066, 0.017)  # bead centre y, radius
KNOT = (-0.118, 0.034, 0.0075, 0.8)  # knot centre y, trefoil scale (half width), tube radius, depth squash
HEAD = (-0.178, 0.0185)  # tassel head ball centre y, radius
NECK_Y = -0.2  # the wrap band under the head
SKIRT_TOP, SKIRT_LEN = -0.2, 0.125  # skirt top y, strand length: the tassel stays modest and on the chest
STRANDS, STRAND_FLARE, STRAND_R_TOP, STRAND_R_END = 26, 0.027, 0.0042, 0.0026
SIDES = 6
SEGS = 8  # points down a strand


def _tube(bm, pts, radii, slot, sides=SIDES, closed=False):
    n = len(pts)
    rows = []
    centre = sum(pts, mathutils.Vector()) / n
    prev = None
    for i in range(n):
        a, b = pts[(i - 1) % n if closed else max(i - 1, 0)], pts[(i + 1) % n if closed else min(i + 1, n - 1)]
        t = (b - a).normalized()
        if closed:
            r = pts[i] - centre
            side = (r - t * r.dot(t))
            side = side.normalized() if side.length > 1e-6 else mathutils.Vector((0, 0, 1))
        else:
            ref = mathutils.Vector((0, 0, 1)) if abs(t.z) < 0.9 else mathutils.Vector((1, 0, 0))
            side = (prev - t * prev.dot(t)).normalized() if prev is not None else t.cross(ref).normalized()
            prev = side
        up = t.cross(side).normalized()
        rad = radii[i] if hasattr(radii, "__getitem__") else radii
        rows.append([bm.verts.new(pts[i] + (side * math.cos(2 * math.pi * k / sides) + up * math.sin(2 * math.pi * k / sides)) * rad)
                     for k in range(sides)])
    for i in range(n if closed else n - 1):
        r0, r1 = rows[i], rows[(i + 1) % n]
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((r0[k], r0[k2], r1[k2], r1[k])).material_index = slot
    if not closed:
        for row in (rows[0][::-1], rows[-1]):
            bm.faces.new(row).material_index = slot


def _ball(bm, centre, radius, slot, squash=(1, 1, 1), segs=14, rings=8):
    grid = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        row = []
        for i in range(segs if 0 < j < rings else 1):
            th = 2 * math.pi * i / segs
            row.append(bm.verts.new(mathutils.Vector((centre[0] + radius * squash[0] * math.sin(phi) * math.cos(th),
                                                       centre[1] + radius * squash[1] * math.cos(phi),
                                                       centre[2] + radius * squash[2] * math.sin(phi) * math.sin(th)))))
        grid.append(row)
    for j in range(rings):
        a, b = grid[j], grid[j + 1]
        for i in range(max(len(a), len(b))):
            if len(a) == 1:
                f = bm.faces.new((a[0], b[(i + 1) % len(b)], b[i % len(b)]))
            elif len(b) == 1:
                f = bm.faces.new((a[i % len(a)], a[(i + 1) % len(a)], b[0]))
            else:
                f = bm.faces.new((a[i], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i]))
            f.material_index = slot


def _loop(bm):
    """The cord that hangs over the welt: a closed loop standing on the bead, with a short cord down into it."""
    cy, b = (TOP_Y + LOOP_BOTTOM) / 2, (TOP_Y - LOOP_BOTTOM) / 2
    n = 40
    path = [mathutils.Vector((LOOP_W * math.sin(2 * math.pi * i / n), cy - b * math.cos(2 * math.pi * i / n), CHARM_Z))
            for i in range(n)]
    _tube(bm, path, CORD_R, STONE_SLOT, sides=8, closed=True)
    _tube(bm, [mathutils.Vector((0, LOOP_BOTTOM, CHARM_Z)), mathutils.Vector((0, BEAD[0], CHARM_Z))], CORD_R * 1.5, STONE_SLOT, sides=8)


def _knot(bm):
    cy, w, r, squash = KNOT
    pts = []
    n = 84
    for i in range(n):
        t = 2 * math.pi * i / n
        x = math.sin(t) + 2 * math.sin(2 * t)
        y = math.cos(t) - 2 * math.cos(2 * t)
        z = -math.sin(3 * t)
        pts.append(mathutils.Vector((x / 3 * w, cy - y / 3 * w, CHARM_Z + z / 3 * w * squash)))
    _tube(bm, pts, r, STONE_SLOT, sides=8, closed=True)
    # the knot's lead-in and lead-out cords
    _tube(bm, [mathutils.Vector((0, BEAD[0] - BEAD[1] * 0.5, CHARM_Z)), mathutils.Vector((0, cy + w * 0.55, CHARM_Z))], CORD_R * 1.4, STONE_SLOT, sides=8)
    _tube(bm, [mathutils.Vector((0, cy - w * 0.55, CHARM_Z)), mathutils.Vector((0, HEAD[0] + HEAD[1] * 0.5, CHARM_Z))], CORD_R * 1.4, STONE_SLOT, sides=8)


def _tassel(bm):
    hy, hr = HEAD
    _ball(bm, (0, hy, CHARM_Z), hr, SILK_SLOT, squash=(1, 1.1, 1))
    # the wrap: a stone cord ringed round the tassel's neck
    ring = [mathutils.Vector((0.0125 * math.cos(2 * math.pi * k / 20), NECK_Y + 0.004, CHARM_Z + 0.0125 * math.sin(2 * math.pi * k / 20)))
            for k in range(20)]
    _tube(bm, ring, 0.0034, STONE_SLOT, sides=6, closed=True)
    ring2 = [mathutils.Vector((0.0132 * math.cos(2 * math.pi * k / 20), NECK_Y - 0.001, CHARM_Z + 0.0132 * math.sin(2 * math.pi * k / 20)))
             for k in range(20)]
    _tube(bm, ring2, 0.0034, STONE_SLOT, sides=6, closed=True)
    # the skirt: strands fan from the neck, each a soft S, with a slight swirl
    for s in range(STRANDS):
        a = 2 * math.pi * s / STRANDS
        ring_r = 0.5 if s % 2 else 1.0
        pts, radii = [], []
        for k in range(SEGS):
            t = k / (SEGS - 1)
            spread = 0.009 + (STRAND_FLARE - 0.009) * (t ** 0.8) * ring_r
            ang = a + 0.35 * t
            wob = 0.0025 * math.sin(2 * math.pi * (t * 1.2 + s * 0.37))
            pts.append(mathutils.Vector(((spread + wob) * math.cos(ang), SKIRT_TOP - SKIRT_LEN * t, CHARM_Z + (spread + wob) * math.sin(ang))))
            radii.append(STRAND_R_TOP + (STRAND_R_END - STRAND_R_TOP) * t)
        _tube(bm, pts, radii, SILK_SLOT, sides=5)


def build(ctx):
    u = ctx.unit
    bm = bmesh.new()
    _loop(bm)
    _ball(bm, (0, BEAD[0], CHARM_Z), BEAD[1], STONE_SLOT)
    _knot(bm)
    _tassel(bm)
    mesh = C.to_object(MESH_NAME, bm, [ctx.material(STONE_FINISH), ctx.material(SILK_FINISH)], u)
    C.sharpen(mesh, math.radians(55))
    geometry.smooth(mesh)
    fin = ctx.specs["finishes"]
    rough = round(sum(materials.SURFACE[fin[n]["material"]][0] * (1 - materials.REFLECT_SMOOTHING * fin[n]["reflectance"])
                      for n in (STONE_FINISH, SILK_FINISH)) / 2, 2)
    C.render_rim()
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: rough})]
