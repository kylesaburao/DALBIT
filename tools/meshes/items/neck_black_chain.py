"""BLACK CHAIN (NECK): a heavy blackened-steel link chain on the neck, one mesh.

BlackChain (colour + roughness baked; metalness a uniform swatch at 1): 36 interlocked forged oval links laid where
the spec's Back and Front blocks lie (back centre round to the front V, links alternating flat and edge-on), pulled in
so the chain's inside just clears the neck form, and the round pendant Ring the two front ends hang from.
Each link is hand-forged: a stadium of slightly flattened wire with a raised weld seam on one side, each a touch
different in length, roll and wire (seeded, fixed). Contact wear: where a neighbour's wire rides inside a link's ends
(and where the pendant ring carries the front links) the blackening is rubbed through to brighter, smoother steel; the
rest has a mottled forge finish. The wear is painted per vertex at build time ("wear") and drives the baked colour
(value of the finish's own near-black only) and roughness. Each link has its own tile in an item-made UV grid, so
every link's wear gets the same texels.
The NECK stand stays parts. Shapes are modelled in the item frame (Roblox axes, studs) and turned to Blender axes at
the end."""
import math
import random

import bmesh
import mathutils

from items import _neck_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "neck_black_chain"
MESH_NAME = "BlackChain"
DETAILS = (
    ("front links and ring", (0.0, -0.2, -0.3), 0.3, 0, 15),
    ("back", (0.0, 0.03, 0.31), 0.3, 180, 20),
    ("links close", (0.0, 0.03, 0.29), 0.1, 180, 15),
)
STEEL_ROUGHNESS = 0.42  # blackened steel, satin (the body of a link)
WORN_ROUGHNESS = 0.2  # rubbed-through steel at the contact points
ROUGH_MOTTLE = 0.06  # +- roughness of the forge finish
WORN_VALUE = 3.0  # the finish's linear value times this where fully rubbed through
MOTTLE = (90.0, 0.7, 1.3)  # forge mottling: (noise scale per stud, linear value low, high)
NECK_GAP = 0.012  # studs between the neck form and the chain's inside
PULL_FULL_Y, PULL_NONE_Y = 0.0, -0.2  # studs: at/above full pull toward the neck, below it none
WIRE = 0.02  # studs, link wire diameter
FORGE_FLAT = (1.08, 0.86)  # the wire section's in-plane and out-of-plane radius over WIRE / 2: hammered a little flat
LINK_WIDTH = 0.06  # studs, the spec blocks' width (z)
END_POINTS = 8  # path points on each end of a link
SIDE_POINTS = 3  # path points along each straight side
WIRE_SIDES = 8
SLACK = 0.004  # studs of clearance between interlocked wires
SEAM = (0.14, 0.18)  # the weld seam: (radius gain, its half-length as a fraction of the straight side)
JITTER = (0.03, 0.08, 0.04)  # per link: length fraction, roll radians, wire radius fraction
SEED = 36
WEAR_TIP = 0.55  # radians from an end's tip over which the contact wear fades
TILES = 7  # UV grid side (36 links + the ring fit in 7 x 7)
RING_STEPS, RING_SIDES = 32, 10


def _link_path(a, b, seam_side):
    """The centre line of a stadium link in its own (x along, z across) plane: [(x, z, wear_tip, inward (x, z),
    seam)] with a = half length, b = end radius."""
    pts = []
    for sign in (1, -1):
        for k in range(END_POINTS):
            ang = -math.pi / 2 + math.pi * k / (END_POINTS - 1)
            x, z = sign * ((a - b) + b * math.cos(ang)), sign * b * math.sin(ang)
            tip = max(0.0, 1 - abs(ang) / WEAR_TIP)  # 1 at the end's tip, where the neighbour rides
            pts.append((x, z, tip, (-sign * math.cos(ang), -sign * math.sin(ang)), 0.0))
        for k in range(1, SIDE_POINTS + 1):
            f = k / (SIDE_POINTS + 1)
            x = sign * (a - b) * (1 - 2 * f)
            z = sign * b
            seam = max(0.0, 1 - abs(f - 0.5) / SEAM[1]) if (sign == seam_side) else 0.0
            pts.append((x, z, 0.0, (0.0, -sign), seam))
    return pts


def _link(bm, wear, centre, along, width_dir, thick_dir, length, rng, tile):
    """One forged link, its faces given loop UVs in `tile`."""
    length *= 1 + rng.uniform(-JITTER[0], JITTER[0])
    roll = mathutils.Matrix.Rotation(rng.uniform(-JITTER[1], JITTER[1]), 3, along)
    width_dir, thick_dir = roll @ width_dir, roll @ thick_dir
    r = WIRE / 2 * (1 + rng.uniform(-JITTER[2], JITTER[2]))
    b = LINK_WIDTH / 2 - r
    a = length / 2 - r
    path = _link_path(a, b, rng.choice((1, -1)))
    n = len(path)
    pts = [centre + along * x + width_dir * z for x, z, _, _, _ in path]
    rows = []
    for i, (x, z, tip, inward, seam) in enumerate(path):
        t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        side = t.cross(thick_dir).normalized()
        inward_v = along * inward[0] + width_dir * inward[1]
        grow = 1 + SEAM[0] * seam
        row = []
        for k in range(WIRE_SIDES):
            c, s = math.cos(2 * math.pi * k / WIRE_SIDES), math.sin(2 * math.pi * k / WIRE_SIDES)
            off = side * (r * FORGE_FLAT[0] * grow * c) + thick_dir * (r * FORGE_FLAT[1] * grow * s)
            v = bm.verts.new(pts[i] + off)
            facing = max(0.0, off.normalized().dot(inward_v))  # the inner face of the end, where it bears
            v[wear] = min(1.0, tip * facing ** 1.5 * 1.4)
            row.append(v)
        rows.append(row)
    u0, v0, size = kit.tile_origin(tile, TILES)
    faces = []
    for i in range(n):
        j = (i + 1) % n
        for k in range(WIRE_SIDES):
            k2 = (k + 1) % WIRE_SIDES
            f = bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))
            corners = ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))
            uv = [(u0 + size * a / n, v0 + size * c / WIRE_SIDES) for a, c in corners]
            faces.append((f, uv))
    kit.tile_uv(bm, faces)


