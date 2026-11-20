"""The plated family's pieces (not an item), on table/_plated.py's toolkit: rice (the packed-grain body, grains,
heaps and clumps), noodles (the strands' looks, nests, tangles, loose and lifted strands), and toppings (slices draped
over the food, julienned sticks, turned pieces, a pool of broth). Blender axes (z up), studs.
"""
import math

import bmesh

from items import _cup_kit as cup
from lib import materials
from table import _kit as kit
from table import _plated as pl


GRAIN_FREQ = 1.0  # rice body cells per grain length (the packed grains between the modelled ones)


CREVICE = (-0.18, 0.25)  # the gaps between packed grains: value, roughness added


GRAIN_DEPTH = 0.35  # the packed grains' relief, a share of a grain's thickness


STRAND_RELIEF = 0.8  # packed noodles' relief, a share of a strand's radius


def grain_field(mat, size, seed=0.0):
    """A packed-grain height (0 in the gaps, 1 on a grain's crown) over object coordinates: three Voronoi fields of
    grain-shaped cells, each stretched along one axis, blended by a slow noise, so the grains lie every way."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    sel = cup.noise(mat, 1.0, 0.6 / size[0], detail=1.0)
    stretch = size[0] / size[1]
    bands = ((NOISE_LO, 0.45), (0.45, 0.55), (0.55, NOISE_HI))
    total = None
    for axis, (lo, hi) in enumerate(bands):
        st = [stretch, stretch, stretch]
        st[axis] = 1.0
        vor = nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "F1"
        vor.inputs["Scale"].default_value = 1.0
        vor.inputs["Randomness"].default_value = 0.85
        if "W" in vor.inputs:
            vor.inputs["W"].default_value = seed
        links.new(cup.coords(mat, 1.0, GRAIN_FREQ / size[0], stretch=tuple(st)), vor.inputs["Vector"])
        dome = cup.remap(mat, vor.outputs["Distance"], 0.15, 0.62, 1.0, 0.0, smooth=True)
        w = cup.math_op(mat, "MULTIPLY", cup.remap(mat, sel, lo - 0.04, lo + 0.04, 0.0, 1.0, smooth=True),
                        cup.remap(mat, sel, hi + 0.04, hi - 0.04, 0.0, 1.0, smooth=True))
        part = cup.math_op(mat, "MULTIPLY", dome, w)
        total = part if total is None else cup.math_op(mat, "ADD", total, part)
    return total


NOISE_LO, NOISE_HI = 0.0, 1.0  # the selector noise's full range


def rice_materials(name, look, roughness, size):
    """(body, grain) materials for rice of a look: the body shows packed grains (crowns lighter, the gaps between them
    darker and rougher, and their relief), the modelled grains a soft translucent mottle."""
    body = pl.food_material(name + "Body", look, roughness)
    field = grain_field(body, size)
    gap = cup.math_op(body, "SUBTRACT", 1.0, field)
    cup.shift(body, gap, value=CREVICE[0])
    cup.mottle(body, 1.0, 9.0, 0.04)
    cup.roughness(body, gap, roughness, roughness + CREVICE[1])
    cup.bump(body, field, 1.0, size[2] * GRAIN_DEPTH, 1.0)
    grain = pl.food_material(name + "Grain", look, roughness * 0.85)
    cup.mottle(grain, 1.0, 60.0, 0.05)
    return body, grain


def rice_heap(name, heap, top, rect, grain_rect, mats, n, seed, size, grid=(26, 72), clear=None):
    """A rice heap's pieces: the body (grid: its rings and segments) and n modelled grains over it, in mats (body,
    grain). The grain may be a list of materials: the grains are then dealt among them in turn, each batch on its own
    strip of grain_rect (the grains share texels, so a batch's colour must be its material's, not a place's). clear
    (x, y, r): no modelled grain within r of (x, y) (under an egg, where they would poke through it)."""
    body = heap.mesh(name + "Body", top, rect, rings=grid[0], segments=grid[1])
    body.data.materials.append(mats[0])
    spots = heap.surface_points(top, n, seed, reach=0.97, lift=size[2] * 0.15)
    if clear:
        spots = [sp for sp in spots if math.hypot(sp[0].x - clear[0], sp[0].y - clear[1]) > clear[2]]
    return [body] + grain_batches(name + "Grains", spots, size, seed + 1, grain_rect, mats[1])


def grain_batches(name, spots, size, seed, rect, mats):
    """Grains (pl.grains) at spots in mats: one material, or a list the grains are dealt among in turn, each batch on
    its own strip of rect (the grains share texels, so a batch's colour must be its material's, not a place's)."""
    kinds = mats if isinstance(mats, (list, tuple)) else [mats]
    u0, v0, u1, v1 = rect
    out = []
    for k, mat in enumerate(kinds):
        strip = (u0, v0 + (v1 - v0) * k / len(kinds), u1, v0 + (v1 - v0) * (k + 1) / len(kinds))
        batch = spots[k::len(kinds)]
        if batch:
            out.append(pl.material_of(pl.grains(name + ("%d" % k if k else ""), batch, size, seed + k, strip), mat))
    return out


class Smoothed:
    """A heap's surface with its hollows bridged: at each point the higher of the heap and its average over a disc of
    `radius` (a slice laid on it spans a scoop instead of folding into it)."""

    def __init__(self, heap, radius, samples=2):
        self.heap = heap
        self.offsets = [(radius * i / samples, radius * j / samples) for i in range(-samples, samples + 1)
                        for j in range(-samples, samples + 1) if i * i + j * j <= samples * samples]

    def h(self, x, y):
        avg = sum(self.heap.h(x + dx, y + dy) for dx, dy in self.offsets) / len(self.offsets)
        return max(avg, self.heap.h(x, y))


def surface_z(heap, top, x, y):
    """The food's surface height at (x, y): the heap's if there is one, else the well top."""
    return top + (heap.h(x, y) if heap is not None else 0.0)


def drape(name, cx, cy, size, yaw, thick, top, rect, heap=None, lift=0.0, curl=0.0, grid=(10, 6), disc=None,
          wave=0.0, twist=0.0, round_edge=0.0):
    """A thin slice laid over the food (or flat on the well): a slab `size` (length, width) studs turned by yaw
    (radians), `thick` thick, following the heap's surface `lift` above it, its long ends curling up by `curl` studs.
    disc: a radius(theta) outline instead of the rectangle (an egg white, a pancake). wave: studs it rumples up and down
    along its length (a wilted leaf); twist: studs its long edges rise and fall against each other along it. round_edge:
    how much of its thickness its top gives up toward its rim (a cooked egg white's rounded edge, not a cut sheet's
    wall). heap may be any object with h(x, y) (pp.Smoothed). UVs planar into rect, the top and bottom faces on the same
    texels."""
    nx, ny = grid
    c, s = math.cos(yaw), math.sin(yaw)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    pts = []
    for i in range(nx + 1):
        row = []
        for j in range(ny + 1):
            a, b = i / nx * 2 - 1, j / ny * 2 - 1
            if disc is not None:
                th = math.atan2(b * size[1], a * size[0])  # the grid laid over the slab's proportions
                rho = max(abs(a), abs(b))
                lx, ly = disc(th) * rho * math.cos(th), disc(th) * rho * math.sin(th)
            else:
                lx, ly = a * size[0] / 2, b * size[1] / 2
            x, y = cx + lx * c - ly * s, cy + lx * s + ly * c
            z = (surface_z(heap, top, x, y) + lift + curl * a * a + wave * (1 + math.sin(math.pi * (1.7 * a + 0.3)))
                 + twist * b * math.sin(math.pi * a))
            row.append((x, y, z, (a + 1) / 2, (b + 1) / 2, max(abs(a), abs(b))))
        pts.append(row)
    tops = [[bm.verts.new((x, y, z + thick * (1 - round_edge * rr ** 4))) for x, y, z, _, _, rr in row]
            for row in pts]
    bots = [[bm.verts.new((x, y, z)) for x, y, z, _, _, _ in row] for row in pts]
    u0, v0, u1, v1 = pl._inset(rect)

    def put(f, ids):
        for lp, (i, j) in zip(f.loops, ids):
            lp[uv].uv = (u0 + (u1 - u0) * pts[i][j][3], v0 + (v1 - v0) * pts[i][j][4])

    for i in range(nx):
        for j in range(ny):
            ids = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            put(bm.faces.new([tops[a][b] for a, b in ids]), ids)
            put(bm.faces.new([bots[a][b] for a, b in reversed(ids)]), list(reversed(ids)))
    ring = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(ny)] + [(i, ny) for i in range(nx, 0, -1)] + \
        [(0, j) for j in range(ny, 0, -1)]
    for k in range(len(ring)):
        a, b = ring[k], ring[(k + 1) % len(ring)]
        ids = (a, b, b, a)
        put(bm.faces.new((bots[a[0]][a[1]], bots[b[0]][b[1]], tops[b[0]][b[1]], tops[a[0]][a[1]])), ids)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # smooth over its faces, crisp where the faces meet its thin edge: smoothing across that edge would round a thin
    # slice into a bead
    return cup.shade(kit._object(name, bm))


def disc_slice(name, cx, cy, radius, thick, top, rect, heap=None, lift=0.0, rings=8, segments=48, round_edge=0.0,
               wave=0.0, twist=0.0, yaw=0.0):
    """A soft round slice (a fried egg white) on a polar grid: a centre, `rings` rings out to the outline radius(theta)
    over `segments` spokes, so its outline is a smooth curve with no corner and no sliver triangles; `thick` thick,
    following the surface of heap (anything with h(x, y), pp.Smoothed) `lift` above it, its top easing down toward the
    rim by round_edge of its thickness (a rounded cooked edge). wave and twist rumple it (drape's). UVs planar into
    rect (its largest radius filling it), top and bottom on the same texels; smooth, crisp only at its thin rim."""
    rmax = max(radius(2 * math.pi * k / segments) for k in range(segments))
    c, s = math.cos(yaw), math.sin(yaw)
    u0, v0, u1, v1 = pl._inset(rect)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)

    def point(th, q):
        rr = radius(th) * q
        lx, ly = rr * math.cos(th), rr * math.sin(th)
        x, y = cx + lx * c - ly * s, cy + lx * s + ly * c
        a = lx / rmax
        z = (surface_z(heap, top, x, y) + lift + wave * (1 + math.sin(math.pi * (1.7 * a + 0.3)))
             + twist * (ly / rmax) * math.sin(math.pi * a))
        t = thick * (1 - round_edge * q ** 4)
        return (x, y, z, t, (0.5 + lx / (2 * rmax), 0.5 + ly / (2 * rmax)))

    grid = [[point(2 * math.pi * j / segments, i / rings) for i in range(rings + 1)] for j in range(segments)]
    tops = [[bm.verts.new((x, y, z + t)) for x, y, z, t, _ in spoke] for spoke in grid]
    bots = [[bm.verts.new((x, y, z)) for x, y, z, _, _ in spoke] for spoke in grid]

    def put(f, ids):
        for lp, (j, i) in zip(f.loops, ids):
            pu, pv = grid[j][i][4]
            lp[uv].uv = (u0 + (u1 - u0) * pu, v0 + (v1 - v0) * pv)

    for j in range(segments):
        j1 = (j + 1) % segments
        for layer, flip in ((tops, False), (bots, True)):
            ids = [(j, 0), (j, 1), (j1, 1)]
            put(bm.faces.new([layer[a][b] for a, b in (ids[::-1] if flip else ids)]), ids[::-1] if flip else ids)
            for i in range(1, rings):
                ids = [(j, i), (j, i + 1), (j1, i + 1), (j1, i)]
                put(bm.faces.new([layer[a][b] for a, b in (ids[::-1] if flip else ids)]), ids[::-1] if flip else ids)
        ids = [(j, rings), (j1, rings), (j1, rings), (j, rings)]
        put(bm.faces.new((bots[j][rings], bots[j1][rings], tops[j1][rings], tops[j][rings])), ids)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return cup.shade(kit._object(name, bm))


