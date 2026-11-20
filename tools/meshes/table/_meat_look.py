"""The raw meat's surfaces as Blender materials the table pipeline bakes (colour, normal; the sear's and the plate
juice's alpha).

- lean and fat (`tone` and `fat` meshes, their surfaces and the walls round the piece): detail maps the runtime tints
  (SurfaceAppearance.Color = FoodTone.part's colour). The lean is muscle: fibres along the grain gathered in bundles,
  pores, a little darker and pinker than white (LEAN_TINT) so the fat stands out paler beside it, and a soft pale halo
  where it meets the fat; the fat a waxy cream (FAT_TINT) whose edge (the `fatness` attribute) sinks toward the
  lean's tone, so thin lacing reads translucent and a vein's edge is soft. Both carry their relief for the normal map;
- the sear overlays: grill-bar marks across the piece at the grate's pitch, a crisp char core in a soft scorched
  halo, broken where the sheet lifts off the bars, and browning at the rim and in patches, in a mask image the
  material samples by object position: the colour is a near-neutral char (the runtime tints it with FoodTone's sear
  colour), the alpha is the mark;
- the plate's juice trace: a thin rosy watery film, a little wetter where it gathered.
"""
import math

import bpy
import numpy as np

from lib import materials

from . import _field

FATNESS = "fatness"  # the per-corner attribute _meat lays: a point's share of fat round it (0 lean .. 1 fat)

