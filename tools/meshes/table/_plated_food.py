"""Shared forms, looks and stage arithmetic for the plated dishes modelled together (haemul pajeon, the stage corn
dogs, the black sesame pudding, the shaved ice, the hotteok, the chocolate dome and the pine tea set). Blender axes
(z up), studs, origin at the plate's foot centre. The plate is the house plate (table/_plated.py, house_plate); the
food here stands on its well. Sizes come from the dump (the well, each stage's box); colours from the dump's resolved
looks where the parts version has the colour, else from ACCENT below.

    stage_top(ctx, stage), share(ctx, stage), eaten(ctx, stage)   a stage's food top and the dish share left/eaten
    look(ctx, part, stage)        the mean resolved sRGB of the parts pieces called `part` (Food, FoodCore, Juice)
    finish_rgb(ctx, name)         a named finish's sRGB from the dump
    food_material(name, rgb, ...) a non-metal Principled (food pieces resolve to Metal or Wood in the parts version)
    mask(obj, fn)                 a per-vertex float (MASK) the materials read: browning at an edge, a bite's rim
    slab(...)                     a flat round food or a sector of one (a pancake, a wedge, a smear), returns top_at
    blend(mat, rgb, fac)          mixes a second colour in by a factor (MASK, a noise)
    blob(...)                     a thin irregular smear lying on the well (sauce, syrup, a melt puddle)
    crumbs(...)                   small irregular bits scattered on the well
    capsule(...)                  a rounded rod along +X (a corn dog's body), lumpy by noise
    subtract(obj, cutter)         an exact boolean cut (a spoon's scoop); ellipsoid(), box_cutter() make cutters
    finish(objs, name)            joins parts into one stage mesh, shaded, smart-unwrapped as a whole
    morsel_piece(ctx, food_key, name), morsel_inside(ctx, food_key)
                                  one bite-sized piece of a dish here, for the held morsel items, and the material
                                  of its bitten face (each dish module's morsel() and morsel_inside())
    show_pieces(ctx, pieces, ...) tags one mesh per portion (a wedge, a half), shown until its portion is eaten and
                                  nudged a little at each later stage, as chopsticks pull at its neighbours
"""
import importlib
import math

import bmesh
import bpy
import mathutils
from mathutils import noise

from items import _cup_kit as cup
from lib import bake, geometry, materials
from lib import table_ctx as tc
from lib.table_ctx import ROLE_SOLID, roblox_matrix
from table import _kit as kit

TAU = 2 * math.pi
# the menu item each dish module serves (Kit.Food.Models.Plated's keys) -> its module in tools/meshes/table
DISHES = {
    "HaemulPajeon": "plated_haemul_pajeon",
    "StageCornDogs": "plated_stage_corn_dogs",
    "BlackSesameMoon": "plated_black_sesame_moon",
    "CloudlineBingsu": "plated_cloudline_bingsu",
    "Hotteok": "plated_hotteok",
    "BlackoutChocolate": "plated_blackout_chocolate",
    "PineCloudTeaSet": "plated_pine_cloud_tea_set",
}
MASK = "Mask"  # the per-vertex float attribute food materials read (1 at a browned edge, a bite, a cut)
POLE = 1e-6
EDGE_POW = 8  # a slab's edge roundness: higher keeps the top flat closer to the edge
BOTTOM_RINGS = 3  # a slab's underside keeps only its outer rings (it lies on the plate, unseen)
SECTOR_SEGS = 10  # a slab's angular steps per radian
CRUMB_SUBDIV = 1  # icosphere subdivisions of a crumb
FOOD_IOR = 1.45
BLOB_RINGS = 4  # a smear's rings: it is thin and flat, a few rings shade it
BLOB_STEP = 0.012  # studs between a smear's steps round its edge: its outline stays round at any size
BLOB_SEGS = (16, 120)  # the fewest and most steps round a smear
CUT = "CutFace"  # a float face attribute: 1 on a sector slab's cut faces (materials_of gives them the cut material;
# on_cut lets the body's own material show the inside there too)

