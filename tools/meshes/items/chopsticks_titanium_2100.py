"""chopsticks_titanium_2100: a pair of machined matte black titanium chopsticks: each stick a lofted bar with a flat
underside and a chamfered (octagonal) section, three turned grooves cut round the grip end, a knurled grip between them
and the stainless ring, the ring itself chamfered with a V groove round its middle, and a lit tip. Two meshes:
- TitaniumChopsticks (textured):
  - colour: bead-blasted black titanium in a fine value grain, the bare machined edges and knurl peaks lighter; the
    stainless ring brushed round its circumference.
  - normal: the diamond knurl on the grip, the blast grain, the ring's brushing.
  - roughness: matte blasted titanium against the polished steel ring and the burnished edges.
  Metalness is one value (uniform swatch).
- TitaniumTip (glow): the lit tip, untextured; the game lights it."""
import math

from items import _chop_kit as K
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: grooves and knurl", (-0.4, 0.015, 0.0), 0.24, 25, 45),
    ("ring", (-0.13, 0.015, 0.0), 0.16, 25, 45),
    ("lit tips", (0.44, 0.012, 0.0), 0.2, 25, 40),
)

MESH, LIT_MESH = "TitaniumChopsticks", "TitaniumTip"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.3, 1  # one segment: a straight chamfer, so the section is a machined octagon
GROOVES = (0.03, 0.042, 0.054)  # item units from the grip end: the turned grooves
GROOVE_HALF, GROOVE_DEPTH = 0.0022, 0.09  # a groove's half-width (item units) and depth (section fraction)
KNURL_FROM = 0.064  # item units from the grip end to the knurl's start
KNURL_TO_RING = 0.03  # item units: the knurl stops this far short of the ring
RING_GROOVE = (0.5, 0.09, 0.05)  # (t, half-width fraction, depth fraction): the V groove round the ring
LIT_ROUND = ((0.0, 0.35), (0.004, 0.8), (0.012, 1.0))  # (distance from the tip end, section scale)
LIT_STEPS = 12
BODY_SLOT, RING_SLOT = 0, 1
SHARP = 0.5  # radians: chamfer facets stay crisp
# surface (studs)
KNURL_PITCH = 0.0032
KNURL_RELIEF = 0.0003
BLAST = 2600.0
BLAST_RELIEF = 0.00003
BRUSH_RELIEF = 0.00004
TI_ROUGH, STEEL_ROUGH = 0.48, 0.16  # matte blasted titanium, polished stainless


def _lit(ctx, name, piece):
    """The lit tip: the piece's extent, tapering from its full section to a rounded point at the stick's end."""
    sx, sy, sz = piece["size"]
    cx, cy, cz = piece["cf"]["pos"]
    x0, x1 = cx - sx / 2, cx + sx / 2
    xs = sorted({round(x0 + sx * i / LIT_STEPS, 5) for i in range(LIT_STEPS + 1)}
                | {round(x1 - d, 5) for d, _ in LIT_ROUND})
    rows = []
    for x in xs:
        taper = 1.0 - 0.45 * (x - x0) / sx  # narrows toward the end like the stick
        s = taper * K.ramp(LIT_ROUND, x1 - x)
        rows.append((x, cz, sz * s, sy * s, cy - sy * s / 2))
    return K.loft(ctx, name, rows, lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))


def _grooved(x0):
    def shape(x):
        d = min(abs(x - (x0 + g)) for g in GROOVES)
        s = 1.0 - GROOVE_DEPTH * max(0.0, 1.0 - d / GROOVE_HALF) if d < GROOVE_HALF else 1.0
        return s, s
    return shape


