"""chopsticks_lacquer: a pair of black lacquer chopsticks with mother-of-pearl: three diamond shell plates set into
each grip's top, following its rounded crown and standing a hair proud, and a turned nacre collar. Each stick is one
lofted bar (flat underside, generously rounded top, fine tip).

One textured mesh, LacquerChopsticks, colour map only: the lacquer in a slow deep drift of value with faint brush
lines and a lighter sheen on its edges; the shell in thin layered bands and patches of shimmer (value and saturation
of the Nacre finish only). Lacquer and nacre are both glossy plastic, so metalness and roughness are uniform."""
import math

from items import _chop_kit as K
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: inlays and collar", (-0.32, 0.015, 0.0), 0.34, 25, 50),
    ("grip, top", (-0.37, 0.02, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH = "LacquerChopsticks"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.42, 4
INLAY_PROUD, INLAY_DEPTH = 0.0005, 0.0012  # item units: a shell plate's face above the lacquer, its depth below
COLLAR_BEAD = 0.03  # the collar's crown swells this much (fraction) at its middle
BODY_SLOT, NACRE_SLOT = 0, 1


def build(ctx):
    body_p = K.pieces(ctx, "Grip")
    band_p = K.pieces(ctx, "Band")
    lacquer, nacre = ctx.material(body_p[0]["finish"]), ctx.material(band_p[0]["finish"])
    knots = K.stick_knots(ctx)
    parts = [K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION),
                    lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    for p in band_p:
        parts.append(K.paint(K.collar(ctx, "Band", p, knots, CORNER, CORNER_SEGMENTS, steps=14,
                                      crown=lambda t: 1.0 - COLLAR_BEAD + COLLAR_BEAD * math.sin(math.pi * t)),
                             NACRE_SLOT))
    for p in K.pieces(ctx, "Inlay"):
        parts.append(K.paint(K.inlay_plate(ctx, "Inlay", p, knots, CORNER, INLAY_PROUD, INLAY_DEPTH), NACRE_SLOT))
    for o in parts:
        o.data.materials.append(lacquer)
        o.data.materials.append(nacre)
    mesh = K.finish_mesh(MESH, parts, (lacquer, nacre))
    rough, metal = K.surface(ctx, body_p[0]["finish"])
    for m in (lacquer, nacre):
        # the finishes differ only in reflectance: the mesh has one uniform surface, the body finish's
        K.set_surface(m, rough, metal)
    K.lacquer(lacquer)
    K.nacre(nacre)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
