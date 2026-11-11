"""chopsticks_titanium_2100: a pair of machined black titanium chopsticks: each stick a lofted bar with a flat
underside and chamfered (faceted) section, a stainless ring at the grip and a lit tip. Two meshes: the metal (black
titanium and the stainless ring, colour map, uniform metal surface) and the lit tip (a glow mesh, untextured, the
game lights it)."""
from items import _batch4_forms as F
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("grip: ring", (-0.13, 0.015, 0.0), 0.24, 25, 45),
    ("lit tips", (0.44, 0.012, 0.0), 0.2, 25, 40),
    ("tips, top", (0.44, 0.012, 0.0), 0.2, 0, 80),
)

MESH, LIT_MESH = "TitaniumChopsticks", "TitaniumTip"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.3, 1  # one segment: a straight chamfer, so the section is a machined octagon
RING_BEVEL = 0.003
LIT_ROUND = ((0.0, 0.35), (0.004, 0.8), (0.012, 1.0))  # (distance from the tip end, section scale)
BODY_SLOT, RING_SLOT = 0, 1
SHARP = 0.5  # radians: chamfer facets stay crisp


def _lit(ctx, name, piece, body_w_h):
    """The lit tip: the piece's extent, tapering from its full section to a rounded point at the stick's end."""
    sx, sy, sz = piece["size"]
    cx, cy, cz = piece["cf"]["pos"]
    x0, x1 = cx - sx / 2, cx + sx / 2
    xs = sorted({round(x0 + sx * i / 10, 5) for i in range(11)} | {round(x1 - d, 5) for d, _ in LIT_ROUND})
    rows = []
    for x in xs:
        taper = 1.0 - 0.45 * (x - x0) / sx  # narrows toward the end like the stick
        s = taper * F.ramp(LIT_ROUND, x1 - x)
        rows.append((x, cz, sz * s, sy * s, cy - sy * s / 2))
    return F.loft(ctx, name, rows, lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))


def build(ctx):
    body_p = F.pieces(ctx, "Grip")
    black, steel = ctx.material(body_p[0]["finish"]), ctx.material(F.pieces(ctx, "Ring")[0]["finish"])
    lit_p = F.pieces(ctx, "Lit")
    lit_x0 = min(p["cf"]["pos"][0] - p["size"][0] / 2 for p in lit_p) + 0.002  # the body runs just into the lit tip
    knots = F.stick_knots(ctx)
    parts = [F.loft(ctx, "Stick%d" % i, F.stick_rows(knots, g["cf"]["pos"][2], STATION, x_end=lit_x0),
                    lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    for p in F.pieces(ctx, "Ring"):
        parts.append(F.paint(F.box(ctx, "Ring", p, RING_BEVEL), RING_SLOT))
    for o in parts:
        o.data.materials.append(black)
        o.data.materials.append(steel)
    mesh = F.finish_mesh(MESH, parts, (black, steel), sharp=SHARP)
    rough, metal = F.surface(ctx, body_p[0]["finish"])
    for m, f in ((black, body_p[0]["finish"]), (steel, F.pieces(ctx, "Ring")[0]["finish"])):
        # the finishes differ only in reflectance: the mesh has one uniform surface, the body finish's
        F.set_surface(m, rough, metal)

    lit_finish = lit_p[0]["finish"]
    lit = ctx.material(lit_finish)
    tips = [_lit(ctx, "Lit", p, None) for p in lit_p]
    lit_mesh = F.finish_mesh(LIT_MESH, tips, (lit,), sharp=SHARP)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough}),
            ctx.tag(lit_mesh, KIND_GLOW, glow_finish=lit_finish)]
