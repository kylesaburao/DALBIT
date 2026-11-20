"""One bite of a dish held up (recipe Morsel, and the garlic Side): a piece of the dish it came off, built by the dish's
own modeller so it looks the same (the meshes builder's ruling), fitted to the dump's piece box and bitten in stages.

The piece comes from the dish's builder: the banchan kinds and the garlic slice from table/_banchan_kinds.py with
table/_banchan_look.py's materials (m1); the plated foods from the morsel_piece and morsel_inside of the helper whose
DISHES serves the variant's food (table/_plated.py, m2: the noodles, the rices and Default; table/_plated_food.py, m3:
the pancakes, desserts, corn dogs and tea set; table/_stew.py, m4: the stews and the steamed egg).

Every stage: the piece is made one set of closed, outward-facing solids (a part built open underneath, as it sits on
the plate, is capped: held up, its underside shows); a loose part (a garnish, a seed, a grain) is seated on what is
under it, lowered if it hovers and raised if it is buried, and with lay_flat a thin standing part (a shard) is laid
down first; it gets one complete UV layer; it is turned with its long axis on the parts box's long side and scaled
uniformly to fit inside that box, on its floor.

Each bite stage then cuts a toothed bite (table/_bite.py's jaw, extruded as a prism) taking (n - k) / n of the
footprint from one end, as the item's Cut says. By default each loose part is cut on its own (a body and the garnishes
pressed into it never meet in one boolean): a part wholly in the jaw goes, a tiny one (a grain) goes or stays whole by
its middle, the rest are cut and take the food's inside material on the cut; a shaving a cut leaves goes and a part
left with nothing under it goes. The cut's rim stays as the boolean leaves it; SOFT_RIM smooths it. WHOLE instead cuts
the piece as its modeller built it in one boolean (no closing or seating first). At b0 it is gone (no mesh). The run's
log gets a line per closing and per cut ("m7 ...").

    Cut(whole, soft_rim, drop_loose, sliver, keep, inset)  how a bite is cut; PARTS (the default), SOFT_RIM, WHOLE
    banchan_colours(ctx, kind)                 a banchan kind's slot colours for this morsel
    banchan_piece(ctx, name, key, seed, count, apart, lift, smooth, align, tint) -> (obj, inside material): a
                                               banchan kind's piece
    plated_owner(food)                         the plated helper module serving a menu key
    plated_piece(ctx, name)                    -> (obj, inside material): the variant's plated food's morsel
    layered_inside(name, outer, middle, band, rough) a cut-face material: an outer layer round a middle one (a filled
                                               pancake's dough round its syrup), by height in the piece
    break_bits(obj, prefix, count, arc_deg, seed)   breaks the rings whose material is named `prefix`... into a few
                                               short arcs scattered over the body (scallion bits)
    tuck_bits(obj, prefix, keep, turn, depth, seed) shortens, turns and sinks the loose sticks whose material is named
                                               `prefix`... into the body (a garnish lying over a noodle twist)
    remove_parts(obj, prefix, below)           removes the loose parts whose material is named `prefix`...
    with_constant(mat, attribute, value)       a copy of mat reading a point attribute as a constant
    crisp_cut(obj, inside)                     the edges round the cut faces (material `inside`) shade sharp
    held_stages(ctx, make, maps, uniform, lay_flat, cut, press, finish, fill) tags one mesh per bite stage from
                                               make(name) -> (obj, inside)
    plated_stages(ctx, lay_flat, cut, finish)  held_stages over plated_piece: a per-food module's whole build
    close_solid(obj)                           welds obj, caps each open rim and turns every face outward
    settle_bits(obj, drop_loose)               seats each loose part on what is under it (drops one on nothing)
    complete_uv(obj)                           keeps obj's own UVs when they cover every face, else smart-unwraps it
    fit_to_box(obj, box, press, fill)          turns, scales and moves obj into a dumped stage box
    bite_solid(obj, share, seed, inside, cut)  cuts the bite from obj
"""
import importlib
import math
from dataclasses import dataclass
from typing import Optional

import bmesh
import bpy
import mathutils
import numpy as np
from mathutils.bvhtree import BVHTree

from lib import bake, geometry
from lib import materials as libmat
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID

from . import _bite, _held

