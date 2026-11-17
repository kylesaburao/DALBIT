"""Shared forms for the table's items, so each family reuses one bowl, plate, pot, glass and bottle instead of growing a
copy. Blender axes (z up), studs, origin at the foot centre (the item frame's origin: Roblox y is Blender z). Sizes come
from the caller (read them from the dump's pieces), never typed here.

Turned forms are lathes of a profile [(radius, height), ...] with surface UVs (u round the axis, v along the profile,
the same texel size both ways), so a form built twice from the same numbers is the same mesh with the same UVs: a
vessel shared across items or stages hashes equal (docs/builders/mb3.md "Library rules learned").

    lathe(name, profile, segments)                 any turned form; a point at radius 0 closes the form at the axis
    bowl(name, r, h, wall, foot_r, foot_h)         -> (obj, inner): a footed bowl; inner is its inside profile
    plate(name, r, h, well_r, well_h, foot_r, foot_h)  -> (obj, top): a footed plate; top its well's height
    pot(name, r, h, wall, foot_r, foot_h, lip)     -> (obj, inner): a straight-walled pot with a rolled lip
    glass(name, r_foot, r_top, h, wall, base)      -> (obj, inner): a tumbler or shot glass with a thick base
    bottle(name, r, h, shoulder_h, neck_r, neck_h, wall)  -> (obj, inner)
    radius_at(inner, y), floor_top(inner)         a vessel's inside radius at a height, its inside floor's height
    fill(name, inner, level, gap)                  the contents of a turned vessel up to `level`, flat-topped
    atlas_grid(objs)                               quick final atlas UVs, one grid cell per object (ATLAS_UV "item")
    mound(name, r, h, seed, bumps, segments)       a lumpy dome of food (a banchan heap, rice) at the origin
    scatter(seed, n, r, gap)                       n points in a disc at least `gap` apart (deterministic)
    piece(name, size, bevel)                       a bevelled box (a cube of radish, a tofu block)
    rng(ctx, *keys)                                a Random seeded by the item id and keys, so stages agree
"""
import math
import random

import bmesh
import bpy
import mathutils
from mathutils import noise

from lib import bake, geometry

SEGMENTS = 64  # round forms' segment count
POLE = 1e-6  # a profile radius at or below this is on the axis
UV_NAME = "UVMap"
SCATTER_TRIES = 60  # attempts per point before scatter gives up on the gap
LIP_ROUND = 0.5  # a rolled lip's radius as a share of the wall