def shreds(name, spots, length, radius, rect, seed, bend=0.3, vary=0.3, sides=5, taper=0.25):
    """Julienned shreds (carrot, pepper, onion, mushroom, beef, egg ribbon): thin round sticks, each gently curved and
    tapered, at spots (x, y, z, yaw, pitch); each piece's length and thickness vary by up to `vary` either way, its
    curve by up to `bend` of its length. Built as pl.strands (one patch, u along the shred)."""
    import random
    rnd = random.Random(seed)
    paths = []
    for x, y, z, yaw, pitch in spots:
        ln = length * (1 + rnd.uniform(-vary, vary))
        arc = ln * bend * rnd.uniform(-1.0, 1.0)
        c, s = math.cos(yaw), math.sin(yaw)
        cp = math.cos(pitch)
        path = []
        for i in range(SHRED_POINTS):
            t = i / (SHRED_POINTS - 1) - 0.5
            along, side = t * ln, arc * (1 - 4 * t * t)
            path.append((x + along * c * cp - side * s, y + along * s * cp + side * c, z - along * math.sin(pitch)))
        paths.append(path)
    r = radius * (1 + rnd.uniform(-vary, vary) * 0.5)
    return pl.strands(name, paths, r, rect, sides=sides, taper=taper, smooth=1)


