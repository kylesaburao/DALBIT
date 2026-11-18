"""The stews' solids as small sculpted meshes (brief 72, m4's family): tofu, potato, zucchini half-moons, onion, chili
and scallion rings, kimchi leaves, pork belly slices, and the steamed egg's scoops, each built at the origin (Blender
axes, z up, studs) and returned as an object with its own materials, for _stew (afloat in the pot) and _stew_plated
(ladled onto the plate) to place and join.

Sizes come from the dump's values (Kit.Food.Models.Pot: TofuSize, ZucchiniR/T, ScallionR/T/Hole, MeatL/W/T,
KimchiSize/W/H), passed in as `pot`; colours from the dump's finishes through _shade, built once per item into a
`Looks` (a dict the caller holds, never module state).

    looks(ctx, broth_rgb, stain, keys=None) -> Looks  the solids' materials (all, or only keys), stained by the broth
    material(ctx, key, broth_rgb, stain, rough, pore) -> material  one of them
    colour(ctx, key, broth_rgb, stain) -> rgb          a solid's colour
    make(kind, looks, pot, rnd, name, scale=1) -> [object]   one solid (a chili ring joined with its seeds)
    scoop(name, r, h, mat, rnd) -> object             a spoonful of steamed egg set down
    KINDS                                             the solid kinds a stew's look may list
"""
import math

import bmesh
import bpy
import mathutils
from mathutils import noise

from items import _cup_kit as cup
from lib import geometry
from table import _shade as sh

UV_LAYER = "UVMap"
SOFT = 0.22  # a cut block's edge rounding, as a share of its smallest side
TOFU_SLAB = 0.6  # a tofu slab's thickness over the dump's TofuSize (its length 1.3, its width 0.95)
SLAB_SOFT = (0.4, 3)  # a slab's edge rounding (a share of its thickness) and bevel segments: soft, spoon-broken tofu
SLAB_LUMPY = 0.06  # its outline's wander, a share of its size: no two slabs a clean rectangle
JITTER = 0.12  # a block's size jitter either way
LUMPY = 0.08  # a potato chunk's surface wander, as a share of its size
HALF_MOON_SEGMENTS = 14
RING_SEGMENTS = 16
ONION_ARC = (100.0, 170.0)  # degrees of ring an onion slice spans
ONION_R = 1.5  # an onion slice's ring radius over the zucchini's radius
ONION_W = 0.26  # an onion slice's width over its ring radius
CHILI_WALL = 0.32  # a chili ring's wall over its radius
CHILI_R = 0.8  # a chili ring's radius over the scallion's
SEEDS = 3  # seeds inside a chili ring
SEED_SIZE = 0.22  # a seed's length over the ring's radius
LEAF_GRID = (10, 5)  # a kimchi leaf's sheet: cells along and across (enough for its curl and cup to read)
PORK_GRID = (8, 6)  # a belly slice's sheet: enough rows across for its fat and lean bands
LEAF_T = 0.012  # studs, a salted cabbage leaf's thickness: thick enough to read as a slice, not paper
LEAF_STEM = 0.4  # the share of a kimchi piece that is the white rib end
LEAF_CURL = 1.4  # radians a kimchi leaf curls along its length
LEAF_CUP = 1.0  # radians it cups across its width
LEAF_WRINKLE = 0.007  # studs, a kimchi leaf's ruffles
LEAF_TAPER = 0.35  # the leafy end narrows by this share of the piece's width (the rib end is the broad one)
LEAF_ENDS = (4.0, 0.4)  # the ends round off: the width falls as 1 - |2u - 1|^power, to this share at the tips
LEAF_RAG = (5.0, 0.18)  # the torn edges: cycles along the leaf, the width's wander
RIB_FIBRE = (160.0, (1.0, 0.1, 1.0), -0.1, 0.1, 0.0008)  # the rib's fibres: cells per stud, stretch, value; its
# translucent mottle's value and saturation swing; the fibres' relief (studs)
VEIN = (70.0, 0.03, -0.12)  # a leaf's veins along its length: cells per stud, line width, value in them
FLAKES = (220.0, 0.04, -0.3, 0.2)  # chili-paste flakes on a leaf: cells per stud, density, value, saturation
LEAF_GLOW = (0.5, 0.18, -0.15)  # the leaf thins toward its edge and lets light through: mottle cells, value, saturation
PORK_BANDS = (0.3, 0.25, 0.45)  # a belly slice's layers across its width: fat, lean, fat-streaked lean
PORK_CURL = 0.6  # radians a cooked belly slice curls along its length
PORK_CUP = 0.3  # radians it cups across its width
PORK_T = 1.0  # a belly slice's thickness over the dump's MeatT
PORK_STREAK = 0.06  # the fat streak through the lean, a share of the slice's width
SCOOP_SEGMENTS = 20
SCOOP_RINGS = 6
SCOOP_PUFF = 0.35  # a steamed-egg scoop's lumps, as a share of its height
SCOOP_LUMPS = 1.2  # the lumps' frequency over the scoop: a few soft swellings, no pleats