# Colours the parts version has no piece for (the parts pile is one food colour and a sauce disc). Each is the real
# ingredient's colour under neutral light, sRGB 0-255; nothing else in Kit names these foods.
ACCENT = {
    "Ketchup": (150, 24, 18),
    "Mustard": (214, 160, 30),
    "Sugar": (246, 242, 232),
    "Mozzarella": (244, 236, 210),
    "Batter": (232, 198, 128),  # a corn dog's fried batter inside its crust
    "Stick": (212, 184, 140),  # a bare birch skewer
    "Squid": (238, 226, 214),
    "Shrimp": (232, 130, 92),
    "RedBean": (92, 34, 30),
    "Injeolmi": (214, 182, 118),  # roasted soybean powder
    "Almond": (226, 196, 150),
    "CondensedMilk": (248, 240, 216),
    "Caramel": (176, 98, 32),
    "IceCream": (246, 238, 220),
    "Cake": (58, 34, 24),
    "Gold": (212, 172, 86),  # a gold leaf fleck
    "PineTea": (198, 181, 88),  # a clear pine-needle infusion held to the light: green-gold
    "PineNut": (236, 222, 186),
    "PineNeedle": (58, 92, 52),
    "Syrup": (98, 52, 18),  # hotteok's melted brown sugar
    "Seeds": (120, 96, 60),  # the hotteok filling's mixed seeds
    "Cinnamon": (124, 72, 40),
}


# ---------------------------------------------------------------- stages and looks

def stage_top(ctx, stage):
    """The top of the stage's parts box (studs): the food's height target."""
    return ctx.stage(stage)["box"]["max"][1]


def share(ctx, stage):
    """The dish share left at the stage (DishLeft: 1 full, 0 finished)."""
    return ctx.stage(stage)["driver"]["DishLeft"]


def eaten(ctx, stage):
    return 1.0 - share(ctx, stage)


def portions_left(ctx, stage):
    return ctx.stage(stage)["driver"]["PortionsLeft"]


def look(ctx, part, stage=None):
    """The mean resolved sRGB of the stage's pieces called `part` (the jitter averaged out)."""
    ps = ctx.find(part, stage or ctx.stages[0])
    assert ps, "%s: no %s piece" % (ctx.id, part)
    return tuple(sum(p["resolved"]["rgb"][i] for p in ps) / len(ps) for i in range(3))


def finish_rgb(ctx, name):
    return tuple(ctx.finishes[name]["rgb"])


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def scale_rgb(rgb, k):
    return tuple(min(255.0, c * k) for c in rgb)


def food_material(name, rgb, rough, metal=0.0, alpha=1.0, sss=0.0, spec=None):
    """A food Principled from an sRGB colour: never metallic (the parts' Metal and Wood stand-ins are looks only).
    spec: the Specular IOR Level (default Blender's), lower for a dry, crumbly face that should not sheen."""
    mat = materials.make(name, {"material": "SmoothPlastic", "rgb": list(rgb), "transparency": 1.0 - alpha,
                                "reflectance": 0})
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["IOR"].default_value = FOOD_IOR
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
    if spec is not None:
        b.inputs["Specular IOR Level"].default_value = spec
    return mat


def mask_socket(mat):
    """The MASK attribute's Fac in a material (0 where a mesh has none)."""
    n = mat.node_tree.nodes.new("ShaderNodeAttribute")
    n.attribute_name = MASK
    return n.outputs["Fac"]


def mask(obj, fn):
    """Sets MASK per vertex to fn(co) (Blender coordinates, clamped 0..1)."""
    me = obj.data
    a = me.attributes.get(MASK) or me.attributes.new(MASK, "FLOAT", "POINT")
    for v, d in zip(me.vertices, a.data):
        d.value = max(0.0, min(1.0, fn(obj.matrix_world @ v.co)))
    return obj


def gloss(mat, rough):
    materials.principled(mat).inputs["Roughness"].default_value = rough
    return mat


# ---------------------------------------------------------------- forms

def n3(x, y, z=0.0):
    """Blender's Perlin noise at a point, about -1..1."""
    return noise.noise(mathutils.Vector((x, y, z)))


