"""The plated family's shared forms (not an item): the house plate every plated dish and the bare place plate sit on,
and the pile helpers the plated foods build their stages from. Blender axes (z up), studs, origin at the foot centre.

    house_plate(ctx) -> (plate, well)   the house plate, built and tagged (role solid, every stage, own_maps, the plate
                                        flair slot's vessel, colour and normal maps, a uniform roughness swatch);
                                        append `plate` to build()'s list. well: {top, r, rim_r, lip, outer_r,
                                        inner}: the well top the food lands on, the flat well's radius, where the rim
                                        starts rising, the lip's height, the outer radius, and the inside profile
                                        [(r, h)] from the centre out to the lip (for _kit.radius_at).

The pile toolkit (below the plate) lays a stage's atlas cell and patches (ATLAS_UV "item"), reads the dump (stage_top,
share, reach, food_look, finish_look, cm), builds heaps (Heap, outline, dome, fit_stage), grains, strands, blobs, and a
finished plate's leftover smear (smear: a thin film whose colour feathers into the glaze, feather).
The pieces built on it (rice, noodles, toppings) are table/_plated_parts.py.

The morsel API (the held items morsel_<food> build their bite from it; any item's ctx will do):

    DISHES                               {Kit.Food.Models.Plated key: dish module}: the foods served here
                                         (MidnightNaengmyeon, Japchae, KimchiFriedRice, SteamedRice, Default)
    morsel_piece(ctx, food_key, name) -> obj   one held bite of that food, a chopstick pinch of the dish's own pieces
                                         in its own materials: buckwheat strands with a cucumber shred, glass noodles
                                         with a carrot shred and an egg ribbon, a clump of red rice with a scrap of
                                         kimchi, a clump of white rice, a glazed piece (Default; an unknown key too).
                                         Untagged, one joined mesh, in its own frame: Blender axes, centred on x and
                                         y, resting on z = 0, its length along the longer plan side of the food's
                                         morsel box (morsel_box). UVs in 0..1 on MORSEL_CELLS' 2 x 2 grid (a food's
                                         repeated strands or grains overlap in one cell by design). Each call builds
                                         a fresh object (call it once per bite stage); materials are shared by name.
    morsel_inside(ctx, food_key) -> material   the material a bite's cut face takes (the noodle or rice body, a
                                         piece's pale inside)
    morsel_box(ctx, food_key) -> (x, y, z)     the dump's morsel_<food> box in Blender axes (Kit.Food.Eat.Morsel
                                         when the dump has none)

The dispatch imports the dish modules, so a caller needs every file of the family: _plated.py, _plated_parts.py and
plated_*.py.

The plate reads only Kit.Food.Models.Plate (the dump's `values`), never an item's pieces, so it is the same mesh with
the same UVs in every item that shows it (the plated dishes, the bare plate, the Edit-time prop plate): one upload.
Its UVs are final (the top and the underside as planar discs, the outer edge as two strips): an own_maps mesh keeps
the UVs its module lays.
"""
import math

import bmesh

from items import _cup_kit as cup
from items import _plate_kit as pk
from lib import materials
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit

PLATE = "HousePlate"  # the upload name, shared by every item that shows the house plate
CERAMIC = "Palette.Ceramic"  # the house plate's finish (FoodDishes.plate builds it in Ceramic)
SEGMENTS = 80  # a plate shows at every seat: kept near 6,000 triangles
CHAIKIN_PASSES = 1

# The profile, as shares of Kit.Food.Models.Plate's lengths (R, T, the foot, the well, the rim). Why shares: the parts
# version is a flat well, a raised rim ring and a bead; the mesh turns them into one thrown plate whose well top, rim
# and lip land on the same heights, with a rounded lip and an underside sloping in to the foot ring.
RISE_FROM = 0.35  # where the inside starts curving up, as a share of the way from the well's edge to the rim
LIP_IN = 0.55  # the lip's crest, as a share of the rim's width in from its inner edge
EDGE_DROP = 0.45  # how far the outer edge drops below the lip, as a share of the rim and bead height
UNDER_IN = 0.06  # the underside's outer turn, a share of R in from the edge
FOOT_SPLAY = 0.04  # the foot ring's outer splay and its bevel, shares of the foot radius
FOOT_W = 0.08  # the foot ring's width, a share of the foot radius
BASE_RISE = 0.7  # the recessed base inside the foot ring, a share of the foot height

# UV layout (final, 0..1): the top disc, the underside disc and the outer edge's two half strips.
TOP_UV = (0.375, 0.625, 0.37)  # centre u, centre v, radius
UNDER_UV = (0.875, 0.625, 0.12)
STRIPS_UV = ((0.005, 0.135, 0.995, 0.245), (0.005, 0.01, 0.995, 0.12))  # (u0, v0, u1, v1) per half
UP_NZ = 0.45  # a face whose normal's z is above this takes the top disc; below minus this, the underside

# The glaze (procedural, object coordinates, baked): every change moves value and saturation only, so the hue is the
# finish's own. Units are studs.
THROW_PERIOD = 0.022  # studs between the throwing rings across the well
THROW_DEPTH = 0.00015  # their relief: a faint ripple under the glaze
PEEL_FREQ = 140.0  # the glaze's orange-peel, cells per stud
PEEL_DEPTH = 0.00025
MOTTLE = (6.0, 0.035)  # cloudy tone in the glaze: cells per stud, value swing
IRON = (90.0, 0.07, -0.55, 0.3)  # iron specks: cells per stud, density, value, saturation
PALE = (55.0, 0.05, 0.05)  # paler flecks where the glaze runs thick
RAW_CLAY = (-0.22, 0.6)  # the unglazed foot ring: value and saturation against the glaze
LIP_THIN = (-0.06, 0.18)  # the glaze thinning over the lip's crest