def _object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def lathe(name, profile, segments=SEGMENTS):
    """Spins a profile [(r, h), ...] round Blender Z with surface UVs. Consecutive points form the surface; a point at
    r 0 is one vertex on the axis (a closed bottom or top)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(UV_NAME)
    rmax = max(r for r, _ in profile)
    circ = 2 * math.pi * max(rmax, POLE)
    acc = [0.0]
    for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
        acc.append(acc[-1] + math.hypot(r1 - r0, h1 - h0))
    rings = []
    for r, h in profile:
        if r <= POLE:
            rings.append([bm.verts.new((0.0, 0.0, h))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * j / segments),
                                        r * math.sin(2 * math.pi * j / segments), h)) for j in range(segments)])
    for i in range(len(profile) - 1):
        a, b = rings[i], rings[i + 1]
        va, vb = acc[i] / circ, acc[i + 1] / circ
        for j in range(segments):
            j1 = (j + 1) % segments
            u0, u1 = j / segments, (j + 1) / segments
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                verts, uvs = (a[0], b[j1], b[j]), [((u0 + u1) / 2, va), (u1, vb), (u0, vb)]
            elif len(b) == 1:
                verts, uvs = (a[j], a[j1], b[0]), [(u0, va), (u1, va), ((u0 + u1) / 2, vb)]
            else:
                verts, uvs = (a[j], a[j1], b[j1], b[j]), [(u0, va), (u1, va), (u1, vb), (u0, vb)]
            try:
                f = bm.faces.new(verts)
            except ValueError:
                continue  # a repeated ring (a profile point twice)
            for loop, (u, v) in zip(f.loops, uvs):
                loop[uv].uv = (u, v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(name, bm)


def _inner(profile_inside):
    """An inside profile as climbing from the floor centre: [(r, h), ...] ascending."""
    return sorted(profile_inside, key=lambda p: (p[1], p[0]))


def bowl(name, r, h, wall, foot_r, foot_h, segments=SEGMENTS):
    """A footed bowl: a ring foot, a belly curving up to a rounded lip of radius r at height h. Returns (obj, inner),
    inner the inside profile from the floor centre to the lip."""
    floor = foot_h + wall
    lip = wall * LIP_ROUND
    outside = [(0.0, 0.0), (foot_r * 0.8, 0.0), (foot_r, 0.0), (foot_r, foot_h), (r * 0.72, foot_h + (h - foot_h) * 0.2),
               (r * 0.92, foot_h + (h - foot_h) * 0.55), (r, h - lip)]
    rim = [(r - lip * (1 - math.cos(a)), h - lip + lip * math.sin(a)) for a in (math.pi / 4, math.pi / 2)]
    inside = [(r - wall, h - lip), (r * 0.92 - wall, foot_h + (h - foot_h) * 0.55),
              (r * 0.72 - wall, floor + (h - floor) * 0.12), (r * 0.4, floor), (0.0, floor)]
    obj = lathe(name, outside + rim + inside, segments)
    return obj, _inner(inside)


def plate(name, r, h, well_r, well_h, foot_r, foot_h, segments=SEGMENTS):
    """A footed plate: the well's floor at well_h out to well_r, a rim rising to radius r at height h. Returns
    (obj, well_h)."""
    lip = (h - well_h) * LIP_ROUND
    prof = [(0.0, 0.0), (foot_r, 0.0), (foot_r, foot_h), (r * 0.9, foot_h + (h - foot_h) * 0.4), (r, h - lip),
            (r - lip, h), (well_r + (r - well_r) * 0.3, h - lip * 0.5), (well_r, well_h), (0.0, well_h)]
    return lathe(name, prof, segments), well_h


def pot(name, r, h, wall, foot_r, foot_h, lip, segments=SEGMENTS):
    """A straight-walled pot (a dolsot or ttukbaegi) with a rolled lip of radius `lip`. Returns (obj, inner)."""
    floor = foot_h + wall
    outside = [(0.0, 0.0), (foot_r, 0.0), (foot_r, foot_h), (r, foot_h + wall), (r, h - lip)]
    rim = [(r - lip + lip * math.cos(a), h - lip + lip * math.sin(a)) for a in (math.pi / 4, math.pi / 2)]
    inside = [(r - wall, h - lip), (r - wall, floor + wall), (r - 2 * wall, floor), (0.0, floor)]
    return lathe(name, outside + rim + inside, segments), _inner(inside)


def glass(name, r_foot, r_top, h, wall, base, segments=SEGMENTS):
    """A tumbler or shot glass: a thick base `base` high, walls flaring from r_foot to r_top. Returns (obj, inner)."""
    def at(y):
        return r_foot + (r_top - r_foot) * y / h
    outside = [(0.0, 0.0), (r_foot, 0.0), (at(h), h)]
    inside = [(at(h) - wall, h), (at(base) - wall, base), (0.0, base)]
    return lathe(name, outside + inside, segments), _inner(inside)


def bottle(name, r, h, shoulder_h, neck_r, neck_h, wall, segments=SEGMENTS):
    """A bottle: a body of radius r to shoulder_h, a shoulder to the neck, the neck neck_h long ending at h. Returns
    (obj, inner)."""
    body_top = shoulder_h
    neck_base = h - neck_h
    outside = [(0.0, 0.0), (r, 0.0), (r, body_top), (neck_r + (r - neck_r) * 0.35, (body_top + neck_base) / 2),
               (neck_r, neck_base), (neck_r, h)]
    inside = [(neck_r - wall, h), (neck_r - wall, neck_base), (r - wall, body_top), (r - wall, wall), (0.0, wall)]
    return lathe(name, outside + inside, segments), _inner(inside)


def radius_at(inner, y):
    """The inside radius of a turned vessel at height y (its inside profile as bowl, pot, glass or bottle return it)."""
    for (r0, h0), (r1, h1) in zip(inner, inner[1:]):
        if h0 <= y <= h1 and h1 > h0:
            return r0 + (r1 - r0) * (y - h0) / (h1 - h0)
    return inner[-1][0] if y > inner[-1][1] else inner[0][0]


def floor_top(inner):
    """The height of a turned vessel's inside floor."""
    return inner[0][1]