def slab(name, radius, height, a0=0.0, a1=TAU, rings=10, lift=0.0, wobble=0.0, bump=0.0, bump_freq=30.0,
         seed=0.0, cut_mat=1, centre=(0.0, 0.0), z0=0.0, edge_pow=EDGE_POW, dome=0.0, squash=(1.0, 1.0), turn=0.0,
         lobes=0, lobe_amp=0.0, segs=None, fray=0.0, fray_freq=0.0):
    """A flat round food or a sector of one, standing on z0 at `centre`: about `radius` across with its edge wobbled by
    `wobble` (a share of the radius) and scalloped by `lobes` lobes `lobe_amp` deep (a flower cookie), `height`
    thick at the middle falling to a rounded edge (`edge_pow`), the top
    rising by `dome` (a share of height) toward the middle and roughened by `bump` studs. A sector (a0..a1 short of a
    full turn) is closed by cut faces of material index `cut_mat`; every other face is index 0. `squash` scales x and
    y, `turn` turns it about its centre (radians). `segs` sets the steps round the edge (default: by size); `fray` (a
    share of the radius) roughens the edge at `fray_freq` waves per radian (a lacy crisp edge). Returns (obj, top_at),
    top_at(x, y) the top's height at a point (centre-relative, before squash and turn) for laying toppings."""
    full = (a1 - a0) >= TAU - 1e-9
    if segs is None:
        segs = max(8, int(abs(a1 - a0) * SECTOR_SEGS * max(1.0, radius / 0.1)), lobes * 8)
    angles = [a0 + (a1 - a0) * i / segs for i in range(segs if full else segs + 1)]

    def rad(a):
        scallop = 1 + lobe_amp * math.cos(lobes * a)
        lace = 1 + fray * n3(a * fray_freq, seed * 1.3, 0.7) if fray else 1.0
        return radius * (1 + wobble * n3(math.cos(a) * 1.7, math.sin(a) * 1.7, seed)) * scallop * lace

    def prof(s):
        return math.sqrt(max(0.0, 1 - s ** edge_pow)) * (1 + dome * (1 - s * s))

    def top_z(s, x, y):
        return z0 + lift * s ** 4 + height * prof(s) + bump * n3(x * bump_freq, y * bump_freq, seed + 3) * prof(s)

    def top_at(x, y):
        a = math.atan2(y, x)
        s = min(1.0, math.hypot(x, y) / max(rad(a), POLE))
        return top_z(s, x, y)

    ss = [math.sin(math.pi / 2 * j / rings) for j in range(1, rings + 1)]
    bm = bmesh.new()
    cx, cy = centre
    rot = mathutils.Matrix.Rotation(turn, 2)

    def place(x, y, z):
        p = rot @ mathutils.Vector((x * squash[0], y * squash[1]))
        return bm.verts.new((p.x + cx, p.y + cy, z))

    top_pole = place(0, 0, top_z(0, 0, 0))
    bot_pole = place(0, 0, z0)
    tops, edge = [], []
    for j, s in enumerate(ss):
        row = []
        for a in angles:
            r = rad(a) * s
            x, y = r * math.cos(a), r * math.sin(a)
            row.append(place(x, y, top_z(s, x, y)) if j < rings - 1 else place(x, y, z0 + lift))
        (tops.append(row) if j < rings - 1 else edge.extend(row))
    tops.append(edge)
    bots = []
    for s in ss[-BOTTOM_RINGS:-1]:
        bots.append([place(rad(a) * s * math.cos(a), rad(a) * s * math.sin(a), z0 + lift * s ** 4) for a in angles])
    bots.append(edge)
    n = len(angles)
    steps = range(n) if full else range(n - 1)

    def strip(pole, rows, flip):
        for i in steps:
            i1 = (i + 1) % n
            f = (pole, rows[0][i], rows[0][i1])
            bm.faces.new(f[::-1] if flip else f)
            for r0, r1 in zip(rows, rows[1:]):
                q = (r0[i], r1[i], r1[i1], r0[i1])
                bm.faces.new(q[::-1] if flip else q)

    strip(top_pole, tops, False)
    strip(bot_pole, bots, True)
    cut_layer = bm.faces.layers.float.new(CUT)
    if not full:
        for i in (0, n - 1):
            col = [top_pole] + [r[i] for r in tops] + [r[i] for r in bots[-2::-1]] + [bot_pole]
            f = bm.faces.new(col)
            f.material_index = cut_mat
            f[cut_layer] = 1.0
            bmesh.ops.triangulate(bm, faces=[f], quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if not full:
        # a cut face looks away from the sector's middle (its centroid lies inside the sector)
        mid = sum((v.co for v in bm.verts), mathutils.Vector()) / len(bm.verts)
        for f in bm.faces:
            if f[cut_layer] > 0.5 and f.normal.dot(f.calc_center_median() - mid) < 0:
                f.normal_flip()
    return geometry._object(name, bm), top_at


def blob(name, centre, radius, thick, seed, z0, wobble=0.35, squash=(1.0, 1.0), turn=0.0, rings=BLOB_RINGS,
         segs=None, bump=0.0, bump_freq=30.0):
    """A thin irregular smear lying on z0 (sauce, syrup, a melt puddle): a slab `thick` high with a soft edge, a step
    round its edge every BLOB_STEP studs (within BLOB_SEGS), so a big pool stays round and a drop stays cheap; `bump`
    studs of slow ripple on its top."""
    n = min(BLOB_SEGS[1], max(BLOB_SEGS[0], int(TAU * radius / BLOB_STEP))) if segs is None else segs
    obj, _ = slab(name, radius, thick, rings=rings, wobble=wobble, seed=seed, centre=centre, z0=z0, edge_pow=2,
                  squash=squash, turn=turn, segs=n, bump=bump, bump_freq=bump_freq)
    return obj


def crumbs(name, points, size, seed, z0, flat=0.6, jag=0.35):
    """Small irregular bits at points [(x, y), ...] on z0, each about `size` across, flattened by `flat`."""
    parts = []
    for k, (x, y) in enumerate(points):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=CRUMB_SUBDIV, radius=size / 2)
        for v in bm.verts:
            v.co *= 1 + jag * n3(v.co.x * 90 + k, v.co.y * 90, seed + k * 0.37)
            v.co.z *= flat
        sc = 0.6 + 0.8 * (0.5 + 0.5 * n3(k * 1.3, seed, 0.5))
        for v in bm.verts:
            v.co = v.co * sc + mathutils.Vector((x, y, z0 + size * flat * sc / 2.4))
        parts.append(geometry._object("%s%d" % (name, k), bm))
    return finish(parts, name)