def _dims(ctx):
    v = ctx.values["Models"]["Plate"]
    r = v["R"]
    foot_r, foot_h = r * v["FootR"], v["FootH"]
    top = foot_h + v["WellT"] + v["StepH"]
    rim_r = r - v["RimT"]
    lip = v["T"]
    return {"R": r, "foot_r": foot_r, "foot_h": foot_h, "top": top, "well_r": r * v["WellR"], "rim_r": rim_r,
            "rim_top": foot_h + v["WellT"] + v["Rim"], "lip": lip}


def _profile(d):
    """The plate's section [(r, h)] from the top centre out over the lip and back under to the bottom centre."""
    r, top, lip = d["R"], d["top"], d["lip"]
    well, rim, fr, fh = d["well_r"], d["rim_r"], d["foot_r"], d["foot_h"]
    crest = rim + (r - rim) * LIP_IN
    edge = lip - (lip - top) * EDGE_DROP
    under = r * (1 - UNDER_IN)
    inside = [(0.0, top), (well * 0.5, top), (well, top), (well + (rim - well) * RISE_FROM, top + (lip - top) * 0.08),
              (rim, d["rim_top"]), (crest, lip)]
    outside = [(r - (r - crest) * 0.35, lip - (lip - edge) * 0.25), (r, edge), (r - (r - crest) * 0.2, top),
               (under, fh + (top - fh) * 0.55), (fr * (1 + FOOT_SPLAY * 3), fh * 1.05), (fr * (1 + FOOT_SPLAY), fh),
               (fr, fh * 0.35), (fr * (1 - FOOT_SPLAY * 0.5), 0.0), (fr * (1 - FOOT_W), 0.0),
               (fr * (1 - FOOT_W - FOOT_SPLAY), fh * BASE_RISE), (fr * 0.6, fh * BASE_RISE), (0.0, fh * BASE_RISE)]
    pts = pk.chaikin(inside + outside, CHAIKIN_PASSES)
    pts[0] = (0.0, top)
    pts[-1] = (0.0, fh * BASE_RISE)
    # the smoothing pulls the edge and the lip in: stretch them back to the Kit's radius and height
    rmax = max(p[0] for p in pts)
    hmax = max(p[1] for p in pts)
    pts = [(pr * r / rmax, ph if ph <= top else top + (ph - top) * (lip - top) / (hmax - top)) for pr, ph in pts]
    return pts, inside


def _final_uvs(obj, d):
    """Lays the plate's final UVs: faces looking up on the top disc, faces looking down on the underside disc (both
    planar, so the well's texels are even), the rest round the edge in two half strips by angle and height."""
    r = d["R"]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.verify()
    side = [f for f in bm.faces if -UP_NZ <= f.normal.z <= UP_NZ]
    zs = [v.co.z for f in side for v in f.verts]
    z0, z1 = min(zs), max(zs)
    for f in bm.faces:
        nz = f.normal.z
        c = f.calc_center_median()
        if nz > UP_NZ or nz < -UP_NZ:
            cu, cv, cr = TOP_UV if nz > 0 else UNDER_UV
            for lp in f.loops:
                x, y = lp.vert.co.x, lp.vert.co.y
                lp[uv].uv = (cu + x / r * cr, cv + y / r * cr * (1 if nz > 0 else -1))
            continue
        half = 0 if math.atan2(c.y, c.x) >= 0 else 1
        u0, v0, u1, v1 = STRIPS_UV[half]
        for lp in f.loops:
            a = math.atan2(lp.vert.co.y, lp.vert.co.x)
            if half == 0 and a < 0:
                a = 0.0 if a > -math.pi / 2 else math.pi  # a corner on the seam of the upper half
            if half == 1 and a > 0:
                a = 0.0 if a < math.pi / 2 else -math.pi
            t = abs(a) / math.pi
            s = (lp.vert.co.z - z0) / (z1 - z0)
            lp[uv].uv = (u0 + (u1 - u0) * t, v0 + (v1 - v0) * s)
    bm.to_mesh(obj.data)
    bm.free()


def _glaze(ctx, d):
    """The plate's glaze: its own material (never the shared Ceramic one, which other meshes use), with the throwing
    rings, orange-peel, mottling, iron specks, a thinner glaze over the lip and the bare clay of the foot ring."""
    mat = materials.make(PLATE + "Glaze", ctx.finishes[CERAMIC])
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    cup.mottle(mat, 1.0, MOTTLE[0], MOTTLE[1])
    cup.speckle(mat, 1.0, PALE[0], PALE[1], PALE[2])
    cup.speckle(mat, 1.0, IRON[0], IRON[1], IRON[2], sat=IRON[3])
    # the lip's crest: the glaze thins and the body shows warmer through it
    lip_band = cup.height(mat, 1.0, d["rim_top"], d["lip"])
    cup.shift(mat, lip_band, value=LIP_THIN[0], sat=LIP_THIN[1])
    # the foot ring is left unglazed: below the foot's top and outside the recessed base
    foot = cup.height(mat, 1.0, d["foot_h"] * 1.3, d["foot_h"] * 0.4)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    ln = nodes.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    comb = nodes.new("ShaderNodeCombineXYZ")
    links.new(sep.outputs["X"], comb.inputs["X"])
    links.new(sep.outputs["Y"], comb.inputs["Y"])
    links.new(comb.outputs["Vector"], ln.inputs[0])
    ring = cup.remap(mat, ln.outputs["Value"], d["foot_r"] * (1 - FOOT_W - FOOT_SPLAY * 2),
                     d["foot_r"] * (1 - FOOT_W), 0.0, 1.0, smooth=True)
    cup.shift(mat, cup.math_op(mat, "MULTIPLY", foot, ring), value=RAW_CLAY[0], sat=RAW_CLAY[1])
    # relief: throwing rings round the well (radial waves), the glaze's orange-peel
    in_well = cup.remap(mat, ln.outputs["Value"], d["rim_r"], d["well_r"], 0.0, 1.0, smooth=True)
    cup.bump(mat, cup.math_op(mat, "MULTIPLY", throw_rings(mat, comb.outputs["Vector"]), in_well), 1.0, THROW_DEPTH,
             1.0)
    cup.bump(mat, cup.noise(mat, 1.0, PEEL_FREQ, detail=2.0), 1.0, PEEL_DEPTH, 1.0)
    return mat


