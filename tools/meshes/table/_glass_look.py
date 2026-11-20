"""Procedural looks for the glassware family (table/_glassware.py's forms): glass, condensation, beer lacing, foam, a
last film, paper labels with an abstract mark, brushed steel and painted caps. Every colour comes from a finish in the
dump (ctx.finishes, by name or a piece's resolved look); the helpers only move value and saturation, mix two finishes,
or set opacity. Patterns use object coordinates in studs (Blender axes, z up), so the renders and the bake agree.

    glass(ctx, finish, base_top, wave, base_shade, lift)   see-through glass: faint waviness, a darker thick base
    bottle_glass(ctx, finish, base_top, heel)    glass with mould seams and a stippled heel ring
    filled(mat, level, value)                    a sealed bottle's contents shading its glass below a level
    condensation(ctx, finish, top, density, size, seed, fade, haze, tone, fog_rough, mist)   an alpha overlay of
                                                 beads and fog below `top` (a cold vessel's wet band; on steel a fixed
                                                 glossy band, its water line)
    lacing(ctx, finish, rings, width)            an alpha overlay of white foam lace, rings of their own height and
                                                 drip at the given heights
    floor_rings(ctx, finish, r)                  an alpha overlay of dried foam rings on a glass floor
    foam(ctx, finish, patchy)                    a beer head: bubbles in relief; patchy cuts holes in it
    film(ctx, rgb, opacity, lift)                a thin glossy film of the drink, partly see-through
    label(ctx, paper, ink, band, mark, front, ...) a paper label: printed bands, an abstract mark, unreadable lines
    steel(ctx, finish, bands)                    turned stainless steel, circumferential brushing, darker grip bands
    paint(ctx, finish, ...)                      a painted or plated cap: fine noise relief
"""
import bpy

from items import _cup_kit as ck
from lib import materials

UNIT = 1.0  # the patterns are written in studs
BACKFACE = True  # Roblox draws a mesh's front faces only; an overlay seen both ways has a flipped second layer
NOISE_MID = 0.5  # a Noise texture's Fac centre
DROP_EDGE = (0.82, 1.0)  # a bead's edge, as its distance over its radius: soft rim to nothing
LACE_EDGE = 0.04  # the width of the noise band a lace edge is cut over
HAZE = 0.1  # condensation's fogging opacity on glass
FOG_ROUGH = 0.55  # fogging is matte; the beads in it are as glossy as glass
COND_TONE = (0.15, -0.3)  # condensation's colour over its vessel finish (value, saturation): a pale mist on glass
MIST = 0.3  # the finest mist's opacity in the fog
FILM_ROUGH = 0.04  # a drink's wet film and drops, glossier than the glass
GLASS_ROUGH = 0.02  # polished drinking glass, smoother than the house Glass surface (materials.SURFACE): Roblox gives a
# glass no specular boost, so a lip and a thick base catch a crisp highlight only from a low roughness. Every glass
# body's material and its uniform roughness swatch read this one value
FILM_OPACITY = 0.55  # a last film's opacity where it pools thickest
FOAM_SHADE = 0.06  # the skin between a head's bubbles, a little darker than the bubbles (value)
# lace: a white film of foam, most of each ring covered, open at small bubble holes
LACE_LIFT = 0.08  # value over the foam finish
LACE_COVER = 0.42  # the web noise's cut: below it open, above it foam (the noise centres on NOISE_MID)
LACE_HOLES = (240.0, 0.25, 0.4, 0.3)  # bubble holes: cells per stud, radius range (of a cell), share of cells holed
LACE_BROKEN = (0.3, 0.38)  # the coarse noise a ring is broken over: open below the first, whole above the second
LACE_ALPHA = 0.45  # thin lace: the glass shows through it
LACE_BAND = (0.45, 0.55)  # a ring's solid core and its soft edge over its height: a wide feathered edge, so no ring
# reads as a wire hoop (the core is the share of the ring's height at full strength, the edge the share it fades over)
LACE_WANDER = 3.0  # how far a ring wanders up and down round the glass, in ring heights
LACE_TRAIL = 0.3  # the trails' opacity under a ring: faint, drying lace rather than streaks
# a thinning head's skin: covered but for its bubble holes and a few open patches
SKIN_HOLES = (110.0, 0.25, 0.45, 0.4)  # bubble holes: cells per stud, radius range (of a cell), share of cells holed
SKIN_OPEN = (0.3, 0.36)  # the coarse noise's cut: open patches below the first