SHRED_POINTS = 3  # a shred's path points (one rounding pass doubles them)


def rings(name, spots, outer, inner, thick, rect, seed, segments=10, ragged=0.15):
    """Sliced rings (scallion): an annulus of radius outer, hole inner, `thick` thick at each spot (x, y, z, yaw,
    tilt), its edge a little ragged (each rim point moved by up to `ragged` of its radius), lying tipped by tilt. UVs:
    round the ring along u, from its inner edge (v low) to its outer skin (v high) on rect, top and bottom alike."""
    import random
    import mathutils
    rnd = random.Random(seed)
    u0, v0, u1, v1 = pl._inset(rect)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    for x, y, z, yaw, tilt in spots:
        m = (mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(yaw, 4, "Z")
             @ mathutils.Matrix.Rotation(tilt, 4, "X"))
        squash = rnd.uniform(0.8, 1.0)  # a sliced ring is rarely round
        ro = [outer * (1 + rnd.uniform(-ragged, ragged)) for _ in range(segments)]
        ri = [inner * (1 + rnd.uniform(-ragged, ragged)) for _ in range(segments)]
        loops = []
        for rr, h in ((ro, -1), (ri, -1), (ri, 1), (ro, 1)):
            loops.append([bm.verts.new(m @ mathutils.Vector((rr[k] * math.cos(2 * math.pi * k / segments),
                                                              rr[k] * math.sin(2 * math.pi * k / segments) * squash,
                                                              h * thick / 2))) for k in range(segments)])
        vs = (1.0, 0.0, 0.0, 1.0)  # the outer skin high in v, the inner edge low (uv_split_material: below, above)
        for a in range(4):
            b = (a + 1) % 4
            for k in range(segments):
                k1 = (k + 1) % segments
                f = bm.faces.new((loops[a][k], loops[a][k1], loops[b][k1], loops[b][k]))
                for lp, (ll, kk) in zip(f.loops, ((a, k), (a, k + 1), (b, k + 1), (b, k))):
                    lp[uv].uv = (u0 + (u1 - u0) * kk / segments, v0 + (v1 - v0) * (0.1 + 0.8 * vs[ll]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


SCALLION_RING = (0.4, 0.25, 0.08)  # cm: a sliced scallion ring's outer radius, its hole's radius, its thickness
SCALLION_ROUGH = 0.65  # fresh scallion: matte


def scallion_material(ctx, name, rect):
    """Sliced scallion's material for rings on rect: Kit's Scallion skin outside, its pale core inside."""
    mat = pl.food_material(name, ctx.finishes["Food.Models.Finish.Scallion"], SCALLION_ROUGH)
    uv_split_material(mat, (rect[1], rect[3]), ctx.finishes["Food.Models.Finish.ScallionCore"],
                      ctx.finishes["Food.Models.Finish.Scallion"])
    cup.mottle(mat, 1.0, 120.0, 0.06)
    return mat


def scallion(ctx, name, heap, top, n, seed, rect, lift=0.0, reach=0.85, flat=None):
    """n thin, slightly ragged scallion rings lying on a heap (or flat on the well, flat=(x, y, r)), on rect."""
    outer, inner, thick = (pl.cm(ctx, v) for v in SCALLION_RING)
    spots = ring_spots(heap, top, n, thick, seed, reach=reach, lift=lift, flat=flat)
    return rings(name, spots, outer, inner, thick, rect, seed)


def ring_spots(heap, top, n, thick, seed, reach=0.85, lift=0.0, flat=None):
    """Spots (x, y, z, yaw, tilt) for n rings lying on a heap's surface (or flat on the well around flat=(x, y, r)),
    a little tipped."""
    import random
    rnd = random.Random(seed)
    if flat:
        fx, fy, fr = flat
        pts = []
        for _ in range(n):
            a, d = rnd.uniform(0, 2 * math.pi), fr * math.sqrt(rnd.random())
            pts.append((fx + d * math.cos(a), fy + d * math.sin(a), top))
    else:
        pts = [(p.x, p.y, p.z) for p, _ in heap.surface_points(top, n, seed, reach=reach)]
    return [(x, y, z + thick / 2 + lift, rnd.uniform(0, 2 * math.pi), rnd.uniform(-0.35, 0.35)) for x, y, z in pts]


def turned(name, profile, rect, segments=24):
    """A small turned piece (an egg half, a yolk) from a profile [(r, h)], its surface UVs put in rect."""
    obj = kit.lathe(name, profile, segments)
    cup.shade(obj)
    return pl.fit_uv(obj, rect, keep_aspect=False)


def place(obj, x, y, z, yaw=0.0, tilt=(0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    """Moves a piece built at the origin: scaled, tilted about x then y, turned by yaw, then to (x, y, z)."""
    import mathutils
    m = (mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(yaw, 4, "Z")
         @ mathutils.Matrix.Rotation(tilt[1], 4, "Y") @ mathutils.Matrix.Rotation(tilt[0], 4, "X")
         @ mathutils.Matrix.Diagonal((*scale, 1.0)))
    obj.data.transform(m)
    return obj


def sticks(name, spots, size, rect, bevel=0.3, segments=1, jitter=0.0, seed=0, vary=0.0, sharp=None):
    """Julienned sticks (cucumber, carrot, scallion) or cut pieces: a bevelled box of `size` at each spot (x, y, z, yaw,
    pitch), every stick on the patch rect. segments: the bevel's rounds (1, a chamfer; more, a softened edge). jitter:
    each corner moved by up to this share of the box along each axis, so no two pieces are the same cut. vary: each
    piece's length and thickness scaled by up to this share either way (a cook's knife, not a machine). sharp: edges
    turning more than this many degrees stay crisp (a julienne's flat cut faces); None shades everything smooth (a
    rounded piece)."""
    import random
    import mathutils
    rnd = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    u0, v0, u1, v1 = pl._inset(rect)
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    corners = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    for x, y, z, yaw, pitch in spots:
        m = (mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(yaw, 4, "Z")
             @ mathutils.Matrix.Rotation(pitch, 4, "Y")
             @ mathutils.Matrix.Diagonal((1 + rnd.uniform(-vary, vary), 1.0, 1 + rnd.uniform(-vary, vary), 1.0)))
        vs = [bm.verts.new(m @ mathutils.Vector((a * hx * (1 + rnd.uniform(-jitter, jitter)),
                                                 b * hy * (1 + rnd.uniform(-jitter, jitter)),
                                                 c * hz * (1 + rnd.uniform(-jitter, jitter)))))
              for a, b, c in corners]
        for fi, f in enumerate(faces):
            face = bm.faces.new([vs[k] for k in f])
            for lp, k in zip(face.loops, f):
                a, b, c = corners[k]
                along = (a + 1) / 2
                across = ((b + 1) / 2 if fi in (0, 1) else (c + 1) / 2) * 0.5 + (0.5 if fi in (1, 4) else 0.0)
                lp[uv].uv = (u0 + (u1 - u0) * along, v0 + (v1 - v0) * across)
    obj = kit._object(name, bm)
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = min(size[1], size[2]) * bevel
    mod.segments = segments
    from lib import geometry
    geometry.apply_modifiers(obj)
    if sharp is not None:
        return cup.shade(obj, sharp)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


MENISCUS_SHARP = 6  # how close to the edge a meniscus rises (the power of the share of the radius)


def broth(name, well, level, rect, edge_drop=0.008, rings=8, segments=64, meniscus=0.0, uv_r=None):
    """A pool of liquid filling the plate to `level` (a broth, a sauce): flat on top, rising `meniscus` studs where it
    meets the plate (its outer rings), its edge just past where the plate's inside meets that level and tucked down
    under it, so it meets the plate with no seam. UVs planar into rect: fitted to the pool, or, given uv_r, the disc
    of radius uv_r about the plate's centre filling rect, so pools at different levels share texels place for place
    (one material bakes the same into every stage's pool)."""
    import mathutils
    r = kit.radius_at(well["inner"], level + meniscus) + edge_drop * 0.5  # the raised edge meets the plate
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    c = bm.verts.new((0.0, 0.0, level))
    grid = []
    for j in range(segments):
        th = 2 * math.pi * j / segments
        row = [bm.verts.new((r * (i / rings) * math.cos(th), r * (i / rings) * math.sin(th),
                             level + meniscus * (i / rings) ** MENISCUS_SHARP))
               for i in range(1, rings + 1)]
        row.append(bm.verts.new((r * math.cos(th), r * math.sin(th), level - edge_drop)))
        grid.append(row)
    for j in range(segments):
        j1 = (j + 1) % segments
        bm.faces.new((c, grid[j][0], grid[j1][0]))
        for i in range(rings):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j1][i + 1], grid[j1][i]))
    for f in bm.faces:
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x, lp.vert.co.y)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.dot(mathutils.Vector((0, 0, 1))) < 0:
            f.normal_flip()
    if uv_r:
        u0, v0, u1, v1 = pl._inset(rect)
        for f in bm.faces:
            for lp in f.loops:
                lp[uv].uv = ((u0 + u1) / 2 + lp.vert.co.x / uv_r * (u1 - u0) / 2,
                             (v0 + v1) / 2 + lp.vert.co.y / uv_r * (v1 - v0) / 2)
    obj = kit._object(name, bm)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj if uv_r else pl.fit_uv(obj, rect)


