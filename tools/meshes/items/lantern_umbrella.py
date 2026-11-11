"""LANTERN UMBRELLA (HAND): a Korean oiled-paper umbrella (jiu-san) furled and carried as a cane, a paper lantern
hanging from its tip on a twisted gold cord. Three meshes.

UmbrellaBody (colour and roughness; uniform metalness 0): the walnut crook and grip, the furled paper canopy (hand-folded
pleats of uneven width and depth that twist down its length and narrow to the tip) with a bamboo rib lying in each
valley, and the red tassel (a bead, a wrapped neck and its strands). Roughness is baked because the mesh mixes satin
walnut, glossy oiled paper (rougher in its fold valleys) and the tassel. UmbrellaMetal (colour; uniform metalness 1 and a
mean roughness): the brass collar and tip, the gold strap, the twisted gold cord and the lantern's beaded cap and base.
UmbrellaLantern (glow, finish SignalGlow): the paper lantern, its frame's ribs pressed in as grooves, so the game's glow
reads a ribbed silhouette.

The umbrella hangs along the item's Y axis with the grip at the origin, like its parts version; the shared furled
umbrella (crook, grip, collar, canopy, strap, tip) comes from items/_hand_kit.py. Sizes, heights and positions come
from the dumped pieces."""
import math

import mathutils

from items import _hand_kit as kit
from lib import geometry
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "lantern_umbrella"
BODY_NAME = "UmbrellaBody"
METAL_NAME = "UmbrellaMetal"
LANTERN_NAME = "UmbrellaLantern"

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crook and grip", (0.0, 0.07, -0.07), 0.42, 40, 20),
    ("furled paper and strap", (0.0, -0.45, 0.0), 0.4, 30, 10),
    ("lantern", (0.0, -1.32, 0.0), 0.42, 25, 15),
    ("tip, cord and tassel", (0.0, -1.3, 0.0), 0.6, 60, 5),
)

CANOPY = dict(flutes=14, samples=4, rows=34, depth=0.3, fade=0.12, twist=1.1, pinch=(0.12, 0.02), jitter_depth=0.14,
              jitter_width=0.22, tip_frac=0.22)  # tip_frac: the paper closes to a point at the brass tip
RIB_RADIUS = 0.0028  # item units, a bamboo rib in a valley
RIB_ENDS = (0.04, 0.05)  # item units the rib stops short of the canopy's collar end and of its tip
RIB_SIDES, RIB_ROWS = 4, 10
LANTERN_BANDS = 12  # paper panels between the frame's ribs
LANTERN_GROOVE = 0.045  # a rib groove's depth, fraction of the radius (pressed in, so the silhouette stays in the box)
LANTERN_SEGMENTS = 32
LANTERN_NECK = 0.62  # the paper's radius where it meets the cap and base, over the end steps'
CORD_TWIST = 3  # strands in the gold cord
CORD_SEGMENTS, CORD_ROWS = 12, 14
TASSEL_STRANDS = 16
TASSEL_FLARE = 1.1  # strand end radius over the dumped tassel radius
TASSEL_STRAND_RADIUS = 0.0028  # item units
TASSEL_HEAD = 0.011  # item units: the bead the strands hang from
TASSEL_WRAP = (0.006, 0.014)  # the wrapped neck under the bead: its radius and length, item units


def _ribs(ctx, canopy, material):
    u = ctx.unit
    y0 = canopy.top - RIB_ENDS[0] * u
    y1 = canopy.bottom + RIB_ENDS[1] * u
    prof = geometry.circle_profile(RIB_RADIUS * u, RIB_SIDES)
    objs = []
    for k in range(len(canopy.edges) - 1):
        path = []
        for i in range(RIB_ROWS + 1):
            y = y0 + (y1 - y0) * i / RIB_ROWS
            th = canopy.valley_theta(y, k)
            r, _ = canopy.shape(y, k, 0.42)
            r += RIB_RADIUS * u * 0.4
            path.append((r * math.cos(th), r * math.sin(th), y))
        o = geometry.sweep("Rib", prof, path)
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.materials.append(material)
        kit.write_attrs(o, mask=lambda c: 0.3)
        objs.append(o)
    return objs