# ---- the look's own choices (none of these is a Kit value)
LEAN_VALUE = (0.62, 1.0)  # the fibres' grey range (linear)
BUNDLE_VALUE = (0.82, 1.0)  # the muscle bundles' grey range (linear), over the fibres
LEAN_HALO = 0.18  # the lean's paler halo at a fat edge (linear grey added at the edge)
FAT_VALUE = (0.84, 1.0)  # the fat's waxy mottle (linear)
FAT_EDGE_VALUE = 0.9  # the fat's grey at its edge with the lean (linear): a soft edge that still reads as fat
FAT_EDGE_FROM = (0.35, 0.75)  # the fatness over which the fat's edge brightens to its body
FAT_LAYERS = (6.0, 120.0)  # the fat's layered striations: cycles per stud across the plan and up (on a wall, layers)
FAT_LAYER_VALUE = (0.88, 1.0)
# the maps' colour by class (display 0..1 factors on the tint): the lean pinker and darker, the fat a paler cream, so
# FoodTone's lean and fat (close on raw pork) part clearly
LEAN_TINT = {"Pork": (0.9, 0.74, 0.74), "Beef": (0.88, 0.76, 0.76)}
FAT_TINT = {"Pork": (1.0, 1.0, 0.95), "Beef": (1.0, 1.0, 0.96)}
FIBRE_SCALE = (110.0, 14.0)  # noise cycles per stud across and along a muscle fibre (several texels a cycle at 1024)
BUNDLE_SCALE = (40.0, 7.0)  # cycles per stud across and along a muscle bundle
PORE_SCALE = 300.0
FAT_MOTTLE_SCALE = 70.0
# a cut's walls (the style's look wall_grain): where a face's normal is within WALL_FROM of level it is a wall; there
# the lean shows its fibre bundles (WALL_FIBRE_SCALE across and along, WALL_FIBRE_VALUE) and the fat its layered
# grain (WALL_FAT_VALUE over the FAT_LAYERS striations)
WALL_FROM = (0.3, 0.7)  # |normal z| from a full wall to none
WALL_FIBRE_SCALE = (45.0, 6.0)
WALL_FIBRE_VALUE = 0.7
WALL_FAT_VALUE = 0.72
# a whole strip's soft fat (the style's strip_look fat_soft): the face's fat polygons rasterised over its plan box
# (FAT_MASK_PX on the long side) and blurred; the fat fades from its body (the mask at FAT_SOFT_FROM[1] and up) to
# its edge (FAT_SOFT_FROM[0] and down), there pulled toward the colour that, under the runtime's fat tint, matches
# the lean beside it (the lean map's FAT_SOFT_LEAN_VALUE grey under the lean tint); the lean (lean_soft) rises toward
# that grey as it nears the fat (LEAN_SOFT_FROM of the mask): an edge feathered both ways, lacing sinking into muscle
FAT_MASK_PX = 512
FAT_SOFT_FROM = (0.25, 0.9)
FAT_SOFT_LEAN_VALUE = 1.0
LEAN_SOFT_FROM = (0.02, 0.5)
WALL_BUMP_SHARE = 0.8  # the wall grain's share of the relief (strip_look wall_bump scales it)
LEAN_ROUGHNESS, FAT_ROUGHNESS, SEAR_ROUGHNESS = 0.55, 0.48, 0.75
# Principled Specular IOR Level: moist meat, not a coat of lacquer
LEAN_SPECULAR, FAT_SPECULAR, SEAR_SPECULAR = 0.3, 0.35, 0.2
LEAN_BUMP, FAT_BUMP = (0.4, 0.0015), (0.15, 0.001)  # (strength, distance studs)
SEAR_MASK_PX = 768  # the sear mask's long side
GRATE_PITCH = 0.16  # studs between the grill's bars: 4 to 5 marks across a strip
BAR_W = (0.5, 0.8, 2.2)  # a mark's char core to its edge, and its scorched halo, as shares of Sear.W
BAR_RAGGED = (0.18, 0.06)  # a mark's edge wobble, coarse and fine, as shares of its width
CHAR_VALUE = (0.08, 0.2)  # the char core's grey range: near black whatever the tint
HALO_VALUE = (0.35, 0.5)
BROWN_VALUE = (0.6, 0.8)  # browning's grey range
MARK_ALPHA, HALO_ALPHA = 0.97, 0.6
BROWN_RIM = 0.03  # studs from the rim over which browning fades in
BROWN_RIM_ALPHA, BROWN_PATCH_ALPHA = 0.55, 0.3
PATCH_FROM = (0.55, 0.78)  # the browning patches: where the patch noise rises through this range
BAR_VARY_WAVES = 14.0  # a varying bar's swings per stud (sear own vary)
BAR_BREAK_WAVES, BAR_BREAK_FROM = 18.0, (0.5, 0.62)  # a breaking bar's gaps per stud, and the noise over which it
#                                                      breaks off (sear own breaks)
BAR_RIM_FADE = 0.01  # studs: a mark fades to the rim (the edge curls off the bar)
# a mark is broken where the sheet's billow lifts it off the bar: contact falls over CONTACT_LIFT of the billow, never
# below CONTACT_FLOOR (the bar still scorches what it nearly touches)
CONTACT_LIFT = (0.58, 0.76)
CONTACT_FLOOR = 0.3
# the juice a raw strip leaves on its plate
JUICE_MASK_PX = 512  # the juice mask's long side
JUICE_TOWARD, JUICE_MIX = (185, 45, 55), 0.5  # the juice: the cut's lean pulled this far toward a watery red
JUICE_FILM_ALPHA = 0.16  # the thin film where it spread (FILM_SPREAD of the patch noise), thinning to nothing between
FILM_SPREAD = (0.3, 0.62)
FILM_SCALE = 9.0  # the film's patches per stud
JUICE_POOL_ALPHA = 0.24  # where it gathered: a wetter spot in the film, never a stain
JUICE_POOLS = (3, 6)  # pools per trace
JUICE_POOL_R = (0.025, 0.07)  # studs
JUICE_EDGE = 0.04  # studs over which the film thins out at its edge
JUICE_POOL_SHADE = 0.92  # a pool's colour, a little deeper than the film's
JUICE_ROUGHNESS, JUICE_SPECULAR = 0.2, 0.5  # wet: a sheen on the stone


def _linear(rgb):
    return materials.linear_rgba(rgb)