def xy_length(mat, cx=0.0, cy=0.0):
    """The horizontal distance from (cx, cy) in object coordinates, as a socket; and the 2D vector socket."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    comb = nodes.new("ShaderNodeCombineXYZ")
    links.new(cup.math_op(mat, "SUBTRACT", sep.outputs["X"], cx, clamp=False), comb.inputs["X"])
    links.new(cup.math_op(mat, "SUBTRACT", sep.outputs["Y"], cy, clamp=False), comb.inputs["Y"])
    ln = nodes.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    links.new(comb.outputs["Vector"], ln.inputs[0])
    return ln.outputs["Value"], comb.outputs["Vector"]


def _strand_waves(mat, r, coil):
    """A strands height (0 in the gaps, 1 on a strand): rings round the nest's axis when coil, else a tangle."""
    if not coil:
        return _tangle(mat, r)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    _, vec = xy_length(mat)
    wave = nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "SPHERICAL"
    wave.inputs["Scale"].default_value = STRAND_WAVE / (2 * r)
    wave.inputs["Distortion"].default_value = COIL_WANDER
    wave.inputs["Detail"].default_value = 1.0
    wave.inputs["Detail Scale"].default_value = 1.0
    links.new(vec, wave.inputs["Vector"])
    return cup.remap(mat, wave.outputs["Fac"], 0.15, 0.6, 0.0, 1.0, smooth=True)