def _cord(ctx, pieces, material):
    """The gold cord: three strands twisted round each other, flared into a knot at each end."""
    u = ctx.unit
    c = pieces["Cord"][0]
    h, r, y = c["size"][0] * u / 2, c["size"][1] * u / 2, c["cf"]["pos"][1] * u
    out = []
    for s in range(CORD_TWIST):
        path = []
        for i in range(CORD_ROWS + 1):
            t = i / CORD_ROWS
            a = 2 * math.pi * (s / CORD_TWIST + 2.5 * t)
            rr = r * 0.55 * (1 + 0.5 * math.exp(-((t - 0.0) / 0.08) ** 2) + 0.5 * math.exp(-((t - 1.0) / 0.08) ** 2))
            path.append((rr * math.cos(a), rr * math.sin(a), y + h - 2 * h * t))
        o = geometry.sweep("Cord", geometry.circle_profile(r * 0.5, 5), path)
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.materials.append(material)
        kit.write_attrs(o, mask=lambda cv: 0.2)
        out.append(o)
    return out


def _disc(ctx, piece, material, name, lip_down):
    """A gold cap or base: a low disc with a beaded rim and a raised boss where the cord or tassel meets it."""
    u = ctx.unit
    h, r, y = piece["size"][0] * u / 2, piece["size"][1] * u / 2, piece["cf"]["pos"][1] * u
    sgn = -1 if lip_down else 1  # the boss faces away from the lantern
    prof = [(0, y + sgn * h), (r * 0.22, y + sgn * h), (r * 0.26, y + sgn * h * 0.5), (r * 0.7, y + sgn * h * 0.3),
            (r * 0.9, y + sgn * h * 0.15), (r * 0.97, y + sgn * h * 0.45), (r, y), (r * 0.97, y - sgn * h * 0.45),
            (r * 0.9, y - sgn * h * 0.6), (r * 0.6, y - sgn * h), (0, y - sgn * h)]
    if lip_down:
        prof = prof[::-1]
    return kit.turned(name, prof, material, segments=LANTERN_SEGMENTS,
                      mask=lambda c: 0.8 if math.hypot(c.x, c.y) > r * 0.95 else (-0.5 if math.hypot(c.x, c.y) > r * 0.85 else 0.0))