TOFU = "Food.Models.Finish.Tofu"
ZUCCHINI = "Food.Models.Finish.Zucchini"
ZUCCHINI_FLESH = "Food.Models.Finish.ZucchiniFlesh"
SCALLION = "Food.Models.Finish.Scallion"
SCALLION_CORE = "Food.Models.Finish.ScallionCore"
KIMCHI = "Palette.Kimchi"
PORK = "Palette.Pork"
CERAMIC = "Palette.Ceramic"
BRASS = "Palette.Brass"
GREENS = "Palette.Greens"
BARK = "Palette.Bark"

# Each look is (base finish, toward finish or None, mix, value scale, saturation scale, roughness); the shares are the
# module's colour choices from the house palette: cooked potato a pale gold, onion near-white gone translucent, a green
# chili darker than scallion, cooked pork belly greyed lean and creamy fat, the kimchi rib paler than its leaf.
LOOK = {
    "tofu": (TOFU, None, 0.0, 1.0, 1.0, 0.45),
    "potato": (TOFU, BRASS, 0.42, 0.97, 1.25, 0.6),
    "zucchini_rind": (ZUCCHINI, None, 0.0, 0.85, 1.1, 0.35),
    "zucchini_flesh": (ZUCCHINI_FLESH, None, 0.0, 1.0, 1.0, 0.4),
    "onion": (CERAMIC, BRASS, 0.16, 0.88, 1.0, 0.25),
    "scallion": (SCALLION, None, 0.0, 1.0, 1.15, 0.35),
    "scallion_core": (SCALLION_CORE, None, 0.0, 1.0, 1.0, 0.35),
    "chili_green": (SCALLION, GREENS, 0.5, 0.7, 1.3, 0.25),
    "chili_red": (KIMCHI, None, 0.0, 0.85, 1.35, 0.25),
    "seed": (CERAMIC, BRASS, 0.45, 0.95, 1.2, 0.5),
    "kimchi_leaf": (KIMCHI, BRASS, 0.22, 1.12, 1.4, 0.2),
    "kimchi_rib": (CERAMIC, KIMCHI, 0.18, 1.0, 1.0, 0.2),
    "pork_fat": (PORK, CERAMIC, 0.8, 1.02, 0.45, 0.3),
    "pork_lean": (PORK, BARK, 0.4, 0.85, 1.0, 0.55),
}
EGG = "egg_skin"  # the steamed egg's spoonfuls, in the stew look's colour
EGG_ROUGH = 0.5
# the solids that take the broth's tint, and how much of the stew's stain each takes (fat soaks up the chili oil, the
# lean and the rib less)
STAIN = {"tofu": 1.0, "potato": 1.0, "zucchini_flesh": 1.0, "onion": 1.0, "pork_fat": 0.35, "pork_lean": 0.4,
         "scallion_core": 1.0, "kimchi_rib": 0.5}
GRAIN_FREQ = 140.0  # fine surface grain (tofu curd, potato starch), cells per stud
GRAIN_DEPTH = 0.0006
MOTTLE_FREQ = 45.0
MOTTLE_VALUE = 0.08
PORE_FREQ = 260.0  # the steamed egg's air pockets
PORE_SIZE = 0.35
PORE_DEPTH = 0.0012
PORE_VALUE = -0.12  # the air pockets' value shift (a smooth custard's are fainter)

KINDS = ("tofu", "tofu_slab", "potato", "zucchini", "onion", "scallion", "chili_green", "chili_red", "kimchi", "pork")


def material_rgb(ctx, key, rgb):
    """A solid's material (a LOOK key's roughness and texture) in a given colour."""
    return _material(ctx, key, None, 0.0, rgb=rgb)


def colour(ctx, key, broth_rgb, stain):
    """A solid's colour (a LOOK key), stained by the broth as its material is."""
    base, toward, share, value, sat, _ = LOOK[key]
    c = sh.rgb(ctx, base)
    if toward is not None:
        c = sh.blend(c, sh.rgb(ctx, toward), share)
    c = sh.saturate(sh.tone(c, value), sat)
    if key in STAIN and broth_rgb is not None:
        c = sh.blend(c, broth_rgb, stain * STAIN[key])
    return c