def atlas_grid(objs, margin=0.01):
    """Final atlas UVs for ATLAS_UV "item": each object smart-unwrapped into its own cell of a square grid, so no two
    objects share texels (a quick layout; a module that paints by island lays its own)."""
    n = max(1, math.ceil(math.sqrt(len(objs))))
    for i, o in enumerate(objs):
        bake.ensure_uv(o)
        cu, cv = (i % n) / n, (i // n) / n
        for d in o.data.uv_layers.active.data:
            d.uv = (cu + margin + d.uv[0] * (1 / n - 2 * margin), cv + margin + d.uv[1] * (1 / n - 2 * margin))
    return objs


def fill(name, inner, level, gap, rings=6, segments=SEGMENTS):
    """The contents of a turned vessel (a drink, a stew, rice) from its floor up to `level`, following the inside
    profile `gap` in from it, flat on top."""
    floor = inner[0][1] + gap
    walls = [(max(radius_at(inner, y) - gap, POLE * 2), y)
             for y in (floor + (level - floor) * k / rings for k in range(rings + 1))]
    return lathe(name, [(0.0, floor)] + walls + [(0.0, level)], segments)


def mound(name, r, h, seed, bumps=0.25, segments=SEGMENTS):
    """A lumpy dome of food: radius r, height h, its surface pushed in and out by noise (`bumps` a share of h)."""
    rings = max(segments // 4, 4)
    dome = [(r * math.cos(math.pi / 2 * k / rings), h * math.sin(math.pi / 2 * k / rings)) for k in range(1, rings)]
    prof = [(0.0, 0.0), (r, 0.0)] + dome + [(0.0, h)]
    obj = lathe(name, prof, segments)
    off = mathutils.Vector((seed * 7.31, seed * 3.17, seed * 1.93))
    for v in obj.data.vertices:
        if v.co.z <= 0:
            continue
        n = noise.noise(v.co / max(r, 1e-6) * 2.5 + off)
        v.co.z = max(v.co.z * (1 + bumps * n), 0.0)
        s = 1 + bumps * 0.5 * noise.noise(v.co / max(r, 1e-6) * 3.1 + off * 2)
        v.co.x *= s
        v.co.y *= s
    return obj


def scatter(seed, n, r, gap):
    """n points (x, y) in a disc of radius r, at least `gap` apart where possible; the same seed gives the same points."""
    rnd = random.Random(seed)
    pts = []
    for _ in range(n):
        best = None
        for _ in range(SCATTER_TRIES):
            a, d = rnd.uniform(0, 2 * math.pi), r * math.sqrt(rnd.random())
            p = (d * math.cos(a), d * math.sin(a))
            if all(math.hypot(p[0] - q[0], p[1] - q[1]) >= gap for q in pts):
                best = p
                break
            best = best or p
        pts.append(best)
    return pts


def piece(name, size, bevel):
    """A bevelled box (x, y, z) centred on the origin."""
    return geometry.bevelled_box(name, size, bevel)


def rng(ctx, *keys):
    """A Random seeded by the item id and keys (a stage, a part), the same in every run."""
    return random.Random("/".join([ctx.id] + [str(k) for k in keys]))