def _mat(name, rgba, rough, alpha=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = materials.principled(mat)
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["IOR"].default_value = materials.GLASS_IOR
    if alpha is not None:
        mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = BACKFACE
    return mat


def rgba(ctx, finish):
    """A finish's colour as linear RGBA (finish a name in ctx.finishes or a resolved look dict)."""
    look = finish if isinstance(finish, dict) else ctx.finishes[finish]
    return materials.linear_rgba(look["rgb"])


def _nodes(mat):
    return mat.node_tree.nodes, mat.node_tree.links


def _alpha(mat, socket, scale):
    """Alpha = socket x scale."""
    _, links = _nodes(mat)
    links.new(ck.math_op(mat, "MULTIPLY", socket, scale), materials.principled(mat).inputs["Alpha"])
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = BACKFACE


def _sep(mat):
    nodes, links = _nodes(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    return sep.outputs


def _offset(mat, vec, seed):
    nodes, links = _nodes(mat)
    add = nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    add.inputs[1].default_value = (seed * 7.31, seed * 3.17, seed * 5.53)
    links.new(vec, add.inputs[0])
    return add.outputs["Vector"]


def _beads(mat, freq, r_lo, r_hi, keep, seed, stretch=(1.0, 1.0, 1.0)):
    """A field of round beads: Voronoi cells `freq` per stud, a bead in a `keep` share of them with a radius r_lo..r_hi
    of a cell. Returns (mask 0..1, height 0..1) sockets."""
    nodes, links = _nodes(mat)
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = 1.0
    links.new(_offset(mat, ck.coords(mat, UNIT, freq, stretch), seed), vor.inputs["Vector"])
    sc = nodes.new("ShaderNodeSeparateColor")
    links.new(vor.outputs["Color"], sc.inputs["Color"])
    rad = ck.math_op(mat, "ADD", ck.math_op(mat, "MULTIPLY", sc.outputs["Red"], r_hi - r_lo, clamp=False), r_lo,
                     clamp=False)
    on = ck.math_op(mat, "LESS_THAN", sc.outputs["Green"], keep)
    t = ck.math_op(mat, "DIVIDE", vor.outputs["Distance"], rad, clamp=False)
    dome = ck.math_op(mat, "SQRT", ck.math_op(mat, "SUBTRACT", 1.0, ck.math_op(mat, "POWER", t, 2.0, clamp=False)))
    edge = ck.remap(mat, t, DROP_EDGE[0], DROP_EDGE[1], 1.0, 0.0, smooth=True)
    return ck.math_op(mat, "MULTIPLY", edge, on), ck.math_op(mat, "MULTIPLY", dome, on)


def _max(mat, a, b):
    return ck.math_op(mat, "MAXIMUM", a, b)


def _band(mat, z, centre, half, soft):
    """1 within `half` of height `centre`, falling to 0 over `soft` beyond it."""
    d = ck.math_op(mat, "ABSOLUTE", ck.math_op(mat, "SUBTRACT", z, centre, clamp=False))
    return ck.remap(mat, d, half, half + soft, 1.0, 0.0, smooth=True)


def _paint(mat, fac, colour):
    """Mixes `colour` (linear RGBA) over the base colour where fac is 1."""
    nodes, links = _nodes(mat)
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(ck._base(mat), mix.inputs["A"])
    mix.inputs["B"].default_value = colour
    links.new(fac, mix.inputs["Factor"])
    links.new(mix.outputs["Result"], materials.principled(mat).inputs["Base Color"])


# ---------------------------------------------------------------- glass

def glass(ctx, finish, base_top, wave=(55.0, 0.25), base_shade=(0.18, 0.15), lift=(0.0, 0.0)):
    """See-through glass in the finish's colour moved by lift (value, saturation; a clear glass whiter than the house
    finish): a faint hand-finished waviness in relief and value, and the thick base reading darker and richer
    (base_shade: value down, saturation up) up to base_top studs. Roughness GLASS_ROUGH and the principled default
    specular, as Roblox shades it, so the procedural render shows what the bake gives."""
    mat = ctx.material(finish).copy()
    mat.name = "Glass_" + finish
    materials.principled(mat).inputs["Roughness"].default_value = GLASS_ROUGH
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = BACKFACE
    if lift != (0.0, 0.0):
        ck.shift(mat, 1.0, value=lift[0], sat=lift[1])
    ck.mottle(mat, UNIT, wave[0] / 4, 0.04)
    ck.shift(mat, ck.height(mat, UNIT, base_top, base_top * 0.4), value=-base_shade[0], sat=base_shade[1])
    n = ck.noise(mat, UNIT, wave[0], detail=2.0, stretch=(1.0, 1.0, 3.0))
    ck.bump(mat, n, wave[1], 0.002, UNIT)
    return mat


def bottle_glass(ctx, finish, base_top, heel, seam_w=0.004):
    """Moulded bottle glass: glass() plus the two mould seams (raised lines where Blender x is 0, at the item's
    sides, away from the label's front) and a stippled heel ring below `heel` studs."""
    mat = glass(ctx, finish, base_top)
    x = _sep(mat)["X"]
    seam = ck.remap(mat, ck.math_op(mat, "ABSOLUTE", x), 0.0, seam_w, 1.0, 0.0, smooth=True)
    stip_mask, stip_h = _beads(mat, 260.0, 0.25, 0.4, 0.9, 11)
    heel_on = ck.height(mat, UNIT, heel, heel * 0.6)
    ck.bump(mat, ck.math_op(mat, "MULTIPLY", seam, 0.6), 0.5, 0.001, UNIT)
    ck.bump(mat, ck.math_op(mat, "MULTIPLY", stip_h, heel_on), 0.6, 0.0015, UNIT)
    ck.shift(mat, ck.math_op(mat, "MULTIPLY", stip_mask, heel_on), value=0.12)
    return mat


def filled(mat, level, value, sat=0.0, meniscus=0.004):
    """A sealed bottle's contents seen through its glass: the colour's value (and saturation) moved below `level`
    studs, with a bright meniscus line at it."""
    ck.shift(mat, ck.height(mat, UNIT, level, level - meniscus), value=value, sat=sat)
    ck.shift(mat, _band(mat, _sep(mat)["Z"], level, meniscus * 0.25, meniscus * 0.5), value=0.35)
    return mat


# ---------------------------------------------------------------- what a cold drink leaves on its vessel

def condensation(ctx, finish, top, density, size=1.0, seed=1, fade=0.03, haze=None, tone=COND_TONE,
                 fog_rough=FOG_ROUGH, mist=MIST):
    """Condensation below height `top` (where the cold drink is): a fine fogging haze, clear beads with darker rims (a
    share `density` 0..1 of the cells beaded) and a few long runs when dense; it thins out over `fade` studs under
    `top`. size scales the beads (larger on a bigger vessel). haze None: the fog is HAZE's opacity scaled with the
    density, fading with the beads (glass, where the drink itself shows the level); a number: the fog's own opacity,
    whatever the density (opaque steel, where the matte fog band killing the steel's shine is the water line and must
    stay plain as the beads thin; pass a small `fade` so the line is crisp). Colour: the finish moved by tone (value,
    saturation); fog_rough the fog's roughness (beads stay glossy); mist the finest mist's opacity."""
    mat = _mat("Condensation", rgba(ctx, finish), materials.SURFACE["Glass"][0], alpha=True)
    ck.shift(mat, 1.0, value=tone[0], sat=tone[1])
    big_m, big_h = _beads(mat, 70.0 / size, 0.18, 0.42, density, seed)
    mist_m, mist_h = _beads(mat, 600.0 / size, 0.25, 0.45, min(1.0, density * 1.8), seed + 1)
    run_m, run_h = _beads(mat, 40.0 / size, 0.08, 0.16, max(0.0, density - 0.45) * 0.5, seed + 2,
                          stretch=(1.0, 1.0, 0.18))
    beads = _max(mat, big_m, run_m)
    h = _max(mat, _max(mat, big_h, run_h), ck.math_op(mat, "MULTIPLY", mist_h, 0.3))
    rim = ck.math_op(mat, "MULTIPLY", beads, ck.math_op(mat, "SUBTRACT", 1.0, h))
    ck.bump(mat, h, 1.0, 0.002 * size, UNIT)
    ck.shift(mat, rim, value=-0.35)  # a bead's rim refracts darker than its crown
    ck.roughness(mat, beads, fog_rough, materials.SURFACE["Glass"][0])  # the fog, glossy beads
    # the fog: a continuous, cloudy film as dense as the beading, with the finest mist dotted through it
    cloud = ck.remap(mat, ck.noise(mat, UNIT, 25.0 / size, detail=3.0), 0.3, 0.7, 0.55, 1.0)
    fog = ck.math_op(mat, "MULTIPLY", cloud, min(1.0, density * 1.5) * HAZE if haze is None else haze)
    fog = _max(mat, fog, ck.math_op(mat, "MULTIPLY", mist_m, mist))
    a = _max(mat, fog, ck.math_op(mat, "MULTIPLY", beads, ck.math_op(mat, "ADD", 0.25,
                                                                      ck.math_op(mat, "MULTIPLY", rim, 0.45))))
    _alpha(mat, ck.math_op(mat, "MULTIPLY", a, ck.height(mat, UNIT, top, top - fade)), 1.0)
    return mat


def lacing(ctx, finish, rings, width=0.018, seed=3):
    """Foam lace left inside a glass, one ring per (height, share, drip) in `rings` (where the head sat between sips):
    each ring share x `width` studs tall, wandering up and down round the glass and broken in places, a white film of
    foam open at small bubble holes, with thin trails running drip x `width` down from it."""
    mat = _mat("Lacing", rgba(ctx, finish), 0.6, alpha=True)
    ck.shift(mat, 1.0, value=LACE_LIFT)
    z = _sep(mat)["Z"]
    wander = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", ck.noise(mat, UNIT, 9.0, detail=2.0), NOISE_MID,
                                                    clamp=False), width * LACE_WANDER, clamp=False)
    zw = ck.math_op(mat, "ADD", z, wander, clamp=False)
    env = 0.0
    below = 0.0
    for i, (y, share, run) in enumerate(rings):
        w = width * share
        ring = _band(mat, zw, y, w * LACE_BAND[0], w * LACE_BAND[1])
        drip = ck.math_op(mat, "MULTIPLY", ck.height(mat, UNIT, y - width * run, y - w * LACE_BAND[0]),
                          ck.height(mat, UNIT, y + w * LACE_BAND[0], y - w * LACE_BAND[0]))
        env = ring if i == 0 else _max(mat, env, ring)
        below = drip if i == 0 else _max(mat, below, drip)
    broken = ck.remap(mat, ck.noise(mat, UNIT, 14.0, detail=2.0, distortion=0.3), LACE_BROKEN[0], LACE_BROKEN[1], 0.0,
                      1.0, smooth=True)
    web = ck.remap(mat, ck.noise(mat, UNIT, 130.0, detail=8.0, distortion=0.8), LACE_COVER - LACE_EDGE, LACE_COVER,
                   0.0, 1.0, smooth=True)
    holes_m, holes_h = _beads(mat, *LACE_HOLES, seed)
    lace = ck.math_op(mat, "MULTIPLY", web, ck.math_op(mat, "SUBTRACT", 1.0, holes_m))
    trail = ck.remap(mat, ck.noise(mat, UNIT, 60.0, detail=2.0, stretch=(1.0, 1.0, 0.06)), 0.64, 0.68, 0.0, LACE_TRAIL,
                     smooth=True)
    a = _max(mat, ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "MULTIPLY", lace, env), broken),
             ck.math_op(mat, "MULTIPLY", trail, below))
    ck.bump(mat, ck.math_op(mat, "SUBTRACT", 1.0, holes_h), 0.1, 0.0006, UNIT)
    _alpha(mat, a, LACE_ALPHA)
    return mat


