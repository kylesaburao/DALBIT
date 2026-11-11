"""chopsticks_lacquer: a pair of black lacquer chopsticks with mother-of-pearl: three raised diamond inlays down each
grip and a pearl band. Each stick is one lofted bar (flat underside, generously rounded top, fine tip). One textured
mesh, colour map only: lacquer and nacre are both glossy plastic, so metalness and roughness are uniform."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("grip: inlays and band", (-0.32, 0.015, 0.0), 0.34, 25, 50),
    ("grip, top", (-0.37, 0.02, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH = "LacquerChopsticks"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.42, 4
INLAY_BEVEL, BAND_BEVEL = 0.0017, 0.0045
BODY_SLOT, NACRE_SLOT = 0, 1


def build(ctx):
    body_p = F.pieces(ctx, "Grip")
    lacquer, nacre = ctx.material(body_p[0]["finish"]), ctx.material(F.pieces(ctx, "Band")[0]["finish"])
    knots = F.stick_knots(ctx)
    parts = [F.loft(ctx, "Stick%d" % i, F.stick_rows(knots, g["cf"]["pos"][2], STATION),
                    lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    for name, bevel in (("Band", BAND_BEVEL), ("Inlay", INLAY_BEVEL)):
        for p in F.pieces(ctx, name):
            parts.append(F.paint(F.box(ctx, name, p, bevel), NACRE_SLOT))
    for o in parts:
        o.data.materials.append(lacquer)
        o.data.materials.append(nacre)
    mesh = F.finish_mesh(MESH, parts, (lacquer, nacre))
    rough, metal = F.surface(ctx, body_p[0]["finish"])
    for m, f in ((lacquer, body_p[0]["finish"]), (nacre, F.pieces(ctx, "Band")[0]["finish"])):
        # the finishes differ only in reflectance: the mesh has one uniform surface, the body finish's
        F.set_surface(m, rough, metal)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