CYLINDER, BALL = "Cylinder", "Ball"  # the dump's part shapes with a round section
ROUND_SAMPLES = 48  # points round a round part's section when measuring its box
BANCHAN = "Banchan"  # the banchan dish's recipe in the dump (where a food index's finish is named)
PLATED_OWNERS = ("_plated", "_plated_food", "_stew")  # the plated dishes' helpers (m2's, m3's, m4's): each maps
# the foods it serves in DISHES ({menu key: dish module}) and builds their morsels
PAD = 0.01  # studs the bite's prism reaches past the piece above and below
WELD = 1e-5  # studs: vertices this close are merged, so each part is one closed solid
FLAT_FACE = 1e-10  # square studs: a face smaller than this has no area to texture
FLAT_UV = 1e-14  # a face with area whose UV area is under this sits on one point of the map (a partial layer)
SPLAY = 0.2  # radians between banchan pieces held together
REST = 0.004  # studs: a loose part this far above what is under it hovers
BODY_SHARE = 0.25  # a part whose box is this share of the piece's (or the largest, or one at its floor) is its body
SINK_SHARE = 0.25  # a seated part sinks this share of its own height into what holds it
BOX_FLOOR = 1e-4  # studs: a flat part's least extent when its box volume is measured
WHOLE_SHARE = 0.002  # a part whose box is under this share of the piece's (a grain, a seed) is bitten whole or not
SLIVER = 0.12  # a part a cut leaves with under this share of its part's box (a shaving between teeth) goes
ON_JAW = 1e-6  # studs: a vertex this near the jaw's outline in plan lies on the cut
RIM_SMOOTH, RIM_PASSES = 0.5, 3  # SOFT_RIM's smoothing of the cut rim: a smoothing factor and its passes
FLOATER = 0.06  # WHOLE: a loose bit with under this share of the piece's vertices is checked for support after a bite
THIN = 0.3  # with lay_flat, a loose part whose least spread is under this share of its most is a thin sheet
STANDING = 0.5  # ... and it is laid down when its sheet's normal is closer to level than this (|normal z|)
BITE_SEED = 13
INSIDE_SCALE = 260.0  # per stud, the inside material's grain
INSIDE_ROUGHNESS = 0.5
LAYER_WAVE = 0.08  # a layered cut face's boundaries wander by this share of the piece's height
LAYER_RELIEF = 0.0006  # studs, a layered cut face's crumb relief
LAYER_EDGE = 0.04  # a layered cut face's boundaries blend over this share of the height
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
UP, DOWN = mathutils.Vector((0.0, 0.0, 1.0)), mathutils.Vector((0.0, 0.0, -1.0))


@dataclass(frozen=True)
class Cut:
    """How bite_solid cuts a piece.

    whole: one boolean over the whole piece as its modeller built it (no closing or seating first), self-intersecting,
    the small bits it leaves on nothing dropped (_drop_floaters); the fields below then do not apply. Otherwise part
    by part (the module header). soft_rim: the cut's rim smoothed (_soften_rim; it pulls the rim vertices on the jaw's
    corners down the cut wall, so a thick piece's rim turns to spikes). drop_loose: a part the cut leaves with nothing
    under it goes (off for pieces held side by side, none resting on another). sliver: a cut part's pieces under this
    share of its box go. keep: a material name prefix; the bite comes from the end away from the faces using it.
    inset: studs; a loose part other than the body (see _fixed) is cut this much deeper than the body, so its cut face
    sits just behind the body's instead of in the same plane (a garnish pressed into the food)."""
    whole: bool = False
    soft_rim: bool = False
    drop_loose: bool = True
    sliver: float = SLIVER
    keep: Optional[str] = None
    inset: float = 0.0


PARTS = Cut()  # the default: part by part, the rim as the boolean leaves it
SOFT_RIM = Cut(soft_rim=True)  # part by part with the rim smoothed: the items the judge passed with it keep it
WHOLE = Cut(whole=True)  # one boolean over the whole piece: the kimchi stew's spoonful, accepted with it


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


def banchan_colours(ctx, kind):
    """{slot: sRGB 0-255} of a banchan kind's piece for this morsel (_banchan_look.colours on its banchan)."""
    from . import _banchan_look

    return _banchan_look.colours(_Variant(ctx, banchan_finish(ctx)), kind)


def _heading(part, slot):
    """The plan angle from a banchan Part's middle to the middle of its faces in material slot `slot`."""
    idx = sorted({i for f, m in zip(part.faces, part.mat) if m == slot for i in f})
    d = part.v[idx, :2].mean(axis=0) - part.v[:, :2].mean(axis=0)
    return math.atan2(d[1], d[0])