def throw_rings(mat, xy):
    """The house plate's throwing rings as a socket (0..1) in mat: a rings wave over xy, a vector socket in the plate's
    frame with z 0 (for the glaze's relief, or a liquid over the well showing them through)."""
    wave = mat.node_tree.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "SPHERICAL"
    wave.inputs["Scale"].default_value = 1.0 / THROW_PERIOD
    wave.inputs["Distortion"].default_value = 1.5
    wave.inputs["Detail"].default_value = 1.0
    mat.node_tree.links.new(xy, wave.inputs["Vector"])
    return wave.outputs["Fac"]


def house_plate(ctx):
    """The house plate, built and tagged for every stage of ctx's item: (plate, well). See the module header."""
    d = _dims(ctx)
    prof, inside = _profile(d)
    plate = kit.lathe(PLATE, prof, SEGMENTS)
    _final_uvs(plate, d)
    mat = _glaze(ctx, d)
    plate.data.materials.append(mat)
    cup.shade(plate)
    ctx.tag(plate, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: cup.roughness_of(mat)},
            own_maps=True, vessel=True)
    well = {"top": d["top"], "r": d["well_r"], "rim_r": d["rim_r"], "lip": d["lip"], "outer_r": d["R"],
            "inner": [(r, h) for r, h in inside]}
    return plate, well


# ---------------------------------------------------------------- the pile toolkit (the plated foods' stages)
# A stage of a plated dish is one joined mesh in the item atlas (ATLAS_UV "item"): a heap (a height field over the
# well, unwrapped from its top by arc length into the stage's cell), plus repeated small things (grains, noodle
# strands, seeds) whose UVs all share one small patch, plus toppings, each smart-unwrapped into its own patch. Every
# material is procedural in object coordinates, so the render and the bake agree.

# The item atlas: a cell per stage (u0, v0, u1, v1), and the patches down the right-hand column.
CELLS = {"p6": (0.0, 0.625, 0.375, 1.0), "p5": (0.375, 0.625, 0.75, 1.0), "p4": (0.0, 0.25, 0.375, 0.625),
         "p3": (0.375, 0.25, 0.75, 0.625), "p2": (0.0, 0.0, 0.25, 0.25), "p1": (0.25, 0.0, 0.5, 0.25),
         "p0": (0.5, 0.0, 0.75, 0.25)}
PATCH_COLS, PATCH_ROWS = 2, 8  # the patches: a 2 x 8 grid over the column u 0.75..1
PATCH_U0 = 0.75
PATCH_INSET = 0.008  # UV units kept clear inside a cell or patch's edge (wider than the bake margin)
TUCK = 0.003  # studs a heap's edge tucks below the well top, so no seam shows against the plate
FLOOR = 0.004  # studs: the thinnest a heap gets where a scoop reaches the plate (a film of food stays)


def patch(i):
    """The i-th patch rect (u0, v0, u1, v1), row by row from the top of the column."""
    col, row = i % PATCH_COLS, i // PATCH_COLS
    assert row < PATCH_ROWS, "patch %d is past the column" % i
    w, h = (1 - PATCH_U0) / PATCH_COLS, 1.0 / PATCH_ROWS
    return (PATCH_U0 + col * w, 1 - (row + 1) * h, PATCH_U0 + (col + 1) * w, 1 - row * h)


def _inset(rect):
    u0, v0, u1, v1 = rect
    return (u0 + PATCH_INSET, v0 + PATCH_INSET, u1 - PATCH_INSET, v1 - PATCH_INSET)


def fit_uv(obj, rect, keep_aspect=True):
    """Moves obj's UVs (any range) into rect, scaled evenly (keep_aspect) or stretched to fill it."""
    u0, v0, u1, v1 = _inset(rect)
    data = obj.data.uv_layers.active.data
    us = [d.uv[0] for d in data]
    vs = [d.uv[1] for d in data]
    a0, a1, b0, b1 = min(us), max(us), min(vs), max(vs)
    su = (u1 - u0) / max(a1 - a0, 1e-9)
    sv = (v1 - v0) / max(b1 - b0, 1e-9)
    if keep_aspect:
        su = sv = min(su, sv)
    for d in data:
        d.uv = (u0 + (d.uv[0] - a0) * su, v0 + (d.uv[1] - b0) * sv)
    return obj


def smart_uv(obj, rect):
    """Smart-unwraps a small piece (a topping) and puts its islands in rect."""
    from lib import bake
    from lib import geometry
    geometry.apply_modifiers(obj)
    bake.ensure_uv(obj)
    return fit_uv(obj, rect)