def _lantern(ctx, pieces, material):
    """The paper lantern: a monotone curve through the dumped steps, necked to the cap and base, its frame's ribs pressed
    in as narrow grooves between rounded paper panels."""
    u = ctx.unit
    steps = sorted(pieces["Lantern"], key=lambda p: p["cf"]["pos"][1])
    bottom = steps[0]["cf"]["pos"][1] - steps[0]["size"][0] / 2
    top = steps[-1]["cf"]["pos"][1] + steps[-1]["size"][0] / 2
    knots = [(bottom, steps[0]["size"][1] / 2 * LANTERN_NECK)]
    knots += [(p["cf"]["pos"][1], p["size"][1] / 2) for p in steps]
    knots.append((top, steps[-1]["size"][1] / 2 * LANTERN_NECK))
    f = kit.mono([k[0] for k in knots], [k[1] for k in knots])
    # per panel: the groove, its two shoulders and the panel's crown
    fr = [0.0, 0.1, 0.5, 0.9]
    groove = [1.0, 0.2, 0.0, 0.2]
    prof = [(0.0, bottom * u)]
    for b in range(LANTERN_BANDS):
        for x, g in zip(fr, groove):
            yy = bottom + (top - bottom) * (b + x) / LANTERN_BANDS
            prof.append((max(f(yy) * u * (1 - LANTERN_GROOVE * g), 1e-4), yy * u))
    prof.append((f(top) * u * (1 - LANTERN_GROOVE), top * u))
    prof.append((0.0, top * u))
    obj = geometry.lathe(LANTERN_NAME, prof, segments=LANTERN_SEGMENTS, axis="Z", closed=True)
    obj.data.materials.append(material)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def _tassel(ctx, pieces, material):
    u = ctx.unit
    t = pieces["Tassel"][0]
    half, rad = t["size"][0] * u / 2, t["size"][1] * u / 2
    y_top, y_bot = t["cf"]["pos"][1] * u + half, t["cf"]["pos"][1] * u - half
    head_y = y_top - TASSEL_HEAD * u * 0.9
    head = geometry.sphere("TasselHead", TASSEL_HEAD * u, segments=14)
    kit.transform(head, mathutils.Matrix.Translation((0, 0, head_y)))
    for p in head.data.polygons:
        p.use_smooth = True
    head.data.materials.append(material)
    kit.write_attrs(head, mask=lambda c: 0.0)
    wr, wl = TASSEL_WRAP[0] * u, TASSEL_WRAP[1] * u
    w0 = head_y - TASSEL_HEAD * u * 0.8
    wrap = kit.turned("Wrap", [(0, w0), (wr * 0.8, w0), (wr, w0 - wl * 0.15), (wr * 0.92, w0 - wl * 0.35), (wr, w0 - wl * 0.5),
                               (wr * 0.92, w0 - wl * 0.65), (wr, w0 - wl * 0.85), (wr * 0.8, w0 - wl), (0, w0 - wl)],
                      material, segments=12, mask=lambda c: 0.0)
    objs = [head, wrap]
    prof = geometry.circle_profile(TASSEL_STRAND_RADIUS * u, 4)
    s0 = w0 - wl * 0.7
    for k in range(TASSEL_STRANDS):
        a = 2 * math.pi * (k + 0.5 * (k % 2)) / TASSEL_STRANDS
        flare = rad * TASSEL_FLARE * (0.75 + 0.25 * ((k * 7) % 5) / 4)
        drop = (y_bot - s0) * (0.93 + 0.07 * ((k * 3) % 4) / 3)
        path = []
        for i in range(5):
            tt = i / 4
            r = wr * 0.6 * (1 - tt) + flare * tt ** 1.6
            path.append((r * math.cos(a), r * math.sin(a), s0 + drop * tt))
        o = geometry.sweep("Strand", prof, path)
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.materials.append(material)
        kit.write_attrs(o, mask=lambda c: -0.6 if c.z > s0 - 0.01 * u else 0.0)
        objs.append(o)
    return objs


def build(ctx):
    pieces = kit.piece_map(ctx)
    mat = {n: ctx.material(pieces[piece][0]["finish"]) for n, piece in
           (("wood", "Grip"), ("brass", "Collar"), ("paper", "Canopy"), ("gold", "Strap"), ("glow", "Lantern"),
            ("red", "Tassel"))}
    kit.wood(mat["wood"])
    kit.metal(mat["brass"])
    kit.gold_leaf(mat["gold"])
    kit.paper(mat["paper"])
    kit.strand(mat["red"])
    canopy = kit.Canopy(ctx, pieces, **CANOPY)

    body = [kit.grip(ctx, pieces, mat["wood"]), *kit.crook(ctx, pieces, mat["wood"]), canopy.mesh("Paper", mat["paper"]),
            *_ribs(ctx, canopy, mat["wood"]), *_tassel(ctx, pieces, mat["red"])]
    metal = [kit.collar(ctx, pieces, mat["brass"]), kit.strap_ring(ctx, pieces, mat["gold"], segments=48, sides=10),
             kit.tip(ctx, pieces, mat["brass"]), *_cord(ctx, pieces, mat["gold"]),
             _disc(ctx, pieces["LanternCap"][0], mat["gold"], "Cap", lip_down=False),
             _disc(ctx, pieces["LanternBase"][0], mat["gold"], "Base", lip_down=True)]
    lantern = _lantern(ctx, pieces, mat["glow"])

    body_mesh = kit.finish_mesh(BODY_NAME, body)
    metal_mesh = kit.finish_mesh(METAL_NAME, metal)
    body_metal = kit.mean_surface(ctx, [pieces[n][0]["finish"] for n in ("Grip", "Canopy", "Tassel")])[1]
    metal_rough = kit.mean_surface(ctx, [pieces[n][0]["finish"] for n in ("Collar", "Strap")])
    return [
        ctx.tag(body_mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: body_metal}),
        ctx.tag(metal_mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: metal_rough[0], MAP_METALNESS: metal_rough[1]}),
        ctx.tag(lantern, KIND_GLOW, glow_finish=pieces["Lantern"][0]["finish"]),
    ]
