"""UNBROKEN PIN (PIN slot; "a graphite plate in a steel frame, the group's signal-red slash across it").

One mesh, three finishes (slate plate, steel frame, red slash): the steel is metal and the rest are not, and the slate is
matte against glossy enamel and brushed steel, so it asks for colour, metalness and roughness maps, plus a normal map
for the relief geometry can't carry at this size: the slate's cleft and the steel's brush lines (1 FBX + 4 PNG).

A cleft-slate plate with a hairline groove inset from the frame and a fine raised steel keyline inside it; a mitred
steel frame cut with polished chamfers either side of a brushed top band (each bar brushed along its own length, the
four mitre seams drawn in); a glossy red slash with rounded edges laid across, the piece's length, any corner that reaches
the frame cut flush with the frame's inner wall.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

from . import _pin_kit as K

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("front", (0.0, 0.0, -0.055), 0.15, 0, 0),
    ("corner, raking", (0.03, 0.045, -0.052), 0.07, -40, 35),
    ("slash end", (0.037, 0.047, -0.056), 0.06, -35, 35),
    ("slate and keyline", (-0.02, -0.03, -0.052), 0.05, 20, 30),
)

ITEM_ID = "pin_unbroken"
MESH_NAME = "UnbrokenPin"
FINISH_PLATE, FINISH_FRAME, FINISH_SLASH = "Graphite", "Stainless", "SignalRed"
PIECE_PLATE, PIECE_TOP, PIECE_SIDE, PIECE_SLASH = "Plate", "FrameTop", "FrameSide", "Slash"
SLOT_PLATE, SLOT_STEEL, SLOT_RED = 0, 1, 2

BACK_CHAMFER = 0.0012
GROOVE_AT, GROOVE_W, GROOVE_D = 0.0016, 0.0010, 0.0008  # a hairline groove this far inside the frame's inner edge
KEYLINE_AT, KEYLINE_W, KEYLINE_RISE, KEYLINE_SINK = 0.0058, 0.0012, 0.0006, 0.0005
FRAME_CHAMFER = 0.0020  # the frame's inner and outer facets, across and up
SLASH_SINK = 0.0005  # the slash's base sits this far into the plate
SLASH_ROUND, ROUND_STEPS = 0.0016, 4  # the slash's rounded top edge
BEVEL = 0.0003  # crisp edge softening, item units
SEAM_LINE = (0.0006, 0.0013)  # studs: a mitre seam's half width, full to faded
BRUSH_SCALE = 3200.0  # studs^-1 across the brush lines


class _Dims:
    def __init__(self, ctx):
        plate = K.piece(ctx, PIECE_PLATE)[0]
        self.back = -plate["cf"]["pos"][2] - plate["size"][2] / 2
        self.top = self.back + plate["size"][2]
        self.plate_half = (plate["size"][0] / 2, plate["size"][1] / 2)
        side, bar = K.piece(ctx, PIECE_SIDE)[0], K.piece(ctx, PIECE_TOP)[0]
        self.hx = abs(side["cf"]["pos"][0]) - side["size"][0] / 2  # the frame's inner half extents
        self.hy = abs(bar["cf"]["pos"][1]) - bar["size"][1] / 2
        self.width = side["size"][0]
        self.frame_base = -side["cf"]["pos"][2] - side["size"][2] / 2
        self.frame_top = self.frame_base + side["size"][2]
        self.slash = K.piece(ctx, PIECE_SLASH)[0]

    def rect(self, hx, hy):
        return [(hx, -hy), (hx, hy), (-hx, hy), (-hx, -hy)]


def _plate(ctx, d):
    inner = d.rect(d.hx, d.hy)
    edge = d.plate_half[0] - d.hx  # the plate runs this far under the frame
    g0, g1 = -GROOVE_AT, -(GROOVE_AT + GROOVE_W)
    prof = [(None, d.back), (edge - BACK_CHAMFER, d.back), (edge, d.back + BACK_CHAMFER), (edge, d.top), (g0, d.top),
            ((g0 + g1) / 2, d.top - GROOVE_D), (g1, d.top), (None, d.top)]
    return K.poly_solid("Plate", inner, prof, ctx.unit)


def _keyline(ctx, d):
    k0, k1 = -KEYLINE_AT, -(KEYLINE_AT + KEYLINE_W)
    lo, hi = d.top - KEYLINE_SINK, d.top + KEYLINE_RISE
    prof = [(k0, lo), (k1, lo), (k1, hi - KEYLINE_RISE / 2), (k1 + KEYLINE_RISE / 2, hi), (k0 - KEYLINE_RISE / 2, hi),
            (k0, hi - KEYLINE_RISE / 2)]
    return K.poly_solid("Keyline", d.rect(d.hx, d.hy), prof, ctx.unit, closed=True)


def _frame(ctx, d):
    w = d.width
    prof = [(0.0, d.frame_base), (w, d.frame_base), (w, d.frame_top - FRAME_CHAMFER),
            (w - FRAME_CHAMFER, d.frame_top), (FRAME_CHAMFER, d.frame_top), (0.0, d.frame_top - FRAME_CHAMFER)]
    return K.poly_solid("Frame", d.rect(d.hx, d.hy), prof, ctx.unit, closed=True)


def _slash(ctx, d):
    """The slash's outline: the piece's rectangle, cut by the frame's inner wall where it reaches it."""
    s = d.slash
    length, width, height = s["size"]
    rot = s["cf"]["rot"]
    ang = math.atan2(rot[1][0], rot[0][0])
    u = (-math.cos(ang), math.sin(ang))  # the long axis in the pin frame (a = -x)
    v = (-u[1], u[0])
    ca, cb = -s["cf"]["pos"][0], s["cf"]["pos"][1]
    band = [(ca + su * length / 2 * u[0] + sv * width / 2 * v[0], cb + su * length / 2 * u[1] + sv * width / 2 * v[1])
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    poly = K.clip_convex(band, d.rect(d.hx, d.hy))
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly)))
    if area < 0:
        poly = poly[::-1]
    base = -s["cf"]["pos"][2] - height / 2 - SLASH_SINK
    top = base + height + SLASH_SINK
    prof = [(0.0, base), (0.0, top - SLASH_ROUND)]
    for i in range(1, ROUND_STEPS + 1):
        th = math.pi / 2 * i / ROUND_STEPS
        prof.append((-SLASH_ROUND * (1 - math.cos(th)), top - SLASH_ROUND + SLASH_ROUND * math.sin(th)))
    prof.append((None, top))
    return K.poly_solid("Slash", poly, prof, ctx.unit), (ca, cb), v