def stage_top(ctx, stage):
    """The parts version's top at a stage (the box's max y, studs): what the stage's food should reach."""
    return ctx.stage(stage)["box"]["max"][1]


def share(ctx, stage):
    """The share of the dish left at a stage (the driver's DishLeft: 1 full, 0 finished)."""
    return float(ctx.stage(stage)["driver"]["DishLeft"])


def food_look(ctx, key=None):
    """A menu item's food look from Kit.Food.Models.Plated (the dump's values): a finish, or Base mixed Toward. key is
    the menu item (default ctx's plated item); an item with no entry takes Default."""
    plated = ctx.values["Models"]["Plated"]
    entry = plated.get(key or ctx.item["variant"]["item"]) or plated[DEFAULT]
    f = entry["Food"]
    return mix(f["Base"], f["Toward"], f["Mix"]) if "Base" in f else dict(f)


def mix(a, b, t):
    """A look between two resolved looks (a's material)."""
    return {"material": a["material"], "rgb": [x + (y - x) * t for x, y in zip(a["rgb"], b["rgb"])],
            "transparency": 0.0, "reflectance": 0.0}


def shifted(look, value=0.0, sat=0.0):
    """A look with a value and saturation shift applied as cup.shift's HSV node applies it (on the linear colour the
    material holds), back in sRGB: the flat colour a uv split or a tint paints to match a shifted material."""
    import colorsys
    lin = [materials.srgb_to_linear(c) for c in look["rgb"]]
    h, s, v = colorsys.rgb_to_hsv(*lin)
    out = colorsys.hsv_to_rgb(h, min(s * (1 + sat), 1.0), v * (1 + value))
    return dict(look, rgb=[255 * _to_srgb(min(max(c, 0.0), 1.0)) for c in out])


def _to_srgb(c):
    """Linear 0..1 to sRGB 0..1 (the inverse of lib/materials.srgb_to_linear's transfer)."""
    return c * 12.92 if c <= materials.SRGB_LINEAR_CUT / 12.92 else 1.055 * c ** (1 / 2.4) - 0.055


def food_material(name, look, roughness):
    """A food material from a resolved look: never metallic (Kit blends toward Brass are a colour, not a metal), its
    roughness the food's own."""
    mat = materials.make(name, look)
    b = materials.principled(mat)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = roughness
    b.inputs["Alpha"].default_value = 1.0
    mat.surface_render_method = "DITHERED"
    return mat


class Heap:
    """A height field of food over the well: height(x, y) (studs above the well top, Blender x, y) inside an outline
    radius(theta) about (cx, cy). Scoops (spoon or chopstick marks) cut it: each (x, y, z, a, c) an ellipsoid of radius
    a across and c deep centred at height z above the well top; the food inside it goes."""

    def __init__(self, cx, cy, radius, height, scoops=()):
        self.cx, self.cy = cx, cy
        self.radius = radius
        self.height = height
        self.scoops = list(scoops)
        self.k = 1.0  # fit_height's scale on the whole field, scoops included

    def raw(self, x, y):
        dx, dy = x - self.cx, y - self.cy
        rr = self.radius(math.atan2(dy, dx))
        if math.hypot(dx, dy) >= rr:
            return 0.0
        z = self.height(x, y)
        for sx, sy, sz, a, c in self.scoops:
            d = math.hypot((x - sx) / a, (y - sy) / a)
            if d < 1:
                z = min(z, sz - c * math.sqrt(1 - d * d))
        return z

    def h(self, x, y):
        dx, dy = x - self.cx, y - self.cy
        if math.hypot(dx, dy) >= self.radius(math.atan2(dy, dx)):
            return 0.0
        return max(self.raw(x, y) * self.k, FLOOR)

    def peak(self, n=48):
        """The highest the field reaches (unscaled), sampled on an n x n grid over its outline."""
        rmax = max(self.radius(2 * math.pi * k / 32) for k in range(32))
        return max(self.raw(self.cx + rmax * (2 * i / n - 1), self.cy + rmax * (2 * j / n - 1))
                   for i in range(n + 1) for j in range(n + 1))

    def fit_height(self, target):
        """Scales the field so its highest point is `target` studs above the well top."""
        self.k = target / max(self.peak(), 1e-6)
        return self

    def normal(self, x, y, e=0.004):
        import mathutils
        gx = (self.h(x + e, y) - self.h(x - e, y)) / (2 * e)
        gy = (self.h(x, y + e) - self.h(x, y - e)) / (2 * e)
        return mathutils.Vector((-gx, -gy, 1.0)).normalized()

    def mesh(self, name, top, rect, rings=26, segments=72, edge_bias=None):
        """The heap's surface as a mesh on the well top `top`, its UVs unwrapped from the summit by arc length along
        each spoke into rect; its edge tucks under the well top. Its rings are a little denser toward the edge, or,
        given edge_bias (> 1), packed toward it by that power (a steep foot shows no facets)."""
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new(kit.UV_NAME)
        grid, arcs = [], []
        centre = bm.verts.new((self.cx, self.cy, top + self.h(self.cx, self.cy)))
        for j in range(segments):
            th = 2 * math.pi * j / segments
            rr = self.radius(th)
            spoke, s, prev = [], [], centre.co.copy()
            acc = 0.0
            for i in range(1, rings + 1):
                q = (i / rings) ** 0.85 if edge_bias is None else 1 - (1 - i / rings) ** edge_bias
                x, y = self.cx + rr * q * math.cos(th), self.cy + rr * q * math.sin(th)
                z = top + (self.h(x, y) if i < rings else -TUCK)
                v = bm.verts.new((x, y, z))
                acc += (v.co - prev).length
                prev = v.co.copy()
                spoke.append(v)
                s.append(acc)
            grid.append(spoke)
            arcs.append(s)
        smax = max(s[-1] for s in arcs)

        def uv_of(j, i):
            if i < 0:
                return (0.5, 0.5)
            th = 2 * math.pi * j / segments
            k = arcs[j][i] / smax * 0.5
            return (0.5 + k * math.cos(th), 0.5 + k * math.sin(th))

        for j in range(segments):
            j1 = (j + 1) % segments
            f = bm.faces.new((centre, grid[j][0], grid[j1][0]))
            for lp, (jj, ii) in zip(f.loops, ((j, -1), (j, 0), (j1, 0))):
                lp[uv].uv = uv_of(jj, ii)
            for i in range(rings - 1):
                f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j1][i + 1], grid[j1][i]))
                for lp, (jj, ii) in zip(f.loops, ((j, i), (j, i + 1), (j1, i + 1), (j1, i))):
                    lp[uv].uv = uv_of(jj, ii)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            if f.normal.z < 0:
                f.normal_flip()
        obj = kit._object(name, bm)
        for p in obj.data.polygons:
            p.use_smooth = True
        fit_uv(obj, rect)
        return obj

    def surface_points(self, top, n, seed, reach=1.0, lift=0.0):
        """n points spread over the heap's surface (a jittered grid in the outline, `reach` of its radius), each
        (position, normal) with the position `lift` studs off the surface along the normal."""
        import random
        import mathutils
        rnd = random.Random(seed)
        side = max(1, int(math.ceil(math.sqrt(n * 4 / math.pi))))
        rmax = max(self.radius(2 * math.pi * k / 16) for k in range(16)) * reach
        cells = [(i, j) for i in range(side) for j in range(side)]
        rnd.shuffle(cells)
        out = []
        for i, j in cells:
            x = self.cx + rmax * (2 * (i + rnd.random()) / side - 1)
            y = self.cy + rmax * (2 * (j + rnd.random()) / side - 1)
            dx, dy = x - self.cx, y - self.cy
            if math.hypot(dx, dy) >= self.radius(math.atan2(dy, dx)) * reach:
                continue
            nrm = self.normal(x, y)
            out.append((mathutils.Vector((x, y, top + self.h(x, y))) + nrm * lift, nrm))
            if len(out) >= n:
                break
        return out


