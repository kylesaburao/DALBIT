"""BLACK CHAIN (NECK): a heavy blackened-steel link chain on the neck, one mesh.

BlackChain (colour; uniform roughness and metalness): 36 interlocked oval links laid where the spec's Back and Front
blocks lie (back centre round to the front V, links alternating flat and edge-on), pulled in so the chain's inside just
clears the neck form, and the small round Ring the two front ends hang from. Each link is a stadium of round wire; the
wire and link length are sized so neighbours really pass through each other at the spec's spacing.
The NECK stand stays parts. Shapes are modelled in the item frame (Roblox axes, studs) and turned to Blender axes at
the end."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "neck_black_chain"
MESH_NAME = "BlackChain"
DETAILS = (
    ("front links and ring", (0.0, -0.2, -0.3), 0.3, 0, 15),
    ("back", (0.0, 0.03, 0.31), 0.3, 180, 20),
)
STEEL_ROUGHNESS = 0.42  # uniform: blackened steel, satin
NECK_GAP = 0.012  # studs between the neck form and the chain's inside
PULL_FULL_Y, PULL_NONE_Y = 0.0, -0.2  # studs: at/above full pull toward the neck, below it none
WIRE = 0.02  # studs, link wire diameter
LINK_WIDTH = 0.06  # studs, the spec blocks' width (z)
END_POINTS = 10  # path points on each end of a link
WIRE_SIDES = 8
SLACK = 0.004  # studs of clearance between interlocked wires


def _pull(y):
    """0..1: how far a point at height y is pulled in to the neck."""
    return min(1.0, max(0.0, (y - PULL_NONE_Y) / (PULL_FULL_Y - PULL_NONE_Y)))


def _to_object(name, bm, material):
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def _tube(bm, path, up, radius_a, radius_b, sides=WIRE_SIDES):
    """A closed tube along path (Roblox points) with an elliptical section: radius_b along the fixed unit vector up,
    radius_a along tangent x up."""
    n = len(path)
    rows = []
    for i in range(n):
        t = (path[(i + 1) % n] - path[i - 1]).normalized()
        side = t.cross(up).normalized()
        rows.append([bm.verts.new(path[i] + side * (radius_a * math.cos(2 * math.pi * k / sides))
                                  + up * (radius_b * math.sin(2 * math.pi * k / sides))) for k in range(sides)])
    for i in range(n):
        j = (i + 1) % n
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))


def _link(bm, centre, along, width_dir, thick_dir, length):
    """One stadium link: its long axis along `along`, flat in the plane of along and width_dir, wire thickness in
    thick_dir."""
    b = LINK_WIDTH / 2 - WIRE / 2  # centre-line half width (end radius)
    a = length / 2 - WIRE / 2  # centre-line half length
    pts = []
    for sign in (1, -1):
        for k in range(END_POINTS):
            ang = -math.pi / 2 + math.pi * k / (END_POINTS - 1)
            lx = sign * ((a - b) + b * math.cos(ang))
            lz = sign * b * math.sin(ang)
            pts.append(centre + along * lx + width_dir * lz)
    _tube(bm, pts, thick_dir, WIRE / 2, WIRE / 2)


def build(ctx):
    u = ctx.unit
    neck = next(p for p in ctx.pieces if p["name"] == "StandNeck")
    neck_r = neck["size"][1] * u / 2
    groups = {}
    for p in ctx.worn_pieces():
        groups.setdefault(p["name"], []).append(p)
    backs, fronts, ring = groups["Back"], groups["Front"], groups["Ring"]
    n_half_back, n_half_front = len(backs) // 2, len(fronts) // 2
    # one path from the front-left end, round the back, to the front-right end
    order = (fronts[:n_half_front][::-1] + backs[:n_half_back] + backs[n_half_back:][::-1] + fronts[n_half_front:])
    pts = [mathutils.Vector(ctx.studs(p["cf"]["pos"])) for p in order]
    # snug: pull the horizontal radius in so the link's inside just clears the neck (flat links are widest radially)
    target_r = neck_r + NECK_GAP + LINK_WIDTH / 2
    pulled = []
    for v in pts:
        r = math.hypot(v.x, v.z)
        k = _pull(v.y)
        r2 = r + (min(r, target_r) - r) * k
        pulled.append(mathutils.Vector((v.x * r2 / r, v.y, v.z * r2 / r)))
    pitch = sum((pulled[i + 1] - pulled[i]).length for i in range(len(pulled) - 1)) / (len(pulled) - 1)
    length = pitch + 2 * WIRE + SLACK  # the next link's wire sits inside this link's hole

    mat = ctx.material(order[0]["finish"])
    bm = bmesh.new()
    for i, c in enumerate(pulled):
        a, b = pulled[max(i - 1, 0)], pulled[min(i + 1, len(pulled) - 1)]
        t = (b - a).normalized()
        out = mathutils.Vector((c.x, 0, c.z)).normalized()
        out = (out - t * out.dot(t)).normalized()
        side = t.cross(out).normalized()
        wide, thick = (out, side) if i % 2 == 0 else (side, out)
        _link(bm, c, t, wide, thick, length)
    # the pendant ring the two front ends hang from: its centre and radii from the dumped Ring blocks
    rc = mathutils.Vector([sum(ctx.studs(p["cf"]["pos"])[k] for p in ring) / len(ring) for k in range(3)])
    r_major = max((mathutils.Vector(ctx.studs(p["cf"]["pos"])) - rc).length for p in ring)
    half_rad, half_depth = ring[0]["size"][1] * u / 2, ring[0]["size"][2] * u / 2
    steps = 28
    circ = [rc + mathutils.Vector((r_major * math.cos(2 * math.pi * i / steps),
                                   r_major * math.sin(2 * math.pi * i / steps), 0)) for i in range(steps)]
    _tube(bm, circ, mathutils.Vector((0, 0, 1)), half_rad, half_depth, sides=10)
    obj = _to_object(MESH_NAME, bm, mat)
    geometry.smooth(obj)
    return [ctx.tag(obj, KIND_TEXTURED, maps=(MAP_COLOR,),
                    uniform={MAP_ROUGHNESS: STEEL_ROUGHNESS, MAP_METALNESS: 1.0})]