def _mask(d, slash_centre, slash_v):
    def fn(co, centre, normal, slot):
        polish = cavity = third = 0.0
        tilt = normal.z
        if slot == SLOT_PLATE:
            off = max(abs(centre.x) - d.hx, abs(centre.y) - d.hy)  # out from the frame's inner edge (negative inside)
            if -GROOVE_AT - GROOVE_W < off < -GROOVE_AT and centre.z < d.top:
                cavity = 1.0
            elif centre.z > d.top - 1e-6:
                o = max(abs(co.x) - d.hx, abs(co.y) - d.hy)
                cavity = 0.55 * K.smoothstep(-GROOVE_AT, 0.0, o)  # grime at the frame's foot
        elif slot == SLOT_STEEL:
            if 0.2 < tilt < 0.95:
                polish = 1.0  # the chamfers and the keyline's facets
            elif centre.z > d.top + KEYLINE_RISE / 2 and centre.z < d.frame_top - 1e-6 and tilt > 0.95:
                polish = 1.0  # the keyline's top
            else:
                third = 1.0  # brushed
        else:
            if tilt < 0.95:
                polish = 0.8 if tilt > 0.2 else 0.0
            across = abs((co.x - slash_centre[0]) * slash_v[0] + (co.y - slash_centre[1]) * slash_v[1])
            third = 0.35 * (1.0 - min(across / 0.01, 1.0))
        return polish, cavity, third
    return fn