def _material(ctx, key, broth_rgb, stain, rough=None, pore=PORE_VALUE, rgb=None):
    if key == EGG:  # a spoonful of the stew's own egg: its colour is the stew look's
        c, rough = broth_rgb, EGG_ROUGH if rough is None else rough
    else:
        c = colour(ctx, key, broth_rgb, stain) if rgb is None else rgb
        rough = LOOK[key][5] if rough is None else rough
    mat = sh.new("Solid_" + key, c, rough)
    cup.mottle(mat, sh.UNIT, MOTTLE_FREQ, MOTTLE_VALUE, detail=3.0)
    if key == "kimchi_leaf":
        # a salted cabbage leaf in chili paste: a net of darker veins, flakes of the paste, and thin parts glow
        # paler where light comes through
        cup.mottle(mat, sh.UNIT, MOTTLE_FREQ * LEAF_GLOW[0], LEAF_GLOW[1], sat=LEAF_GLOW[2])
        vein = cup.crackle(mat, sh.UNIT, VEIN[0], VEIN[1])
        cup.shift(mat, vein, value=VEIN[2])
        cup.speckle(mat, sh.UNIT, FLAKES[0], FLAKES[1], FLAKES[2], sat=FLAKES[3])
    if key == "kimchi_rib":
        # the napa rib: fine fibres along it and a watery translucence in patches
        fibre = cup.noise(mat, sh.UNIT, RIB_FIBRE[0], detail=2.0, stretch=RIB_FIBRE[1])
        cup.shift(mat, cup.remap(mat, fibre, 0.45, 0.75, 0.0, 1.0, smooth=True), value=RIB_FIBRE[2])
        cup.mottle(mat, sh.UNIT, MOTTLE_FREQ / 2, RIB_FIBRE[3], sat=RIB_FIBRE[3])
        cup.bump(mat, fibre, 1.0, RIB_FIBRE[4], sh.UNIT)
        return mat
    if key == EGG:
        pore_mask = cup.remap(mat, sh.cells(mat, PORE_FREQ), 0.0, PORE_SIZE, 1.0, 0.0, smooth=True)
        cup.shift(mat, pore_mask, value=pore)
        cup.bump(mat, cup.math_op(mat, "SUBTRACT", 1.0, pore_mask), 1.0, PORE_DEPTH, sh.UNIT)
    else:
        cup.bump(mat, cup.noise(mat, sh.UNIT, GRAIN_FREQ, detail=3.0), 1.0, GRAIN_DEPTH, sh.UNIT)
    return mat


def looks(ctx, broth_rgb, stain, keys=None):
    """The solids' materials for one item (every one, or only `keys`), stained `stain` of the way toward the broth's
    colour."""
    return {k: _material(ctx, k, broth_rgb, stain) for k in (keys or list(LOOK) + [EGG])}


def material(ctx, key, broth_rgb, stain, rough=None, pore=PORE_VALUE):
    """One solid's material (a LOOK key, or EGG with broth_rgb its colour), as looks() builds it; rough overrides the
    look's roughness, pore the egg's air pockets' value shift."""
    return _material(ctx, key, broth_rgb, stain, rough, pore)


def _obj(name, bm, mats):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)
    return obj


def _block(name, size, mat, rnd, lumpy=0.0, soft=SOFT, segments=2):
    s = [x * (1 + rnd.uniform(-JITTER, JITTER)) for x in size]
    obj = geometry.bevelled_box(name, s, min(s) * soft, segments=segments)
    geometry.apply_modifiers(obj)
    if lumpy:
        off = mathutils.Vector((rnd.random() * 50, rnd.random() * 50, rnd.random() * 50))
        for v in obj.data.vertices:
            v.co *= 1 + lumpy * noise.noise(v.co / max(s) * 3 + off)
    obj.data.materials.append(mat)
    return obj


def _half_moon(name, r, t, rind, flesh):
    """A zucchini half-moon on its flat side: the cut faces pale, the curved edge the rind."""
    bm = bmesh.new()
    pts = [(r * math.cos(math.pi * k / HALF_MOON_SEGMENTS), r * math.sin(math.pi * k / HALF_MOON_SEGMENTS))
           for k in range(HALF_MOON_SEGMENTS + 1)]
    lo = [bm.verts.new((x, y - r / 2, -t / 2)) for x, y in pts]
    hi = [bm.verts.new((x, y - r / 2, t / 2)) for x, y in pts]
    bm.faces.new(list(reversed(lo))).material_index = 1
    bm.faces.new(hi).material_index = 1
    for i in range(len(pts) - 1):
        bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i])).material_index = 0
    bm.faces.new((lo[-1], lo[0], hi[0], hi[-1])).material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, [rind, flesh])