def _tangle(mat, r):
    """Tangled strands' height: TANGLE_DIRS fields of gently wavy bands, each turned its own way, blended by a slow
    noise into patches TANGLE_PATCH strand widths across, so the strands run every way with no repeating weave."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    sel = cup.remap(mat, cup.noise(mat, 1.0, 1.0 / (TANGLE_PATCH * 2 * r), detail=2.0), 0.3, 0.7, 0.0, 1.0)
    tc = nodes.new("ShaderNodeTexCoord")
    total = None
    for k in range(TANGLE_DIRS):
        turn = nodes.new("ShaderNodeMapping")
        turn.inputs["Rotation"].default_value = (0.0, 0.0, math.pi * (k + 0.37 * (k % 2)) / TANGLE_DIRS)
        turn.inputs["Location"].default_value = (0.13 * k, 0.29 * k, 0.0)
        links.new(tc.outputs["Object"], turn.inputs["Vector"])
        wave = nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "X"
        wave.inputs["Scale"].default_value = STRAND_WAVE / (2 * r)
        wave.inputs["Distortion"].default_value = TANGLE_WANDER
        wave.inputs["Detail"].default_value = 1.0
        wave.inputs["Detail Scale"].default_value = 0.5
        links.new(turn.outputs["Vector"], wave.inputs["Vector"])
        field = cup.remap(mat, wave.outputs["Fac"], 0.15, 0.6, 0.0, 1.0, smooth=True)
        lo, hi = k / TANGLE_DIRS, (k + 1) / TANGLE_DIRS
        w = cup.math_op(mat, "MULTIPLY", cup.remap(mat, sel, lo - TANGLE_BLEND, lo + TANGLE_BLEND, 0.0, 1.0,
                                                   smooth=True),
                        cup.remap(mat, sel, hi + TANGLE_BLEND, hi - TANGLE_BLEND, 0.0, 1.0, smooth=True))
        part = cup.math_op(mat, "MULTIPLY", field, w)
        total = part if total is None else cup.math_op(mat, "ADD", total, part)
    return total


MASS_LAYERS = 7  # a packed noodle mass's strand layers, each running its own way
MASS_WANDER = 3.0  # how far its strands curve (the wave's distortion)
MASS_PATCH = 10.0  # strand widths across a layer's patches (where it lies on top)
MASS_STRAND = (0.2, 0.55)  # the wave's band read as one strand: from its edge to its crown


def noodle_mass(mat, r, gap, relief, rough):
    """A packed mass of noodles of radius r painted into mat: MASS_LAYERS layers of curving strands, each turned its
    own way and lying on top in its own patches, overlapping (the highest wins), so strands cross every way with no
    uniform area and no repeating weave; the gaps between them `gap` darker (value), `relief` (a share of r) deep, and
    rougher by rough = (strands, gaps). Returns the strands' height socket (0 in a gap, 1 on a crown)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    total = None
    for k in range(MASS_LAYERS):
        turn = nodes.new("ShaderNodeMapping")
        turn.inputs["Rotation"].default_value = (0.0, 0.0, math.pi * ((k * 0.618) % 1.0))
        turn.inputs["Location"].default_value = (0.37 * k, 0.21 * k, 0.0)
        links.new(tc.outputs["Object"], turn.inputs["Vector"])
        wave = nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "X"
        wave.inputs["Scale"].default_value = STRAND_WAVE / (2 * r)
        wave.inputs["Distortion"].default_value = MASS_WANDER
        wave.inputs["Detail"].default_value = 2.0
        wave.inputs["Detail Scale"].default_value = 1.0
        links.new(turn.outputs["Vector"], wave.inputs["Vector"])
        field = cup.remap(mat, wave.outputs["Fac"], MASS_STRAND[0], MASS_STRAND[1], 0.0, 1.0, smooth=True)
        mask = cup.remap(mat, cup.noise(mat, 1.0, (1 + 0.17 * k) / (MASS_PATCH * 2 * r), detail=1.0,
                                        stretch=(1.0, 1.0 + 0.1 * k, 1.0)), 0.47, 0.53, 0.0, 1.0, smooth=True)
        part = cup.math_op(mat, "MULTIPLY", field, mask)
        total = part if total is None else cup.math_op(mat, "MAXIMUM", total, part)
    gaps = cup.math_op(mat, "SUBTRACT", 1.0, total)
    cup.shift(mat, gaps, value=gap)
    cup.roughness(mat, gaps, rough[0], rough[1])
    cup.bump(mat, total, 1.0, r * relief, 1.0)
    return total


