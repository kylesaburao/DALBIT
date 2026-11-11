"""chopsticks_red_lacquer: a pair of red lacquer chopsticks with a black lacquer end cap on each grip and a fine
turned brass line behind it. Each stick is one lofted bar (flat underside, generously rounded top, fine tip); the cap
is a sleeve over the grip end with a small lip where it meets the line, domed at its outer end. Two textured meshes:
- RedLacquerChopsticks: colour map (the red and the black lacquer each in a slow deep drift of value, faint brush
  lines, a lighter sheen on the edges); uniform plastic surface.
- BrassLine: colour map (brass in a soft value drift, rubbed brighter on its crown); uniform metal surface."""
from items import _chop_kit as K
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: cap and line", (-0.45, 0.015, 0.0), 0.2, 25, 40),
    ("grip, top", (-0.4, 0.02, 0.0), 0.24, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

MESH, LINE_MESH = "RedLacquerChopsticks", "BrassLine"
STATION = 0.012
CORNER, CORNER_SEGMENTS = 0.42, 5
CAP_DOME = ((0.0, 0.78), (0.003, 0.9), (0.008, 0.97), (0.016, 1.0))  # (distance from the cap's outer end, scale)
CAP_LIP = ((0.0, 1.0), (0.0025, 1.0), (0.004, 0.975))  # (distance from the cap's inner end, scale): a small lip
CAP_STEPS = 12
LINE_CORNER, LINE_SEGMENTS = 0.42, 5
RED_SLOT, CAP_SLOT = 0, 1


def _cap(ctx, name, piece):
    """The end cap: the piece's extent, rounded section, a lip at its inner end, domed at its outer end."""
    sx, sy, sz = piece["size"]
    cx, cy, cz = piece["cf"]["pos"]
    x0, x1 = cx - sx / 2, cx + sx / 2
    xs = {round(x0 + d, 5) for d, _ in CAP_DOME} | {round(x1 - d, 5) for d, _ in CAP_LIP}
    xs |= {round(x0 + sx * i / CAP_STEPS, 5) for i in range(CAP_STEPS + 1)}
    rows = []
    for x in sorted(xs):
        s = K.ramp(CAP_DOME, x - x0)
        if x1 - x <= CAP_LIP[-1][0]:
            s *= K.ramp(CAP_LIP, x1 - x)
        elif x - x0 > CAP_DOME[-1][0]:
            s *= CAP_LIP[-1][1]
        rows.append((x, cz, sz * s, sy * s, cy - sy / 2))
    return K.loft(ctx, name, rows, lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS))


def _brass(mat):
    t = K.Tex(mat)
    drift = t.noise(t.coords(offset=(1.3, 0.2, 0.8)), 60.0, 4.0, 0.5)
    wear = t.wear()
    t.colour(t.mul(t.remap(drift, 0.3, 0.7, 0.9, 1.05), t.math("MULTIPLY_ADD", wear, 0.14, 1.0)),
             t.remap(drift, 0.3, 0.7, 1.05, 0.95))


def build(ctx):
    body_p = K.pieces(ctx, "Grip")
    cap_p, line_p = K.pieces(ctx, "Cap"), K.pieces(ctx, "Line")
    red, black = ctx.material(body_p[0]["finish"]), ctx.material(cap_p[0]["finish"])
    brass = ctx.material(line_p[0]["finish"])
    knots = K.stick_knots(ctx)
    parts = [K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION),
                    lambda w, h, x: K.rounded_profile(w, h, CORNER, CORNER_SEGMENTS)) for i, g in enumerate(body_p)]
    for p in cap_p:
        parts.append(K.paint(_cap(ctx, "Cap", p), CAP_SLOT))
    for o in parts:
        o.data.materials.append(red)
        o.data.materials.append(black)
    mesh = K.finish_mesh(MESH, parts, (red, black))
    rough, metal = K.surface(ctx, body_p[0]["finish"])
    for m in (red, black):
        # the finishes differ only in reflectance: the mesh has one uniform surface, the body finish's
        K.set_surface(m, rough, metal)
    K.lacquer(red)
    K.lacquer(black, depth=(0.88, 1.12), edge=0.3)

    lines = [K.collar(ctx, "Line", p, knots, LINE_CORNER, LINE_SEGMENTS, steps=10, shoulder=0.35) for p in line_p]
    line_mesh = K.finish_mesh(LINE_MESH, lines, (brass,))
    lr, lm = K.surface(ctx, line_p[0]["finish"])
    K.set_surface(brass, lr, lm)
    _brass(brass)
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough}),
            ctx.tag(line_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: lm, MAP_ROUGHNESS: lr})]
