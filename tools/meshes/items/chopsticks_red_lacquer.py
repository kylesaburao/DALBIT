"""chopsticks_red_lacquer: a pair of red lacquer chopsticks with a black lacquer end cap on each grip and a fine
brass line behind it. Each stick is one lofted bar (flat underside, generously rounded top, fine tip); the cap is a
domed cup over the grip end. Two textured meshes: the lacquer (red body and black cap, colour map, uniform plastic
surface) and the brass lines (colour map, uniform metal surface)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("grip: cap and line", (-0.45, 0.015, 0.0), 0.2, 25, 40),
    ("grip, top", (-0.4, 0.02, 0.0), 0.24, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH, LINE_MESH = "RedLacquerChopsticks", "BrassLine"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.42, 4
CAP_DOME = ((0.0, 0.8), (0.004, 0.93), (0.012, 1.0))  # (distance from the cap's outer end, section scale)
LINE_BEVEL = 0.0015
RED_SLOT, CAP_SLOT = 0, 1


def _cap(ctx, name, piece):
    """The end cap: the piece's extent, rounded section, domed at its outer end, open to the body at the inner end."""
    sx, sy, sz = piece["size"]
    cx, cy, cz = piece["cf"]["pos"]
    x0, x1 = cx - sx / 2, cx + sx / 2
    xs = sorted({round(x0 + d, 5) for d, _ in CAP_DOME} | {round(x0 + sx * i / 8, 5) for i in range(9)})
    rows = []
    for x in xs:
        s = F.ramp(CAP_DOME, x - x0)
        rows.append((x, cz, sz * s, sy * s, cy - sy * s / 2))
    return F.loft(ctx, name, rows, lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))


def build(ctx):
    body_p = F.pieces(ctx, "Grip")
    red, black = ctx.material(body_p[0]["finish"]), ctx.material(F.pieces(ctx, "Cap")[0]["finish"])
    brass = ctx.material(F.pieces(ctx, "Line")[0]["finish"])
    knots = F.stick_knots(ctx)
    parts = [F.loft(ctx, "Stick%d" % i, F.stick_rows(knots, g["cf"]["pos"][2], STATION),
                    lambda w, h, x: F.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    for p in F.pieces(ctx, "Cap"):
        parts.append(F.paint(_cap(ctx, "Cap", p), CAP_SLOT))
    for o in parts:
        o.data.materials.append(red)
        o.data.materials.append(black)
    mesh = F.finish_mesh(MESH, parts, (red, black))
    rough, metal = F.surface(ctx, body_p[0]["finish"])
    for m, f in ((red, body_p[0]["finish"]), (black, F.pieces(ctx, "Cap")[0]["finish"])):
        # the finishes differ only in reflectance: the mesh has one uniform surface, the body finish's
        F.set_surface(m, rough, metal)

    lines = [F.box(ctx, "Line", p, LINE_BEVEL) for p in F.pieces(ctx, "Line")]
    line_mesh = F.finish_mesh(LINE_MESH, lines, (brass,))
    lr, lm = F.surface(ctx, F.pieces(ctx, "Line")[0]["finish"])
    F.set_surface(brass, lr, lm)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough}),
            ctx.tag(line_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: lm, MAP_ROUGHNESS: lr})]