def noodle_materials(name, look, roughness, r, coil=True, flecks=0.0, gap=None, relief=STRAND_RELIEF):
    """(body, strand) materials for noodles of a look and radius r: the body shows packed strands (coiled round the
    nest's axis when coil, else tangled), the gaps between them darker by `gap` (default STRAND_GAP) and `relief` (a
    share of a strand's radius) deep; flecks > 0 adds dark specks (buckwheat)."""
    body = pl.food_material(name + "Body", look, roughness)
    strand = _strand_waves(body, r, coil)
    cup.shift(body, cup.math_op(body, "SUBTRACT", 1.0, strand), value=STRAND_GAP if gap is None else gap)
    if flecks:
        cup.speckle(body, 1.0, 1.0 / (r * 0.8), 0.05, -flecks)
    cup.bump(body, strand, 1.0, r * relief, 1.0)
    cup.roughness(body, cup.math_op(body, "SUBTRACT", 1.0, strand), roughness, roughness + 0.2)
    s = pl.food_material(name + "Strand", look, roughness * 0.9)
    if flecks:
        cup.speckle(s, 1.0, 1.0 / (r * 0.8), 0.05, -flecks)
    cup.mottle(s, 1.0, 30.0, 0.05)
    return body, s


STRAND_WAVE = 0.32  # Blender's wave texture: about this many studs per band at Scale 1, so Scale = this / band width