def banchan_piece(ctx, name, key, seed, count=1, apart=0.0, lift=0.0, smooth=0, align=None, tint=None):
    """A banchan kind's piece (m1's sculpt and materials) as an object, and the material for its bitten inside.
    count: pieces held together (the parts morsel's two bean sprouts; a wad of spinach), each laid `apart` studs to the
    side and `lift` of the first's height higher than the one before, turned a little apart. smooth: subdivision
    levels (a thin slice of garlic is a smooth curve, not its sculpt's facets). align: a slot name; each piece is
    first turned so its faces in that slot lie toward +x (the sprouts' heads all at one end). tint: {slot: (toward
    slot, share)}; each slot colour _banchan_look.colours gives is pulled that share toward another before the look
    and the inside use it (a held piece seen close, where the dish's pale patches read as blotches)."""
    from . import _banchan, _banchan_kinds, _banchan_look, _field

    kind = _banchan_kinds.KINDS[key](ctx.values, ctx.values["Models"])
    colours = banchan_colours(ctx, kind)
    for slot, (toward, share) in (tint or {}).items():
        colours[slot] = [a + (b - a) * share for a, b in zip(colours[slot], colours[toward])]
    parts = []
    for i in range(count):
        p = kind.piece(np.random.default_rng(seed + i), _field.Noise(seed + i), 1.0)
        if align is not None:
            p.transform(_banchan._rot(-_heading(p, kind.slot(align))))
        if i:
            p.transform(_banchan._rot(SPLAY * i))
            p.v[:, 1] += apart * i
            p.v[:, 2] += lift * np.ptp(parts[0].v[:, 2]) * i
        parts.append(p)
    part = parts[0] if count == 1 else _banchan.join(parts)
    w, h = part.island
    span = max(w, h, 1e-6)
    obj = _banchan._object(name, [part], lambda p: [[(u / span, v / span) for u, v in f] for f in p.uv],
                           kind.slot_names())
    _banchan_look.Looks(kind, colours, 0.0, (0.0, 0.0), seed).dress(obj)
    if smooth:
        mod = obj.modifiers.new("Smooth", "SUBSURF")
        mod.levels = mod.render_levels = smooth
        geometry.apply_modifiers(obj)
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


def layered_inside(name, outer, middle, band, rough):
    """A cut face's material: `outer` (0-255 sRGB) below and above, `middle` between band (low, high: shares of the
    piece's height, its generated texture space), the boundaries wavering and blended, a crumb relief; rough:
    (outer, middle) roughness."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = 0.0
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = INSIDE_SCALE
    noise.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeMath")
    wave.operation = "MULTIPLY_ADD"
    nt.links.new(noise.outputs["Fac"], wave.inputs[0])
    wave.inputs[1].default_value = LAYER_WAVE
    nt.links.new(sep.outputs["Z"], wave.inputs[2])
    lo, hi = (x + LAYER_WAVE / 2 for x in band)  # the wave adds noise (about 0.5) times LAYER_WAVE to the height
    inner = [(lo - LAYER_EDGE, 0), (lo, 1), (hi, 1), (hi + LAYER_EDGE, 0)]
    for socket, values in ((b.inputs["Base Color"], (libmat.linear_rgba(outer), libmat.linear_rgba(middle))),
                           (b.inputs["Roughness"], ((rough[0],) * 3 + (1.0,), (rough[1],) * 3 + (1.0,)))):
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        els = ramp.color_ramp.elements
        els[0].position, els[0].color = 0.0, values[0]
        els[1].position, els[1].color = 1.0, values[0]
        for pos, which in inner:
            els.new(min(max(pos, 0.0), 1.0)).color = values[which]
        nt.links.new(wave.outputs["Value"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], socket)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = LAYER_RELIEF
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return mat


# ---------------------------------------------------------------- parts of a piece

def _coords(obj):
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def _islands(bm):
    """The loose parts of a bmesh: [vertex index array], joined by edges."""
    bm.verts.ensure_lookup_table()
    seen = np.zeros(len(bm.verts), dtype=bool)
    out = []
    for v in bm.verts:
        if seen[v.index]:
            continue
        stack, island = [v], []
        seen[v.index] = True
        while stack:
            w = stack.pop()
            island.append(w.index)
            for e in w.link_edges:
                o = e.other_vert(w)
                if not seen[o.index]:
                    seen[o.index] = True
                    stack.append(o)
        out.append(np.array(island, dtype=np.int64))
    return out


def _obj_islands(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    out = _islands(bm)
    bm.free()
    return out


def _box_volume(pts):
    return float(np.prod(np.maximum(np.ptp(pts, axis=0), BOX_FLOOR)))


def _delete_verts(obj, idx):
    if not len(idx):
        return
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[int(i)] for i in idx], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _part_object(obj, keep, name):
    """A new object holding only the vertices `keep` of obj (one loose part), with obj's materials and layers."""
    me = obj.data.copy()
    me.name = name
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    kept = set(int(i) for i in keep)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in kept], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    part = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(part)
    return part


def _fixed(islands, co):
    """The indices of the body's parts, by box volume (a shard's many vertices don't make it the body): the largest,
    any with BODY_SHARE of the piece's box, any at the piece's floor."""
    floor = co[:, 2].min()
    whole = _box_volume(co)
    vols = [_box_volume(co[isl]) for isl in islands]
    largest = int(np.argmax(vols))
    return {k for k, isl in enumerate(islands)
            if k == largest or vols[k] >= BODY_SHARE * whole or co[isl, 2].min() <= floor + REST}


