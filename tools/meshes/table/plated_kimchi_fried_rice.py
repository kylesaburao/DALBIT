"""plated_kimchi_fried_rice: kimchi bokkeumbap as a Seoul table serves it, mounded on the house plate: rice fried red
in kimchi and gochugaru oil with chopped kimchi, pork and scallion through it, a sunny-side-up egg on top (crisp lacy
edge, a soft yolk), gim strips and sesame over it. Eaten by spoon over six portions (p6..p1): the yolk breaks and runs,
the egg goes, the mound is scooped down to a red oil smear with a few grains and a scrap of kimchi (p0).

Each stage is one mesh in the item atlas (ATLAS_UV "item"): the rice body (a height field showing the packed grains)
with modelled grains, the mix-ins and garnish, and the egg at the stages it is there. The plate is the shared
HousePlate."""
import math
import random

import mathutils

from items import _cup_kit as cup
from lib import materials
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "FriedRicePlate"
MENU_KEY = "KimchiFriedRice"  # Kit.Food.Models.Plated's key, for a morsel built in another item
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("mound and egg", (0.0, 0.16, 0.0), 0.7, 30, 28),
    ("rice, kimchi, egg edge", (0.1, 0.22, 0.0), 0.25, 20, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

RICE_ROUGH = 0.5  # rice fried in a little oil: dry grains with a faint sheen
GRAIN_SCALE = 0.7  # fried rice's grains against steamed rice's: smaller, dried out in the pan
GRAIN_VARY = (150.0, 0.08)  # the grains' colour variation: cells per stud, value swing
# the modelled grains, dealt in turn: mostly red-orange, some the paste missed (still cream), some crisped brown
GRAIN_DEAL = ("red", "cream", "red", "browned", "red", "cream", "pale")
CREAM = (0.55, 0.65, 0.35, 0.8)  # the body's paler flecks (a grain-sized noise's band, from, to; how far toward
# Tofu's look: fine and low in contrast), and a cream grain's mix toward it (the white rice is the modelled grains)
FLECK = 0.9  # the body's pale flecks: about one grain length across
PALE = 0.4  # a grain only lightly coated: this far toward Tofu's look
BODY_MOTTLE = (0.6, 0.05)  # a gentle mottle over the body (cells per grain length, value swing)
BROWNED = (0.62, 0.75, -0.35)  # the body's crisped patches (noise band) and a browned grain's value
BODY_BROWN = -0.2  # the body's crisped patches' value: lower in contrast than a whole browned grain
OIL_SHEEN = (0.3, 0.6)  # the rice's roughness where the oil coats it, and where it is dry
FULL_GRAINS = 230  # modelled grains on the full mound (the body's colour and relief carry the rest)
POWER = 0.6  # the mound: spooned up, softer than a turned-out bowl
MOUND_R = 0.82  # the mound's radius as a share of the parts' full reach
# looks with no Kit finish of their own, from the nearest Kit looks: (base, toward, mix, value, saturation)
PORK = ("Palette.Pork", "Palette.Bark", 0.45, 0.0, -0.1)  # pork belly fried with the rice
GIM = ("Palette.Hood", "Palette.Greens", 0.2, 0.45, 0.0)  # roasted laver: a dull dark green-black
# a soft fried yolk: a pale warm golden yellow. Value only: a saturation shift works on linear colour, where warm
# colours are already near full saturation, so it would clamp them to a plastic orange
YOLK = ("Palette.Brass", "Palette.Kimchi", 0.12, 0.5, 0.0)
YOLK_RIM = (-0.2, 0.0)  # the yolk darker toward its rim (value, saturation), from YOLK_RIM_FROM of its radius
YOLK_RIM_FROM = 0.55
YOLK_SKIN = (0.15, 0.4)  # its roughness: a thin glossy membrane on the crown, a duller skin toward the rim
YOLK_MOTTLE = (3.0, 0.09)  # the yolk's mottle: cells across its radius, value swing
FRIED = ("Palette.Brass", "Palette.Walnut", 0.4)  # the white's crisp fried edge: golden brown (base, toward, mix)
FRIED_MAX = 0.85  # the most the edge takes of it
COOKED = 0.35  # a run yolk has set on the hot rice: its colour this far toward Ceramic, matte
EGG_ROUGH = 0.75  # a fried white is matte
EGG_COOKED = 0.3  # cooked white is not a glaze's white: Kit's Ceramic taken this far toward Tofu's cream
EGG_WRINKLE = 0.0012  # studs: the crisp edge's wrinkled, blistered relief
YOLK_HALO = (1.25, 0.35)  # the yolk's colour bleeding into the white round it: radius (a share of the yolk's), strength
YOLK_RUN = (1.1, 0.55)  # a broken yolk run over the white: radius (a share of the yolk's), its roughness
YOLK_EDGE = 0.3  # how far a noise breaks the yolk's painted edge (a share of its radius)
KIMCHI_ROUGH = 0.85  # kimchi fried soft: matte
KIMCHI_ROUND = 0.6  # a scrap's top eases down toward its torn edge (no glassy cut wall)
KIMCHI_TEXTURE = (60.0, -0.18, 220.0, 0.06, -0.35)  # darker veins along a scrap (cells per stud, value) and chili
# flecks (cells per stud, density, value)
GIM_ROUGH = 0.85  # laver is dull
PORK_ROUGH = 0.78  # fried pork: matte
PORK_CUT = (0.3, 2, 0.15)  # its bevel (a share of its thinnest side), the bevel's rounds, its corners' jitter
SESAME_ROUGH = 0.6
TEAR = 0.18  # how ragged a torn scrap's edge is (kimchi, laver)
KIMCHI_REACH = 0.72  # kimchi scraps lie this far out on the mound at most: whole on its top, never folded down its edge
KIMCHI_FLAT = 0.75  # and only where the mound's surface faces this far up (its normal's z): never on a scoop's wall

# real sizes (cm), scaled to the plate by pl.cm
KIMCHI = (1.1, 0.8, 0.08)
PORK_BIT = (0.9, 0.8, 0.6)
GIM_STRIP = (3.0, 0.3, 0.015)
SESAME = (0.3, 0.18, 0.1)
EGG_R = 4.4  # the white's radius
EGG_T = 0.35
YOLK_R, YOLK_H = 1.9, 0.8  # a soft yolk slumps: low for its width

# per stage: mound radius share, centre offset, spoon scoops (x, y, height, radius, depth: x, y, radius in studs;
# height and depth as shares of the uncut mound's height), the egg (whole, broken, scrap, none), mix-in counts
STAGES = {
    "p6": dict(r=1.0, c=(0.0, 0.0), scoops=[], egg="whole", kimchi=26, pork=12, scallion=18, gim=8, sesame=30),
    "p5": dict(r=1.0, c=(0.0, 0.0), scoops=[(0.15, -0.13, 0.85, 0.14, 0.45)], egg="pierced", kimchi=22, pork=10,
               scallion=14, gim=6, sesame=24),
    "p4": dict(r=0.95, c=(0.0, 0.0), scoops=[(0.15, -0.12, 0.8, 0.16, 0.55), (-0.17, -0.05, 0.75, 0.14, 0.5)],
               egg="broken", kimchi=20, pork=9, scallion=12, gim=4, sesame=18),
    "p3": dict(r=0.86, c=(0.02, 0.04), scoops=[(0.02, -0.2, 0.65, 0.22, 0.7)], egg="scrap", kimchi=16, pork=7,
               scallion=10, gim=3, sesame=12),
    "p2": dict(r=0.64, c=(0.05, 0.07), scoops=[(0.05, -0.06, 0.75, 0.12, 0.5)], egg=None, kimchi=11, pork=5,
               scallion=7, gim=1, sesame=8),
    "p1": dict(r=0.42, c=(0.08, 0.1), scoops=[(0.07, 0.05, 0.85, 0.08, 0.5)], egg=None, kimchi=6, pork=3,
               scallion=4, gim=0, sesame=5),
}
LEFT = dict(c=(0.04, 0.05), r=0.17, grains=14, kimchi=3, sesame=6)  # the finished plate's smear and leftovers
SMEAR = (0.6, 0.001, 1.7, 0.3)  # the red oil's smear: its radius (a share of LEFT's), thickness, stretch, drag

# the atlas patches. Each egg kind's white has its own (their materials differ: a halo, a run yolk, a scrap's own edge),
# the scrap's in the p0 cell, which the finished plate leaves empty (its pieces use the patches)
PATCH = {"grain": pl.patch(0), "kimchi": pl.patch(1), "pork": pl.patch(2), "scallion": pl.patch(3),
         "gim": pl.patch(4), "sesame": pl.patch(5), "yolk": pl.patch(6), "oil": pl.patch(7)}
# the egg kinds' whites: a pierced egg's white is the whole one's (the same material), its yolk differs and so has its
# own rect, as does the scrap: the two quarters of the p0 cell (the finished plate's pieces use the patches)
_P0 = pl.CELLS["p0"]
_P0_HALF = (_P0[2] - _P0[0]) / 2
EGG_PATCH = {"whole": (0.75, 0.0, 1.0, 0.25), "pierced": (0.75, 0.0, 1.0, 0.25), "broken": (0.75, 0.25, 1.0, 0.5),
             "scrap": (_P0[0], _P0[1], _P0[0] + _P0_HALF, _P0[1] + _P0_HALF)}
YOLK_PATCH = {"whole": PATCH["yolk"], "pierced": (_P0[0] + _P0_HALF, _P0[1], _P0[2], _P0[1] + _P0_HALF)}
EGG_SHAPE = {"whole": (1.0, 0.15, 1.0), "pierced": (1.0, 0.15, 1.0), "broken": (0.75, 0.25, 1.0),
             "scrap": (0.35, 0.3, 0.8)}  # the white's radius (a share of EGG_R), its outline's wobble (torn soft lobes,
# never shards) and its thickness (a share of EGG_T)
EGG_ROUND = 0.9  # how much of its thickness a white gives up toward its rim: a cooked white's soft rounded edge
EGG_BRIDGE = 0.5  # a white spans hollows narrower than this share of its radius (pp.Smoothed): no sharp folds
SCRAP_CRUMPLE = (0.08, 0.05)  # cm: the leftover scrap's rumple and twist
YOLK_LOW = {"whole": 1.0, "pierced": 0.7}  # the yolk's height, a share of YOLK_H: pierced, it has slumped
YOLK_COOKED = (0.15, 0.55, 26.0, 0.0006)  # a pierced yolk: its colour this far toward Ceramic (set), its roughness, its
# broken skin's wrinkle cells across its radius and their relief (studs)
EGG_GRID = (8, 48)  # the white's rings and spokes (pp.disc_slice): a smooth round outline
YOLK_PROFILE = [(0.0, 1.0), (0.35, 0.94), (0.6, 0.78), (0.8, 0.52), (0.93, 0.26), (1.0, 0.08), (1.04, 0.0),
                (0.0, 0.0)]  # a soft yolk's dome (shares of its radius and height): rounded, easing out to the white


def _look(ctx, spec):
    base, toward, t, _, _ = spec
    look = dict(ctx.finishes[base])
    return pl.mix(look, ctx.finishes[toward], t) if toward else look


def _mat(ctx, key, spec, rough):
    mat = pl.food_material(NAME + key, _look(ctx, spec), rough)
    cup.shift(mat, 1.0, value=spec[3], sat=spec[4])
    return mat


def _mats(ctx):
    size = _grain(ctx)
    body, grain = pp.rice_materials(NAME, pl.food_look(ctx, MENU_KEY), RICE_ROUGH, size)
    cream = ctx.finishes["Food.Models.Finish.Tofu"]
    # the body (each stage's own cell): cream patches the paste missed, crisped brown ones, the oil's sheen in patches
    freq = 1.0 / (size[0] * 2.5)
    pl.tint(body, cup.remap(body, cup.noise(body, 1.0, 1.0 / (size[0] * FLECK), detail=1.0), CREAM[0], CREAM[1], 0.0,
                            CREAM[2], smooth=True), cream)
    cup.shift(body, cup.remap(body, cup.noise(body, 1.0, freq * 1.3, detail=1.0), BROWNED[0], BROWNED[1], 0.0, 1.0,
                              smooth=True), value=BODY_BROWN)
    cup.roughness(body, cup.remap(body, cup.noise(body, 1.0, freq / 3), 0.4, 0.6, 0.0, 1.0), OIL_SHEEN[0],
                  OIL_SHEEN[1])
    # the modelled grains share texels: each kind is its own flat material (pp.grain_batches)
    cup.mottle(body, 1.0, BODY_MOTTLE[0] / size[0], BODY_MOTTLE[1])
    cup.mottle(grain, 1.0, GRAIN_VARY[0], GRAIN_VARY[1])
    kinds = {"red": grain, "cream": pl.tint(grain.copy(), CREAM[3], cream), "pale": pl.tint(grain.copy(), PALE, cream),
             "browned": grain.copy()}
    cup.shift(kinds["browned"], 1.0, value=BROWNED[2])
    m = {"body": body, "grain": [kinds[k] for k in GRAIN_DEAL]}
    m["kimchi"] = pl.food_material(NAME + "Kimchi", ctx.finishes["Palette.Kimchi"], KIMCHI_ROUGH)
    vein = cup.noise(m["kimchi"], 1.0, KIMCHI_TEXTURE[0], detail=3.0, stretch=(4.0, 1.0, 1.0))
    cup.shift(m["kimchi"], cup.remap(m["kimchi"], vein, 0.55, 0.7, 0.0, 1.0, smooth=True), value=KIMCHI_TEXTURE[1])
    cup.speckle(m["kimchi"], 1.0, KIMCHI_TEXTURE[2], KIMCHI_TEXTURE[3], KIMCHI_TEXTURE[4])
    cup.mottle(m["kimchi"], 1.0, 80.0, 0.08)
    cup.bump(m["kimchi"], vein, 1.0, 0.0005, 1.0)
    cup.bump(m["kimchi"], cup.noise(m["kimchi"], 1.0, 300.0, detail=4.0), 1.0, 0.0003, 1.0)
    m["pork"] = _mat(ctx, "Pork", PORK, PORK_ROUGH)
    cup.mottle(m["pork"], 1.0, 90.0, 0.1)
    cup.bump(m["pork"], cup.noise(m["pork"], 1.0, 220.0, detail=4.0), 1.0, 0.0006, 1.0)
    m["scallion"] = pp.scallion_material(ctx, NAME + "Scallion", PATCH["scallion"])
    m["gim"] = _mat(ctx, "Gim", GIM, GIM_ROUGH)
    cup.mottle(m["gim"], 1.0, 120.0, 0.1)
    cup.bump(m["gim"], cup.noise(m["gim"], 1.0, 200.0), 1.0, 0.0004, 1.0)
    m["sesame"] = pl.food_material(NAME + "Sesame", ctx.finishes["Food.Models.Finish.Sesame"], SESAME_ROUGH)
    m["oil"] = pl.food_material(NAME + "Oil", pl.finish_look(ctx, "Oil"), 0.08)
    return m


def _grain(ctx):
    """Fried rice's grain size: steamed rice's (table/_plated.grain_size) shrunk by GRAIN_SCALE."""
    return tuple(v * GRAIN_SCALE for v in pl.grain_size(ctx))


def _shifted(ctx, spec):
    """A spec's look with its value and saturation shifts applied, as its material shows it (a flat colour)."""
    return pl.shifted(_look(ctx, spec), spec[3], spec[4])


def _yolk_mat(ctx, x, y, yr, pierced=False):
    """A standing yolk centred at (x, y), radius yr: warm golden, deeper and darker toward its rim, a wet crown and a
    duller skin, a faint skin texture. pierced: set paler and dull, its skin broken into wrinkles."""
    mat = _mat(ctx, "Yolk", YOLK, YOLK_SKIN[0])
    d, _ = pp.xy_length(mat, x, y)
    rim = cup.remap(mat, d, yr * YOLK_RIM_FROM, yr, 0.0, 1.0, smooth=True)
    cup.shift(mat, rim, value=YOLK_RIM[0], sat=YOLK_RIM[1])
    cup.mottle(mat, 1.0, YOLK_MOTTLE[0] / yr, YOLK_MOTTLE[1])
    if pierced:
        pale, rough, cells, depth = YOLK_COOKED
        pl.tint(mat, pale, ctx.finishes["Palette.Ceramic"])
        materials.principled(mat).inputs["Roughness"].default_value = rough
        wr = mat.node_tree.nodes.new("ShaderNodeTexVoronoi")
        wr.feature = "DISTANCE_TO_EDGE"
        wr.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
        mat.node_tree.links.new(cup.coords(mat, 1.0, cells / yr), wr.inputs["Vector"])
        crease = cup.remap(mat, wr.outputs["Distance"], 0.0, 0.12, 0.0, 1.0, smooth=True)
        cup.shift(mat, cup.math_op(mat, "SUBTRACT", 1.0, crease), value=YOLK_RIM[0])
        cup.bump(mat, crease, 1.0, depth, 1.0)
        return mat
    cup.roughness(mat, rim, YOLK_SKIN[0], YOLK_SKIN[1])
    cup.bump(mat, cup.noise(mat, 1.0, 12.0 / yr, detail=3.0), 1.0, 0.0002, 1.0)
    return mat


def _egg_white(ctx, cx, cy, er, yolk=None):
    """The fried white of radius er: Kit's Ceramic a little warmer and matte, browning to a crisp lacy golden edge with
    blisters toward its rim (by its own radius, so every stage's white bakes the same into the shared egg patch).
    yolk (x, y, r, run): the yolk's colour on the white there, feathered: a faint halo round a standing yolk, or a run
    yolk spread over the white (run True), set paler on the hot rice."""
    mat = pl.food_material(NAME + "EggWhite%d" % int(cx * 1000 + cy * 100), ctx.finishes["Palette.Ceramic"],
                           EGG_ROUGH)
    pl.tint(mat, EGG_COOKED, ctx.finishes["Food.Models.Finish.Tofu"])
    dist, _ = pp.xy_length(mat, cx, cy)
    edge = cup.remap(mat, dist, er * 0.7, er * 0.97, 0.0, 1.0, smooth=True)
    lace = cup.noise(mat, 1.0, 90.0, detail=6.0, distortion=0.6)
    brown = cup.math_op(mat, "MULTIPLY", edge, cup.remap(mat, lace, 0.35, 0.6, 0.4 * FRIED_MAX, FRIED_MAX))
    base, toward, t = FRIED
    pl.tint(mat, brown, pl.mix(ctx.finishes[base], ctx.finishes[toward], t))
    cup.bump(mat, cup.math_op(mat, "MULTIPLY", lace, edge), 1.0, EGG_WRINKLE, 1.0)
    cup.mottle(mat, 1.0, 30.0, 0.03)
    if yolk:
        yx, yy, yr, run = yolk
        reach, strength = (YOLK_RUN[0], 1.0) if run else YOLK_HALO
        yd, _ = pp.xy_length(mat, yx, yy)
        wob = cup.remap(mat, cup.noise(mat, 1.0, 3.0 / yr, detail=3.0), 0.3, 0.7, -YOLK_EDGE * yr, YOLK_EDGE * yr)
        d = cup.math_op(mat, "ADD", yd, wob, clamp=False)
        fac = cup.remap(mat, d, yr * reach, yr * (reach - 0.6 if run else 0.9), 0.0, strength, smooth=True)
        yolk_look = _shifted(ctx, YOLK)
        pl.tint(mat, fac, pl.mix(yolk_look, ctx.finishes["Palette.Ceramic"], COOKED) if run else yolk_look)
        if run:
            cup.roughness(mat, fac, EGG_ROUGH, YOLK_RUN[1])
    return mat


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    size = _grain(ctx)
    m = _mats(ctx)
    full = pl.reach(ctx, "p6") * MOUND_R
    out = [plate]
    for stage, s in STAGES.items():
        parts = pl.fit_stage(ctx, stage, lambda over: _stage(ctx, stage, s, top, full, size, m, over))
        obj = pl.join_stage(ctx.mesh_name("Rice", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS))
    out.append(_finished(ctx, top, size, m))
    return out


def _stage(ctx, stage, s, top, full, size, m, over=0.0):
    seed = int(stage[1:])
    cx, cy = s["c"]
    r = full * s["r"]
    heap = pl.Heap(cx, cy, pl.outline(r, 0.06, 70 + seed), pl.dome(cx, cy, r, 1.0, POWER, 0.08, 13), s["scoops"])
    egg_h = pl.cm(ctx, YOLK_H) * YOLK_LOW.get(s["egg"], 0.0)
    heap.fit_height(pl.stage_top(ctx, stage) - top - size[2] - egg_h - over)
    ex, ey, er = _egg_spot(ctx, s["egg"], heap) if s["egg"] else (0.0, 0.0, 0.0)
    parts = pp.rice_heap(ctx.mesh_name("Rice", stage), heap, top, pl.CELLS[stage], PATCH["grain"],
                         (m["body"], m["grain"]), max(30, int(FULL_GRAINS * s["r"] ** 2)), 20 + seed, size,
                         clear=(ex, ey, er) if s["egg"] else None)
    parts += _kimchi(ctx, stage, s["kimchi"], heap, top, size, m, 80 + seed * 3)
    if s["pork"]:
        sz = [pl.cm(ctx, v) for v in PORK_BIT]
        spots = pp.surface_sticks(heap, top, s["pork"], sz, 84 + seed * 3, reach=0.92, lift=-sz[2] * 0.1)
        parts.append(pl.material_of(pp.sticks(ctx.mesh_name("Pork", stage), spots, sz, PATCH["pork"],
                                              bevel=PORK_CUT[0], segments=PORK_CUT[1], jitter=PORK_CUT[2],
                                              seed=seed * 7 + 4, vary=0.25), m["pork"]))
    if s["scallion"]:
        parts.append(pl.material_of(pp.scallion(ctx, ctx.mesh_name("Scallion", stage), heap, top, s["scallion"],
                                                88 + seed * 3, PATCH["scallion"], reach=0.92), m["scallion"]))
    if s["egg"]:
        parts += _egg(ctx, stage, s["egg"], heap, top, m)
    for i in range(s["gim"]):
        a = 0.4 + i * 0.8
        x, y = cx + r * 0.25 * math.cos(a * 2.3), cy + r * 0.25 * math.sin(a * 2.3)
        sz = (pl.cm(ctx, GIM_STRIP[0]), pl.cm(ctx, GIM_STRIP[1]))
        strip = pp.drape(ctx.mesh_name("Gim", stage, i), x, y, sz, a, pl.cm(ctx, GIM_STRIP[2]), top, PATCH["gim"],
                         heap=heap, lift=_egg_lift(ctx, s["egg"], x, y, cx, cy) + size[2] * 0.6, grid=(10, 3),
                         curl=0.002, disc=pp.torn_outline(*sz, 60 + i + seed * 5, tear=TEAR))
        parts.append(pl.material_of(strip, m["gim"]))
    spots = heap.surface_points(top, s["sesame"], 40 + seed, reach=0.8, lift=size[2])
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    return parts


def _kimchi(ctx, stage, n, heap, top, size, m, seed, flat=None):
    """n soft scraps of fried kimchi: thin torn pieces lying on the heap (or flat on the well around flat=(x, y, r))."""
    import random
    rnd = random.Random(seed)
    if not n:
        return []
    sz = [pl.cm(ctx, v) for v in KIMCHI]
    if flat:
        fx, fy, fr = flat
        spots = [(x, y, top, yaw, 0.0) for x, y, _, yaw, _ in pp.flat_sticks(fx, fy, n, fr, sz, top, seed)]
    else:
        spots = [sp for sp in pp.surface_sticks(heap, top, n * 3, sz, seed, reach=KIMCHI_REACH)
                 if heap.normal(sp[0], sp[1]).z >= KIMCHI_FLAT][:n]
    out = []
    for i, (x, y, _, yaw, _) in enumerate(spots):
        k = rnd.uniform(0.7, 1.15)
        dims = (sz[0] * k, sz[1] * k)
        scrap = pp.drape(ctx.mesh_name("Kimchi", stage, i), x, y, dims, yaw, sz[2], top, PATCH["kimchi"],
                         heap=None if flat else heap, lift=size[2] * 0.3, curl=sz[2] * rnd.uniform(-1.0, 1.5),
                         grid=(3, 2), disc=pp.torn_outline(*dims, seed + i, tear=TEAR), round_edge=KIMCHI_ROUND)
        out.append(pl.material_of(scrap, m["kimchi"]))
    return out


def _egg_lift(ctx, egg, x, y, cx, cy):
    """How far the gim lies above the rice where the egg white is under it."""
    if egg in ("whole", "pierced", "broken") and math.hypot(x - cx, y - cy) < pl.cm(ctx, EGG_R) * 0.9:
        return pl.cm(ctx, EGG_T)
    return 0.0


def _egg_spot(ctx, kind, heap):
    """Where an egg kind's white lies on the mound: (x, y, its radius)."""
    er = pl.cm(ctx, EGG_R) * EGG_SHAPE[kind][0]
    return (heap.cx, heap.cy, er) if kind != "scrap" else (heap.cx - 0.08, heap.cy + 0.06, er)


def _egg(ctx, stage, kind, heap, top, m):
    """The fried egg on the mound's top: whole (the yolk standing, its colour bleeding into the white round it),
    pierced (the yolk slumped and set, its skin broken), broken (the yolk run out over a torn white, painted on it), or
    a crumpled scrap of white. The white has real thickness and a rounded edge, and spans the mound's hollows."""
    share, wobble, thin = EGG_SHAPE[kind]
    ex, ey, er = _egg_spot(ctx, kind, heap)
    outline = pl.outline(er, wobble, 11 + len(kind), lobes=(2, 3, 4))
    yr = pl.cm(ctx, YOLK_R)
    yolk_at = {"whole": (ex + 0.01, ey - 0.01, yr, False), "pierced": (ex + 0.01, ey - 0.01, yr, False),
               "broken": (ex + 0.02, ey - 0.02, yr, True)}.get(kind)
    crumple = SCRAP_CRUMPLE if kind == "scrap" else (0.0, 0.0)
    white = pp.disc_slice(ctx.mesh_name("EggWhite", stage), ex, ey, outline, pl.cm(ctx, EGG_T) * thin, top,
                          EGG_PATCH[kind], heap=pp.Smoothed(heap, er * EGG_BRIDGE), lift=_grain(ctx)[2] * 0.4,
                          rings=EGG_GRID[0], segments=EGG_GRID[1], round_edge=EGG_ROUND, wave=pl.cm(ctx, crumple[0]),
                          twist=pl.cm(ctx, crumple[1]), yaw=0.3)
    parts = [pl.material_of(white, _egg_white(ctx, ex, ey, er, yolk_at))]
    if kind in YOLK_LOW:
        yz = top + pp.Smoothed(heap, er * EGG_BRIDGE).h(ex, ey) + pl.cm(ctx, EGG_T)
        yolk = pp.turned(ctx.mesh_name("Yolk", stage), YOLK_PROFILE, YOLK_PATCH[kind], segments=32)
        pp.place(yolk, yolk_at[0], yolk_at[1], yz - pl.cm(ctx, EGG_T) * 0.5,
                 scale=(yr, yr, pl.cm(ctx, YOLK_H) * YOLK_LOW[kind]))
        parts.append(pl.material_of(yolk, _yolk_mat(ctx, yolk_at[0], yolk_at[1], yr, pierced=kind == "pierced")))
    return parts


def _finished(ctx, top, size, m):
    """The finished plate: a thin smear of the red oil feathered into the glaze, a few grains and soft torn kimchi
    scraps in and around it, and seeds."""
    stage = "p0"
    rnd = random.Random(12)
    cx, cy = LEFT["c"]
    parts = []
    parts.append(pl.smear(ctx, ctx.mesh_name("Oil", stage), cx, cy, LEFT["r"] * SMEAR[0], top, SMEAR[1], 29,
                          PATCH["oil"], m["oil"], stretch=SMEAR[2], drag=SMEAR[3]))
    spots = []
    for _ in range(LEFT["grains"]):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT["r"] * rnd.random() ** 0.7
        spots.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + size[2] * 0.4)),
                      mathutils.Vector((0, 0, 1))))
    parts += pp.grain_batches(ctx.mesh_name("Grains", stage), spots, size, 3, PATCH["grain"], m["grain"])
    parts += _kimchi(ctx, stage, LEFT["kimchi"], None, top, size, m, 6, flat=(cx, cy, LEFT["r"] * 0.6))
    seeds = []
    for _ in range(LEFT["sesame"]):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT["r"] * rnd.random()
        seeds.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + pl.cm(ctx, SESAME[2]))),
                      mathutils.Vector((0, 0, 1))))
    g2 = pl.grains(ctx.mesh_name("Sesame", stage), seeds, [pl.cm(ctx, v) for v in SESAME], 4, PATCH["sesame"],
                   ring_n=4)
    parts.append(pl.material_of(g2, m["sesame"]))
    obj = pl.join_stage(ctx.mesh_name("Rice", stage), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS)


def morsel_piece(ctx, name):
    """A spoonful (table/_plated.py "morsels"): a clump of the red rice with a scrap of kimchi on it, sized to the
    cube morsel."""
    m = _mats(ctx)
    size = _grain(ctx)
    box, turn = pl.along(pl.morsel_box(ctx, MENU_KEY))
    cells = pl.MORSEL_CELLS
    clump = pp.rice_clump(name + "Rice", box, (m["body"], m["grain"]), size, 7, cells[0], cells[1])
    top = max(v.co.z for v in clump.data.vertices)
    sz = [pl.cm(ctx, v) for v in KIMCHI]
    kim = m["kimchi"].copy()
    pp.uv_split_material(kim, (cells[2][1], cells[2][3]), ctx.finishes["Food.Models.Finish.LeafStem"],
                         ctx.finishes["Palette.Kimchi"])
    bit = pp.sticks(name + "Kimchi", [(0.0, 0.0, top - sz[2], 0.5, 0.25)], sz, cells[2], bevel=0.25)
    return pl.settle(pl.join_stage(name, [clump, pl.material_of(bit, kim)]), turn)


def morsel_inside(ctx):
    """The cut face of a spoonful: the rice body."""
    return _mats(ctx)["body"]