STRAND_GAP = -0.25  # the value of the gaps between packed strands
COIL_WANDER = 1.5  # a coiled nest's rings: how far they wander (the wave's distortion; more reads as zig-zags)
TANGLE_DIRS = 5  # a tangle's strand directions
TANGLE_PATCH = 8.0  # strand widths across a patch of strands running one way
TANGLE_BLEND = 0.06  # the selector's overlap between neighbouring directions (soft hand-overs)
TANGLE_WANDER = 1.2  # how far a tangled strand wanders off straight (the wave's distortion)


def coil_paths(heap, top, n, r, seed, turns=(1.0, 1.6), rise=0.85, points=44, floor=None):
    """n noodle strands wound round a nest: each starts near the foot at its own angle and spirals in and up over the
    heap's surface (lying on it), like a twisted skein. floor: a height no point goes below (a broth's surface: a strand
    cut by the liquid's plane would show its section there)."""
    import random
    rnd = random.Random(seed)
    rmax = max(heap.radius(2 * math.pi * k / 16) for k in range(16))
    out = []
    for k in range(n):
        p0 = 2 * math.pi * k / n + rnd.uniform(-0.3, 0.3)
        tn = rnd.uniform(*turns) * (1 if k % 5 else -1)
        start = rnd.uniform(0.8, 0.98)
        stop = rnd.uniform(0.05, 0.4)
        wob = rnd.uniform(0, 6.0)
        path = []
        for i in range(points):
            t = i / (points - 1)
            rho = rmax * (start - (start - stop) * t ** rise) * (1 + 0.05 * math.sin(9 * t + wob))
            ph = p0 + tn * 2 * math.pi * t
            x, y = heap.cx + rho * math.cos(ph), heap.cy + rho * math.sin(ph)
            z = top + heap.h(x, y) + r * 0.55
            path.append((x, y, z if floor is None else max(z, floor)))
        out.append(path)
    return out


def loose_paths(cx, cy, n, r0, r1, z, r, seed, points=30, dip=1.0, tangle=0.6):
    """n loose strands lying around (cx, cy) between radii r0 and r1 at height z (in a broth, on the plate), meandering,
    each dipping by `dip` strand radii in and out of the surface."""
    import random
    rnd = random.Random(seed)
    out = []
    for k in range(n):
        ph = rnd.uniform(0, 2 * math.pi)
        rho = rnd.uniform(r0, r1)
        span = rnd.uniform(0.5, 1.4)
        bend = rnd.uniform(-tangle, tangle)
        path = []
        for i in range(points):
            t = i / (points - 1)
            a = ph + span * t
            rr = rho + (r1 - r0) * 0.5 * math.sin(3 * t + bend * 4) * tangle
            path.append((cx + rr * math.cos(a), cy + rr * math.sin(a),
                         z + r * dip * math.sin(t * 7 + k)))
        out.append(path)
    return out