def outline(r0, wobble, seed, lobes=(2, 3, 5)):
    """A food outline radius(theta): r0 swelling and shrinking by `wobble` (a share of r0) in a few lobes."""
    import random
    rnd = random.Random(seed)
    phases = [(k, rnd.uniform(0, 2 * math.pi), rnd.uniform(0.5, 1.0)) for k in lobes]
    norm = sum(a for _, _, a in phases)

    def radius(th):
        return r0 * (1 + wobble * sum(a * math.sin(k * th + p) for k, p, a in phases) / norm)
    return radius


def dome(cx, cy, r, h, power, lumps, seed):
    """A dome height(x, y): h at the centre falling to 0 at r ((1 - rho^2)^power), with noise lumps (a share of h)."""
    import mathutils
    from mathutils import noise
    off = mathutils.Vector((seed * 3.7, seed * 1.3, seed * 0.7))

    def height(x, y):
        rho = min(math.hypot(x - cx, y - cy) / r, 1.0)
        base = h * (1 - rho * rho) ** power
        n = noise.noise(mathutils.Vector((x / r * 2.2, y / r * 2.2, 0.0)) + off)
        return max(base * (1 + lumps * n), 0.0)
    return height


def _lozenge(bm, uv, centre, axis, side, up, half, rect, ring_n):
    """One grain: a smooth lozenge (a ring of ring_n round its middle, two half-rings, two tips), UVs on rect by its
    own length and angle, so every grain shares the patch."""
    hl, hw, ht = half
    u0, v0, u1, v1 = _inset(rect)
    rows = [(-1.0, 0.0), (-0.55, 0.8), (0.0, 1.0), (0.55, 0.8), (1.0, 0.0)]
    verts = []
    for t, w in rows:
        if w == 0:
            verts.append([bm.verts.new(centre + axis * hl * t)])
            continue
        ring = []
        for k in range(ring_n):
            a = 2 * math.pi * k / ring_n
            ring.append(bm.verts.new(centre + axis * hl * t + side * hw * w * math.cos(a) + up * ht * w * math.sin(a)))
        verts.append(ring)

    def uvp(ri, k):
        t = ri / (len(rows) - 1)
        return (u0 + (u1 - u0) * t, v0 + (v1 - v0) * (k / ring_n if k is not None else 0.5))

    for ri in range(len(rows) - 1):
        a, b = verts[ri], verts[ri + 1]
        for k in range(ring_n):
            k1 = (k + 1) % ring_n
            if len(a) == 1:
                f, ids = bm.faces.new((a[0], b[k], b[k1])), [(ri, None), (ri + 1, k), (ri + 1, k + 1)]
            elif len(b) == 1:
                f, ids = bm.faces.new((a[k], b[0], a[k1])), [(ri, k), (ri + 1, None), (ri, k + 1)]
            else:
                f, ids = bm.faces.new((a[k], b[k], b[k1], a[k1])), [(ri, k), (ri + 1, k), (ri + 1, k + 1), (ri, k + 1)]
            for lp, (r_i, kk) in zip(f.loops, ids):
                lp[uv].uv = uvp(r_i, kk)


