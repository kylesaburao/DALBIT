"""UNBROKEN LIGHTSTICK (HAND, held in the left fist): a concert lightstick, a slate-graphite handle with fine ring
grooves and two steel accent bands, a diamond-knurled brushed-steel grip sleeve, a stepped steel collar with a bezel
lip, a steel butt cap with an eyelet and a braided graphite wrist loop, and a fluted signal-red head with a rounded top
that glows on the beat.

Three meshes: UnbrokenHandle (textured: graphite handle and wrist loop; colour (mineral speckle, faint banding, darker
grooves and braid cuts); uniform values of Slate), UnbrokenSteel (textured: sleeve, accent bands, butt cap, eyelet and
collar; colour and roughness: brushed along the stick, a soft patina, knurl peaks and handled edges rubbed bright and
smooth, the cuts between them dark and rough; uniform metalness of Metal) and UnbrokenHead (glow, finish SignalGlow: the
head, which the game pulses; the game draws it unlit, so its flutes are cut crisp enough to show in the silhouette).

The shared lightstick body comes from items/_hand_kit.py, built stick-local from the dumped pieces and placed with the
dumped stick direction, so the handle sits in the fist where the parts' does."""
import math

from items import _hand_kit as kit
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views: (label, centre, framed width, azimuth, elevation), item units. Centres lie on the stick at the given s.
DETAILS = (
    ("head", (0.0, 0.18, -0.74), 0.4, 30, 20),
    ("grip sleeve", (0.0, 0.07, -0.41), 0.3, 25, 25),
    ("butt and loop", (0.0, -0.14, 0.15), 0.3, 35, 25),
    ("collar", (0.0, 0.115, -0.55), 0.25, 40, 20),
)

HANDLE, STEEL, HEAD = "UnbrokenHandle", "UnbrokenSteel", "UnbrokenHead"
HEAD_SEGMENTS = 72  # six samples per flute
HEAD_FLUTES = 12  # flutes round the head
HEAD_FLUTE_DEPTH = 0.007  # radius change from crest to trough, item units: enough to scallop the unlit silhouette
HEAD_FLUTE_END = 0.03  # item units under the dome over which the flutes ease out
HEAD_RINGS = 10  # rows of stations across the dome
HEAD_BASE_CHAMFER = 0.01
HEAD_LIP = 0.008  # the plain band at the head's base before the flutes start
COLLAR_SHOULDER = 0.012  # the collar's stepped shoulder above its neck


def _head(ctx, st):
    """The glowing head: crisp flutes (rounded troughs, sharp-ish crests) on a cylinder from the collar to the Glow
    piece's far end, a plain lip at the base, the flutes easing out just under a smooth dome to the GlowTop ball's far
    side."""
    s0, s1 = st.span(ctx, "Glow")
    r = st.radius(ctx, "Glow")
    top_r = kit._piece(ctx, "GlowTop")[0]["size"][1] / 2

    def flute(base, mask):
        def rf(th):
            x = (HEAD_FLUTES * th / (2 * math.pi)) % 1.0
            trough = math.sin(math.pi * x) ** 0.6  # 0 at a crest, 1 mid-flute
            return base - HEAD_FLUTE_DEPTH * mask * trough
        return rf

    stations = [(s0, flute(r - HEAD_BASE_CHAMFER, 0.0)), (s0 + 0.004, flute(r, 0.0)), (s0 + HEAD_LIP, flute(r, 0.0)),
                (s0 + HEAD_LIP + 0.008, flute(r, 1.0)), (s1 - HEAD_FLUTE_END, flute(r, 1.0)),
                (s1 - HEAD_FLUTE_END * 0.4, flute(r, 0.35)), (s1, flute(r, 0.0))]
    for k in range(1, HEAD_RINGS):
        a = (math.pi / 2) * k / HEAD_RINGS
        stations.append((s1 + top_r * math.sin(a), flute(top_r * math.cos(a) + 1e-5, 0.0)))
    stations.append((s1 + top_r, lambda th: 1e-5))
    return kit.revolve_fn(HEAD, stations, HEAD_SEGMENTS, ctx.unit)


def _collar(ctx, st, mat):
    """A short stepped ring under the head: a neck, a shoulder, and a bezel lip the head sits in. Its rims rubbed."""
    u = ctx.unit
    cs0, cs1 = st.span(ctx, "Collar")
    cr = st.radius(ctx, "Collar")
    hr = st.radius(ctx, "Glow")
    neck = cr - COLLAR_SHOULDER
    obj = kit.lathe_u("Collar", [
        (0, cs0), (neck - 0.006, cs0), (neck, cs0 + 0.004), (neck, cs0 + 0.012), (cr - 0.004, cs0 + 0.014),
        (cr, cs0 + 0.017), (cr, cs1 - 0.014), (cr - 0.003, cs1 - 0.012), (cr - 0.003, cs1 - 0.01), (cr, cs1 - 0.008),
        (hr * 0.92, cs1 - 0.003), (hr * 0.9, cs1), (0, cs1)], u, kit.STICK_SEGMENTS)
    obj.data.materials.append(mat)
    kit.write_attrs(obj, mask=lambda c: -0.9 if abs(math.hypot(c.x, c.y) - (cr - 0.003) * u) < 0.001 * u
                    else (0.7 if math.hypot(c.x, c.y) > (cr - 0.001) * u else 0.0))
    return obj


def build(ctx):
    st = kit.Stick(ctx)
    mat_graphite = ctx.material(kit._piece(ctx, "Handle")[0]["finish"])
    mat_steel = ctx.material(kit._piece(ctx, "Grip")[0]["finish"])
    mat_head = ctx.material(kit._piece(ctx, "Glow")[0]["finish"])
    kit.slate(mat_graphite)
    kit.metal(mat_steel)

    graphite = [kit.stick_handle(ctx, st, mat_graphite), kit.stick_loop(ctx, st, mat_graphite)]
    steel = [*kit.stick_bands(ctx, st, mat_steel), kit.stick_sleeve(ctx, st, mat_steel), kit.stick_cap(ctx, st, mat_steel),
             kit.stick_eyelet(ctx, st, mat_steel), _collar(ctx, st, mat_steel)]
    handle_obj = kit.finish_mesh(HANDLE, graphite, weighted=False)
    steel_obj = kit.finish_mesh(STEEL, steel, weighted=False)  # the knurl's flat faces kept
    head_obj = _head(ctx, st)
    head_obj.data.materials.append(mat_head)

    slate = kit.mean_surface(ctx, [kit._piece(ctx, "Handle")[0]["finish"]])
    steel_metal = kit.mean_surface(ctx, [kit._piece(ctx, "Grip")[0]["finish"]])[1]
    out = [ctx.tag(handle_obj, KIND_TEXTURED, uniform={MAP_ROUGHNESS: slate[0], MAP_METALNESS: slate[1]}),
           ctx.tag(steel_obj, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: steel_metal}),
           ctx.tag(head_obj, KIND_GLOW, glow_finish=kit._piece(ctx, "Glow")[0]["finish"])]
    return st.place(out)