def _ring(bm, wear, centre, r_major, half_rad, half_depth, tile):
    """The pendant ring, worn where the two front links hang in it (its top)."""
    rows = []
    for i in range(RING_STEPS):
        a = 2 * math.pi * i / RING_STEPS
        d = mathutils.Vector((math.cos(a), math.sin(a), 0))
        p = centre + d * r_major
        row = []
        for k in range(RING_SIDES):
            b = 2 * math.pi * k / RING_SIDES
            off = d * (half_rad * math.cos(b)) + mathutils.Vector((0, 0, half_depth * math.sin(b)))
            v = bm.verts.new(p + off)
            top = max(0.0, math.sin(a)) ** 6  # the top of the ring carries the links
            v[wear] = top * max(0.0, -math.cos(b))  # on its inner face
            row.append(v)
        rows.append(row)
    u0, v0, size = kit.tile_origin(tile, TILES)
    faces = []
    for i in range(RING_STEPS):
        j = (i + 1) % RING_STEPS
        for k in range(RING_SIDES):
            k2 = (k + 1) % RING_SIDES
            f = bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))
            faces.append((f, [(u0 + size * i / RING_STEPS, v0 + size * k / RING_SIDES),
                              (u0 + size * (i + 1) / RING_STEPS, v0 + size * k / RING_SIDES),
                              (u0 + size * (i + 1) / RING_STEPS, v0 + size * (k + 1) / RING_SIDES),
                              (u0 + size * i / RING_STEPS, v0 + size * (k + 1) / RING_SIDES)]))
    kit.tile_uv(bm, faces)


def _steel(mat):
    sh = kit.Shade(mat)
    wear = sh.attribute("wear")
    mottle = sh.span(sh.noise((MOTTLE[0],) * 3, detail=6.0), MOTTLE[1], MOTTLE[2])
    sh.apply(sh.op("MULTIPLY", mottle, sh.span(wear, 1.0, WORN_VALUE)))
    rough = sh.span(sh.noise((MOTTLE[0] * 0.5,) * 3, detail=3.0), STEEL_ROUGHNESS - ROUGH_MOTTLE,
                    STEEL_ROUGHNESS + ROUGH_MOTTLE)
    sh.roughness(sh.op("ADD", rough, sh.op("MULTIPLY", wear, WORN_ROUGHNESS - STEEL_ROUGHNESS)))


def build(ctx):
    u = ctx.unit
    groups = kit.pieces_by_name(ctx)
    backs, fronts, ring = groups["Back"], groups["Front"], groups["Ring"]
    n_half_back, n_half_front = len(backs) // 2, len(fronts) // 2
    # one path from the front-left end, round the back, to the front-right end
    order = (fronts[:n_half_front][::-1] + backs[:n_half_back] + backs[n_half_back:][::-1] + fronts[n_half_front:])
    pts = [mathutils.Vector(ctx.studs(p["cf"]["pos"])) for p in order]
    # snug: the link's inside just clears the neck (flat links are widest radially)
    pulled = kit.snug(pts, kit.neck_radius(ctx) + NECK_GAP + LINK_WIDTH / 2, PULL_FULL_Y, PULL_NONE_Y)
    pitch = sum((pulled[i + 1] - pulled[i]).length for i in range(len(pulled) - 1)) / (len(pulled) - 1)
    length = pitch + 2 * WIRE + SLACK  # the next link's wire sits inside this link's hole

    mat = ctx.material(order[0]["finish"])
    _steel(mat)
    rng = random.Random(SEED)
    bm = bmesh.new()
    wear = kit.float_layer(bm, "wear")
    for i, c in enumerate(pulled):
        a, b = pulled[max(i - 1, 0)], pulled[min(i + 1, len(pulled) - 1)]
        t = (b - a).normalized()
        out = mathutils.Vector((c.x, 0, c.z)).normalized()
        out = (out - t * out.dot(t)).normalized()
        side = t.cross(out).normalized()
        wide, thick = (out, side) if i % 2 == 0 else (side, out)
        _link(bm, wear, c, t, wide, thick, length, rng, i)
    # the pendant ring the two front ends hang from: its centre and radii from the dumped Ring blocks
    rc = mathutils.Vector([sum(ctx.studs(p["cf"]["pos"])[k] for p in ring) / len(ring) for k in range(3)])
    r_major = max((mathutils.Vector(ctx.studs(p["cf"]["pos"])) - rc).length for p in ring)
    _ring(bm, wear, rc, r_major, ring[0]["size"][1] * u / 2, ring[0]["size"][2] * u / 2, len(pulled))
    obj = kit.shade_smooth(kit.to_object(MESH_NAME, bm, mat))
    return [ctx.tag(obj, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: 1.0})]
