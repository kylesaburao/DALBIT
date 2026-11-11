"""chopsticks_bangjja_brass: a pair of flat bangjja (Korean brass) chopsticks. Each stick is one lofted bar, flat
underside, softly rounded top, tapering to a fine tip; two raised darker-brass bands near the grip end and three
slanted raised tally marks on its top. One textured mesh, colour map only: brass is one metalness and one roughness
(uniform); the bands and marks take the BrassShade colour from the dump."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("grip: marks and bands", (-0.32, 0.01, 0.0), 0.3, 25, 50),
    ("grip, top", (-0.32, 0.015, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH = "BangjjaChopsticks"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.28, 4
BAND_BEVEL, MARK_BEVEL = 0.0035, 0.0009
BODY_SLOT, SHADE_SLOT = 0, 1


def build(ctx):
    body_p = F.pieces(ctx, "Grip")
    brass, shade = ctx.material(body_p[0]["finish"]), ctx.material(F.pieces(ctx, "Band")[0]["finish"])
    knots = F.stick_knots(ctx)
    parts = []
    for i, g in enumerate(body_p):
        s = F.loft(ctx, "Stick%d" % i, F.stick_rows(knots, g["cf"]["pos"][2], STATION),
                                    lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))
        parts.append(s)
    for name, bevel in (("Band", BAND_BEVEL), ("Mark", MARK_BEVEL)):
        for p in F.pieces(ctx, name):
            parts.append(F.paint(F.box(ctx, name, p, bevel), SHADE_SLOT))
    for o in parts:
        o.data.materials.append(brass)
        o.data.materials.append(shade)
    mesh = F.finish_mesh(MESH, parts, (brass, shade))
    rough, metal = F.surface(ctx, body_p[0]["finish"])
    F.set_surface(brass, rough, metal)
    rs, ms = F.surface(ctx, F.pieces(ctx, "Band")[0]["finish"])
    F.set_surface(shade, rs, ms)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
