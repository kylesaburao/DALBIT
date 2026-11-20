"""The banchan foods' surfaces as Blender materials the table pipeline bakes, one per material slot of a kind
(_banchan_kinds), and the shared bowl's glaze. Colours come from the dump (`colours(ctx, kind)`): the food's finish
(the item's variant, or the kind's Kit.Food.Models.Finish entry), the sauce (the kind's Pieces Liner finish, else the
food JuiceStep tone steps darker, as FoodDishes.pile), the stem, head and seed finishes, each piece's tone jitter
(the `tone` attribute, Pile.Jitter steps) applied as Kit.tone does (steps on 0-255 channels, here as a brightness
ratio on the colour's mean).

The look's own numbers (gloss, the scale of flakes, veins and streaks) are named where they are set.
"""
import math

import bpy

from lib import materials
from lib.table_ctx import MAP_COLOR, MAP_ROUGHNESS, ROLE_SOLID

from . import _field
from ._banchan_kinds import FOOD, HEAD, POOL, SEED, SMEAR, STEM

GLAZE_ROUGHNESS = 0.22  # the bowl's glaze
GLAZE_BUMP = (0.04, 0.002)
ROUGH = {FOOD: 0.38, STEM: 0.42, HEAD: 0.4, SEED: 0.5, POOL: 0.12, SMEAR: 0.25}
CUBE_ROUGH = 0.25  # braised radish: a glazed sheen
FLAKE_SCALE = 150.0  # chilli flakes per stud on a kimchi piece (several texels each at 1024)
# kimchi: every part of a piece is coated in gochugaru paste, opaque and matte. The napa under it shows only as a paler,
# paste-tinted stem and a narrow midrib ridge (no white, no soft pale bands: a soft pale band on red reads as a glint
# on glass). One noise octave sets where the coat is thinner, so no fine pale speckle either.
GOCHUGARU, PASTE_MIX = (170, 38, 16), 0.45  # the kimchi finish pulled this far toward a deep red-orange chilli coat
STEM_COAT = 0.6  # the bare stem's colour: the pale napa pulled this far toward the paste (pale orange, not white)
COAT_SCALE, COAT_FROM = 22.0, (0.36, 0.52)  # the coat's thin patches on the stem: the noise's scale and the ramp
#                                             over which the paste thins to the bare stem colour
RIB_FROM = (0.55, 0.8)  # the `rib` attribute's ramp to the midrib colour: narrow, a ridge with an edge
FLAKES_DARK = (0.58, 0.64), -75  # the dark chilli flakes: the flake noise's ramp, tone steps below the paste
FLAKES_BRIGHT = 1.37, (0.62, 0.67), (214, 74, 26)  # the bright orange flakes: their noise's scale over FLAKE_SCALE,
#                                                    its ramp, their colour
LEAF_EDGE = 0.12  # the share of the leaf, from the stem, over which the paler stem turns to the deeper red leaf
DRAG_LINES = 70.0  # smear streaks per stud across the drag
TRACK_GAP = 0.03  # studs between the two chopstick tracks in the smear
TRACK_W = 0.006  # studs, a track's width
# the foods' colours where the Kit's finish reads wrong as a sculpted food (each a lerp from the dump's colour):
BRAISE_TOWARD, BRAISE_MIX = (184, 122, 58), 0.62  # braised radish: the Bark finish pulled to soy-glazed amber
GLAZE_STEP = -55  # the braising glaze under the radish, this many tone steps below the radish
SPINACH_LIFT = 0.7  # spinach: the Spinach finish pulled this far back toward its own Base green (fresh, dressed)
LINER_LIFT = 0.45  # spinach's liner (sesame oil and juice) pulled this far toward the spinach
OIL = (196, 150, 72)  # garlic's film of sesame oil (golden, see-through over the glaze)
OIL_MIX = 0.55  # the oil over the bowl's glaze
RIB_PALE = (242, 236, 222), 0.45  # the kimchi midrib's colour pulled this far toward napa white
GARLIC_RIM = (214, 184, 140)  # a garlic slice's warm, papery rim
GARLIC_CREAM, GARLIC_WARM = (240, 222, 180), 0.65  # the slice pulled this far toward a warm cream
GARLIC_ROUGH = 0.45  # a cut clove's soft moist sheen (glossier reads as grey metal)
LEAF_ROUGH = 0.88  # kimchi: the gochugaru paste is matte, no sheen
LEAF_SPECULAR = 0.05  # Principled Specular IOR Level on kimchi: no white glints on the heap's top
RIB_SHOW = 0.35  # how far the midrib shows through the paste, at most (a paler ridge, never a white patch)
POOL_EDGE = 0.7  # the pool's edge share (of its `edge` attribute) over which it fades into the glaze