def floor_rings(ctx, finish, r, seed=4):
    """Dried foam on a glass's floor: a broken ring at the wall (radius r) and a few patches toward the middle."""
    mat = _mat("FloorRings", rgba(ctx, finish), 0.65, alpha=True)
    o = _sep(mat)
    nodes, links = _nodes(mat)
    xy = nodes.new("ShaderNodeCombineXYZ")
    links.new(o["X"], xy.inputs["X"])
    links.new(o["Y"], xy.inputs["Y"])
    ln = nodes.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    links.new(xy.outputs["Vector"], ln.inputs[0])
    d = ln.outputs["Value"]
    rim = ck.remap(mat, ck.math_op(mat, "ABSOLUTE", ck.math_op(mat, "SUBTRACT", d, r * 0.86, clamp=False)),
                   r * 0.06, r * 0.14, 1.0, 0.0, smooth=True)
    inner = ck.remap(mat, d, r * 0.25, r * 0.55, 0.5, 0.0, smooth=True)
    n = ck.noise(mat, UNIT, 70.0, detail=5.0, distortion=0.5)
    lace = ck.remap(mat, n, NOISE_MID - 0.04, NOISE_MID, 0.0, 1.0, smooth=True)
    holes_m, _ = _beads(mat, 380.0, 0.25, 0.45, 0.6, seed)
    a = ck.math_op(mat, "MULTIPLY", _max(mat, rim, ck.math_op(mat, "MULTIPLY", inner, lace)),
                   ck.math_op(mat, "SUBTRACT", 1.0, holes_m))
    ck.bump(mat, a, 0.5, 0.0008, UNIT)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", a, lace), 0.8)
    return mat