def _new(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    return mat, mat.node_tree.nodes, mat.node_tree.links, mat.node_tree.nodes["Principled BSDF"]


def _object_coords(nodes, links, scale):
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def _noise(nodes, links, vec, detail=6.0, rough=0.6):
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    links.new(vec, n.inputs["Vector"])
    return n.outputs["Fac"]


def _range(nodes, links, src, lo, hi, from_lo=0.3, from_hi=0.7):
    m = nodes.new("ShaderNodeMapRange")
    m.inputs["From Min"].default_value = from_lo
    m.inputs["From Max"].default_value = from_hi
    m.inputs["To Min"].default_value = lo
    m.inputs["To Max"].default_value = hi
    links.new(src, m.inputs["Value"])
    return m.outputs["Result"]


def _math(nodes, links, op, a, b):
    m = nodes.new("ShaderNodeMath")
    m.operation = op
    for i, x in enumerate((a, b)):
        if isinstance(x, float):
            m.inputs[i].default_value = x
        else:
            links.new(x, m.inputs[i])
    return m.outputs[0]


def _tinted(nodes, links, value, tint, bsdf):
    """Base Color = a grey value times the map's colour factor (display 0..1, made linear)."""
    c = nodes.new("ShaderNodeCombineColor")
    for k in ("Red", "Green", "Blue"):
        links.new(value, c.inputs[k])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    links.new(c.outputs["Color"], mix.inputs["A"])
    mix.inputs["B"].default_value = tuple(f ** 2.2 for f in tint) + (1.0,)
    links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])


def _bump(nodes, links, height, bsdf, strength_distance):
    b = nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = strength_distance
    links.new(height, b.inputs["Height"])
    links.new(b.outputs["Normal"], bsdf.inputs["Normal"])


def _stretched(nodes, links, along_x, scale, detail, rough):
    across, along = scale
    vec = _object_coords(nodes, links, (along, across, across) if along_x else (across, along, across))
    return _noise(nodes, links, vec, detail=detail, rough=rough)


def _fatness(nodes):
    a = nodes.new("ShaderNodeAttribute")
    a.attribute_name = FATNESS
    return a.outputs["Fac"]


def _wall(nodes, links):
    """1 on a wall (a face standing near upright), 0 on a face lying near level (object-space normal)."""
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Normal"], sep.inputs["Vector"])
    return _range(nodes, links, _math(nodes, links, "ABSOLUTE", sep.outputs["Z"], 0.0), 1.0, 0.0, *WALL_FROM)


def _on_wall(nodes, links, value, wall, grain):
    """value times `grain` on a wall, untouched off it: value x (1 - wall x (1 - grain))."""
    keep = _math(nodes, links, "SUBTRACT", 1.0, _math(nodes, links, "MULTIPLY", wall,
                                                      _math(nodes, links, "SUBTRACT", 1.0, grain)))
    return _math(nodes, links, "MULTIPLY", value, keep)


