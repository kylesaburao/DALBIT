"""One bite of a dish held up (recipe Morsel, and the garlic Side): a piece of the dish it came off, built by the dish's
own modeller so it looks the same (the meshes builder's ruling), fitted to the dump's piece box and bitten in stages.

The piece comes from the dish's builder: the banchan kinds and the garlic slice from table/_banchan_kinds.py with
table/_banchan_look.py's materials (m1); the plated foods from the morsel_piece and morsel_inside of the helper whose
DISHES serves the variant's food (table/_plated.py, m2: the noodles, the rices and Default; table/_plated_food.py, m3:
the pancakes, desserts, corn dogs and tea set; table/_stew.py, m4: the stews and the steamed egg). This module makes
the piece one closed, outward-facing solid with one complete UV layer (a piece built open underneath, as it sits on
the plate, is capped: held up, its underside shows), turns its long axis onto the parts piece's, scales it to that
box's length and stands it on the box's floor, then, for each bite stage, cuts a toothed bite (table/_bite.py's jaw,
extruded as a prism and subtracted) taking (n - k) / n of its footprint from one end; the cut face takes the food's
inside material, and the result is closed and turned outward again (a loose bit the bite left in the air is dropped;
one at the piece's floor is its body). At b0 it is gone (no mesh).

    banchan_piece(ctx, name, key, seed)        -> (obj, inside material): a banchan kind's piece and its inside
    plated_owner(food)                         the plated helper module serving a menu key
    plated_piece(ctx, name)                    -> (obj, inside material): the variant's plated food's morsel
    held_stages(ctx, make, maps, uniform)      tags one mesh per bite stage from make(name) -> (obj, inside)
    plated_stages(ctx)                         held_stages over plated_piece: a per-food module's whole build
    close_solid(obj)                           welds obj, caps each open rim and turns every face outward
    complete_uv(obj)                           keeps obj's own UVs when they cover every face, else smart-unwraps it
    fit_to_box(obj, box)                       turns, scales and moves obj onto a dumped stage box
    bite_solid(obj, share, seed, inside)       cuts the bite from obj (an exact boolean)
"""
import importlib
import math

import bmesh
import bpy
import numpy as np

from lib import bake, geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID

from . import _bite, _held

CYLINDER, BALL = "Cylinder", "Ball"  # the dump's part shapes with a round section
ROUND_SAMPLES = 48  # points round a round part's section when measuring its box
BANCHAN = "Banchan"  # the banchan dish's recipe in the dump (where a food index's finish is named)
PLATED_OWNERS = ("_plated", "_plated_food", "_stew")  # the plated dishes' helpers (m2's, m3's, m4's): each maps
# the foods it serves in DISHES ({menu key: dish module}) and builds their morsels
PAD = 0.01  # studs the bite's prism reaches past the piece above and below
TALL = 1.15  # a fitted piece may stand this much taller than the parts box before it is pressed down
WELD = 1e-5  # studs: vertices this close are merged before the cut, so the piece is one closed solid
FLAT_FACE = 1e-10  # square studs: a face smaller than this has no area to texture
FLAT_UV = 1e-14  # a face with area whose UV area is under this sits on one point of the map (a partial layer)
SPLAY = 0.2  # radians between pieces held together
FLOATER = 0.06  # a loose bit with under this share of the piece's vertices is checked for support after a bite
REST = 0.004  # studs: a loose bit resting on nothing within this height of what is under it is dropped
BITE_SEED = 13
INSIDE_SCALE = 260.0  # per stud, the inside material's grain
INSIDE_ROUGHNESS = 0.5
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]  # the dishes' looks vary roughness across a piece: it is baked
TEX_SIZE = 512  # a small held piece's atlas (the meshes builder's ruling)
# a banchan kind's inside colours, by the slot colours _banchan_look.colours gives (0-255 steps where shifted): the
# white napa rib under kimchi's paste, spinach's dark leaf, the sprout's pale stem, braised radish's paler amber
# middle (the soy reaches only so far in), the garlic's ivory and its core
INSIDE = {
    "leaf": ("Rib", None, 0, 12),
    "heap": ("Food", None, 0, 10),
    "sprout": ("Stem", None, 0, 14),
    "cube": ("Food", None, 70, 40),
    "garlic": ("Food", "Core", 0, 0),
}