def foam(ctx, finish, patchy=False, seed=5):
    """A beer head in the foam finish: bubbles in relief (two sizes), a slightly darker skin between them (FOAM_SHADE).
    patchy: a thinning head's white skin, open at its bubble holes and in a few patches through to the drink (alpha)."""
    mat = _mat("Foam", rgba(ctx, finish), 0.75, alpha=True if patchy else None)
    big_m, big_h = _beads(mat, 160.0, 0.3, 0.48, 0.85, seed)
    fine_m, fine_h = _beads(mat, 520.0, 0.3, 0.48, 0.95, seed + 1)
    h = _max(mat, big_h, ck.math_op(mat, "MULTIPLY", fine_h, 0.6))
    ck.bump(mat, h, 0.8, 0.0015, UNIT)
    ck.shift(mat, ck.math_op(mat, "SUBTRACT", 1.0, _max(mat, big_m, fine_m)), value=-FOAM_SHADE, sat=0.05)
    ck.mottle(mat, UNIT, 30.0, 0.02)
    if patchy:
        holes_m, _ = _beads(mat, *SKIN_HOLES, seed + 2)
        n = ck.noise(mat, UNIT, 18.0, detail=3.0, distortion=0.3)
        cover = ck.remap(mat, n, SKIN_OPEN[0], SKIN_OPEN[1], 0.0, 1.0, smooth=True)
        _alpha(mat, ck.math_op(mat, "MULTIPLY", cover, ck.math_op(mat, "SUBTRACT", 1.0, holes_m)), 1.0)
    return mat