def _slate(ctx):
    """The graphite slate: a mottled cleft surface with fine lighter flecks, matte, the cleft relief in the bump."""
    mat = K.finish_copy(ctx, FINISH_PLATE, "UnbrokenSlate")
    t = K.Tree(mat)
    _, cavity, _ = t.mask()
    rgba = K.base_rgba(mat)
    base_rough = t.bsdf.inputs["Roughness"].default_value
    mott = t.remap(t.noise(45.0, detail=6.0, rough=0.62), 0.86, 1.14)
    fleck = t.remap(t.noise(900.0, detail=1.0), 0.0, 0.12, 0.6, 0.7)
    value = t.math("MULTIPLY", mott, t.math("ADD", 1.0, fleck))
    value = t.math("MULTIPLY", value, t.lerp(1.0, 0.55, cavity))
    t.set(t.bsdf.inputs["Base Color"], t.tint(rgba, value))
    t.set(t.bsdf.inputs["Roughness"], t.lerp(t.remap(t.noise(120.0, detail=3.0), base_rough - 0.1, base_rough + 0.06),
                                             0.92, cavity))
    cleft = t.noise((260.0, 600.0, 110.0), detail=7.0, rough=0.65)  # layers streaked along b (Blender z)
    t.bump(cleft, 0.45, 0.004)
    return mat


def _steel(ctx, d):
    hx, hy = ctx.studs(d.hx), ctx.studs(d.hy)

    def lines(t):
        side, _ = K.rect_mitre(t, hx, hy, SEAM_LINE)
        along_b = t.noise((BRUSH_SCALE, BRUSH_SCALE, BRUSH_SCALE / 60), detail=2.0)  # side bars: lines along b
        along_a = t.noise((BRUSH_SCALE / 60, BRUSH_SCALE, BRUSH_SCALE), detail=2.0)  # top and bottom: along a
        return t.lerp(along_a, along_b, side)

    def seam(t):
        return K.rect_mitre(t, hx, hy, SEAM_LINE)[1]

    mat, _ = K.metal_finish(ctx, FINISH_FRAME, "UnbrokenSteel", polish_rough=0.08, brushed_rough=0.30,
                            cavity_dark=0.45, polish_bright=1.08, mottle=0.03, brush_bump=0.12, lines=lines,
                            extra_cavity=seam)
    return mat


def build(ctx):
    d = _Dims(ctx)
    plate, keyline, frame = _plate(ctx, d), _keyline(ctx, d), _frame(ctx, d)
    slash, slash_centre, slash_v = _slash(ctx, d)
    red, _ = K.enamel_finish(ctx, FINISH_SLASH, "UnbrokenRed", depth=0.16, edge_glow=0.0, mottle=0.03,
                             polish_bright=1.06, gloss=0.08)
    steel = _steel(ctx, d)
    mats = {SLOT_PLATE: _slate(ctx), SLOT_STEEL: steel, SLOT_RED: red}
    for o, slot in ((plate, SLOT_PLATE), (keyline, SLOT_STEEL), (frame, SLOT_STEEL), (slash, SLOT_RED)):
        for k in sorted(mats):  # every part carries the three slots, so the join keeps the indices
            o.data.materials.append(mats[k])
        for p in o.data.polygons:
            p.material_index = slot
    for o in (plate, keyline, frame, slash):
        geometry.bevel(o, ctx.studs(BEVEL), segments=2)
        o.matrix_world = K.PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, [plate, keyline, frame, slash])
    K.clean_mesh(mesh)
    geometry.smooth(mesh)
    K.write_mask(mesh, _mask(d, slash_centre, slash_v), ctx.unit)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS, MAP_NORMAL))]