def _move_island(obj, idx, matrix):
    co = _coords(obj)
    pts = np.column_stack([co[idx], np.ones(len(idx))]) @ np.array(matrix).T
    co[idx] = pts[:, :3]
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()


def lay_flat(obj):
    """Lays each thin loose part that stands on edge (a shard of shell) down on its face, turned about its middle."""
    islands = _obj_islands(obj)
    if len(islands) < 2:
        return
    co = _coords(obj)
    fixed = _fixed(islands, co)
    for k, isl in enumerate(islands):
        if k in fixed or len(isl) < 3:
            continue
        pts = co[isl]
        c = pts.mean(axis=0)
        w, v = np.linalg.eigh(np.cov((pts - c).T))
        if w[-1] <= 0 or math.sqrt(max(w[0], 0.0) / w[-1]) >= THIN:
            continue
        normal = mathutils.Vector(v[:, 0] if v[2, 0] >= 0 else -v[:, 0])
        if abs(normal.z) >= STANDING:
            continue
        turn = normal.rotation_difference(UP).to_matrix().to_4x4()
        at = mathutils.Matrix.Translation(c)
        _move_island(obj, isl, at @ turn @ at.inverted())
        print("m7 lay %s: part %d laid flat" % (obj.name, k))


def settle_bits(obj, drop_loose):
    """Seats each loose part (not the body: see _fixed) on what is under it, lowest first: one buried wholly inside
    another part is raised until it rests on it, one hovering over REST above the surface under it is lowered onto
    it, each sinking SINK_SHARE of its height; one partly pressed in stays. One with nothing under it is removed when
    drop_loose (after a bite), else left. Surfaces are found by casting rays up and down from each vertex against the
    other parts (faces turned outward: a ray up that meets a face facing up is inside that part)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    islands = _islands(bm)
    if len(islands) < 2:
        bm.free()
        return
    bm.faces.ensure_lookup_table()
    faces = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    co = _coords(obj)
    owner = np.empty(len(co), dtype=np.int64)
    for k, isl in enumerate(islands):
        owner[isl] = k
    face_owner = np.array([owner[f[0]] for f in faces])
    fixed = _fixed(islands, co)
    alive = np.ones(len(islands), dtype=bool)
    moved = dropped = 0
    for k in sorted(set(range(len(islands))) - fixed, key=lambda i: co[islands[i], 2].min()):
        others = [faces[i] for i in np.flatnonzero((face_owner != k) & alive[face_owner])]
        if not others:
            continue
        tree = BVHTree.FromPolygons([tuple(p) for p in co], others)
        idx = islands[k]
        inside, gaps, raise_by = 0, [], 0.0
        for p in co[idx]:
            at = mathutils.Vector(p)
            hit, normal, _, dist = tree.ray_cast(at, UP)
            if hit is not None and normal.z > 0:
                inside += 1
                raise_by = max(raise_by, dist)
            hit, normal, _, dist = tree.ray_cast(at, DOWN)
            if hit is not None and normal.z > 0:
                gaps.append(dist)
        sink = SINK_SHARE * np.ptp(co[idx, 2])
        if inside == len(idx):
            co[idx, 2] += raise_by - sink
            moved += 1
        elif not inside and gaps and min(gaps) > REST:
            co[idx, 2] -= min(gaps) + sink
            moved += 1
        elif not inside and not gaps and drop_loose:
            alive[k] = False
            dropped += 1
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()
    _delete_verts(obj, np.concatenate([islands[k] for k in np.flatnonzero(~alive)]) if dropped else [])
    if moved or dropped:
        print("m7 settle %s: %d parts seated, %d with nothing under them dropped" % (obj.name, moved, dropped))


def break_bits(obj, prefix, count, arc_deg, seed):
    """Breaks each loose part using a material named `prefix`... (a scallion ring) into `count` short arcs of arc_deg
    round its middle, and scatters them over the body's top in plan, each turned at random (settle_bits seats them;
    close_solid caps their ends)."""
    slots = {i for i, m in enumerate(obj.data.materials) if m is not None and m.name.startswith(prefix)}
    if not slots:
        return
    islands = _obj_islands(obj)
    co = _coords(obj)
    fixed = _fixed(islands, co)
    body = np.concatenate([islands[k] for k in fixed])
    centre = co[body, :2].mean(axis=0)
    reach = 0.5 * np.ptp(co[body, :2], axis=0).min() / 2
    rnd = np.random.default_rng(seed)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    owner = np.empty(len(co), dtype=np.int64)
    for k, isl in enumerate(islands):
        owner[isl] = k
    rings = {owner[f.verts[0].index] for f in bm.faces if f.material_index in slots} - fixed
    kill = []
    for k in rings:
        mid = co[islands[k], :2].mean(axis=0)
        starts = (np.arange(count) / count + rnd.uniform(0, 1.0 / count, count)) * 2 * math.pi
        for f in bm.faces:
            if owner[f.verts[0].index] != k:
                continue
            fc = f.calc_center_median()
            a = math.atan2(fc.y - mid[1], fc.x - mid[0]) % (2 * math.pi)
            if not np.any(((a - starts) % (2 * math.pi)) < math.radians(arc_deg)):
                kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    islands = _obj_islands(obj)
    co = _coords(obj)
    owner = np.empty(len(co), dtype=np.int64)
    for k, isl in enumerate(islands):
        owner[isl] = k
    bits = {owner[p.vertices[0]] for p in obj.data.polygons if p.material_index in slots} - _fixed(islands, co)
    for k in sorted(bits):
        isl = islands[k]
        c = co[isl].mean(axis=0)
        r, a = reach * math.sqrt(rnd.uniform()), rnd.uniform(0, 2 * math.pi)
        to = mathutils.Vector((centre[0] + r * math.cos(a), centre[1] + r * math.sin(a), c[2]))
        m = (mathutils.Matrix.Translation(to) @ mathutils.Matrix.Rotation(rnd.uniform(0, 2 * math.pi), 4, "Z")
             @ mathutils.Matrix.Translation(-mathutils.Vector(c)))
        _move_island(obj, isl, m)
    print("m7 bits %s: %d rings broken into %d bits" % (obj.name, len(rings), len(bits)))


def tuck_bits(obj, prefix, keep, turn, depth, seed):
    """Each loose part (not the body: see _fixed) using a material named `prefix`... (a long garnish stick lying over
    a noodle twist like a plank) is shortened to `keep` of its length about its middle, turned `turn` radians about the
    vertical (either way, at random) and sunk so its middle lies `depth` of the body's height below the body's top
    (settle_bits then seats it among the strands)."""
    slots = {i for i, m in enumerate(obj.data.materials) if m is not None and m.name.startswith(prefix)}
    if not slots:
        print("m7 tuck %s: no material named %s..." % (obj.name, prefix))
        return
    islands = _obj_islands(obj)
    co = _coords(obj)
    fixed = _fixed(islands, co)
    body = np.concatenate([islands[k] for k in fixed])
    top, height = co[body, 2].max(), np.ptp(co[body, 2])
    owner = np.empty(len(co), dtype=np.int64)
    for k, isl in enumerate(islands):
        owner[isl] = k
    bits = {owner[p.vertices[0]] for p in obj.data.polygons if p.material_index in slots} - fixed
    rnd = np.random.default_rng(seed)
    for k in sorted(bits):
        isl = islands[k]
        c = co[isl].mean(axis=0)
        _, ax = _axis(co[isl, :2])
        a = math.atan2(ax[1], ax[0])
        side = rnd.choice((-1.0, 1.0))
        m = (mathutils.Matrix.Translation((c[0], c[1], top - depth * height))
             @ mathutils.Matrix.Rotation(a + side * turn, 4, "Z") @ mathutils.Matrix.Diagonal((keep, 1.0, 1.0, 1.0))
             @ mathutils.Matrix.Rotation(-a, 4, "Z") @ mathutils.Matrix.Translation(-mathutils.Vector(c)))
        _move_island(obj, isl, m)
    print("m7 tuck %s: %d %s... sticks tucked" % (obj.name, len(bits), prefix))


def with_constant(mat, attribute, value):
    """A copy of mat in which every Attribute node reading `attribute` is a constant `value` (a dish's material that
    tells its heaped surface from a cut face by an attribute the bite's cut faces lack, made to read as heaped)."""
    out = mat.copy()
    nt = out.node_tree
    for node in [n for n in nt.nodes if n.type == "ATTRIBUTE" and n.attribute_name == attribute]:
        const = nt.nodes.new("ShaderNodeValue")
        const.outputs[0].default_value = value
        for link in [lk for lk in nt.links if lk.from_node == node]:
            nt.links.new(const.outputs[0], link.to_socket)
        nt.nodes.remove(node)
    return out


def remove_parts(obj, prefix, below=None):
    """Removes each loose part using a material named `prefix`...; with `below`, only the ones whose box volume is
    under that share of the largest such part's (a sprout's thin root beside its stem). Unused slots go with them."""
    slots = {i for i, m in enumerate(obj.data.materials) if m is not None and m.name.startswith(prefix)}
    islands = _obj_islands(obj)
    co = _coords(obj)
    owner = np.empty(len(co), dtype=np.int64)
    for k, isl in enumerate(islands):
        owner[isl] = k
    hit = sorted({owner[p.vertices[0]] for p in obj.data.polygons if p.material_index in slots})
    if not hit:
        print("m7 remove %s: no part uses a material named %s..." % (obj.name, prefix))
        return
    vols = {k: _box_volume(co[islands[k]]) for k in hit}
    big = max(vols.values())
    gone = [k for k in hit if below is None or vols[k] < below * big]
    _delete_verts(obj, np.concatenate([islands[k] for k in gone]) if gone else [])
    _drop_empty_slots(obj)  # a material only the removed parts used would leave a slot the bake refuses
    print("m7 remove %s: %d %s... parts removed" % (obj.name, len(gone), prefix))


def crisp_cut(obj, inside):
    """Marks sharp the edges between the faces using material `inside` (a bite's cut faces) and the rest: the cut
    face's few tall faces are not shaded with the skin's normals (streaks down the face)."""
    slots = {i for i, m in enumerate(obj.data.materials) if m == inside}
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        sides = {f.material_index in slots for f in e.link_faces}
        if len(sides) > 1:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


# ---------------------------------------------------------------- closing and UVs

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
        uv = np.empty(n * 2)
        me.uv_layers.active.data.foreach_get("uv", uv)
        solid = _face_areas(me, _coords(obj)[vi]) > FLAT_FACE
        if not np.any(solid & (_face_areas(me, uv.reshape(-1, 2)) < FLAT_UV)):
            return obj
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    bake.ensure_uv(obj)
    return obj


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
    """Makes obj a set of closed, outward-facing solids: welds near vertices, caps each open rim (a piece built open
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


# ---------------------------------------------------------------- fitting

def _axis(plan):
    c = plan.mean(axis=0)
    w, v = np.linalg.eigh(np.cov((plan - c).T))
    return c, v[:, int(np.argmax(w))]


def fit_to_box(obj, box, press=False, fill=False):
    """Turns obj's long plan axis onto the box's longer plan side, scales it uniformly to the largest size that fits
    inside the box, centres it on the box in plan and stands it on the box's floor. box: a dumped stage box
    (Roblox). press: it is scaled to fit the box in plan alone, then pressed down to the box's height if it stands
    taller (a wad of leaves that would otherwise fit by its height and lose most of the footprint). fill: each plan
    side is scaled to the box's own and the height by the smaller of the two, then pressed down the same way (a sheet
    narrower for its length than the parts' piece)."""
    geometry.bake_transform(obj)
    lo, hi = np.array(box["min"]), np.array(box["max"])
    blo = np.array([lo[0], -hi[2], lo[1]])  # Blender (x, -z, y)
    bhi = np.array([hi[0], -lo[2], hi[1]])
    size = bhi - blo
    co = _coords(obj)
    c, ax = _axis(co[:, :2])
    want = 0.0 if size[0] >= size[1] else math.pi / 2
    turn = want - math.atan2(ax[1], ax[0])
    ca, sa = math.cos(turn), math.sin(turn)
    p = co[:, :2] - c
    co[:, :2] = np.column_stack([p[:, 0] * ca - p[:, 1] * sa, p[:, 0] * sa + p[:, 1] * ca])
    if fill:
        k = size[:2] / np.maximum(np.ptp(co[:, :2], axis=0), 1e-9)
        co[:, 0] *= k[0]
        co[:, 1] *= k[1]
        co[:, 2] *= float(k.min())
    elif press:
        co *= float(np.min(size[:2] / np.maximum(np.ptp(co[:, :2], axis=0), 1e-9)))
    if fill or press:
        tall = np.ptp(co[:, 2])
        if tall > size[2]:
            co[:, 2] *= size[2] / tall
    else:
        co *= float(np.min(size / np.maximum(np.ptp(co, axis=0), 1e-9)))
    mid = (co.min(axis=0) + co.max(axis=0)) / 2
    target = (blo + bhi) / 2
    co[:, 0] += target[0] - mid[0]
    co[:, 1] += target[1] - mid[1]
    co[:, 2] += blo[2] - co[:, 2].min()
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()
    return obj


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


# ---------------------------------------------------------------- biting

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


def _jaw(co, share, seed, keep_at=None):
    """The bite's plan outline: the jaw _bite.solve lays on the footprint's hull, taking `share` of it from one end of
    its long axis (with keep_at, a plan point, the end farther from it)."""
    c, ax = _axis(co[:, :2])
    ang = math.atan2(ax[1], ax[0])
    ca, sa = math.cos(-ang), math.sin(-ang)
    p = co[:, :2] - c
    local = np.column_stack([p[:, 0] * ca - p[:, 1] * sa, p[:, 0] * sa + p[:, 1] * ca])
    end = 1  # _bite.solve bites from +x
    if keep_at is not None:
        k = np.asarray(keep_at) - c
        if k[0] * ca - k[1] * sa > 0:
            end = -1
    jaw = _bite.solve(_hull(local), share, seed, end=end)
    cb, sb = math.cos(ang), math.sin(ang)
    return np.column_stack([jaw[:, 0] * cb - jaw[:, 1] * sb, jaw[:, 0] * sb + jaw[:, 1] * cb]) + c


def _offset_loop(loop, d):
    """The plan loop moved `d` studs outward, each corner along the mean of its two edges' outward normals."""
    nxt = np.roll(loop, -1, axis=0)
    e = nxt - loop
    turn = 1.0 if np.sum(loop[:, 0] * nxt[:, 1] - nxt[:, 0] * loop[:, 1]) > 0 else -1.0  # counter-clockwise: 1
    n = np.column_stack([e[:, 1], -e[:, 0]]) * turn
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    v = n + np.roll(n, 1, axis=0)
    v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)
    return loop + v * d