class _Variant:
    """What _banchan_look.colours reads from a ctx, with the banchan's finish named (a morsel names its food by its
    Kit.Finish.Banchan index; colours reads the finish name the banchan item carries)."""

    def __init__(self, ctx, finish):
        self.values, self.specs = ctx.values, ctx.specs
        self.finishes = ctx.finishes
        self.item = {"variant": {"finish": finish}}


def banchan_finish(ctx):
    """The finish name of the banchan this morsel came off: its variant's, else the banchan item with its food index."""
    variant = ctx.item.get("variant") or {}
    if variant.get("finish"):
        return variant["finish"]
    food = variant.get("food")
    for it in ctx.specs["items"].values():
        v = it.get("variant") or {}
        if it.get("recipe") == BANCHAN and food is not None and v.get("food") == food:
            return v.get("finish")
    return None


def _tone(rgb, step):
    return [min(max(c + step, 0), 255) for c in rgb]


def banchan_piece(ctx, name, key, seed, count=1, apart=0.0):
    """A banchan kind's piece (m1's sculpt and materials) as an object, and the material for its bitten inside.
    count: pieces held together (the parts morsel's two bean sprouts), laid `apart` studs side by side, turned a
    little apart."""
    from . import _banchan, _banchan_kinds, _banchan_look, _field

    kind = _banchan_kinds.KINDS[key](ctx.values, ctx.values["Models"])
    colours = _banchan_look.colours(_Variant(ctx, banchan_finish(ctx)), kind)
    parts = []
    for i in range(count):
        p = kind.piece(np.random.default_rng(seed + i), _field.Noise(seed + i), 1.0)
        if i:
            p.transform(_banchan._rot(SPLAY * i))
            p.v[:, 1] += apart * i
        parts.append(p)
    part = parts[0] if count == 1 else _banchan.join(parts)
    w, h = part.island
    span = max(w, h, 1e-6)
    obj = _banchan._object(name, [part], lambda p: [[(u / span, v / span) for u, v in f] for f in p.uv],
                           kind.slot_names())
    _banchan_look.Looks(kind, colours, 0.0, (0.0, 0.0), seed).dress(obj)
    a_slot, b_slot, a_step, b_step = INSIDE[key]
    a = colours[a_slot]
    b = colours[b_slot] if b_slot else a
    inside = _held.flat_material(name + "Inside", _tone(a, a_step), _tone(b, b_step), INSIDE_SCALE, INSIDE_ROUGHNESS)
    return obj, inside


def plated_owner(food):
    """The one plated helper module whose DISHES serves `food` (a menu key)."""
    owners = [mod for mod in (importlib.import_module("table." + o) for o in PLATED_OWNERS) if food in mod.DISHES]
    if len(owners) != 1:
        raise KeyError("%r is served by %d plated helpers, not one" % (food, len(owners)))
    return owners[0]


def plated_piece(ctx, name):
    """A plated dish's morsel (its modeller's morsel_piece and morsel_inside), for the food the item's variant names."""
    food = (ctx.item.get("variant") or {}).get("item")
    owner = plated_owner(food)
    return owner.morsel_piece(ctx, food, name), owner.morsel_inside(ctx, food)


# ---------------------------------------------------------------- fitting and biting

def _world(obj):
    m = np.array(obj.matrix_world)
    co = np.array([v.co for v in obj.data.vertices])
    return co @ m[:3, :3].T + m[:3, 3]


def _set_world(obj, co):
    geometry.bake_transform(obj)
    obj.data.vertices.foreach_set("co", np.asarray(co, dtype=np.float64).ravel())
    obj.data.update()


def _axis(plan):
    c = plan.mean(axis=0)
    w, v = np.linalg.eigh(np.cov((plan - c).T))
    return c, v[:, int(np.argmax(w))]