def film(ctx, rgb, opacity=FILM_OPACITY, lift=(0.0, 0.0)):
    """The last film of a drink: its colour (a resolved rgb 0-255) moved by lift (value, saturation: a thin film of a
    deep drink reads paler than the glassful), glossy, partly see-through, with faint ripples."""
    mat = _mat("Film", materials.linear_rgba(rgb), FILM_ROUGH, alpha=True)
    if lift != (0.0, 0.0):
        ck.shift(mat, 1.0, value=lift[0], sat=lift[1])
    ck.bump(mat, ck.noise(mat, UNIT, 120.0, detail=2.0), 0.3, 0.0004, UNIT)
    n = ck.noise(mat, UNIT, 40.0, detail=2.0)
    _alpha(mat, ck.remap(mat, n, 0.3, 0.7, opacity * 0.7, opacity), 1.0)
    return mat


def droplets(ctx, rgb, top, density, size=1.0, seed=6):
    """A few drops of the drink clinging to a wall below `top`: its colour, glossy, alpha."""
    mat = _mat("Drops", materials.linear_rgba(rgb), FILM_ROUGH, alpha=True)
    m, h = _beads(mat, 90.0 / size, 0.2, 0.4, density, seed, stretch=(1.0, 1.0, 0.6))
    ck.bump(mat, h, 1.0, 0.0015 * size, UNIT)
    ck.shift(mat, 1.0, value=0.2)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", m, ck.height(mat, UNIT, top, top - 0.01)), 0.7)
    return mat


