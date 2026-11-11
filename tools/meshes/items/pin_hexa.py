"""HEXA PIN (PIN slot; "a black hexagon, a red edge round its corners and a red centre").

One mesh, two glossy hard-coat finishes and no metal: it asks for the colour map only and a uniform metalness and
roughness (a shared swatch) instead of baked maps. A black lacquer hexagon with a bevelled inset panel, a raised
mitred red frame round its edge (the Edge pieces joined into one hexagonal ring) and a domed red centre stone.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

import bmesh
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("front", (0.0, 0.0, -0.055), 0.13, 0, 0),
    ("corner, raking", (-0.04, 0.02, -0.056), 0.07, 40, 30),
    ("centre", (0.0, 0.0, -0.056), 0.05, 20, 25),
)

ITEM_ID = "pin_hexa"
MESH_NAME = "HexaPin"
FINISH_BLACK, FINISH_RED = "HexBlack", "HexEdge"
PIECE_HEX, PIECE_EDGE, PIECE_CENTRE = "Hex", "Edge", "Centre"

# pin frame (a, b, c) -> Blender world: a = -item x, c = -item z
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

SIDES = 6
PANEL_INSET = 0.0150  # the raised black panel's apothem sits this far inside the red frame's inner edge
PANEL_RISE = 0.0020  # its height above the slab's top
SLOPE = 0.0010  # the slab's top falls this far from the red frame to the panel's foot
DOME_STEPS = 8
DOME_RISE = 0.0025  # the centre stone's dome height above its straight side
STONE_SIDE = 0.0030  # the stone's straight side height
BEVEL_BODY = 0.0007  # edge softening (item units)
BEVEL_FRAME = 0.0013


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _polylathe(ctx, name, profile, closed=False):
    """Spins a profile of (apothem, c) points into a hexagonal solid: each point becomes a hexagon ring (corners on
    the a axis, matching the parts' hexagon), a point on the axis a single vertex. `closed` joins the last point back
    to the first."""
    s = ctx.studs
    bm = bmesh.new()
    rings = []
    for ap, c in profile:
        if ap <= 0:
            rings.append([bm.verts.new((0.0, 0.0, s(c)))] * SIDES)
            continue
        corner = s(ap) / math.cos(math.pi / SIDES)
        rings.append([bm.verts.new((corner * math.cos(2 * math.pi * k / SIDES), corner * math.sin(2 * math.pi * k / SIDES),
                                    s(c))) for k in range(SIDES)])
    pairs = list(zip(rings, rings[1:] + ([rings[0]] if closed else [])))
    for r0, r1 in pairs:
        for k in range(SIDES):
            k2 = (k + 1) % SIDES
            quad = list(dict.fromkeys((r0[k], r0[k2], r1[k2], r1[k])))
            if len(quad) >= 3:
                bm.faces.new(quad)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return geometry._object(name, bm)


def _geometry(ctx):
    hexes = _piece(ctx, PIECE_HEX)
    slab = max(hexes, key=lambda h: h["size"][2])  # the thickest plate gives the slab's thickness
    apothem = slab["size"][1] / 2
    back = -slab["cf"]["pos"][2] - slab["size"][2] / 2
    top = -slab["cf"]["pos"][2] + slab["size"][2] / 2
    edges = _piece(ctx, PIECE_EDGE)
    e_mid = math.hypot(*edges[0]["cf"]["pos"][:2])  # the edge bars' apothem
    e_w, e_h = edges[0]["size"][2], edges[0]["size"][1]  # radial width, then height off the slab (the bar's local axes)
    e_base = -edges[0]["cf"]["pos"][2] - e_h / 2
    frame_in, frame_out = e_mid - e_w / 2, e_mid + e_w / 2
    frame_top = e_base + e_h
    panel_ap = frame_in - PANEL_INSET
    foot = top - SLOPE
    black = [(0.0, back), (apothem, back), (apothem, top), (frame_in, top), (panel_ap + PANEL_RISE, foot),
             (panel_ap, foot + PANEL_RISE), (0.0, foot + PANEL_RISE)]
    frame = [(frame_in, e_base), (frame_out, e_base), (frame_out, frame_top), (frame_in, frame_top)]
    centre = _piece(ctx, PIECE_CENTRE)[0]
    stone_r = centre["size"][1] / 2
    stone_base = foot + PANEL_RISE
    stone_c = -centre["cf"]["pos"][2] + centre["size"][0] / 2  # the parts stone's top
    side_top = stone_c - DOME_RISE
    stone = [(0.0, stone_base), (stone_r, stone_base), (stone_r, side_top)]
    for i in range(1, DOME_STEPS + 1):
        ang = math.pi / 2 * i / DOME_STEPS
        stone.append((stone_r * math.cos(ang), side_top + DOME_RISE * math.sin(ang)))
    return black, frame, stone


def build(ctx):
    black_prof, frame_prof, stone_prof = _geometry(ctx)
    body = _polylathe(ctx, "Body", black_prof)
    frame = _polylathe(ctx, "Frame", frame_prof, closed=True)
    stone = geometry.lathe("Stone", [(ctx.studs(r), ctx.studs(c)) for r, c in stone_prof], segments=48)
    body.data.materials.append(ctx.material(FINISH_BLACK))
    for o in (frame, stone):
        o.data.materials.append(ctx.material(FINISH_RED))
    geometry.bevel(body, ctx.studs(BEVEL_BODY), segments=2)
    geometry.bevel(frame, ctx.studs(BEVEL_FRAME), segments=3)
    parts = [body, frame, stone]
    for o in parts:
        o.matrix_world = PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, parts)
    geometry.smooth(mesh)
    rough, metal = materials.SURFACE["SmoothPlastic"]
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