def capsule(name, length, radius, rings=20, segs=24, lump=0.0, lump_freq=40.0, seed=0.0, taper=0.12):
    """A rounded rod along +X from x 0 to `length` (a corn dog's body), lying with its axis at z 0, ends domed,
    `taper` narrowing the far end, its surface pushed in and out by `lump` studs of noise."""
    prof = []
    cap = radius * 0.9
    for k in range(rings + 1):
        t = k / rings
        x = t * length
        if x < cap:
            r = radius * math.sqrt(max(0.0, 1 - ((cap - x) / cap) ** 2))
        elif x > length - cap:
            r = radius * math.sqrt(max(0.0, 1 - ((x - (length - cap)) / cap) ** 2))
        else:
            r = radius
        r *= 1 - taper * t
        prof.append((max(r, POLE * 2) if 0 < k < rings else 0.0, x))
    obj = _lathe_x(name, prof, segs)
    if lump:
        for v in obj.data.vertices:
            rr = math.hypot(v.co.y, v.co.z)
            if rr <= POLE:
                continue
            d = lump * (n3(v.co.x * lump_freq, v.co.y * lump_freq, v.co.z * lump_freq + seed) +
                        0.5 * n3(v.co.x * lump_freq * 2.3, v.co.y * lump_freq * 2.3, seed + 5))
            k = (rr + d) / rr
            v.co.y *= k
            v.co.z *= k
    return obj


def _lathe_x(name, prof, segs):
    """A lathe of [(r, x), ...] about Blender X."""
    obj = kit.lathe(name, prof, segs)
    # kit.lathe spins about Z; a quarter turn about Y lays its height along +X
    obj.data.transform(mathutils.Matrix.Rotation(math.pi / 2, 4, "Y"))
    return obj