# ---------------------------------------------------------------- labels, steel, caps

def label(ctx, paper, ink, band, r, y0, y1, mark="crescent", band_rows=(0.08, 0.92)):
    """A paper label wrapped round the vessel's axis, centred on Blender +x (the item's front), from y0 to y1 at radius
    r: paper with fibre, printed bands in `band` at the band_rows shares of its height, an abstract mark in `ink`
    (mark "crescent": a crescent moon; "ring": a moon ring with a dot), and three rows of unreadable lines under it.
    No word is printed."""
    mat = _mat("Label", rgba(ctx, paper), 0.6)
    o = _sep(mat)
    nodes, links = _nodes(mat)
    ang = ck.math_op(mat, "ARCTAN2", o["Y"], o["X"], clamp=False)
    s = ck.math_op(mat, "MULTIPLY", ang, r, clamp=False)  # arc length from the front, studs
    z = o["Z"]
    hgt = y1 - y0
    ck.mottle(mat, UNIT, 140.0, 0.035, stretch=(1.0, 1.0, 0.3))
    fibre = ck.noise(mat, UNIT, 900.0, detail=2.0)
    ck.bump(mat, fibre, 0.25, 0.0004, UNIT)

    soft = hgt * 0.004
    bands = 0.0
    for k, share in enumerate(band_rows):
        b = _band(mat, z, y0 + hgt * share, hgt * 0.025, soft)
        bands = b if k == 0 else _max(mat, bands, b)
    _paint(mat, bands, rgba(ctx, band))
    # the mark: centred on the front, upper half of the label
    mz = y0 + hgt * 0.62
    mr = hgt * 0.17
    vec = nodes.new("ShaderNodeCombineXYZ")
    links.new(s, vec.inputs["X"])
    links.new(ck.math_op(mat, "SUBTRACT", z, mz, clamp=False), vec.inputs["Y"])

    def dist(dx, dy):
        sub = nodes.new("ShaderNodeVectorMath")
        sub.operation = "SUBTRACT"
        sub.inputs[1].default_value = (dx, dy, 0.0)
        links.new(vec.outputs["Vector"], sub.inputs[0])
        ln = nodes.new("ShaderNodeVectorMath")
        ln.operation = "LENGTH"
        links.new(sub.outputs["Vector"], ln.inputs[0])
        return ln.outputs["Value"]

    edge = mr * 0.04
    disc = ck.remap(mat, dist(0.0, 0.0), mr - edge, mr, 1.0, 0.0, smooth=True)
    if mark == "crescent":
        bite = ck.remap(mat, dist(mr * 0.38, mr * 0.18), mr * 0.86 - edge, mr * 0.86, 1.0, 0.0, smooth=True)
        mk = ck.math_op(mat, "MULTIPLY", disc, ck.math_op(mat, "SUBTRACT", 1.0, bite))
    else:
        hole = ck.remap(mat, dist(0.0, 0.0), mr * 0.78 - edge, mr * 0.78, 1.0, 0.0, smooth=True)
        dot = ck.remap(mat, dist(mr * 0.3, mr * 0.22), mr * 0.16 - edge, mr * 0.16, 1.0, 0.0, smooth=True)
        mk = _max(mat, ck.math_op(mat, "SUBTRACT", disc, hole), dot)
    # unreadable lines: short dashes along three rows under the mark, narrower each row
    lines = 0.0
    for k, (share, half_w) in enumerate(((0.36, 0.5), (0.29, 0.38), (0.23, 0.3))):
        row = _band(mat, z, y0 + hgt * share, hgt * 0.012, soft)
        span = ck.remap(mat, ck.math_op(mat, "ABSOLUTE", s), mr * 2.4 * half_w, mr * 2.4 * half_w + soft, 1.0, 0.0)
        dash_n = nodes.new("ShaderNodeTexNoise")
        dash_n.inputs["Scale"].default_value = 1.0
        dash_n.inputs["Detail"].default_value = 0.0
        cx = nodes.new("ShaderNodeCombineXYZ")
        links.new(ck.math_op(mat, "MULTIPLY", s, 160.0 + 40 * k, clamp=False), cx.inputs["X"])
        cx.inputs["Y"].default_value = 3.1 * (k + 1)
        links.new(cx.outputs["Vector"], dash_n.inputs["Vector"])
        dash = ck.remap(mat, dash_n.outputs["Fac"], 0.46, 0.5, 0.0, 1.0)
        one = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "MULTIPLY", row, span), dash)
        lines = one if k == 0 else _max(mat, lines, one)
    ink_fac = _max(mat, mk, ck.math_op(mat, "MULTIPLY", lines, 0.85))
    _paint(mat, ink_fac, rgba(ctx, ink))
    ck.bump(mat, ink_fac, 0.3, 0.0003, UNIT)
    return mat