def kit_tone(rgb, step):
    return [min(max(c + step, 0), 255) for c in rgb]


def _lerp(a, b, t):
    return [x + (y - x) * t for x, y in zip(a, b)]


def colours(ctx, kind):
    """{slot: sRGB 0-255} for a kind, from the dump (each change from it named above)."""
    v = ctx.values["Models"]
    fin = v["Finish"]
    pile, pc = v["Pile"], v["Pieces"][kind.key]
    variant = ctx.item.get("variant") or {}
    food = None
    if variant.get("finish"):
        food = _field.rgb(ctx.specs["finishes"][variant["finish"]])
    own = {"heap": "Spinach", "sprout": "Sprout", "garlic": "Garlic"}.get(kind.key)
    if own is not None:  # the kinds whose pieces take their own finish, as FoodDishes' and FoodSides' builders do
        food = _field.rgb(fin[own])
    if kind.key == "garlic":
        food = _lerp(food, GARLIC_CREAM, GARLIC_WARM)
    if kind.key == "heap":
        food = _lerp(food, fin["Spinach"]["Base"]["rgb"], SPINACH_LIFT)
    if kind.key == "leaf":
        food = _lerp(food, GOCHUGARU, PASTE_MIX)
    if kind.key == "cube":
        food = _lerp(food, BRAISE_TOWARD, BRAISE_MIX)
    out = {FOOD: food, SEED: _field.rgb(fin["Sesame"])}
    liner = pc.get("Liner")
    out[POOL] = _field.rgb(fin[liner]) if liner else kit_tone(food, pile["JuiceStep"])
    if kind.key == "heap":
        out[POOL] = _lerp(out[POOL], food, LINER_LIFT)
    if kind.key == "cube":
        out[POOL] = kit_tone(food, GLAZE_STEP)
    if kind.key == "garlic":
        out[POOL] = _lerp(_field.rgb(ctx.specs["finishes"]["Palette.Ceramic"]), OIL, OIL_MIX)
    out[SMEAR] = out[POOL]
    if kind.key == "leaf":
        out["Rib"] = _lerp(_field.rgb(fin["LeafStem"]), *RIB_PALE)
    if kind.key == "heap":
        out[STEM] = kit_tone(food, pc["Stem"]["Step"])
    if kind.key == "sprout":
        out[STEM] = food
        out[HEAD] = kit_tone(_field.rgb(fin["SproutHead"]), pc["HeadStep"])
    if kind.key == "garlic":
        out["Core"] = kit_tone(food, pc["CoreStep"])
    out["Bowl"] = _field.rgb(ctx.specs["finishes"]["Palette.Ceramic"])
    return out


def dress_bowl(ctx, obj):
    mat = ctx.material("Palette.Ceramic").copy()  # the cached finish stays plain for other meshes
    mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.0
    obj.data.materials.append(mat)
    materials.noise_bump(mat, scale=60, strength=GLAZE_BUMP[0], distance=GLAZE_BUMP[1])
    for p in obj.data.polygons:
        p.use_smooth = True
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: GLAZE_ROUGHNESS}, own_maps=True)


# ---------------------------------------------------------------- node helpers