def lean(name, along_x, seed, cls, look=None, soft=None):
    """Muscle: fibres along the grain in bundles, pores, a pale halo at the fat's edge. `look`: a cut style's own
    (_meat STYLES: lean_tint, halo, lean_mottle (cycles per stud, its darkest), lean_grain (cycles across and along
    the grain, its darkest), lean_soft (with soft, Looks.soft: how far it rises to FAT_SOFT_LEAN_VALUE at the fat),
    wall_grain); absent keys add nothing."""
    look = look or {}
    mat, nodes, links, bsdf = _new(name)
    fib = _stretched(nodes, links, along_x, FIBRE_SCALE, 8.0, 0.55)
    bundles = _stretched(nodes, links, along_x, BUNDLE_SCALE, 3.0, 0.5)
    pores = _noise(nodes, links, _object_coords(nodes, links, (PORE_SCALE + seed,) * 3), detail=2.0)
    value = _range(nodes, links, fib, *LEAN_VALUE)
    value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, bundles, *BUNDLE_VALUE, 0.35, 0.65))
    value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, pores, 0.95, 1.0, 0.55, 0.75))
    if "lean_mottle" in look:  # broad darker and paler patches through the muscle
        scale, darkest = look["lean_mottle"]
        mottle = _noise(nodes, links, _object_coords(nodes, links, (scale,) * 3), detail=3.0)
        value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, mottle, darkest, 1.0))
    if "lean_grain" in look:  # the muscle's grain, broader than its fibres
        across, along, darkest = look["lean_grain"]
        grain = _stretched(nodes, links, along_x, (across, along), 4.0, 0.6)
        value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, grain, darkest, 1.0))
    if soft is not None and "lean_soft" in look:
        near = _range(nodes, links, _plan_image(nodes, links, name + "FatMask", soft[0], soft[1], soft[2]), 0.0,
                      float(look["lean_soft"]), *LEAN_SOFT_FROM)
        rise = _math(nodes, links, "SUBTRACT", FAT_SOFT_LEAN_VALUE, value)
        value = _math(nodes, links, "ADD", value, _math(nodes, links, "MULTIPLY", rise, near))
    wall = wall_fib = None
    if look.get("wall_grain"):
        wall_fib = _stretched(nodes, links, along_x, look.get("wall_fibre_scale", WALL_FIBRE_SCALE), 4.0, 0.6)
        wall = _wall(nodes, links)
        value = _on_wall(nodes, links, value, wall,
                         _range(nodes, links, wall_fib, look.get("wall_fibre_value", WALL_FIBRE_VALUE), 1.0))
    halo = _range(nodes, links, _fatness(nodes), 0.0, look.get("halo", LEAN_HALO), 0.1, 0.5)
    value = _math(nodes, links, "MINIMUM", _math(nodes, links, "ADD", value, halo), 1.0)
    _tinted(nodes, links, value, look.get("lean_tint", LEAN_TINT[cls]), bsdf)
    bsdf.inputs["Roughness"].default_value = LEAN_ROUGHNESS
    bsdf.inputs["Specular IOR Level"].default_value = LEAN_SPECULAR
    height = _math(nodes, links, "ADD", fib, _math(nodes, links, "MULTIPLY", bundles, 0.5))
    if wall is not None and look.get("wall_bump"):
        height = _wall_relief(nodes, links, height, wall, wall_fib, look["wall_bump"])
    _bump(nodes, links, height, bsdf, LEAN_BUMP)
    return mat


def _wall_relief(nodes, links, height, wall, grain, scale):
    """height plus the wall grain on a wall (WALL_BUMP_SHARE x scale of it)."""
    k = _math(nodes, links, "MULTIPLY", wall, WALL_BUMP_SHARE * float(scale))
    return _math(nodes, links, "ADD", height, _math(nodes, links, "MULTIPLY", grain, k))


def _plan_image(nodes, links, name, rgba, lo, hi):
    """An image over the plan box lo..hi sampled at the object position's plan point: its Color output."""
    size = hi - lo
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / size[0], 1 / size[1], 1.0)
    mp.inputs["Location"].default_value = (-lo[0] / size[0], -lo[1] / size[1], 0.0)
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = _image(name, rgba)
    tex.extension = "EXTEND"
    links.new(mp.outputs["Vector"], tex.inputs["Vector"])
    return tex.outputs["Color"]