def fit_to_box(obj, box):
    """Turns obj's long plan axis onto the box's longer plan side, scales it so its length along that side matches
    the box's, centres it on the box in plan and stands it on the box's floor. box: a dumped stage box (Roblox)."""
    lo, hi = np.array(box["min"]), np.array(box["max"])
    blo = np.array([lo[0], -hi[2], lo[1]])  # Blender (x, -z, y)
    bhi = np.array([hi[0], -lo[2], hi[1]])
    size = bhi - blo
    co = _world(obj)
    c, ax = _axis(co[:, :2])
    want = 0.0 if size[0] >= size[1] else math.pi / 2
    turn = want - math.atan2(ax[1], ax[0])
    ca, sa = math.cos(turn), math.sin(turn)
    p = co[:, :2] - c
    co[:, :2] = np.column_stack([p[:, 0] * ca - p[:, 1] * sa, p[:, 0] * sa + p[:, 1] * ca])
    long_i = 0 if size[0] >= size[1] else 1
    k = size[long_i] / max(np.ptp(co[:, long_i]), 1e-9)
    co *= k
    tall = np.ptp(co[:, 2])
    if tall > size[2] * TALL:
        co[:, 2] *= size[2] / tall  # a sculpt that stands taller than the parts piece is pressed down to its height
    mid = (co.min(axis=0) + co.max(axis=0)) / 2
    target = (blo + bhi) / 2
    co[:, 0] += target[0] - mid[0]
    co[:, 1] += target[1] - mid[1]
    co[:, 2] += blo[2] - co[:, 2].min()
    _set_world(obj, co)
    return obj


def _hull(points):
    """The convex hull of plan points, counter-clockwise (monotone chain)."""
    pts = sorted(set(map(tuple, np.round(points, 7))))
    if len(pts) < 3:
        return np.array(pts)

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return np.array(lower[:-1] + upper[:-1])