def steel(ctx, finish, bands=(), band_finish=None, band_half=0.008):
    """Turned stainless steel: fine circumferential brushing (streaks round the axis) in relief and roughness, and
    grip bands (heights in `bands`, each band_half studs either side) in band_finish's colour."""
    mat = ctx.material(finish).copy()
    mat.name = "Steel_" + finish
    b = materials.principled(mat)
    base = b.inputs["Roughness"].default_value
    n = ck.noise(mat, UNIT, 30.0, detail=6.0, stretch=(0.05, 0.05, 40.0))
    ck.roughness(mat, n, max(base - 0.12, 0.0), base + 0.12)
    ck.bump(mat, n, 0.15, 0.0004, UNIT)
    ck.mottle(mat, UNIT, 6.0, 0.05)
    if bands:
        z = _sep(mat)["Z"]
        fac = 0.0
        for i, y in enumerate(bands):
            one = _band(mat, z, y, band_half, band_half * 0.15)
            fac = one if i == 0 else _max(mat, fac, one)
        _paint(mat, fac, rgba(ctx, band_finish))
    return mat


def paint(ctx, finish, freq=200.0, depth=0.0004):
    """A painted or plated cap in the finish's colour, opaque, with a fine orange-peel relief."""
    look = dict(ctx.finishes[finish])
    look["transparency"] = 0.0  # a cap is solid metal or plastic whatever the parts version's see-through stand-in
    mat = materials.make("Paint_" + finish, look)
    ck.bump(mat, ck.noise(mat, UNIT, freq, detail=3.0), 0.3, depth, UNIT)
    ck.mottle(mat, UNIT, 20.0, 0.04)
    return mat
