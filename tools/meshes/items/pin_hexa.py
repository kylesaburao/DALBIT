"""HEXA PIN (PIN slot; "a black hexagon, a red edge round its corners and a red centre").

One mesh, two glossy hard-coat finishes and no metal: colour map only, with a uniform metalness and roughness (a shared
swatch). A black lacquer hexagon whose field carries two fine engraved hexagonal lines and a raised chamfered inner
panel, a raised mitred red frame cut with crisp facets (outer chamfer, flat band, inner chamfer, the mitre seams at the
six corners), and a domed red cabochon in a red collar at the centre.

The colour map carries the depth: the black field deepens away from the frame and darkens in the engraved lines and at
the frame's foot, the chamfers catch light, the red band deepens toward its middle with its mitre seams drawn in, and
the cabochon glows at its crown and deepens at its rim.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

from . import _pin_kit as K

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
SLOT_BLACK, SLOT_RED = 0, 1

SIDES = 6
PANEL_INSET = 0.0150  # the raised black panel's apothem sits this far inside the red frame's inner edge
PANEL_RISE = 0.0020  # its height above the field's foot
SLOPE = 0.0010  # the field falls this far from the red frame to the panel's foot
BACK_CHAMFER = 0.0012
GROOVES = (0.0042, 0.0084)  # engraved lines, this far inside the frame's inner edge
GROOVE_W, GROOVE_D = 0.0012, 0.0006
FRAME_CHAMFER = 0.0018  # the frame's outer and inner facets, across and up
FRAME_WALL = 0.0035  # the frame's straight walls above its base
COLLAR_W, COLLAR_RISE = 0.0018, 0.0028  # the cabochon's collar: radial width, height above the panel
DOME_STEPS = 10
STONE_SIDE = 0.0012  # the cabochon's straight side above the panel
BEVEL = 0.00035  # crisp edge softening, item units
MITRE_LINE = (0.0008, 0.0016)  # studs: a mitre seam's half width, full to faded


class _Dims:
    def __init__(self, ctx):
        hexes = K.piece(ctx, PIECE_HEX)
        slab = max(hexes, key=lambda h: h["size"][2])
        self.apothem = slab["size"][1] / 2
        self.back = -slab["cf"]["pos"][2] - slab["size"][2] / 2
        self.top = -slab["cf"]["pos"][2] + slab["size"][2] / 2
        edge = K.piece(ctx, PIECE_EDGE)[0]
        mid = math.hypot(*edge["cf"]["pos"][:2])
        w, h = edge["size"][2], edge["size"][1]  # radial width, height (the bar's local axes)
        self.frame_base = -edge["cf"]["pos"][2] - h / 2
        self.frame_top = self.frame_base + h
        self.frame_in, self.frame_out = mid - w / 2, mid + w / 2
        self.panel = self.frame_in - PANEL_INSET
        self.foot = self.top - SLOPE
        self.panel_top = self.foot + PANEL_RISE
        centre = K.piece(ctx, PIECE_CENTRE)[0]
        self.stone_r = centre["size"][1] / 2 - COLLAR_W
        self.stone_top = -centre["cf"]["pos"][2] + centre["size"][0] / 2

    def field_c(self, ap):
        """The field's height at apothem ap (it falls from the frame to the panel's foot)."""
        t = (self.frame_in - ap) / (self.frame_in - self.panel - PANEL_RISE)
        return self.top + (self.foot - self.top) * min(max(t, 0.0), 1.0)


def _body(ctx, d):
    a0 = d.apothem
    prof = [(None, d.back), (-BACK_CHAMFER, d.back), (0.0, d.back + BACK_CHAMFER), (0.0, d.top),
            (d.frame_in - a0, d.top)]
    for g in GROOVES:  # engraved V lines across the field
        for ap, dc in ((d.frame_in - g + GROOVE_W / 2, 0.0), (d.frame_in - g, -GROOVE_D), (d.frame_in - g - GROOVE_W / 2, 0.0)):
            prof.append((ap - a0, d.field_c(ap) + dc))
    prof += [(d.panel + PANEL_RISE - a0, d.foot), (d.panel - a0, d.panel_top), (None, d.panel_top)]
    return K.poly_solid("Body", K.regular_polygon(SIDES, a0), prof, ctx.unit)


def _frame(ctx, d):
    base = K.regular_polygon(SIDES, d.frame_in)
    w = d.frame_out - d.frame_in
    wall = d.frame_base + FRAME_WALL
    prof = [(0.0, d.frame_base), (w, d.frame_base), (w, wall), (w - FRAME_CHAMFER, d.frame_top),
            (FRAME_CHAMFER, d.frame_top), (0.0, wall)]
    return K.poly_solid("Frame", base, prof, ctx.unit, closed=True)


def _stone(ctx, d):
    """The collar ring and the domed cabochon, one solid of revolution each."""
    s = ctx.studs
    r, ro = d.stone_r, d.stone_r + COLLAR_W
    collar_top = d.panel_top + COLLAR_RISE
    collar = [(r, d.panel_top - 0.0005), (ro, d.panel_top - 0.0005), (ro, collar_top - COLLAR_W / 2)]
    for i in range(1, 5):
        ang = math.pi * i / 4
        collar.append(((r + ro) / 2 + COLLAR_W / 2 * math.cos(ang), collar_top - COLLAR_W / 2 + COLLAR_W / 2 * math.sin(ang)))
    side = d.panel_top + STONE_SIDE
    dome = [(0.0, d.panel_top - 0.0005), (r, d.panel_top - 0.0005), (r, side)]
    for i in range(1, DOME_STEPS + 1):
        ang = math.pi / 2 * i / DOME_STEPS
        dome.append((r * math.cos(ang), side + (d.stone_top - side) * math.sin(ang)))
    c = geometry.lathe("Collar", [(s(a), s(b)) for a, b in collar], segments=64, closed=True)
    st = geometry.lathe("Stone", [(s(a), s(b)) for a, b in dome], segments=64)
    return c, st


def _mask(d):
    grooves = [d.frame_in - g for g in GROOVES]

    def fn(co, centre, normal, slot):
        ca = K.hex_apothem(centre.x, centre.y)
        polish = cavity = deep = 0.0
        tilt = normal.z
        if slot == SLOT_BLACK:
            if any(abs(ca - g) < GROOVE_W / 2 and centre.z < d.top for g in grooves):
                cavity = 1.0  # an engraved line
            elif centre.z > d.back + BACK_CHAMFER:
                ap = K.hex_apothem(co.x, co.y)
                cavity = 0.6 * K.smoothstep(d.frame_in - 0.003, d.frame_in, ap)  # the frame's foot
                cavity = max(cavity, 0.5 * K.smoothstep(d.panel + PANEL_RISE + 0.002, d.panel + PANEL_RISE, ap)
                             * (1.0 if ap > d.panel else 0.0))  # the panel's foot
                if 0.2 < tilt < 0.95 and ca <= d.panel + PANEL_RISE:
                    polish = 1.0  # the panel's chamfer
                deep = 0.4 + 0.6 * K.smoothstep(d.frame_in, d.panel, ap) if ap > d.panel else 0.25
        else:
            r = math.hypot(co.x, co.y)
            if r < d.stone_r + COLLAR_W + 0.001:  # the collar and the cabochon
                if math.hypot(centre.x, centre.y) < d.stone_r - 1e-4 and centre.z > d.panel_top:
                    deep = 0.8 * (r / d.stone_r) ** 2
                    polish = max(0.0, 1.0 - r / (0.45 * d.stone_r))
                else:
                    polish = 0.6 if tilt > 0.3 else 0.0
            elif 0.2 < tilt < 0.95:
                polish = 1.0  # the frame's facets
            elif tilt >= 0.95:
                ap = K.hex_apothem(co.x, co.y)
                mid = (d.frame_in + d.frame_out) / 2
                deep = 0.5 * (1.0 - abs(ap - mid) / ((d.frame_out - d.frame_in) / 2))
        return polish, cavity, deep
    return fn


def _mitre(d, unit):
    """A shader socket: 1 on the frame's six mitre seams (from each corner's ray, faded), 0 elsewhere."""
    def extra(t):
        tc = t.node("ShaderNodeTexCoord")
        sep = t.node("ShaderNodeSeparateXYZ")
        t.set(sep.inputs["Vector"], tc.outputs["Object"])
        a = t.math("MULTIPLY", sep.outputs["X"], -1.0)  # a = -Blender x, b = Blender z
        b = sep.outputs["Z"]
        theta = t.math("ARCTAN2", b, a)
        phi = t.math("FLOORED_MODULO", theta, math.pi / 3)
        near = t.math("MINIMUM", phi, t.math("SUBTRACT", math.pi / 3, phi))
        r = t.math("SQRT", t.math("ADD", t.math("MULTIPLY", a, a), t.math("MULTIPLY", b, b)))
        dist = t.math("MULTIPLY", r, t.math("SINE", near))
        line = t.remap(dist, 1.0, 0.0, MITRE_LINE[0], MITRE_LINE[1])
        on_frame = t.remap(r, 0.0, 1.0, (d.frame_in - 0.001) * unit, d.frame_in * unit)
        return t.math("MULTIPLY", line, on_frame)
    return extra


def build(ctx):
    d = _Dims(ctx)
    body, frame = _body(ctx, d), _frame(ctx, d)
    collar, stone = _stone(ctx, d)
    rough, metal = materials.SURFACE["SmoothPlastic"]  # the exported swatches; the render uses the same gloss
    black, _ = K.enamel_finish(ctx, FINISH_BLACK, "HexaBlack", depth=0.35, edge_glow=0.15, mottle=0.06,
                               polish_bright=2.2, cavity_dark=0.45, gloss=rough)
    red, _ = K.enamel_finish(ctx, FINISH_RED, "HexaRed", depth=0.14, edge_glow=0.04, mottle=0.04,
                             polish_bright=1.12, cavity_dark=0.5, gloss=rough, extra_cavity=_mitre(d, ctx.unit))
    body.data.materials.append(black)
    for o in (frame, collar, stone):
        o.data.materials.append(red)
    for o in (body, frame, collar):
        geometry.bevel(o, ctx.studs(BEVEL), segments=2)
    parts = [body, frame, collar, stone]
    for o in parts:
        o.matrix_world = K.PIN_TO_BLENDER
    mesh = geometry.join(MESH_NAME, parts)
    K.clean_mesh(mesh)
    geometry.smooth(mesh)
    K.write_mask(mesh, _mask(d), ctx.unit)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
