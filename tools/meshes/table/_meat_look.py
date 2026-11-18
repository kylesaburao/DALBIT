"""The raw meat's surfaces as Blender materials the table pipeline bakes (colour, normal; the sear's alpha).

- lean and fat (`tone` and `fat` meshes): near-neutral grey detail whose mean is near white, so the runtime tint
  (SurfaceAppearance.Color = FoodTone.part's colour) is today's ramp colour: muscle grain and pores on the lean, a soft
  waxy mottle on the fat, each with its relief for the normal map;
- the cut face (`solid`): the cut's real colours, Kit.Food.Models Lean[class] and Fat, banded as Cuts[cut].Bands, the
  fat cap (and a shaved slice's fat bands) fat through its depth;
- the sear overlays: grill marks laid as the parts lay them (Cuts[cut].Sear marks per segment; Sear W, Reach, Slack,
  Spread, Wobble, Yaw) and browning toward the rim, in a mask image the material samples by object position: the
  colour is a near-neutral char (the runtime tints it with FoodTone's sear colour), the alpha is the mark.
"""
import math

import bpy
import numpy as np

from lib import materials

from . import _field

# ---- the look's own choices (none of these is a Kit value)
LEAN_VALUE = (0.8, 0.98)  # the lean map's grey range (mean about 0.89): the fat reads a little paler beside it
FAT_VALUE = (0.94, 1.0)
CUT_GRAIN_VALUE = (0.86, 1.0)  # the cut face's colours are multiplied by this grain range
FIBRE_SCALE = (110.0, 14.0)  # noise cycles per stud across and along a muscle fibre (several texels a cycle at 1024)
PORE_SCALE = 300.0
FAT_MOTTLE_SCALE = 70.0
LEAN_ROUGHNESS, FAT_ROUGHNESS, CUT_ROUGHNESS, SEAR_ROUGHNESS = 0.55, 0.42, 0.6, 0.75
# Principled Specular IOR Level: moist meat, not a coat of lacquer
LEAN_SPECULAR, FAT_SPECULAR, CUT_SPECULAR, SEAR_SPECULAR = 0.3, 0.42, 0.3, 0.2
LEAN_BUMP, FAT_BUMP, CUT_BUMP = (0.35, 0.0015), (0.15, 0.001), (0.3, 0.0012)  # (strength, distance studs)
BAND_WOBBLE = 0.006  # studs a band boundary on the cut face wanders
SEAR_MASK_PX = 768  # the sear mask's long side
CHAR_VALUE = (0.28, 0.52)  # a grill mark's grey range: the tint times this reads as char, darker than the browning
BROWN_VALUE = (0.8, 0.95)  # browning's grey range
BROWN_RIM = 0.025  # studs from the rim over which browning fades in
# the overlay browns the rim and a few patches only: the tone's own ramp browns the face, so a blanket overlay would
# lay a flat veil over it
BROWN_RIM_ALPHA, BROWN_BLOTCH_ALPHA = 0.5, 0.22
BLOTCH_FROM = (0.52, 0.75)  # the browning patches: where the patch noise rises through this range
# a grate bar crosses the whole strip where the meat lies on it: a mark reaches this share of the width (the parts'
# Sear.Reach draws short blocks), broken where the sheet's billow lifts it off the bar (CONTACT_LIFT of the billow)
MARK_REACH = (0.8, 0.96)
CONTACT_LIFT = (0.5, 0.68)
MARK_ALPHA = 0.96
MARK_EDGE = 0.6  # a mark's soft edge as a share of its width (char fades into browning)
# the juice a raw strip leaves on its plate
JUICE_MASK_PX = 512  # the juice mask's long side
JUICE_DARKEN = 0.55  # the juice's colour: the cut's lean scaled this much (watery, darker than the meat)
JUICE_FILM_ALPHA = (0.0, 0.5)  # the film's alpha from where it pulled apart to where it pooled
JUICE_RING = 0.012  # studs, the dried ring's width inside the trace's edge
JUICE_RING_ALPHA = 0.7
JUICE_RING_SHADE = 0.35  # how much darker the dried ring and drops are
JUICE_DROPS = 6
JUICE_DROP_R = (0.004, 0.012)  # studs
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