def grains(name, spots, size, seed, rect, ring_n=5, jitter=0.15):
    """Grains (rice, seeds) at spots [(position, normal)]: each a lozenge of `size` (length, width, thickness, studs),
    lying along the surface at a random heading, a little embedded. One mesh, every grain on the patch rect."""
    import random
    import mathutils
    rnd = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    for pos, nrm in spots:
        ref = mathutils.Vector((1, 0, 0)) if abs(nrm.x) < 0.9 else mathutils.Vector((0, 1, 0))
        t1 = nrm.cross(ref).normalized()
        t2 = nrm.cross(t1).normalized()
        a = rnd.uniform(0, 2 * math.pi)
        axis = (t1 * math.cos(a) + t2 * math.sin(a))
        tilt = rnd.uniform(-0.5, 0.5)
        axis = (axis + nrm * tilt).normalized()
        side = nrm.cross(axis).normalized()
        up = axis.cross(side).normalized()
        k = 1 + rnd.uniform(-jitter, jitter)
        half = (size[0] / 2 * k, size[1] / 2 * k, size[2] / 2 * k)
        _lozenge(bm, uv, pos, axis, side, up, half, rect, ring_n)
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


STRAND_TIP = 0.15  # a tapered strand's radius at its very end, a share of its radius: a point, no flat cap


def _smooth_path(pts, passes):
    """Chaikin corner cutting on a 3D polyline, its two ends kept: the turns rounded, no zig-zag."""
    for _ in range(passes):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            out += [a.lerp(b, 0.25), a.lerp(b, 0.75)]
        out.append(pts[-1])
        pts = out
    return pts


def strands(name, paths, radius, rect, sides=4, taper=0.0, smooth=0):
    """Noodle strands: a tube of `radius` along each path (a list of Blender points), UVs on rect (u along the strand,
    v round it), every strand sharing the patch. taper: the share of the strand's length at each end over which it
    narrows to STRAND_TIP (0: only the end rings narrow a little). smooth: Chaikin passes rounding the path's turns
    (each doubles its points)."""
    import mathutils
    u0, v0, u1, v1 = _inset(rect)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    for path in paths:
        pts = _smooth_path([mathutils.Vector(p) for p in path], smooth)
        n = len(pts)
        tang = [(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(n)]
        ref = mathutils.Vector((0, 0, 1)) if abs(tang[0].z) < 0.95 else mathutils.Vector((1, 0, 0))
        side = tang[0].cross(ref).normalized()
        rings = []
        for i in range(n):
            if i:
                ax = tang[i - 1].cross(tang[i])
                if ax.length > 1e-9:
                    side = mathutils.Quaternion(ax.normalized(), tang[i - 1].angle(tang[i])) @ side
            up = tang[i].cross(side).normalized()
            if taper:
                t = min(i, n - 1 - i) / ((n - 1) * taper)
                thin = STRAND_TIP + (1 - STRAND_TIP) * min(t, 1.0) ** 0.5
            else:
                thin = 1.0 if 0 < i < n - 1 else 0.6
            rings.append([bm.verts.new(pts[i] + (side * math.cos(2 * math.pi * k / sides)
                                                 + up * math.sin(2 * math.pi * k / sides)) * radius * thin)
                          for k in range(sides)])
        for i in range(n - 1):
            for k in range(sides):
                k1 = (k + 1) % sides
                f = bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][k1], rings[i][k1]))
                for lp, (ii, kk) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
                    lp[uv].uv = (u0 + (u1 - u0) * ii / (n - 1), v0 + (v1 - v0) * kk / sides)
        for ring in (rings[0], rings[-1]):
            f = bm.faces.new(ring)
            for lp in f.loops:
                lp[uv].uv = (u0, v0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def blob(name, cx, cy, r, z, thick, seed, rect, wobble=0.35, segments=40, rings=4):
    """A flat irregular blob lying on the well at height z (a sauce smear, a broth film, an oil pool): a disc of radius
    r with a lobed outline, `thick` studs at its middle thinning to its edge, UVs planar into rect."""
    rad = outline(r, wobble, seed, lobes=(2, 3, 4, 7))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    c = bm.verts.new((cx, cy, z + thick))
    grid = []
    for j in range(segments):
        th = 2 * math.pi * j / segments
        rr = rad(th)
        grid.append([bm.verts.new((cx + rr * (i / rings) * math.cos(th), cy + rr * (i / rings) * math.sin(th),
                                   z + thick * (1 - (i / rings) ** 2) if i < rings else z - TUCK * 0.3))
                     for i in range(1, rings + 1)])
    for j in range(segments):
        j1 = (j + 1) % segments
        bm.faces.new((c, grid[j][0], grid[j1][0]))
        for i in range(rings - 1):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j1][i + 1], grid[j1][i]))
    for f in bm.faces:
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x, lp.vert.co.y)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    return fit_uv(obj, rect)


# A finished plate's leftover smear: a film thinning to nothing, its colour feathered into the plate's glaze.
SMEAR_SEGMENTS, SMEAR_RINGS = 96, 10
SMEAR_LOBES = (2, 3, 5)  # a smear's outline: a few broad lobes, no small jags
SMEAR_WOBBLE = 0.22
SMEAR_FEATHER = 0.6  # the share of the film's thickness under which its colour fades into the glaze
SMEAR_BREAK = 0.5  # how far a noise moves the feathered edge (a share of the fade)
SMEAR_STREAK = (0.12, 0.18)  # the drag streaks: their width against their length, and their value swing
SMEAR_CELLS = 8.0  # the streaks' and the edge noise's cells across a smear's radius


