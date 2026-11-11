"""BRASS MOON PIN (PIN slot; "a full moon in brass: a domed disc in a raised rim, three shaded craters").

One mesh, all brass metal, so it asks for the colour map only (the crater shade is colour) and a uniform metalness and
roughness (a shared swatch) instead of baked maps. Modelled as one solid of revolution: a flat back, a rolled rim, a
fine step where the Dome part ends, and a convex moon face; the three craters are cut into the face (boolean) with a
dished floor, their floors and walls take the BrassShade finish.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

import bpy
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("face and craters", (0.0, 0.0, -0.058), 0.14, 0, 0),
    ("craters, raking", (0.0, 0.0, -0.058), 0.12, 30, 30),
    ("rim, three-quarter", (0.03, 0.03, -0.056), 0.07, 50, 35),
)

ITEM_ID = "pin_brass_moon"
MESH_NAME = "BrassMoonPin"
FINISH_BODY, FINISH_SHADE = "Brass", "BrassShade"
PIECE_MOON, PIECE_DOME, PIECE_RIM, PIECE_CRATER = "Moon", "Dome", "Rim", "Crater"

# pin frame (a, b, c) -> Blender world: a = -item x, c = -item z
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

SEGMENTS = 48
CRATER_SEGMENTS = 24
FACE_STEPS = 9  # rings of the convex moon face
FACE_RISE = 0.0045  # the face's centre stands this high above its edge (item units)
RIM_ROUND_STEPS = 5  # segments of the rim's rolled top
CORNER_ROUND = 0.0014  # the back edge's rounding
GROOVE_WIDTH = 0.0016  # the fine step ring where the Dome part ends
GROOVE_DEPTH = 0.0010
CRATER_DEPTH = 0.0032  # below the face surface at the crater's centre
CRATER_DISH = 0.0010  # the floor's dish: its edge stands this far above the centre
CRATER_DISH_STEPS = 3
BEVEL = 0.0005  # edge softening on crater lips (item units)
EDGE_TOL = 0.0003  # a face counts as inside a crater within this of its radius


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


class _Dims:
    """The moon's measures, item units, read from the reference pieces."""

    def __init__(self, ctx):
        moon = _piece(ctx, PIECE_MOON)[0]
        rims = _piece(ctx, PIECE_RIM)
        dome = _piece(ctx, PIECE_DOME)[0]
        self.back = -moon["cf"]["pos"][2] - moon["size"][0] / 2
        ring = math.hypot(*rims[0]["cf"]["pos"][:2])
        self.rim_in, self.rim_out = ring - rims[0]["size"][0] / 2, ring + rims[0]["size"][0] / 2
        self.rim_top = -rims[0]["cf"]["pos"][2] + rims[0]["size"][1] / 2
        self.face_edge = -moon["cf"]["pos"][2] + moon["size"][0] / 2  # the moon disc's own top, where its face starts
        self.dome_r = dome["size"][1] / 2
        self.craters = [(-p["cf"]["pos"][0], p["cf"]["pos"][1], p["size"][1] / 2) for p in _piece(ctx, PIECE_CRATER)]
        # the face is a circular cap from (rim_in, face_edge) rising FACE_RISE at the centre
        self.cap_radius = (self.rim_in ** 2 + FACE_RISE ** 2) / (2 * FACE_RISE)

    def face_c(self, r):
        """Height of the convex face at radius r."""
        return self.face_edge + FACE_RISE - self.cap_radius + math.sqrt(max(self.cap_radius ** 2 - r * r, 0.0))