def fat(name, seed, cls, look=None, soft=None):
    """Waxy cream fat with fine layered striations (on a wall, the cap's layers), its edge with the lean a little
    darker (soft lacing). `look`: a cut style's own (fat_tint, fat_edge (edge value, fatness range), wall_grain,
    wall_fat_value, wall_fat_layers, wall_bump); soft: (mask rgba, lo, hi, edge tint) for fat_soft (Looks)."""
    look = look or {}
    mat, nodes, links, bsdf = _new(name)
    mottle = _noise(nodes, links, _object_coords(nodes, links, (FAT_MOTTLE_SCALE + seed,) * 3), detail=4.0)
    value = _range(nodes, links, mottle, *FAT_VALUE)
    edge_value, edge_from = look.get("fat_edge", (FAT_EDGE_VALUE, FAT_EDGE_FROM))
    edge = _range(nodes, links, _fatness(nodes), edge_value, 1.0, *edge_from)
    layers = _noise(nodes, links, _object_coords(nodes, links, (FAT_LAYERS[0], FAT_LAYERS[0], FAT_LAYERS[1])),
                    detail=3.0)
    value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, layers, *FAT_LAYER_VALUE))
    height = mottle
    if look.get("wall_grain"):  # the layers drawn deeper on a wall: grain, not a plastic slab
        wall = _wall(nodes, links)
        grain = _range(nodes, links, layers, look.get("wall_fat_value", WALL_FAT_VALUE), 1.0)
        if "wall_fat_layers" in look:  # coarser layers over the fine ones
            across, up = look["wall_fat_layers"]
            coarse = _noise(nodes, links, _object_coords(nodes, links, (across, across, up)), detail=2.0)
            grain = _math(nodes, links, "MULTIPLY", grain,
                          _range(nodes, links, coarse, look.get("wall_fat_value", WALL_FAT_VALUE), 1.0))
        value = _on_wall(nodes, links, value, wall, grain)
        if look.get("wall_bump"):
            height = _wall_relief(nodes, links, height, wall, grain, look["wall_bump"])
    tint = look.get("fat_tint", FAT_TINT[cls])
    grey = _math(nodes, links, "MULTIPLY", value, edge)
    if soft is None:
        _tinted(nodes, links, grey, tint, bsdf)
    else:
        rgba, lo, hi, edge_tint = soft
        body = _range(nodes, links, _plan_image(nodes, links, name + "FatMask", rgba, lo, hi), 0.0, 1.0,
                      *FAT_SOFT_FROM)
        c = nodes.new("ShaderNodeCombineColor")
        for k in ("Red", "Green", "Blue"):
            links.new(grey, c.inputs[k])
        toward = nodes.new("ShaderNodeMix")
        toward.data_type = "RGBA"
        links.new(body, toward.inputs["Factor"])
        toward.inputs["A"].default_value = tuple(f ** 2.2 for f in edge_tint) + (1.0,)
        toward.inputs["B"].default_value = tuple(f ** 2.2 for f in tint) + (1.0,)
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        links.new(c.outputs["Color"], mix.inputs["A"])
        links.new(toward.outputs["Result"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = FAT_ROUGHNESS
    bsdf.inputs["Specular IOR Level"].default_value = FAT_SPECULAR
    _bump(nodes, links, height, bsdf, FAT_BUMP)
    return mat


def fat_mask(polys, lo, hi, blur):
    """An RGBA image (float, rows from lo.y up) over the plan box lo..hi: the fat polygons' union blurred by a
    gaussian of `blur` studs (grey 0 in the lean, 1 deep in the fat)."""
    X, Y = _grid(lo, hi, FAT_MASK_PX)
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)
    m = np.zeros(len(pts), dtype=bool)
    for p in polys:
        a = np.asarray(p)
        box = np.all((pts >= a.min(axis=0)) & (pts <= a.max(axis=0)), axis=1)
        if box.any():
            m[box] |= _field.inside(pts[box], p)
    m = m.reshape(X.shape).astype(np.float64)
    px = (hi[0] - lo[0]) / X.shape[1]
    sigma = blur / px
    r = int(math.ceil(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    m = np.apply_along_axis(lambda row: np.convolve(row, k, mode="same"), 1, m)
    m = np.apply_along_axis(lambda col: np.convolve(col, k, mode="same"), 0, m)
    return np.stack([m, m, m, np.ones_like(m)], axis=-1)


# ---------------------------------------------------------------- sear marks

def _smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def bite_segments(cut_values, share):
    """The segments FoodMeat.meat draws a cut bite in (its `shared` cut): max(1, round(Segments x share))."""
    return max(1, math.floor(cut_values["Segments"] * share + 0.5))


def _grid(lo, hi, px):
    size = hi - lo
    nx = px if size[0] >= size[1] else int(px * size[0] / size[1])
    ny = int(round(nx * size[1] / size[0]))
    return np.meshgrid(lo[0] + (np.arange(nx) + 0.5) / nx * size[0], lo[1] + (np.arange(ny) + 0.5) / ny * size[1])


def sear_mask(cut, ref_loop, lo, hi, side_up, seed, own=None):
    """An RGBA image (float, rows from lo.y up) over the plan box lo..hi: char grey and the mark alpha. The grill's
    bars cross the piece every GRATE_PITCH (at least one on a bite), each turned up to Sear.Yaw, Sear.W wide: a char
    core in a scorched halo, fading at the rim and broken where this side lifted off the bars (the down side where
    the sheet's billow, Cut.mid's, is high; the up side, laid on the grill when flipped, where it is low); browning
    at the rim and in patches. own: the marks' own keys (default the cut style's sear: bar_w, contact_floor, and
    vary: each bar's width swinging this share either way along it and from bar to bar; breaks: how fully a bar
    breaks off where the break noise rises through BAR_BREAK_FROM)."""
    sear = cut.models["Sear"]
    if own is None:
        own = cut.style.get("sear", {})  # the cut style's own marks (_meat STYLES)
    bar_w, floor = own.get("bar_w", BAR_W), own.get("contact_floor", CONTACT_FLOOR)
    rng = np.random.default_rng(seed + (7 if side_up else 13))
    noise = _field.Noise(seed + (3 if side_up else 5))
    X, Y = _grid(lo, hi, SEAR_MASK_PX)
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)
    d, _ = _field.distance(pts, ref_loop)
    d = d.reshape(X.shape)
    inside = _field.inside(pts, ref_loop).reshape(X.shape)
    centre = (lo[0] + hi[0]) / 2
    phase = rng.uniform(0, GRATE_PITCH)
    k0 = math.floor((lo[0] - centre - phase) / GRATE_PITCH)
    bars = [centre + phase + k * GRATE_PITCH for k in range(k0, k0 + int((hi[0] - lo[0]) / GRATE_PITCH) + 3)]
    bars = [x for x in bars if lo[0] + BAR_RIM_FADE < x < hi[0] - BAR_RIM_FADE] or [centre]
    ragged = 1 + BAR_RAGGED[0] * noise.signed(X * 70, Y * 70) + BAR_RAGGED[1] * noise.signed(X * 220, Y * 220)
    core, halo = np.zeros_like(X), np.zeros_like(X)
    w = sear["W"]
    vary, breaks = own.get("vary"), own.get("breaks")
    for k, x in enumerate(bars):
        yaw = math.radians(rng.uniform(-1, 1) * sear["Yaw"])
        u = np.abs((X - x) * math.cos(yaw) + (Y - (lo[1] + hi[1]) / 2) * math.sin(yaw)) / ragged
        if vary:  # the bar fatter and thinner along its run, and bar to bar
            u = u / (1 + vary * noise.signed(x * BAR_VARY_WAVES + k * 3.7, Y * BAR_VARY_WAVES, 4.4))
        mark = 1 - _smooth(w * bar_w[0] / 2, w * bar_w[1] / 2, u)
        scorch = 1 - _smooth(w * bar_w[1] / 2, w * bar_w[2] / 2, u)
        if breaks:  # gaps where the bar never touched
            gap = 1 - breaks * _smooth(BAR_BREAK_FROM[0], BAR_BREAK_FROM[1],
                                       noise(Y * BAR_BREAK_WAVES + k * 5.1, x * 3.0, 7.7))
            mark, scorch = mark * gap, scorch * gap
        core = np.maximum(core, mark)
        halo = np.maximum(halo, scorch)
    billow = cut.noise.fbm(X * 5, Y * 5, 2.0, octaves=2)
    lifted = billow if not side_up else 1 - billow
    contact = floor + (1 - floor) * (1 - _smooth(CONTACT_LIFT[0], CONTACT_LIFT[1], lifted))
    rim_fade = _smooth(0, BAR_RIM_FADE, d)
    core, halo = core * contact * rim_fade * inside, halo * contact * rim_fade * inside
    patch = _smooth(PATCH_FROM[0], PATCH_FROM[1], noise.fbm(X * 22, Y * 22, 1.0))
    rim = 1 - _smooth(0, BROWN_RIM, d)
    brown = np.maximum(BROWN_RIM_ALPHA * rim, BROWN_PATCH_ALPHA * patch)
    alpha = np.maximum(np.maximum(MARK_ALPHA * core, HALO_ALPHA * halo), brown)
    grain = noise.fbm(X * 200, Y * 200, 2.0)
    char = CHAR_VALUE[0] + (CHAR_VALUE[1] - CHAR_VALUE[0]) * grain
    scorch = HALO_VALUE[0] + (HALO_VALUE[1] - HALO_VALUE[0]) * grain
    browned = BROWN_VALUE[0] + (BROWN_VALUE[1] - BROWN_VALUE[0]) * grain
    value = browned + (scorch - browned) * np.clip(halo * 1.5, 0, 1)
    value = value + (char - value) * core
    return np.stack([value, value, value, alpha], axis=-1)


def _image(name, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"  # the grey and the alpha are separate data, not a premultiplied colour
    img.pixels.foreach_set(rgba.astype(np.float32).ravel())
    img.pack()
    return img


def juice_mask(loop, lo, hi, lean_rgb, seed):
    """An RGBA image (linear float, rows from lo.y up) over the plan box lo..hi: the watery juice a raw strip leaves
    where it lay, inside `loop` (its trace's outline): a thin rosy film in patches, thinning out at its edge, with a
    few soft pools where it gathered; its colour the cut's lean pulled toward a watery red (JUICE_TOWARD)."""
    rng = np.random.default_rng(seed + 29)
    noise = _field.Noise(seed + 31)
    X, Y = _grid(lo, hi, JUICE_MASK_PX)
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)
    inside = _field.inside(pts, loop).reshape(X.shape)
    d, _ = _field.distance(pts, loop)
    d = d.reshape(X.shape) * inside
    edge = _smooth(0, JUICE_EDGE, d) * (0.7 + 0.6 * noise.fbm(X * 25, Y * 25, 1.0))
    pools = np.zeros_like(X)
    for _ in range(int(rng.integers(JUICE_POOLS[0], JUICE_POOLS[1] + 1))):
        cx, cy = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
        r = rng.uniform(*JUICE_POOL_R)
        stretch, a = rng.uniform(1.0, 2.5), rng.uniform(0, math.pi)
        u = ((X - cx) * math.cos(a) + (Y - cy) * math.sin(a)) / stretch
        v = -(X - cx) * math.sin(a) + (Y - cy) * math.cos(a)
        wob = 1 + 0.3 * noise.signed(X * 40 + cx, Y * 40 + cy)
        pools = np.maximum(pools, np.exp(-((u * u + v * v) / (r * wob) ** 2) * 2))
    spread = _smooth(FILM_SPREAD[0], FILM_SPREAD[1], noise.fbm(X * FILM_SCALE, Y * FILM_SCALE, 4.0))
    alpha = np.clip(edge * np.maximum(JUICE_FILM_ALPHA * spread, JUICE_POOL_ALPHA * pools), 0, 1)
    rosy = [c + (t - c) * JUICE_MIX for c, t in zip(lean_rgb, JUICE_TOWARD)]
    base = np.array(_linear(rosy)[:3])
    shade = 1 - (1 - JUICE_POOL_SHADE) * pools[..., None]
    return np.concatenate([base[None, None, :] * shade, alpha[..., None]], axis=-1)


def juice(name, rgba, lo, hi):
    """The plate's juice trace: a wet overlay of `juice_mask`."""
    return _overlay(name, rgba, lo, hi, JUICE_ROUGHNESS, JUICE_SPECULAR)


def sear(name, rgba, lo, hi):
    """The overlay: the mask sampled at the object position's plan point; colour = its grey, alpha = its alpha."""
    return _overlay(name, rgba, lo, hi, SEAR_ROUGHNESS, SEAR_SPECULAR)


def _overlay(name, rgba, lo, hi, roughness, specular):
    mat, nodes, links, bsdf = _new(name)
    size = hi - lo
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / size[0], 1 / size[1], 1.0)
    mp.inputs["Location"].default_value = (-lo[0] / size[0], -lo[1] / size[1], 0.0)
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = _image(name + "Mask", rgba)
    tex.extension = "EXTEND"
    links.new(mp.outputs["Vector"], tex.inputs["Vector"])
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = specular
    mat.surface_render_method = "BLENDED"
    return mat


class Looks:
    """Hands each of a piece's meshes its material (one material per mesh, so a render can tint each)."""

    def __init__(self, models, cut, cls, seed, ref_loop, look=None, fat_polys=None):
        """ref_loop: the whole piece's outline (the sear's rim browning follows it); look: the piece's look keys
        (_meat STYLES look, and strip_look on a whole strip); fat_polys: {side up?: the face's fat polygons} (fat_soft
        reads them)."""
        self.models, self.cut, self.cls, self.seed = models, cut, cls, seed
        self.look, self.fat_polys = look or {}, fat_polys or {}
        cut.models = models
        self.along_x = cut.style["grain"] == "along"
        a = np.asarray(ref_loop)
        self.lo, self.hi = a.min(axis=0), a.max(axis=0)
        self.ref = ref_loop
        self.masks = {}

    def mask(self, side_up):
        if side_up not in self.masks:
            self.masks[side_up] = sear_mask(self.cut, self.ref, self.lo, self.hi, side_up, self.seed,
                                            self.look.get("sear"))
        return self.masks[side_up]

    def soft(self, side_up):
        """fat()'s soft fat for a side (None without fat_soft): its blurred mask, the plan box, the edge tint."""
        if "fat_soft" not in self.look:
            return None
        key = ("fat", side_up)
        if key not in self.masks:
            blur, pull = self.look["fat_soft"]
            lean_rgb, fat_rgb = _field.rgb(self.models["Lean"][self.cls]), _field.rgb(self.models["Fat"])
            lean_tint = self.look.get("lean_tint", LEAN_TINT[self.cls])
            fat_tint = self.look.get("fat_tint", FAT_TINT[self.cls])
            matched = [min(t * FAT_SOFT_LEAN_VALUE * ln / max(f, 1.0), 1.0)
                       for t, ln, f in zip(lean_tint, lean_rgb, fat_rgb)]
            edge = [a + (b - a) * pull for a, b in zip(fat_tint, matched)]
            self.masks[key] = (fat_mask(self.fat_polys.get(side_up, []), self.lo, self.hi, blur), self.lo, self.hi,
                               edge)
        return self.masks[key]

    def dress(self, obj, part):
        name = obj.name
        look = self.look
        if part.endswith("Lean"):
            mat = lean(name, self.along_x, self.seed, self.cls, look, self.soft(part.startswith("Top")))
        elif part.endswith("Fat"):
            mat = fat(name, self.seed, self.cls, look, self.soft(part.startswith("Top")))
        else:
            assert part.endswith("Sear"), part
            mat = sear(name, self.mask(part.startswith("Top")), self.lo, self.hi)
        obj.data.materials.append(mat)