def smear(ctx, name, cx, cy, r, top, thick, seed, rect, mat, stretch=1.7, drag=0.0, ring=0.0):
    """A leftover smear on the well: a film `thick` studs at its middle thinning smoothly to the glaze, its outline a
    few broad lobes of radius r stretched `stretch` times along `drag` (radians, the way a chopstick or spoon dragged
    it), UVs planar into rect. Its material is a copy of mat feathered into the plate (feather): no hard edge; ring > 0
    darkens a tide line where it fades (a dried broth's ring)."""
    import mathutils
    from mathutils import noise
    rad = outline(r, SMEAR_WOBBLE, seed, lobes=SMEAR_LOBES)
    c, s = math.cos(drag), math.sin(drag)
    off = mathutils.Vector((seed * 2.3, seed * 0.9, 0.0))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)

    def at(th, q):
        rr = rad(th) * q
        lx, ly = rr * math.cos(th) * stretch, rr * math.sin(th)
        x, y = cx + lx * c - ly * s, cy + lx * s + ly * c
        if q >= 1:
            return bm.verts.new((x, y, top - TUCK * 0.3))
        n = noise.noise(mathutils.Vector((x / r * 3.0, y / r * 3.0, 0.0)) + off)
        return bm.verts.new((x, y, top + thick * (1 - q * q) ** 1.5 * (1 + 0.35 * n)))

    centre = at(0.0, 0.0)
    grid = [[at(2 * math.pi * j / SMEAR_SEGMENTS, i / SMEAR_RINGS) for i in range(1, SMEAR_RINGS + 1)]
            for j in range(SMEAR_SEGMENTS)]
    for j in range(SMEAR_SEGMENTS):
        j1 = (j + 1) % SMEAR_SEGMENTS
        bm.faces.new((centre, grid[j][0], grid[j1][0]))
        for i in range(SMEAR_RINGS - 1):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j1][i + 1], grid[j1][i]))
    for f in bm.faces:
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x, lp.vert.co.y)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    fit_uv(obj, rect)
    return material_of(obj, feather(ctx, mat.copy(), top, thick, r, drag, ring))


def feather(ctx, mat, top, thick, r, drag=0.0, ring=0.0):
    """mat with its colour fading into the house plate's glaze where a film on the well stands lower than
    SMEAR_FEATHER of `thick` above `top` (object height), the fade moved about by a noise, and faint streaks along
    `drag`. r (the film's size) sets the noise's and the streaks' scale. ring: a tide line's value shift (negative,
    darker) where the fade is half done, as a drying liquid leaves at its edge."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    fade = cup.remap(mat, sep.outputs["Z"], top, top + thick * SMEAR_FEATHER, 1.0, 0.0, smooth=True)
    # the noise moves the fade, never off the ends: fade * (1 + B) - noise * B, clamped, is 1 at the edge, 0 inside
    brk = cup.remap(mat, cup.noise(mat, 1.0, SMEAR_CELLS / r, detail=3.0), 0.3, 0.7, 0.0, SMEAR_BREAK)
    fade = cup.math_op(mat, "SUBTRACT", cup.math_op(mat, "MULTIPLY", fade, 1.0 + SMEAR_BREAK, clamp=False), brk)
    turn = nodes.new("ShaderNodeMapping")  # the drag onto x (a Mapping scales before it turns: two nodes)
    turn.inputs["Rotation"].default_value = (0.0, 0.0, -drag)
    links.new(tc.outputs["Object"], turn.inputs["Vector"])
    long = nodes.new("ShaderNodeMapping")  # the streaks: long along x
    long.inputs["Scale"].default_value = (SMEAR_STREAK[0] * SMEAR_CELLS / r, SMEAR_CELLS / r, 1.0)
    links.new(turn.outputs["Vector"], long.inputs["Vector"])
    st = nodes.new("ShaderNodeTexNoise")
    st.inputs["Scale"].default_value = 1.0  # the mappings set the frequency
    st.inputs["Detail"].default_value = 2.0
    links.new(long.outputs["Vector"], st.inputs["Vector"])
    cup.shift(mat, cup.remap(mat, st.outputs["Fac"], 0.35, 0.65, 0.0, 1.0, smooth=True), value=SMEAR_STREAK[1])
    if ring:
        line = cup.math_op(mat, "MULTIPLY", cup.remap(mat, fade, 0.2, 0.45, 0.0, 1.0, smooth=True),
                           cup.remap(mat, fade, 0.7, 0.5, 0.0, 1.0, smooth=True))
        cup.shift(mat, line, value=ring)
    return tint(mat, fade, ctx.finishes[CERAMIC])


def tint(mat, fac, look):
    """mat's colour mixed toward a resolved look's colour by fac (a socket or a number, 0..1). Unlike a value or
    saturation shift it moves the hue too (a white browning to gold)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    mx = nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    if isinstance(fac, (int, float)):
        mx.inputs["Factor"].default_value = fac
    else:
        links.new(fac, mx.inputs["Factor"])
    links.new(cup._base(mat), mx.inputs["A"])
    mx.inputs["B"].default_value = materials.linear_rgba(look["rgb"])
    links.new(mx.outputs["Result"], materials.principled(mat).inputs["Base Color"])
    return mat


def join_stage(name, objs):
    """Joins a stage's pieces into one mesh (every piece already has its UVs in place)."""
    from lib import geometry
    return geometry.join(name, objs) if len(objs) > 1 else objs[0]