def _body(ctx, d):
    """The solid of revolution, profile points (radius, c), from the back's centre round the rim and up the face."""
    prof = [(0.0, d.back)]
    for i in range(4):  # the back's rounded outer corner
        ang = math.pi / 2 * i / 3
        prof.append((d.rim_out - CORNER_ROUND + CORNER_ROUND * math.sin(ang), d.back + CORNER_ROUND - CORNER_ROUND * math.cos(ang)))
    shoulder = d.rim_top - (d.rim_out - d.rim_in) / 2
    prof.append((d.rim_out, shoulder))
    mid = (d.rim_out + d.rim_in) / 2
    for i in range(1, RIM_ROUND_STEPS):  # the rolled top, outer side to inner side
        ang = math.pi * i / RIM_ROUND_STEPS
        prof.append((mid + (d.rim_out - d.rim_in) / 2 * math.cos(ang), shoulder + (d.rim_out - d.rim_in) / 2 * math.sin(ang)))
    prof.append((d.rim_in, shoulder))
    prof.append((d.rim_in, d.face_c(d.rim_in) + 0.0))
    for i in range(1, FACE_STEPS + 1):  # the face, edge to centre, with the fine step ring at the Dome part's edge
        r = d.rim_in * (1 - i / FACE_STEPS)
        if prof[-1][0] > d.dome_r + GROOVE_WIDTH / 2 >= r:
            prof += [(d.dome_r + GROOVE_WIDTH / 2, d.face_c(d.dome_r + GROOVE_WIDTH / 2)),
                     (d.dome_r, d.face_c(d.dome_r) - GROOVE_DEPTH),
                     (d.dome_r - GROOVE_WIDTH / 2, d.face_c(d.dome_r - GROOVE_WIDTH / 2))]
        prof.append((r, d.face_c(r)))
    s = ctx.studs
    return geometry.lathe("Body", [(s(r), s(c)) for r, c in prof], segments=SEGMENTS)


def _crater_cutter(ctx, d, index, crater):
    """A dished cylinder, authored in the pin frame, that cuts one crater out of the face."""
    a, b, radius = crater
    surface = d.face_c(math.hypot(a, b))
    floor = surface - CRATER_DEPTH
    prof = [(0.0, floor)]
    for i in range(1, CRATER_DISH_STEPS + 1):  # a shallow dish rising to the wall
        t = i / CRATER_DISH_STEPS
        prof.append((radius * t, floor + CRATER_DISH * t * t))
    prof += [(radius, d.rim_top + 0.01), (0.0, d.rim_top + 0.01)]
    s = ctx.studs
    cut = geometry.lathe("Cut%d" % index, [(s(r), s(c)) for r, c in prof], segments=CRATER_SEGMENTS)
    cut.location = (s(a), s(b), 0.0)
    return cut


def _cut_craters(ctx, d, body):
    cutters = [_crater_cutter(ctx, d, i, c) for i, c in enumerate(d.craters)]
    for cut in cutters:
        m = body.modifiers.new("Crater", "BOOLEAN")
        m.operation, m.solver, m.object = "DIFFERENCE", "MANIFOLD", cut
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.data.objects.remove(cut)


def _shade_craters(ctx, d, body):
    """Faces wholly inside a crater's circle, below the surface, take the shade material (slot 1)."""
    s = ctx.studs
    spots = [(s(a), s(b), s(r + EDGE_TOL)) for a, b, r in d.craters]
    surface = [s(d.face_c(math.hypot(a, b))) for a, b, _ in d.craters]
    mesh = body.data
    for poly in mesh.polygons:
        for (a, b, r), top in zip(spots, surface):
            verts = [mesh.vertices[i].co for i in poly.vertices]
            if all(math.hypot(v.x - a, v.y - b) <= r and v.z < top - s(EDGE_TOL) / 2 for v in verts):
                poly.material_index = 1
                break


def _drop_cutter_slots(body):
    """The boolean adds the cutter's (empty) material slot for the crater walls: those faces take the shade material
    (slot 1) and the empty slots go, so no face bakes black."""
    keep = 2  # body and shade
    for poly in body.data.polygons:
        if poly.material_index >= keep:
            poly.material_index = 1
    while len(body.data.materials) > keep:
        body.data.materials.pop()


def build(ctx):
    d = _Dims(ctx)
    body = _body(ctx, d)
    body.data.materials.append(ctx.material(FINISH_BODY))
    body.data.materials.append(ctx.material(FINISH_SHADE))
    _cut_craters(ctx, d, body)
    _drop_cutter_slots(body)
    _shade_craters(ctx, d, body)
    geometry.bevel(body, ctx.studs(BEVEL), segments=2)
    body.matrix_world = PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, [body])
    geometry.smooth(mesh)
    rough, metal = materials.SURFACE["Metal"]
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