def _grey(nodes, links, value, bsdf):
    c = nodes.new("ShaderNodeCombineColor")
    for k in ("Red", "Green", "Blue"):
        links.new(value, c.inputs[k])
    links.new(c.outputs["Color"], bsdf.inputs["Base Color"])


def _bump(nodes, links, height, bsdf, strength_distance):
    b = nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value, b.inputs["Distance"].default_value = strength_distance
    links.new(height, b.inputs["Height"])
    links.new(b.outputs["Normal"], bsdf.inputs["Normal"])


def _fibres(nodes, links, along_x):
    across, along = FIBRE_SCALE
    scale = (along, across, across) if along_x else (across, along, across)
    return _noise(nodes, links, _object_coords(nodes, links, scale), detail=8.0, rough=0.55)


def lean(name, along_x, seed):
    mat, nodes, links, bsdf = _new(name)
    fib = _fibres(nodes, links, along_x)
    pores = _noise(nodes, links, _object_coords(nodes, links, (PORE_SCALE + seed,) * 3), detail=2.0)
    value = _range(nodes, links, fib, *LEAN_VALUE)
    value = _math(nodes, links, "MULTIPLY", value, _range(nodes, links, pores, 0.97, 1.0, 0.55, 0.75))
    _grey(nodes, links, value, bsdf)
    bsdf.inputs["Roughness"].default_value = LEAN_ROUGHNESS
    bsdf.inputs["Specular IOR Level"].default_value = LEAN_SPECULAR
    _bump(nodes, links, fib, bsdf, LEAN_BUMP)
    return mat


def fat(name, seed):
    mat, nodes, links, bsdf = _new(name)
    mottle = _noise(nodes, links, _object_coords(nodes, links, (FAT_MOTTLE_SCALE + seed,) * 3), detail=4.0)
    _grey(nodes, links, _range(nodes, links, mottle, *FAT_VALUE), bsdf)
    bsdf.inputs["Roughness"].default_value = FAT_ROUGHNESS
    bsdf.inputs["Specular IOR Level"].default_value = FAT_SPECULAR
    _bump(nodes, links, mottle, bsdf, FAT_BUMP)
    return mat