def _prism(name, loop, z0, z1, mat, uv_name):
    """The bite's cutter; its UVs go in the layer `uv_name`, the piece's, so the cut faces carry them: the walls one
    unbroken strip round the outline, the ends flat."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(uv_name)
    lo_ring = [bm.verts.new((x, y, z0)) for x, y in loop]
    hi_ring = [bm.verts.new((x, y, z1)) for x, y in loop]
    span = max(np.ptp(loop[:, 0]), np.ptp(loop[:, 1]), z1 - z0, 1e-6)
    along = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(np.vstack([loop, loop[:1]]), axis=0).T))]) / span
    n = len(loop)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((lo_ring[i], lo_ring[j], hi_ring[j], hi_ring[i]))
        for lp, u in zip(f.loops, (along[i], along[i + 1], along[i + 1], along[i])):
            lp[uv].uv = (u, (lp.vert.co.z - z0) / span)
    for ring in (lo_ring, hi_ring[::-1]):
        f = bm.faces.new(ring)
        for lp in f.loops:
            lp[uv].uv = ((lp.vert.co.x - loop[:, 0].min()) / span, (lp.vert.co.y - loop[:, 1].min()) / span)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def _cut(part, cutter):
    """Subtracts the cutter from one closed part (an exact boolean on that part alone); (faces before, after)."""
    before = len(part.data.polygons)
    mod = part.modifiers.new("Bite", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.use_self = False
    mod.use_hole_tolerant = True  # a dish's piece can carry small gaps its modeller never saw on the plate
    mod.material_mode = "TRANSFER"
    mod.object = cutter
    geometry.apply_modifiers(part)
    return before, len(part.data.polygons)


def _drop_slivers(part, whole, sliver):
    """Removes the pieces of a cut part whose box is under `sliver` of the part's box before the cut; how many."""
    islands = _obj_islands(part)
    co = _coords(part)
    gone = [isl for isl in islands if _box_volume(co[isl]) < sliver * whole]
    _delete_verts(part, np.concatenate(gone) if gone else [])
    return len(gone)