def subtract(obj, cutter):
    """Cuts `cutter` out of obj (an exact boolean, applied) and removes the cutter. The cut faces take obj's first
    material: any slot the boolean appends is dropped and every face set to slot 0 when obj has one material."""
    m = obj.modifiers.new("Cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.solver = "EXACT"
    m.object = cutter
    geometry.apply_modifiers(obj)
    bpy.data.objects.remove(cutter)
    for i in reversed(range(len(obj.data.materials))):
        if obj.data.materials[i] is None:
            obj.data.materials.pop(index=i)
    if len(obj.data.materials) <= 1:
        for p in obj.data.polygons:
            p.material_index = 0
    return obj


def ellipsoid(centre, size, turn=(0.0, 0.0, 0.0), segments=20, rings=12):
    """A UV-sphere cutter scaled to half sizes `size` (a spoon's bowl)."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=centre)
    c = bpy.context.active_object
    c.scale = size
    c.rotation_euler = turn
    return c


def box_cutter(centre, size):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=centre)
    c = bpy.context.active_object
    c.scale = size
    return c


def finish(objs, name, sharp_deg=cup.SHARP_DEG):
    """Joins the parts into one mesh named `name`, smooth shaded with sharp edges kept; one material slot list. Its UVs
    are smart-unwrapped as a whole: parts built without UVs would otherwise join with every corner at (0, 0) and bake
    one texel's colour (the atlas only unwraps a mesh with no UV layer at all)."""
    objs = [o for o in objs if o is not None]
    obj = objs[0] if len(objs) == 1 else geometry.join(name, objs)
    obj.name = name
    obj.data.name = name
    cup.shade(obj, sharp_deg)
    for layer in list(obj.data.uv_layers):
        obj.data.uv_layers.remove(layer)
    bake.ensure_uv(obj)
    return obj


def place(obj, x=0.0, y=0.0, z=0.0, turn=0.0, tilt=(0.0, 0.0), scale=1.0):
    """Moves obj's vertices: scale, tilt about X then Y (radians), turn about Z, then move."""
    m = (mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(turn, 4, "Z") @
         mathutils.Matrix.Rotation(tilt[1], 4, "Y") @ mathutils.Matrix.Rotation(tilt[0], 4, "X") @
         mathutils.Matrix.Scale(scale, 4))
    obj.data.transform(m)
    return obj


def materials_of(obj, mats):
    """Gives obj its material slots; with a second slot, a slab's cut faces (CUT) take it, whatever index survived."""
    for m in mats:
        obj.data.materials.append(m)
    cut = obj.data.attributes.get(CUT)
    if cut is not None and len(mats) > 1:
        for p, c in zip(obj.data.polygons, cut.data):
            p.material_index = 1 if c.value > 0.5 else 0
    return obj


def surface(mat, freq, value, rough=None, bump=0.0, depth=0.004, sat=0.0, detail=4.0, stretch=(1.0, 1.0, 1.0)):
    """A cloudy tone (value and saturation swing by +-value, +-sat) and an optional relief from the same scale."""
    cup.mottle(mat, 1.0, freq, value, sat=sat, detail=detail, stretch=stretch)
    if bump:
        cup.bump(mat, cup.noise(mat, 1.0, freq * 2.2, detail=detail), bump, depth, 1.0)
    if rough is not None:
        cup.roughness(mat, cup.noise(mat, 1.0, freq * 1.3), rough[0], rough[1])
    return mat


def blend(mat, rgb, fac):
    """Mixes the base colour toward an sRGB colour by `fac` (a socket or number): a second food on one mesh (cheese
    at a bite, a powder dusting)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    b = materials.principled(mat)
    src = cup._base(mat)
    m = nodes.new("ShaderNodeMix")
    m.data_type = "RGBA"
    if isinstance(fac, (int, float)):
        m.inputs["Factor"].default_value = fac
    else:
        links.new(fac, m.inputs["Factor"])
    a_in, b_in = (next(i for i in m.inputs if i.name == k and i.type == "RGBA") for k in ("A", "B"))
    links.new(src, a_in)
    b_in.default_value = materials.linear_rgba(rgb)
    links.new(next(o for o in m.outputs if o.type == "RGBA"), b.inputs["Base Color"])
    return mat


def on_cut(mat, rgb, rough):
    """The body material shows the inside on a slab's cut faces (CUT), whichever slot those faces render with: the
    colour `rgb`, roughness `rough` and no specular there. Call it last on the material, after every other change."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    n = nodes.new("ShaderNodeAttribute")
    n.attribute_name = CUT
    fac = n.outputs["Fac"]
    b = materials.principled(mat)
    for name, value in (("Roughness", rough), ("Specular IOR Level", 0.0)):
        sock = b.inputs[name]
        m = nodes.new("ShaderNodeMix")
        m.data_type = "FLOAT"
        links.new(fac, m.inputs["Factor"])
        a_in, b_in = (next(i for i in m.inputs if i.name == k and i.type == "VALUE") for k in ("A", "B"))
        if sock.is_linked:
            links.new(sock.links[0].from_socket, a_in)
        else:
            a_in.default_value = sock.default_value
        b_in.default_value = value
        links.new(next(o for o in m.outputs if o.type == "VALUE"), sock)
    return blend(mat, rgb, fac)


def by_mask(mat, value=0.0, sat=0.0, lo=0.0, hi=1.0):
    """Shifts value and saturation where MASK runs lo..hi (an edge browns, a bite pales)."""
    cup.shift(mat, cup.remap(mat, mask_socket(mat), lo, hi, 0.0, 1.0, smooth=True), value=value, sat=sat)
    return mat


def is_bpy_object(o):
    return isinstance(o, bpy.types.Object)


def show_pieces(ctx, pieces, nudge, nudge_turn, **tag):
    """pieces: [(obj, (x, y) its middle in Blender axes)], one per portion of the full stage; piece i shows while more
    than i portions are left (the last goes first). Its first stage shows it where built; each later stage moves it by
    a further random pull of up to `nudge` studs and `nudge_turn` degrees about its middle. tag: ctx.tag's maps and
    uniform."""
    assert len(pieces) == portions_left(ctx, ctx.stages[0]), "%s: one piece per portion" % ctx.id
    rnd = kit.rng(ctx, "nudge")
    for i, (obj, centre) in enumerate(pieces):
        shown = [s for s in ctx.stages if portions_left(ctx, s) > i]
        ctx.tag(obj, ROLE_SOLID, stages=shown[:1], **tag)
        dx = dy = turn = 0.0
        # Roblox item frame: Blender (x, y) is Roblox (x, -z); the pull turns about the piece's own middle
        about = (centre[0], 0.0, -centre[1])
        for s in shown[1:]:
            dx += rnd.uniform(-nudge, nudge) / 2
            dy += rnd.uniform(-nudge, nudge) / 2
            turn += rnd.uniform(-nudge_turn, nudge_turn) / 2
            ctx.copy(obj, roblox_matrix(offset=(dx, 0.0, -dy), yaw_deg=turn, about=about), stages=[s])
    return [o for o, _ in pieces]


def gone_after(ctx, stage):
    """The piece indices eaten by the stage (show_pieces' order: the last index first)."""
    n = portions_left(ctx, ctx.stages[0])
    return list(range(n - 1, portions_left(ctx, stage) - 1, -1))


def _dish(ctx, food_key):
    """The dish module serving a menu item and a context on its own dump item (from ctx.specs, which holds every
    item), so its materials read the dish's own looks from any item's build."""
    mod_name = DISHES[food_key]
    mod = importlib.import_module("table." + mod_name)
    assert hasattr(mod, "morsel"), "%s has no morsel()" % mod_name
    return mod, tc.TableCtx(getattr(mod, "ITEM_ID", mod_name), ctx.specs, mod.NAME)


def morsel_piece(ctx, food_key, name):
    """One bite-sized piece of the dish serving `food_key` (a menu item), with that dish's materials: untagged, in
    its own frame (Blender axes, centred on x and y, resting on z 0), sized to Kit.Food.Models.Pieces[kind] from
    ctx.values. The held morsel items cut their bite from it."""
    mod, dish = _dish(ctx, food_key)
    obj = mod.morsel(dish, ctx, name)
    vs = [v.co for v in obj.data.vertices]
    lo = [min(c[i] for c in vs) for i in range(3)]
    hi = [max(c[i] for c in vs) for i in range(3)]
    obj.data.transform(mathutils.Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))
    return obj


def morsel_inside(ctx, food_key):
    """The material of a bitten face of that dish's morsel."""
    mod, dish = _dish(ctx, food_key)
    return mod.morsel_inside(dish)


def piece_size(ctx, kind):
    """(radius, height) of a morsel of pile kind `kind` from Kit.Food.Models.Pieces: its radius (R, or half the side
    S) at the largest size jitter, and its height H."""
    p = ctx.values["Models"]["Pieces"][kind]
    big = p.get("Size", [1.0, 1.0])[1]
    r = p.get("R", p.get("S", 0.0) / 2) * big
    return r, p["H"] * big