def _prism(name, loop, z0, z1, mat, uv_name):
    """The bite's cutter; its UVs go in the layer `uv_name`, the piece's, so the cut faces carry them."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(uv_name)
    lo_ring = [bm.verts.new((x, y, z0)) for x, y in loop]
    hi_ring = [bm.verts.new((x, y, z1)) for x, y in loop]
    span = max(np.ptp(loop[:, 0]), np.ptp(loop[:, 1]), z1 - z0, 1e-6)
    n = len(loop)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((lo_ring[i], lo_ring[j], hi_ring[j], hi_ring[i]))
        for lp in f.loops:
            co = lp.vert.co
            lp[uv].uv = ((co.x + co.y) / span % 1.0, (co.z - z0) / span)
    for ring in (lo_ring, hi_ring[::-1]):
        f = bm.faces.new(ring)
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x / span % 1.0, lp.vert.co.y / span % 1.0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def bite_solid(obj, share, seed, inside):
    """Cuts a toothed bite from obj taking `share` of its plan footprint from one end of its long axis: the jaw (as
    _bite.solve lays it on the footprint's hull) extruded through the piece and subtracted. The cut faces take
    `inside`. The result is closed again and its faces turned outward (a held piece shows every side)."""
    close_solid(obj)
    complete_uv(obj)
    co = _world(obj)
    c, ax = _axis(co[:, :2])
    ang = math.atan2(ax[1], ax[0])
    ca, sa = math.cos(-ang), math.sin(-ang)
    p = co[:, :2] - c
    local = np.column_stack([p[:, 0] * ca - p[:, 1] * sa, p[:, 0] * sa + p[:, 1] * ca])
    jaw = _bite.solve(_hull(local), share, seed)
    cb, sb = math.cos(ang), math.sin(ang)
    loop = np.column_stack([jaw[:, 0] * cb - jaw[:, 1] * sb, jaw[:, 0] * sb + jaw[:, 1] * cb]) + c
    cutter = _prism(obj.name + "Jaw", loop, co[:, 2].min() - PAD, co[:, 2].max() + PAD, inside,
                    obj.data.uv_layers.active.name)
    mod = obj.modifiers.new("Bite", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.use_self = True
    mod.use_hole_tolerant = True  # a dish's piece can carry small gaps its modeller never saw on the plate
    mod.material_mode = "TRANSFER"
    mod.object = cutter
    geometry.apply_modifiers(obj)
    bpy.data.objects.remove(cutter)
    close_solid(obj)
    _drop_floaters(obj)
    _drop_empty_slots(obj)
    return obj


def _face_areas(me, coords):
    """Each polygon's area from per-loop 2D or 3D coordinates (a fan from its first corner)."""
    start = np.empty(len(me.polygons), dtype=np.int64)
    total = np.empty(len(me.polygons), dtype=np.int64)
    me.polygons.foreach_get("loop_start", start)
    me.polygons.foreach_get("loop_total", total)
    if coords.shape[1] == 2:
        coords = np.column_stack([coords, np.zeros(len(coords))])
    area = np.zeros(len(start))
    for k in range(1, int(total.max()) - 1):
        has = total > k + 1
        a, b, c = coords[start[has]], coords[start[has] + k], coords[start[has] + k + 1]
        area[has] += np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    return area


def complete_uv(obj):
    """Gives obj one UV layer that covers every face: its own when every face with area has UV area (a piece its
    modeller laid out), else a fresh smart unwrap (a join of unwrapped and bare parts leaves the bare ones on one point
    of the map, and a piece with no layer would take its layer from the bite's cutter alone)."""
    me = obj.data
    if me.uv_layers and len(me.polygons):
        n = len(me.loops)
        vi = np.empty(n, dtype=np.int64)
        me.loops.foreach_get("vertex_index", vi)
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        uv = np.empty(n * 2)
        me.uv_layers.active.data.foreach_get("uv", uv)
        solid = _face_areas(me, co.reshape(-1, 3)[vi]) > FLAT_FACE
        if not np.any(solid & (_face_areas(me, uv.reshape(-1, 2)) < FLAT_UV)):
            return obj
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    bake.ensure_uv(obj)
    return obj


def _drop_floaters(obj):
    """Removes small loose bits the bite left resting on nothing (a seed whose leaf was bitten away). A bit that
    reaches the piece's floor is never one: a piece of many small parts (a clump of grains) keeps its body."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    seen, islands = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, island = [v], []
        seen.add(v.index)
        while stack:
            w = stack.pop()
            island.append(w)
            for e in w.link_edges:
                o = e.other_vert(w)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        islands.append(island)
    co = np.array([v.co[:] for v in bm.verts])
    floor = co[:, 2].min()
    drop = []
    for island in islands:
        if len(island) >= FLOATER * len(bm.verts):
            continue
        idx = np.array([v.index for v in island])
        mine = co[idx]
        lo = mine[:, 2].min()
        if lo <= floor + REST:
            continue
        reach = max(np.ptp(mine[:, 0]), np.ptp(mine[:, 1])) / 2 + REST
        centre = mine[:, :2].mean(axis=0)
        others = np.setdiff1d(np.arange(len(co)), idx)
        near = others[np.hypot(co[others, 0] - centre[0], co[others, 1] - centre[1]) < reach]
        under = co[near, 2][co[near, 2] <= lo + REST]
        if len(under) == 0 or lo - under.max() > REST:
            drop += island
    if drop:
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _cap_uv(face, uv):
    """Lays a cap face's corners flat in its own plane, in 0..1 (the pipeline packs it as its own island)."""
    face.normal_update()
    n = np.array(face.normal)
    if not np.any(n):
        n = np.array([0.0, 0.0, 1.0])
    u = np.cross(n, np.eye(3)[int(np.argmin(np.abs(n)))])
    u /= np.linalg.norm(u)
    v = np.cross(n, u)
    co = np.array([lp.vert.co[:] for lp in face.loops])
    flat = np.column_stack([co @ u, co @ v])
    flat -= flat.min(axis=0)
    flat /= max(float(np.ptp(flat, axis=0).max()), 1e-9)
    for lp, (a, b) in zip(face.loops, flat):
        lp[uv].uv = (a, b)


def close_solid(obj):
    """Makes obj one closed, outward-facing solid: welds near vertices, caps each open rim (a piece built open
    underneath, a gap a cut left) with faces of the material beside it, laid flat in the UVs, and turns every face
    outward (Roblox culls back faces). Prints what it capped and any edge still open, for the run's log. Applies obj's
    modifiers first (a solidify or subdivision a modeller left on the piece shapes what is closed)."""
    if obj.modifiers:
        geometry.apply_modifiers(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=WELD)
    rims = [e for e in bm.edges if e.is_boundary]
    caps = bmesh.ops.holes_fill(bm, edges=rims, sides=0)["faces"] if rims else []
    uv = bm.loops.layers.uv.active
    for f in caps:
        beside = [g.material_index for e in f.edges for g in e.link_faces if g is not f]
        if beside:
            f.material_index = max(set(beside), key=beside.count)
        if uv is not None:
            _cap_uv(f, uv)
    if caps:
        bmesh.ops.triangulate(bm, faces=caps, quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    still = sum(1 for e in bm.edges if not e.is_manifold)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    if caps or still:
        print("m7 close %s: %d open edges capped by %d faces, %d edges not manifold after" % (
            obj.name, len(rims), len(caps), still))
    return still


def _drop_empty_slots(obj):
    """Removes material slots no face uses or that are empty (a boolean can leave one; the bake refuses them)."""
    used = {p.material_index for p in obj.data.polygons}
    mats = list(obj.data.materials)
    keep = [i for i, m in enumerate(mats) if m is not None and i in used]
    remap = {old: new for new, old in enumerate(keep)}
    idx = [remap.get(p.material_index, 0) for p in obj.data.polygons]
    obj.data.materials.clear()
    for i in keep:
        obj.data.materials.append(mats[i])
    obj.data.polygons.foreach_set("material_index", idx)
    obj.data.update()


def parts_box(ctx, stage):
    """The parts version's true box at a stage (Roblox {min, max}): each piece's own shape (a Cylinder round its X
    axis, a Ball round its centre, a Block's corners) at its cf, so a tipped disc's box is not its block's."""
    ang = np.linspace(0, 2 * math.pi, ROUND_SAMPLES, endpoint=False)
    pts = []
    for p in ctx.pieces(stage):
        sx, sy, sz = p["size"]
        if p["shape"] == CYLINDER:
            r = min(sy, sz) / 2
            ring = np.column_stack([np.zeros_like(ang), np.cos(ang) * r, np.sin(ang) * r])
            local = np.concatenate([ring + (sx / 2, 0, 0), ring - (sx / 2, 0, 0)])
        elif p["shape"] == BALL:
            r = min(sx, sy, sz) / 2
            local = np.concatenate([np.column_stack([np.cos(ang) * r, np.sin(ang) * r, np.zeros_like(ang)]),
                                    np.column_stack([np.cos(ang) * r, np.zeros_like(ang), np.sin(ang) * r]),
                                    np.column_stack([np.zeros_like(ang), np.cos(ang) * r, np.sin(ang) * r])])
        else:
            local = np.array([(x, y, z) for x in (-sx / 2, sx / 2) for y in (-sy / 2, sy / 2)
                              for z in (-sz / 2, sz / 2)])
        rot = np.array(p["cf"]["rot"])
        pts.append(local @ rot.T + np.array(p["cf"]["pos"]))
    allp = np.concatenate(pts)
    return {"min": list(allp.min(axis=0)), "max": list(allp.max(axis=0))}


def held_stages(ctx, make, maps=MAPS, uniform=None):
    """One tagged mesh per bite stage with pieces: make(name) -> (obj, inside) builds the whole piece afresh (the same
    piece each call), fitted to the stage's box and bitten by the stage's share."""
    out = []
    for stage, share in _held.bitten_stages(ctx):
        obj, inside = make(ctx.mesh_name(stage))
        close_solid(obj)
        complete_uv(obj)
        fit_to_box(obj, parts_box(ctx, stage))
        if share > 0:
            bite_solid(obj, share, BITE_SEED, inside)
        for p in obj.data.polygons:
            p.use_smooth = True
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=list(maps), uniform=uniform))
    return out


def plated_stages(ctx):
    """The bite stages of a plated dish's morsel (plated_piece), for a thin per-food module."""
    return held_stages(ctx, lambda name: plated_piece(ctx, name))