def _soften_rim(obj, loop):
    """Smooths the vertices where the cut walls meet the food's skin (a paper-thin lip between teeth); SOFT_RIM only:
    a rim vertex on a jaw corner's wall edge is pulled toward the far rim, dragging the skin down the cut face."""
    a, b = _held.loop_segments(loop)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    co = np.array([v.co[:] for v in bm.verts])
    on = _held.seg_distance(co[:, :2], a, b) < ON_JAW
    wall = [all(on[v.index] for v in f.verts) for f in bm.faces]
    rim = {v for f, w in zip(bm.faces, wall) if not w for v in f.verts if on[v.index]}
    rim = [v for v in rim if any(wall[g.index] for g in v.link_faces)]
    for _ in range(RIM_PASSES if rim else 0):
        bmesh.ops.smooth_vert(bm, verts=rim, factor=RIM_SMOOTH, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _material_middle(obj, prefix):
    """The plan middle of the vertices of obj's faces using a material named `prefix`..., or None."""
    slots = {i for i, m in enumerate(obj.data.materials) if m is not None and m.name.startswith(prefix)}
    idx = sorted({v for p in obj.data.polygons if p.material_index in slots for v in p.vertices})
    return _coords(obj)[idx, :2].mean(axis=0) if idx else None


def _weld(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=WELD)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _drop_floaters(obj):
    """WHOLE: removes small loose bits the bite left resting on nothing (a seed whose leaf was bitten away), judged by
    the vertices of other parts round them."""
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
    drop = []
    for island in islands:
        if len(island) >= FLOATER * len(bm.verts):
            continue
        idx = np.array([v.index for v in island])
        mine = co[idx]
        lo = mine[:, 2].min()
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


def _bite_whole(obj, share, seed, inside):
    """WHOLE: the jaw's prism subtracted from the whole piece in one self-intersecting boolean, as the piece was
    built (only welded); then the bits left on nothing go."""
    complete_uv(obj)
    _weld(obj)
    co = _coords(obj)
    cutter = _prism(obj.name + "Jaw", _jaw(co, share, seed), co[:, 2].min() - PAD, co[:, 2].max() + PAD, inside,
                    obj.data.uv_layers.active.name)
    mod = obj.modifiers.new("Bite", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.use_self = True
    mod.material_mode = "TRANSFER"
    mod.object = cutter
    geometry.apply_modifiers(obj)
    bpy.data.objects.remove(cutter)
    _drop_floaters(obj)
    _drop_empty_slots(obj)
    return obj


def bite_solid(obj, share, seed, inside, cut=PARTS):
    """Cuts a toothed bite from obj taking `share` of its plan footprint from one end of its long axis, as `cut` says
    (see Cut and the module header); the cut faces take `inside`."""
    if cut.whole:
        return _bite_whole(obj, share, seed, inside)
    geometry.bake_transform(obj)
    close_solid(obj)
    complete_uv(obj)
    co = _coords(obj)
    loop = _jaw(co, share, seed, _material_middle(obj, cut.keep) if cut.keep else None)
    cutter = _prism(obj.name + "Jaw", loop, co[:, 2].min() - PAD, co[:, 2].max() + PAD, inside,
                    obj.data.uv_layers.active.name)
    deeper = cutter
    if cut.inset:
        deeper = _prism(obj.name + "JawInset", _offset_loop(loop, cut.inset), co[:, 2].min() - PAD,
                        co[:, 2].max() + PAD, inside, obj.data.uv_layers.active.name)
    gone = _bite.inside(co[:, :2], loop)
    whole = _box_volume(co)
    islands = _obj_islands(obj)
    body = _fixed(islands, co) if cut.inset else set(range(len(islands)))
    drop, split = [], []
    for k, isl in enumerate(islands):
        g = gone[isl]
        small = _box_volume(co[isl]) < WHOLE_SHARE * whole
        if not g.any() or (small and not _bite.inside(co[isl, :2].mean(axis=0)[None, :], loop)[0]):
            continue
        if g.all() or small:
            drop.append(isl)
        else:
            split.append((k, isl))
    parts = [(_part_object(obj, isl, "%sPart%d" % (obj.name, i)), _box_volume(co[isl]), k in body)
             for i, (k, isl) in enumerate(split)]
    _delete_verts(obj, np.concatenate(drop + [isl for _, isl in split]) if drop or split else [])
    for part, vol, is_body in parts:
        before, after = _cut(part, cutter if is_body else deeper)
        print("m7 bite %s: %d faces cut to %d, %d shavings dropped" % (part.name, before, after,
                                                                       _drop_slivers(part, vol, cut.sliver)))
    bpy.data.objects.remove(cutter)
    if deeper is not cutter:
        bpy.data.objects.remove(deeper)
    if parts:
        geometry.join(obj.name, [obj] + [p for p, _, _ in parts])
    close_solid(obj)
    settle_bits(obj, drop_loose=cut.drop_loose)
    if cut.soft_rim:
        _soften_rim(obj, loop)
    _drop_empty_slots(obj)
    return obj


def held_stages(ctx, make, maps=MAPS, uniform=None, lay_flat_bits=False, cut=PARTS, press=False, finish=None,
                fill=False):
    """One tagged mesh per bite stage with pieces: make(name) -> (obj, inside) builds the whole piece afresh (the same
    piece each call), closed, seated (lay_flat_bits: thin standing parts laid down first; a WHOLE cut takes the piece
    as built, neither closed nor seated), fitted to the stage's box (press, fill: see fit_to_box) and bitten by the
    stage's share as `cut` says. finish(obj, inside, stage), if given, runs on each bitten stage's mesh last (its cut
    faces use `inside`)."""
    out = []
    for stage, share in _held.bitten_stages(ctx):
        obj, inside = make(ctx.mesh_name(stage))
        geometry.bake_transform(obj)
        if not cut.whole:
            close_solid(obj)
            if lay_flat_bits:
                lay_flat(obj)
            settle_bits(obj, drop_loose=False)
        complete_uv(obj)
        fit_to_box(obj, parts_box(ctx, stage), press, fill)
        if share > 0:
            bite_solid(obj, share, BITE_SEED, inside, cut)
        for p in obj.data.polygons:
            p.use_smooth = True
        if finish is not None and share > 0:
            finish(obj, inside, stage)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=list(maps), uniform=uniform))
    return out


def plated_stages(ctx, lay_flat_bits=False, cut=PARTS, finish=None):
    """The bite stages of a plated dish's morsel (plated_piece), for a thin per-food module."""
    return held_stages(ctx, lambda name: plated_piece(ctx, name), lay_flat_bits=lay_flat_bits, cut=cut,
                       finish=finish)