def _titanium(ctx, mat, x0, ring_x):
    t = K.Tex(mat)
    u = ctx.unit
    x = t.axis("X")
    knurl_zone = t.mul(t.remap(x, (x0 + KNURL_FROM) * u, (x0 + KNURL_FROM) * u + KNURL_PITCH),
                       t.remap(x, (ring_x - KNURL_TO_RING) * u - KNURL_PITCH, (ring_x - KNURL_TO_RING) * u, 1.0, 0.0))
    yz = t.add(t.axis("Y"), t.axis("Z"))
    k1 = t.math("ABSOLUTE", t.math("SINE", t.mul(t.add(x, yz), math.pi / KNURL_PITCH)))
    k2 = t.math("ABSOLUTE", t.math("SINE", t.mul(t.math("SUBTRACT", x, yz), math.pi / KNURL_PITCH)))
    knurl = t.mul(t.mul(k1, k2), knurl_zone)  # 0..1 pyramids
    blast = t.noise(t.coords(), BLAST, 2.0, 0.5)
    grain = t.noise(t.coords(offset=(0.7, 2.6, 1.4)), 25.0, 4.0, 0.5)
    wear = t.wear()
    value = t.mul(t.mul(t.remap(blast, 0.35, 0.65, 0.9, 1.08), t.remap(grain, 0.3, 0.7, 0.93, 1.06)),
                  t.add(1.0, t.mul(wear, 0.45), t.mul(knurl, 0.3)))
    t.colour(value)
    t.roughness(t.add(t.remap(blast, 0.35, 0.65, TI_ROUGH - 0.05, TI_ROUGH + 0.05), t.mul(wear, -0.16),
                      t.mul(knurl, -0.1)))
    t.bump(t.add(knurl, t.mul(blast, BLAST_RELIEF / KNURL_RELIEF)), KNURL_RELIEF)


def _steel(mat):
    t = K.Tex(mat)
    brush = t.noise(t.coords((2400.0, 3.0, 3.0)), 1.0, 2.0, 0.5)  # round the ring: varies along the stick only
    wear = t.wear()
    t.colour(t.mul(t.remap(brush, 0.35, 0.65, 0.93, 1.05), t.math("MULTIPLY_ADD", wear, 0.08, 1.0)))
    t.roughness(t.add(t.remap(brush, 0.35, 0.65, STEEL_ROUGH - 0.04, STEEL_ROUGH + 0.05), t.mul(wear, -0.04)))
    t.bump(brush, BRUSH_RELIEF)


def build(ctx):
    body_p = K.pieces(ctx, "Grip")
    ring_p = K.pieces(ctx, "Ring")
    black, steel = ctx.material(body_p[0]["finish"]), ctx.material(ring_p[0]["finish"])
    lit_p = K.pieces(ctx, "Lit")
    lit_x0 = min(p["cf"]["pos"][0] - p["size"][0] / 2 for p in lit_p) + 0.002  # the body runs just into the lit tip
    knots = K.stick_knots(ctx)
    x0 = knots[0][0]
    extra = [x0 + g + d * GROOVE_HALF for g in GROOVES for d in (-1, -0.5, 0, 0.5, 1)]
    parts = [K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION / 2, x_end=lit_x0, extra=extra,
                                                    shape=_grooved(x0)),
                    lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    c, hw, dp = RING_GROOVE

    def vgroove(t):
        return 1.0 - dp * max(0.0, 1.0 - abs(t - c) / hw)

    for p in ring_p:
        parts.append(K.paint(K.collar(ctx, "Ring", p, knots, CORNER, CORNER_SEGMENTS, steps=20, shoulder=0.2,
                                      crown=vgroove), RING_SLOT))
    for o in parts:
        o.data.materials.append(black)
        o.data.materials.append(steel)
    mesh = K.finish_mesh(MESH, parts, (black, steel), sharp=SHARP)
    _, metal = K.surface(ctx, body_p[0]["finish"])
    K.set_surface(black, TI_ROUGH, metal)
    K.set_surface(steel, STEEL_ROUGH, metal)
    _titanium(ctx, black, x0, ring_p[0]["cf"]["pos"][0] - ring_p[0]["size"][0] / 2)
    _steel(steel)

    lit_finish = lit_p[0]["finish"]
    lit = ctx.material(lit_finish)
    lit_mesh = K.finish_mesh(LIT_MESH, [_lit(ctx, "Lit", p) for p in lit_p], (lit,), sharp=SHARP)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal}),
            ctx.tag(lit_mesh, KIND_GLOW, glow_finish=lit_finish)]