def uv_split_material(mat, rect_v, below, above):
    """Paints mat's base colour by where a face sits in its patch: the lower half of the patch's v takes `below`, the
    upper half `above` (looks): a julienned stick's flesh and skin."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["UV"], sep.inputs["Vector"])
    mid = (rect_v[0] + rect_v[1]) / 2
    fac = cup.remap(mat, sep.outputs["Y"], mid - 0.004, mid + 0.004, 0.0, 1.0)
    mx = nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs["A"].default_value = materials.linear_rgba(below["rgb"])
    mx.inputs["B"].default_value = materials.linear_rgba(above["rgb"])
    links.new(fac, mx.inputs["Factor"])
    links.new(mx.outputs["Result"], materials.principled(mat).inputs["Base Color"])
    return mat


def tangle_paths(heap, top, n, r, seed, length, points=36, reach=0.9, wander=2.2):
    """n noodle strands tangled over a heap: each a meandering walk `length` studs long from a random point on the
    heap (within `reach` of its outline), lying on its surface."""
    import random
    rnd = random.Random(seed)
    rmax = min(heap.radius(2 * math.pi * k / 16) for k in range(16)) * reach
    out = []
    for _ in range(n):
        a, d = rnd.uniform(0, 2 * math.pi), rmax * math.sqrt(rnd.random())
        x, y = heap.cx + d * math.cos(a), heap.cy + d * math.sin(a)
        head = rnd.uniform(0, 2 * math.pi)
        turn = rnd.uniform(-wander, wander)
        step = length / (points - 1)
        path = []
        for i in range(points):
            path.append((x, y, top + heap.h(x, y) + r * 0.6))
            head += (turn + rnd.uniform(-1.0, 1.0) * wander) * step / max(length, 1e-6) * 2.5
            nx, ny = x + step * math.cos(head), y + step * math.sin(head)
            if math.hypot(nx - heap.cx, ny - heap.cy) > rmax:
                head += math.pi * 0.6  # turn back in at the heap's edge
                nx, ny = x + step * math.cos(head), y + step * math.sin(head)
            x, y = nx, ny
        out.append(path)
    return out


STICK_TIP = 0.6  # radians: the most a stick tips to follow a slope (a scoop's wall would stand it on end)


def surface_sticks(heap, top, n, size, seed, reach=0.85, lift=0.0):
    """Spots (x, y, z, yaw, pitch) for n sticks of `size` lying on a heap's surface at random headings, tipped to its
    slope, `lift` studs above it."""
    import random
    rnd = random.Random(seed)
    out = []
    for pos, nrm in heap.surface_points(top, n, seed, reach=reach):
        yaw = rnd.uniform(0, 2 * math.pi)
        slope = -(nrm.x * math.cos(yaw) + nrm.y * math.sin(yaw)) / max(nrm.z, 0.2)
        pitch = max(-STICK_TIP, min(STICK_TIP, -math.atan(slope)))
        out.append((pos.x, pos.y, pos.z + size[2] / 2 + lift, yaw, pitch))
    return out


def flat_sticks(cx, cy, n, spread, size, z, seed):
    """Spots for n sticks lying flat on the well around (cx, cy) within `spread` studs (leftovers)."""
    import random
    rnd = random.Random(seed)
    out = []
    for _ in range(n):
        a, d = rnd.uniform(0, 2 * math.pi), spread * math.sqrt(rnd.random())
        out.append((cx + d * math.cos(a), cy + d * math.sin(a), z + size[2] / 2, rnd.uniform(0, 2 * math.pi), 0.0))
    return out


def leaf_outline(length, width):
    """A leaf's outline radius(theta) for drape(disc=...): pointed at both ends of its length."""
    def radius(th):
        c, s = abs(math.cos(th)), abs(math.sin(th))
        return 1.0 / max(math.hypot(c / (length / 2), s / (width / 2 * (0.4 + 0.6 * s))), 1e-6)
    return radius


def torn_outline(length, width, seed, tear=0.18):
    """A torn scrap's outline radius(theta) for drape(disc=...): a rectangle length x width with its edges torn by up
    to `tear` of its size (a sheet of laver, a kimchi leaf scrap)."""
    import random
    rnd = random.Random(seed)
    waves = [(k, rnd.uniform(0, 2 * math.pi), rnd.uniform(0.3, 1.0) / k) for k in (3, 5, 7, 11)]
    norm = sum(a for _, _, a in waves)

    def radius(th):
        c, s = abs(math.cos(th)), abs(math.sin(th))
        box = 1.0 / max(c / (length / 2), s / (width / 2), 1e-6)
        return box * (1 - tear * (0.5 + 0.5 * sum(a * math.sin(k * th + p) for k, p, a in waves) / norm))
    return radius


def noodle_bundle(name, box, r, n, seed, rect, twist=1.6, points=30, sides=4, taper=0.0):
    """A twist of n noodle strands lifted in a bite: a bundle along x, `box` (length, width, height), arching up in the
    middle, the strands winding round its axis (each `sides` round, tapered as pl.strands); resting on z = 0."""
    import random
    rnd = random.Random(seed)
    length, width, height = box
    rad = max(min(width, height) / 2 - r, r)
    paths = []
    for k in range(n):
        ph = 2 * math.pi * k / n + rnd.uniform(-0.3, 0.3)
        rr = rad * rnd.uniform(0.3, 1.0)
        path = []
        for i in range(points):
            t = i / (points - 1)
            x = (t - 0.5) * length * rnd.uniform(0.9, 1.0)
            arch = (height / 2 - r) * math.sin(math.pi * t) * 0.6
            a = ph + twist * 2 * math.pi * t
            path.append((x, rr * math.cos(a) + width * 0.08 * math.sin(3 * t + k),
                         r + rad * 0.9 + arch * 0.5 + rr * math.sin(a) * 0.8))
        paths.append(path)
    obj = pl.strands(name, paths, r, rect, sides=sides, taper=taper)
    lo = min(v.co.z for v in obj.data.vertices)
    for v in obj.data.vertices:
        v.co.z -= lo
    return obj


def rice_clump(name, box, mats, size, seed, rect, grain_rect, n=26):
    """A spoonful of rice: a lumpy clump `box` (length, width, height), its grains over it; resting on z = 0."""
    r = min(box[0], box[1]) / 2
    heap = pl.Heap(0.0, 0.0, pl.outline(r, 0.15, seed), pl.dome(0.0, 0.0, r, 1.0, 0.5, 0.2, seed))
    heap.fit_height(box[2] - size[2])
    parts = rice_heap(name, heap, 0.0, rect, grain_rect, mats, n, seed, size, grid=(8, 24))
    obj = pl.join_stage(name, parts)
    lo = min(v.co.z for v in obj.data.vertices)
    for v in obj.data.vertices:
        v.co.z -= lo
    return obj
