"""UNBROKEN PIN (PIN slot; "a graphite plate in a steel frame, the group's signal-red slash across it").

One mesh, three finishes (slate plate, steel frame, red slash): the steel is metal and the rest are not, and the slate is
matte against glossy plastic and polished steel, so it asks for the colour, metalness and roughness maps (1 FBX +
3 PNG) rather than three meshes.

A bevelled graphite plate with a hairline groove inset from its edge, a thin steel keyline inside it, a mitred steel
frame with a rounded top overlapping the plate's edge, and a raised red slash with softened edges.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

import bmesh
import mathutils

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("front", (0.0, 0.0, -0.055), 0.15, 0, 0),
    ("corner, raking", (0.03, 0.045, -0.052), 0.07, -40, 35),
    ("slash end", (0.037, 0.047, -0.056), 0.06, -35, 35),
)

ITEM_ID = "pin_unbroken"
MESH_NAME = "UnbrokenPin"
FINISH_PLATE, FINISH_FRAME, FINISH_SLASH = "Graphite", "Stainless", "SignalRed"
PIECE_PLATE, PIECE_TOP, PIECE_SIDE, PIECE_SLASH = "Plate", "FrameTop", "FrameSide", "Slash"

# pin frame (a, b, c) -> Blender world: a = -item x, c = -item z
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

PLATE_CHAMFER = 0.0015  # the plate's top edge
GROOVE_AT, GROOVE_WIDTH, GROOVE_DEPTH = 0.0035, 0.0010, 0.0009  # a hairline groove, inset from the plate's edge
KEYLINE_AT, KEYLINE_WIDTH, KEYLINE_RISE = 0.0085, 0.0012, 0.0008  # a thin steel line inside the groove
BEVEL_FRAME = 0.0022
BEVEL_SLASH = 0.0012
SLASH_SINK = 0.0005  # the slash's base sits this far into the plate


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _rect_lathe(ctx, name, half, profile, closed=False):
    """Spins a profile of (u, c) points into a rectangular solid: each point becomes a rectangle ring of half extents
    (half[0] + u, half[1] + u), so u is the offset out from a base rectangle. Open: flat caps close the first and last
    rings. `closed` instead joins the last point back to the first (a ring)."""
    s = ctx.studs
    bm = bmesh.new()
    rings = []
    for u, c in profile:
        hx, hy = half[0] + u, half[1] + u
        rings.append([bm.verts.new((s(sx * hx), s(sy * hy), s(c))) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))])
    pairs = list(zip(rings, rings[1:] + ([rings[0]] if closed else [])))
    for r0, r1 in pairs:
        for k in range(4):
            bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]))
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return geometry._object(name, bm)


def _plate(ctx, plate):
    half = (plate["size"][0] / 2, plate["size"][1] / 2)
    back = -plate["cf"]["pos"][2] - plate["size"][2] / 2
    top = back + plate["size"][2]
    inset = -(PLATE_CHAMFER)
    g0, g1 = -GROOVE_AT, -(GROOVE_AT + GROOVE_WIDTH)
    prof = [(0.0, back), (0.0, top - PLATE_CHAMFER), (inset, top), (g0, top),
            ((g0 + g1) / 2, top - GROOVE_DEPTH), (g1, top)]
    return _rect_lathe(ctx, "Plate", half, prof), half, top


def _frame(ctx, tops, sides):
    """The frame ring: inner edge at the side bars' inner face and the top bars' inner face."""
    side, bar = sides[0], tops[0]
    inner_x = abs(side["cf"]["pos"][0]) - side["size"][0] / 2
    inner_y = abs(bar["cf"]["pos"][1]) - bar["size"][1] / 2
    width = side["size"][0]
    base = -side["cf"]["pos"][2] - side["size"][2] / 2
    top = base + side["size"][2]
    prof = [(0.0, base), (width, base), (width, top), (0.0, top)]
    return _rect_lathe(ctx, "Frame", (inner_x, inner_y), prof, closed=True)


def _keyline(ctx, half, plate_top):
    prof = [(-KEYLINE_AT, plate_top - KEYLINE_RISE), (-KEYLINE_AT - KEYLINE_WIDTH, plate_top - KEYLINE_RISE),
            (-KEYLINE_AT - KEYLINE_WIDTH, plate_top + KEYLINE_RISE), (-KEYLINE_AT, plate_top + KEYLINE_RISE)]
    return _rect_lathe(ctx, "Keyline", half, prof, closed=True)


def _slash(ctx, slash):
    """A raised bar along the slash piece's long axis, in the pin frame (a = -item x)."""
    s = ctx.studs
    length, width, height = slash["size"]
    base = -slash["cf"]["pos"][2] - height / 2 - SLASH_SINK
    obj = geometry.bevelled_box("Slash", s((length, width, height + SLASH_SINK)), s(BEVEL_SLASH), segments=3,
                                centre=(0, 0, s(base + (height + SLASH_SINK) / 2)))
    rot = slash["cf"]["rot"]  # row-major; the long axis is the first column, in item (x, y)
    ang = math.atan2(rot[1][0], rot[0][0])
    place = mathutils.Matrix.Translation((-s(slash["cf"]["pos"][0]), s(slash["cf"]["pos"][1]), 0)) @ \
        mathutils.Matrix.Rotation(math.pi - ang, 4, "Z")  # item x -> -a mirrors the angle
    obj.matrix_world = place
    return geometry.bake_transform(obj)  # the pin-frame placement goes into the vertices before the final frame


def build(ctx):
    plate_obj, half, top = _plate(ctx, _piece(ctx, PIECE_PLATE)[0])
    frame = _frame(ctx, _piece(ctx, PIECE_TOP), _piece(ctx, PIECE_SIDE))
    keyline = _keyline(ctx, half, top)
    slash = _slash(ctx, _piece(ctx, PIECE_SLASH)[0])
    plate_obj.data.materials.append(ctx.material(FINISH_PLATE))
    for o in (frame, keyline):
        o.data.materials.append(ctx.material(FINISH_FRAME))
    slash.data.materials.append(ctx.material(FINISH_SLASH))
    geometry.bevel(frame, ctx.studs(BEVEL_FRAME), segments=3)
    parts = [plate_obj, frame, keyline, slash]
    for o in parts:
        o.matrix_world = PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, parts)
    geometry.smooth(mesh)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS))]