class _Mat:
    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.bsdf = self.nt.nodes["Principled BSDF"]

    def node(self, kind, **inputs):
        n = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if hasattr(v, "is_output"):
                self.nt.links.new(v, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return n

    def coords(self, scale, rot_z=0.0):
        tc = self.node("ShaderNodeTexCoord")
        mp = self.node("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        mp.inputs["Rotation"].default_value = (0, 0, rot_z)
        self.nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        return mp.outputs["Vector"]

    def noise(self, scale, detail=4.0, rough=0.55):
        n = self.node("ShaderNodeTexNoise", Vector=self.coords((scale,) * 3))
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        return n.outputs["Fac"]

    def attr(self, name):
        a = self.nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = name
        return a.outputs["Fac"]

    def ramp(self, fac, lo, hi):
        m = self.node("ShaderNodeMapRange", Value=fac)
        m.inputs["From Min"].default_value, m.inputs["From Max"].default_value = lo, hi
        return m.outputs["Result"]

    def mix(self, fac, a, b, blend="MIX"):
        m = self.nt.nodes.new("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = blend
        for sock, v in (("Factor", fac), ("A", a), ("B", b)):
            if hasattr(v, "is_output"):
                self.nt.links.new(v, m.inputs[sock])
            elif isinstance(v, (int, float)):
                m.inputs[sock].default_value = v
            else:
                m.inputs[sock].default_value = materials.linear_rgba(v)
        return m.outputs["Result"]

    def jitter(self, colour, rgb, jitter):
        """colour times the piece's tone step as a brightness ratio on the colour's mean (Kit.tone's steps)."""
        mean = max(sum(rgb) / 3, 1.0)
        f = self.ramp(self.attr("tone"), -jitter, jitter)
        f.node.inputs["To Min"].default_value = 1 - jitter / mean
        f.node.inputs["To Max"].default_value = 1 + jitter / mean
        c = self.node("ShaderNodeCombineColor")
        for k in ("Red", "Green", "Blue"):
            self.nt.links.new(f, c.inputs[k])
        return self.mix(1.0, colour, c.outputs["Color"], "MULTIPLY")

    def finish(self, colour, rough, bump=None):
        self.nt.links.new(colour, self.bsdf.inputs["Base Color"])
        self.bsdf.inputs["Roughness"].default_value = rough
        if bump is not None:
            height, strength, distance = bump
            b = self.node("ShaderNodeBump", Height=height, Strength=strength, Distance=distance)
            self.nt.links.new(b.outputs["Normal"], self.bsdf.inputs["Normal"])
        return self.mat


class Looks:
    """One material per slot of a kind: dress(obj) fills the object's slots in the kind's order."""

    def __init__(self, kind, colours_by_slot, drag, smear_at, seed):
        self.kind, self.c, self.drag, self.seed = kind, colours_by_slot, drag, seed
        # the smear's middle line across the drag, in the drag-turned frame its material reads
        self.smear_mid = math.sin(-drag) * smear_at[0] + math.cos(-drag) * smear_at[1]
        self.jit = kind.jitter
        self.made = {}

    def dress(self, obj):
        for slot in self.kind.slot_names():
            if slot not in self.made:
                self.made[slot] = getattr(self, "_" + slot.lower())(self.kind.key + slot)
            obj.data.materials.append(self.made[slot])

    def _food(self, name):
        m, c, key = _Mat(name), self.c, self.kind.key
        food = c[FOOD]
        grain = m.noise(140.0, detail=6)
        if key == "leaf":  # opaque gochugaru paste over everything: a paler stem and midrib, the leaf deeper red, flakes
            zone = m.attr("zone")
            bare = _lerp(c["Rib"], food, STEM_COAT)
            coat = m.ramp(m.noise(COAT_SCALE, detail=0.0), *COAT_FROM)
            stem = m.mix(coat, bare, food)
            rib = m.ramp(m.attr("rib"), *RIB_FROM)
            rib.node.inputs["To Max"].default_value = RIB_SHOW
            stem = m.mix(rib, stem, bare)  # the midrib's ridge, paler through the paste
            body = m.mix(m.ramp(zone, 0.0, LEAF_EDGE), stem, kit_tone(food, -12))
            (lo, hi), step = FLAKES_DARK
            col = m.mix(m.ramp(m.noise(FLAKE_SCALE, detail=2), lo, hi), body, kit_tone(food, step))
            scale, (lo, hi), bright = FLAKES_BRIGHT
            col = m.mix(m.ramp(m.noise(FLAKE_SCALE * scale, detail=2), lo, hi), col, bright)
        elif key == "garlic":  # a paler core inside a creamy slice, its rim warm and papery
            zone = m.attr("zone")
            col = m.mix(m.ramp(zone, 0.35, 0.55), c["Core"], food)
            col = m.mix(m.ramp(zone, 0.8, 1.0), col, GARLIC_RIM)
            col = m.mix(m.ramp(grain, 0.3, 0.7), col, kit_tone(food, -10))
        elif key == "heap":  # dark wilted spinach, its veins a shade lighter
            veins = m.node("ShaderNodeTexWave", Vector=m.coords((90.0, 90.0, 90.0)))
            veins.inputs["Distortion"].default_value = 6.0
            col = m.mix(m.ramp(veins.outputs["Fac"], 0.85, 1.0), food, kit_tone(food, 22))
        else:  # braised radish: soy-glazed amber, the glaze pooled darker in the face's dips, a paler flesh glinting
            dips = m.ramp(m.noise(45.0, detail=3), 0.4, 0.7)
            col = m.mix(dips, kit_tone(food, 22), kit_tone(food, -30))
            col = m.mix(m.ramp(grain, 0.6, 0.8), col, kit_tone(food, 40))
        col = m.jitter(col, food, self.jit)
        rough = {"cube": CUBE_ROUGH, "garlic": GARLIC_ROUGH, "leaf": LEAF_ROUGH}.get(key, ROUGH[FOOD])
        if key == "leaf":
            m.bsdf.inputs["Specular IOR Level"].default_value = LEAF_SPECULAR
        return m.finish(col, rough, (grain, 0.35, 0.002))

    def _stem(self, name):
        m = _Mat(name)
        rgb = self.c[STEM]
        streak = m.node("ShaderNodeTexWave", Vector=m.coords((40.0, 40.0, 40.0)))
        col = m.mix(m.ramp(streak.outputs["Fac"], 0.2, 0.9), kit_tone(rgb, -10), kit_tone(rgb, 8))
        return m.finish(m.jitter(col, rgb, self.jit), ROUGH[STEM], (streak.outputs["Fac"], 0.2, 0.001))

    def _head(self, name):
        m = _Mat(name)
        rgb = self.c[HEAD]
        n = m.noise(200.0)
        col = m.mix(m.ramp(n, 0.3, 0.7), kit_tone(rgb, -14), kit_tone(rgb, 10))
        return m.finish(col, ROUGH[HEAD], (n, 0.2, 0.001))

    def _seed(self, name):
        m = _Mat(name)
        rgb = self.c[SEED]
        n = m.noise(500.0)
        return m.finish(m.mix(m.ramp(n, 0.3, 0.7), kit_tone(rgb, -25), rgb), ROUGH[SEED])

    def _pool(self, name):
        m = _Mat(name)
        rgb = self.c[POOL]
        n = m.noise(30.0, detail=3)
        col = m.mix(m.ramp(n, 0.35, 0.65), kit_tone(rgb, -12), kit_tone(rgb, 12))
        if self.kind.key == "leaf":
            col = m.mix(m.ramp(m.noise(FLAKE_SCALE * 0.6, detail=2), 0.64, 0.7), col, kit_tone(rgb, -40))
        # its edge thins out to the bowl's glaze (the film's `edge`, 0 at its rim), so it is no hard disc
        col = m.mix(m.ramp(m.attr("edge"), 0.0, POOL_EDGE), self.c["Bowl"], col)
        return m.finish(col, ROUGH[POOL], (n, 0.08, 0.001))

    def _smear(self, name):
        """The dragged smear: streaks along the drag, and two chopstick tracks wiped down to the glaze."""
        m = _Mat(name)
        rgb = self.c[SMEAR]
        along = m.coords((1.0, 1.0, 1.0), rot_z=-self.drag)
        sep = m.node("ShaderNodeSeparateXYZ", Vector=along)
        wobble = m.ramp(m.noise(25.0, detail=2), 0.0, 1.0)
        y = m.node("ShaderNodeMath")
        y.operation = "ADD"
        m.nt.links.new(sep.outputs["Y"], y.inputs[0])
        sc = m.node("ShaderNodeMath")
        sc.operation = "MULTIPLY"
        m.nt.links.new(wobble, sc.inputs[0])
        sc.inputs[1].default_value = TRACK_W * 2
        m.nt.links.new(sc.outputs[0], y.inputs[1])
        lines = m.node("ShaderNodeMath")
        lines.operation = "SINE"
        k = m.node("ShaderNodeMath")
        k.operation = "MULTIPLY"
        m.nt.links.new(y.outputs[0], k.inputs[0])
        k.inputs[1].default_value = 2 * math.pi * DRAG_LINES
        m.nt.links.new(k.outputs[0], lines.inputs[0])
        col = m.mix(m.ramp(lines.outputs[0], -1.0, 1.0), kit_tone(rgb, 18), kit_tone(rgb, -18))
        # the tracks: |(y - centre) mod gap| near zero, two of them about the smear's middle line
        tracks = None
        for off in (-TRACK_GAP / 2, TRACK_GAP / 2):
            d = m.node("ShaderNodeMath")
            d.operation = "SUBTRACT"
            m.nt.links.new(y.outputs[0], d.inputs[0])
            d.inputs[1].default_value = off + self.smear_mid
            ab = m.node("ShaderNodeMath")
            ab.operation = "ABSOLUTE"
            m.nt.links.new(d.outputs[0], ab.inputs[0])
            t = m.ramp(ab.outputs[0], TRACK_W, TRACK_W * 0.4)
            if tracks is None:
                tracks = t
            else:
                mx = m.node("ShaderNodeMath")
                mx.operation = "MAXIMUM"
                m.nt.links.new(tracks, mx.inputs[0])
                m.nt.links.new(t, mx.inputs[1])
                tracks = mx.outputs[0]
        edge = m.ramp(m.attr("edge"), 0.0, 1.0)
        thin = m.mix(edge, self.c["Bowl"], col)
        col = m.mix(tracks, thin, m.mix(0.7, self.c["Bowl"], rgb))
        return m.finish(col, ROUGH[SMEAR], (lines.outputs[0], 0.05, 0.0005))