def _ring(name, r, wall, t, outer, cut, arc=360.0, segments=RING_SEGMENTS):
    """A ring (or an arc of one) lying flat: outer and inner skins `outer`, the cut faces `cut`."""
    bm = bmesh.new()
    full = arc >= 360.0
    n = segments if full else max(int(segments * arc / 360.0), 3)
    steps = n if full else n + 1
    rings = []
    for ri, z in ((r, -t / 2), (r, t / 2), (r - wall, t / 2), (r - wall, -t / 2)):
        rings.append([bm.verts.new((ri * math.cos(math.radians(arc) * k / n), ri * math.sin(math.radians(arc) * k / n),
                                    z)) for k in range(steps)])
    for a in range(4):
        b = (a + 1) % 4
        for k in range(n):
            k1 = (k + 1) % steps
            f = bm.faces.new((rings[a][k], rings[a][k1], rings[b][k1], rings[b][k]))
            f.material_index = 1 if a in (1, 3) else 0
    if not full:
        for k in (0, steps - 1):
            f = bm.faces.new([rings[a][k] for a in range(4)])
            f.material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, [outer, cut])


def _seeds(name, r, mat, rnd):
    objs = []
    for i in range(SEEDS):
        s = geometry.sphere("%sSeed%d" % (name, i), 1.0, segments=8)
        s.scale = (r * SEED_SIZE / 2, r * SEED_SIZE / 3, r * SEED_SIZE / 6)
        a = rnd.uniform(0, 2 * math.pi)
        s.location = (r * 0.35 * math.cos(a), r * 0.35 * math.sin(a), 0.0)
        s.rotation_euler = (0, 0, a)
        s.data.materials.append(mat)
        objs.append(s)
    return objs