def cut_face(name, cut, lean_rgb, fat_rgb, along_x):
    """The interior: Bands (kind, thickness) stacked over the bottom crust (slab_z from the piece's underside), the
    fat_edge attribute (1 on the cap) fat through the depth."""
    mat, nodes, links, bsdf = _new(name)
    attr = nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "slab_z"
    wob = _noise(nodes, links, _object_coords(nodes, links, (40.0, 40.0, 40.0)), detail=2.0)
    z = _math(nodes, links, "ADD", attr.outputs["Fac"], _math(nodes, links, "MULTIPLY", wob, BAND_WOBBLE * 2))
    z = _math(nodes, links, "SUBTRACT", z, BAND_WOBBLE)
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    span = cut.T
    stops = []
    h = cut.side_t
    for kind, t in cut.c["Bands"]:
        stops.append((h / span, fat_rgb if kind == "fat" else lean_rgb))
        h += t
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.0, _linear(lean_rgb)
    els[1].position, els[1].color = stops[0][0], _linear(stops[0][1])
    for pos, rgb in stops[1:]:
        e = els.new(pos)
        e.color = _linear(rgb)
    e = els.new(min(h / span, 0.999))
    e.color = _linear(lean_rgb)
    links.new(_math(nodes, links, "DIVIDE", z, span), ramp.inputs["Fac"])
    edge = nodes.new("ShaderNodeAttribute")
    edge.attribute_name = "fat_edge"
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(edge.outputs["Fac"], mix.inputs["Factor"])
    links.new(ramp.outputs["Color"], mix.inputs["A"])
    mix.inputs["B"].default_value = _linear(fat_rgb)
    fib = _fibres(nodes, links, along_x)
    grain = nodes.new("ShaderNodeMix")
    grain.data_type = "RGBA"
    grain.blend_type = "MULTIPLY"
    grain.inputs["Factor"].default_value = 1.0
    links.new(mix.outputs["Result"], grain.inputs["A"])
    gv = _range(nodes, links, fib, *CUT_GRAIN_VALUE)
    gc = nodes.new("ShaderNodeCombineColor")
    for k in ("Red", "Green", "Blue"):
        links.new(gv, gc.inputs[k])
    links.new(gc.outputs["Color"], grain.inputs["B"])
    links.new(grain.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = CUT_ROUGHNESS
    bsdf.inputs["Specular IOR Level"].default_value = CUT_SPECULAR
    _bump(nodes, links, fib, bsdf, CUT_BUMP)
    return mat


# ---------------------------------------------------------------- sear marks

def _smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def bite_segments(cut_values, share):
    """The segments FoodMeat.meat draws a cut bite in (its `shared` cut): max(1, round(Segments x share))."""
    return max(1, math.floor(cut_values["Segments"] * share + 0.5))


def sear_mask(cut, ref_loop, lo, hi, side_up, share, seed):
    """An RGBA image (float, rows from lo.y up) over the plan box lo..hi: char grey and the mark alpha. share: a cut
    bite's share of the strip (None for the whole strip), its marks laid as FoodMeat lays a bite's (its own segments,
    the first of Cuts[cut].Sear's counts)."""
    c = cut.c
    sear = cut.models["Sear"]
    rng = np.random.default_rng(seed + (7 if side_up else 13))
    noise = _field.Noise(seed + (3 if side_up else 5))
    size = hi - lo
    nx = SEAR_MASK_PX if size[0] >= size[1] else int(SEAR_MASK_PX * size[0] / size[1])
    ny = int(round(nx * size[1] / size[0]))
    xs = lo[0] + (np.arange(nx) + 0.5) / nx * size[0]
    ys = lo[1] + (np.arange(ny) + 0.5) / ny * size[1]
    X, Y = np.meshgrid(xs, ys)
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)
    d, _ = _field.distance(pts, ref_loop)
    d = d.reshape(X.shape)
    jitter = lambda a: (rng.random() - 0.5) * 2 * a  # noqa: E731
    marks = np.zeros_like(X)
    S, length = (c["Segments"], cut.L) if share is None else (bite_segments(c, share), cut.L * share)
    seg_len = length / S
    width_at = lambda x: float(np.diff(np.asarray(cut.sides(np.array([x]))), axis=0)[0, 0])  # noqa: E731
    layout = [((i + 0.5) * seg_len - length / 2, c["Sear"][i]) for i in range(S)]
    for cx, n in layout:
        for j in range(n):
            lx = jitter(sear["Wobble"]) if n == 1 else ((j / (n - 1)) - 0.5) * sear["Spread"] * seg_len
            w = width_at(cx + lx)
            reach = rng.uniform(*MARK_REACH)
            ly = jitter((1 - reach) / 2 * sear["Slack"]) * w
            yaw = math.radians(jitter(sear["Yaw"]))
            lo_y, hi_y = cut.sides(np.array([cx + lx]))
            cy = float(lo_y[0] + hi_y[0]) / 2 + ly
            dx, dy = X - (cx + lx), Y - cy
            u = dx * math.cos(yaw) + dy * math.sin(yaw)
            v = -dx * math.sin(yaw) + dy * math.cos(yaw)
            half_w, half_l = sear["W"] / 2, reach * w / 2
            ragged = 1 + 0.45 * noise.signed(X * 70, Y * 70) + 0.2 * noise.signed(X * 220, Y * 220)
            across = 1 - _smooth(half_w * (1 - MARK_EDGE), half_w * (1 + MARK_EDGE), np.abs(u) / ragged)
            # the ends taper (the bar's contact fades where the meat lifts off it)
            reach_v = np.abs(v) * (1 + 0.2 * noise.signed(Y * 30, X * 30))
            along = 1 - _smooth(half_l * 0.55, half_l, reach_v)
            across = across * (1 - 0.5 * _smooth(half_l * 0.4, half_l, reach_v))
            marks = np.maximum(marks, (across * along) ** 0.8)
    # where this side touched the bars: the down side where the sheet's billow (Cut.mid's) is low, the up side (laid
    # on the grill when flipped) where it is high
    billow = cut.noise.fbm(X * 5, Y * 5, 2.0, octaves=2)
    contact = 1 - _smooth(CONTACT_LIFT[0], CONTACT_LIFT[1], (1 - billow) if side_up else billow)
    marks = marks * contact
    blotch = _smooth(BLOTCH_FROM[0], BLOTCH_FROM[1], noise.fbm(X * 22, Y * 22, 1.0))
    rim = 1 - _smooth(0, BROWN_RIM, d)
    brown = np.maximum(BROWN_RIM_ALPHA * rim, BROWN_BLOTCH_ALPHA * blotch)
    alpha = np.maximum(MARK_ALPHA * marks, brown)
    grain = noise.fbm(X * 200, Y * 200, 2.0)
    char = CHAR_VALUE[0] + (CHAR_VALUE[1] - CHAR_VALUE[0]) * grain
    browned = BROWN_VALUE[0] + (BROWN_VALUE[1] - BROWN_VALUE[0]) * grain
    wm = np.clip(marks / np.maximum(marks + brown * 0.5, 1e-6), 0, 1) ** 0.7
    value = char * wm + browned * (1 - wm)
    rgba = np.stack([value, value, value, alpha], axis=-1)
    return rgba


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
    where it lay, inside `loop` (its trace's outline): a thin patchy film, darker and denser in a dried ring at its edge,
    a few drops; its colour the cut's lean darkened (JUICE_DARKEN)."""
    rng = np.random.default_rng(seed + 29)
    noise = _field.Noise(seed + 31)
    size = hi - lo
    nx = JUICE_MASK_PX if size[0] >= size[1] else int(JUICE_MASK_PX * size[0] / size[1])
    ny = int(round(nx * size[1] / size[0]))
    X, Y = np.meshgrid(lo[0] + (np.arange(nx) + 0.5) / nx * size[0], lo[1] + (np.arange(ny) + 0.5) / ny * size[1])
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)
    inside = _field.inside(pts, loop).reshape(X.shape)
    d, _ = _field.distance(pts, loop)
    d = d.reshape(X.shape)
    patch = _smooth(0.35, 0.65, noise.fbm(X * 14, Y * 14, 1.0))  # where the film pooled and where it pulled apart
    ring = (1 - _smooth(0, JUICE_RING, d)) * inside
    film = JUICE_FILM_ALPHA[0] + (JUICE_FILM_ALPHA[1] - JUICE_FILM_ALPHA[0]) * patch
    alpha = np.where(inside, np.maximum(film, JUICE_RING_ALPHA * ring * (0.5 + patch)), 0.0)
    drops = np.zeros_like(X)
    for _ in range(JUICE_DROPS):
        cx, cy = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
        r = rng.uniform(*JUICE_DROP_R)
        drops = np.maximum(drops, 1 - _smooth(r * 0.6, r, np.hypot(X - cx, Y - cy)))
    drops = drops * inside
    alpha = np.minimum(np.maximum(alpha, JUICE_RING_ALPHA * drops), 1.0)
    base = np.array(_linear([c * JUICE_DARKEN for c in lean_rgb])[:3])
    shade = 1 - JUICE_RING_SHADE * np.maximum(ring, drops)[..., None]  # the dried edge and drops read darker
    grain = 0.92 + 0.08 * noise.fbm(X * 160, Y * 160, 4.0)[..., None]
    rgb = base[None, None, :] * shade * grain
    return np.concatenate([rgb, alpha[..., None]], axis=-1)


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

    def __init__(self, models, cut, cls, seed, ref_loop, share):
        """ref_loop: the whole piece's outline (the sear's rim browning follows it; a bite's edge has none)."""
        self.models, self.cut, self.cls, self.seed, self.share = models, cut, cls, seed, share
        cut.models = models
        self.along_x = cut.style["grain"] == "along"
        a = np.asarray(ref_loop)
        self.lo, self.hi = a.min(axis=0), a.max(axis=0)
        self.ref = ref_loop
        self.masks = {}

    def mask(self, side_up):
        if side_up not in self.masks:
            self.masks[side_up] = sear_mask(self.cut, self.ref, self.lo, self.hi, side_up, self.share, self.seed)
        return self.masks[side_up]

    def dress(self, obj, part):
        name = obj.name
        if part.endswith("Lean"):
            mat = lean(name, self.along_x, self.seed)
        elif part.endswith("Fat"):
            mat = fat(name, self.seed)
        elif part.endswith("Sear"):
            mat = sear(name, self.mask(part.startswith("Top")), self.lo, self.hi)
        else:
            m = self.models
            mat = cut_face(name, self.cut, _field.rgb(m["Lean"][self.cls]), _field.rgb(m["Fat"]), self.along_x)
        obj.data.materials.append(mat)