# ---------------------------------------------------------------- rice (steamed rice, kimchi fried rice)
# A cooked short-grain rice grain is about 5 x 2.7 x 2.2 mm; the house plate (Kit.Food.Models.Plate.R) is a 26 cm plate,
# so a grain's size is these shares of the plate's radius.
GRAIN_SHARE = (0.038, 0.02, 0.017)


def grain_size(ctx):
    r = ctx.values["Models"]["Plate"]["R"]
    return tuple(r * s for s in GRAIN_SHARE)


def reach(ctx, stage):
    """How far the parts version's food reaches from the plate's centre at a stage (studs): its pieces' farthest edge."""
    out = 0.0
    for p in ctx.find("Food", stage):
        x, _, z = p["cf"]["pos"]
        out = max(out, math.hypot(x, z) + max(p["size"]) / 2)
    return out


# ---------------------------------------------------------------- toppings


def material_of(obj, mat):
    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------- real sizes, noodles
PLATE_CM = 26.0  # the house plate is a 26 cm Korean restaurant plate: real food sizes in cm scale to its Kit radius


def cm(ctx, x):
    """A real length in cm as studs at the house plate's scale."""
    return x * 2 * ctx.values["Models"]["Plate"]["R"] / PLATE_CM


def noodle_r(ctx):
    """A noodle's radius (Kit.Food.Models.Pieces.noodle.R)."""
    return ctx.values["Models"]["Pieces"]["noodle"]["R"]


def finish_look(ctx, name):
    """A Kit.Food.Models.Finish entry's resolved look (Base mixed Toward when it is a blend)."""
    f = ctx.values["Models"]["Finish"][name]
    look = mix(f["Base"], f["Toward"], f.get("Mix", 0.0)) if "Base" in f and "Toward" in f else dict(f.get("Base", f))
    look["material"] = f.get("Material", look["material"])
    return look


FIT_TOL = 0.004  # studs a stage's food may stand above or below the parts version's top before it is rebuilt
FIT_TRIES = 3


def fit_stage(ctx, stage, make):
    """Builds a stage's pieces with make(over) and, while their top misses the parts version's top at that stage by
    more than FIT_TOL, removes them and rebuilds with `over` (studs) taken off the heap (negative: added): the toppings
    ride on the heap, so moving the heap brings the whole stage to the parts' height."""
    import bpy
    from lib import frames
    target = stage_top(ctx, stage)
    over = 0.0
    for _ in range(FIT_TRIES):
        parts = make(over)
        hi = frames.bbox_roblox(parts)[1][1]
        if abs(hi - target) <= FIT_TOL:
            return parts
        over += hi - target
        for o in parts:
            bpy.data.objects.remove(o)
    return make(over)


# ---------------------------------------------------------------- morsels (one bite held up, for the held items)
# A morsel is built in its own frame (Blender axes, centred on x and y, resting on z = 0), untagged, its UVs in 0..1 on
# a 2 x 2 grid of cells (the holder fits them into its own atlas).
MORSEL_CELLS = ((0.0, 0.5, 0.5, 1.0), (0.5, 0.5, 1.0, 1.0), (0.0, 0.0, 0.5, 0.5), (0.5, 0.0, 1.0, 0.5))
MORSEL_RECIPE = "Morsel"  # the dump's recipe of a held bite (FoodModels.morsel)
DEFAULT = "Default"  # Kit.Food.Models.Plated's entry for a plated item with no entry of its own
DISHES = {"MidnightNaengmyeon": "plated_midnight_naengmyeon", "Japchae": "plated_japchae",
          "KimchiFriedRice": "plated_kimchi_fried_rice", "SteamedRice": "plated_steamed_rice",
          DEFAULT: "plated_default"}


def _morsel_module(food_key):
    import importlib
    return importlib.import_module("table." + DISHES.get(food_key, DISHES[DEFAULT]))


def morsel_piece(ctx, food_key, name):
    """One bite of a plated dish (by its menu key; any other key takes Default's look), in that dish's materials."""
    return _morsel_module(food_key).morsel_piece(ctx, name)


def morsel_inside(ctx, food_key):
    """The material a bite's cut face takes for that dish."""
    return _morsel_module(food_key).morsel_inside(ctx)


def morsel_box(ctx, food_key):
    """A plated food's morsel size in Blender axes (x, y, z): the box of the dump's held Morsel item whose variant names
    that food (morsel_<food>), at its first stage with pieces; else Kit.Food.Eat.Morsel (its length along x)."""
    for item in ctx.specs["items"].values():
        if item.get("recipe") == MORSEL_RECIPE and (item.get("variant") or {}).get("item") == food_key:
            for stage in item["stages"]:
                if stage.get("box"):
                    lo, hi = stage["box"]["min"], stage["box"]["max"]
                    return (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1])
    e = ctx.values["Eat"]["Morsel"]
    return (e["L"], e["W"], e["H"])


def along(box):
    """(length, width, height) of a Blender-axes box, its long side first; and whether that side is y."""
    return (max(box[0], box[1]), min(box[0], box[1]), box[2]), box[1] > box[0]


def settle(obj, turn):
    """Centres a morsel on x and y, rests it on z = 0 and, when turn, turns its length from x onto y."""
    import mathutils
    if turn:
        obj.data.transform(mathutils.Matrix.Rotation(math.pi / 2, 4, "Z"))
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    obj.data.transform(mathutils.Matrix.Translation((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, -min(zs))))
    return obj