def _sheet(name, length, width, t, mats, rnd, curl, region, wrinkle=LEAF_WRINKLE, grid=LEAF_GRID, taper=None, cup_=0.0):
    """A thin curled sheet (a kimchi leaf, a belly slice) along x, with face materials by `region(u, v)` (0..1 across
    the sheet's length and width) and thickness t; taper(u) scales its width along it (default none); cup_ (radians)
    curls it across its width as well, its edges up."""
    nu, nv = grid
    bm = bmesh.new()
    off = rnd.random() * 100
    grid = [[None] * (nv + 1) for _ in range(nu + 1)]
    for i in range(nu + 1):
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            x, y = (u - 0.5) * length, (v - 0.5) * width * (taper(u) if taper else 1.0)
            ang = curl * (u - 0.5)
            rad = length / max(abs(curl), 1e-3)
            z = (rad * (1 - math.cos(ang))) if abs(curl) > 1e-3 else 0.0
            x = rad * math.sin(ang) if abs(curl) > 1e-3 else x
            if abs(cup_) > 1e-3:
                z += width / abs(cup_) * (1 - math.cos(cup_ * (v - 0.5)))
            z += wrinkle * noise.noise(mathutils.Vector((u * 3 + off, v * 3, 0.3)))
            grid[i][j] = bm.verts.new((x, y, z))
    for i in range(nu):
        for j in range(nv):
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            f.material_index = region((i + 0.5) / nu, (j + 0.5) / nv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _obj(name, bm, mats)
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = t
    sol.offset = 0.0
    geometry.apply_modifiers(obj)
    return obj


def make(kind, lk, pot, rnd, name, scale=1.0, thick=1.0):
    """One solid of `kind` at the origin, sized from the dump's Pot values times `scale` (a sheet's thickness also
    times `thick`), with its seeded variation. Returns [the object]."""
    if kind == "tofu":
        s = pot["TofuSize"] * scale
        return [_block(name, (s, s, s * 0.85), lk["tofu"], rnd)]
    if kind == "tofu_slab":
        s = pot["TofuSize"] * scale
        return [_block(name, (s * 1.3, s * 0.95, s * TOFU_SLAB), lk["tofu"], rnd, lumpy=SLAB_LUMPY, soft=SLAB_SOFT[0],
                       segments=SLAB_SOFT[1])]
    if kind == "potato":
        s = pot["TofuSize"] * 0.85 * scale
        return [_block(name, (s, s * 0.9, s * 0.8), lk["potato"], rnd, lumpy=LUMPY)]
    if kind == "zucchini":
        return [_half_moon(name, pot["ZucchiniR"] * scale, pot["ZucchiniT"] * scale, lk["zucchini_rind"],
                           lk["zucchini_flesh"])]
    if kind == "onion":
        r = pot["ZucchiniR"] * ONION_R * scale
        return [_ring(name, r, r * ONION_W, pot["ScallionT"] * scale, lk["onion"], lk["onion"],
                      arc=rnd.uniform(*ONION_ARC), segments=RING_SEGMENTS * 2)]
    if kind == "scallion":
        r = pot["ScallionR"] * scale
        return [_ring(name, r, r * (1 - pot["ScallionHole"]), pot["ScallionT"] * scale, lk["scallion"],
                      lk["scallion_core"])]
    if kind in ("chili_green", "chili_red"):
        r = pot["ScallionR"] * CHILI_R * scale
        ring = _ring(name, r, r * CHILI_WALL, pot["ScallionT"] * scale, lk[kind], lk[kind])
        return [geometry.join(name, [ring] + _seeds(name, r, lk["seed"], rnd))]
    if kind == "kimchi":
        s = pot["KimchiSize"] * scale * (1 + rnd.uniform(-JITTER, JITTER))
        stem = rnd.random() < 0.5
        rag = rnd.random() * 50

        def width(u):  # tapered to the leafy end, rounded at both ends, its edges torn
            ends = max(1 - abs(2 * u - 1) ** LEAF_ENDS[0], LEAF_ENDS[1])
            torn = 1 + LEAF_RAG[1] * noise.noise(mathutils.Vector((u * LEAF_RAG[0] + rag, 0.5, 0.5)))
            return (1 - LEAF_TAPER * ((1 - u) if not stem else u)) * ends * torn

        return [_sheet(name, s * 1.3, s * pot["KimchiW"], LEAF_T * scale * thick,
                       [lk["kimchi_leaf"], lk["kimchi_rib"]], rnd,
                       LEAF_CURL * rnd.uniform(0.5, 1.2),
                       lambda u, v: 1 if (u < LEAF_STEM if stem else u > 1 - LEAF_STEM) else 0,
                       taper=width, cup_=LEAF_CUP * rnd.uniform(0.5, 1.2))]
    if kind == "pork":
        bands = [sum(PORK_BANDS[:i + 1]) for i in range(len(PORK_BANDS))]
        return [_sheet(name, pot["MeatL"] * scale, pot["MeatW"] * scale, pot["MeatT"] * scale * PORK_T * thick,
                       [lk["pork_fat"], lk["pork_lean"]], rnd, PORK_CURL * rnd.uniform(0.3, 1.0),
                       lambda u, v: 0 if v < bands[0] or bands[1] < v < bands[1] + PORK_STREAK else 1, wrinkle=0.0,
                       grid=PORK_GRID, cup_=PORK_CUP * rnd.uniform(0.5, 1.2))]
    raise KeyError(kind)


def scoop(name, r, h, mat, rnd):
    """A spoonful of steamed egg set down: a soft lumpy dome with a torn edge."""
    bm = bmesh.new()
    off = mathutils.Vector((rnd.random() * 40, rnd.random() * 40, 0.0))
    rings = []
    for k in range(SCOOP_RINGS + 1):
        a = math.pi / 2 * k / SCOOP_RINGS
        ring = []
        for s in range(SCOOP_SEGMENTS):
            t = 2 * math.pi * s / SCOOP_SEGMENTS
            p = mathutils.Vector((math.cos(t), math.sin(t), 0.0))
            wob = 1 + SCOOP_PUFF * 0.5 * noise.noise(p * SCOOP_LUMPS + off)
            rr = r * math.cos(a) * wob
            q = mathutils.Vector((p.x * math.cos(a), p.y * math.cos(a), math.sin(a)))
            z = h * math.sin(a) * (1 + SCOOP_PUFF * noise.noise(q * SCOOP_LUMPS + off))
            ring.append(bm.verts.new((rr * math.cos(t), rr * math.sin(t), max(z, 0.0))))
        rings.append(ring)
    bottom = bm.verts.new((0.0, 0.0, 0.0))
    for s in range(SCOOP_SEGMENTS):
        s1 = (s + 1) % SCOOP_SEGMENTS
        bm.faces.new((bottom, rings[0][s1], rings[0][s]))
        for k in range(SCOOP_RINGS):
            bm.faces.new((rings[k][s], rings[k][s1], rings[k + 1][s1], rings[k + 1][s]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, [mat])
