"""The spill (FoodDrinks.spill, recipe Spill): a thin puddle where a pour went past full, with a few drops flung beyond
it, one stage, every face looking up (face_up). See-through and reflective: the mesh names the Spill finish, so the
runtime gives it that finish's Transparency, and its roughness is one low value. Its colour map is the finish's colour
warmed a little, palest at the thin edge and amber where the film is deepest, with a bright meniscus rim.

The parts version stacks its Puddle discs one above another (COPLANAR_SET apart) only so they never z-fight; here the
puddle is one flat height field on the table: the outline is the smooth union of the dump's Puddle discs (centre and
radius each), its edge a rounded meniscus Spill.T high, and each Drop a small domed bead at its disc. So the mesh box
is the parts box in plan and the puddle's real thickness in height (fit.txt shows the stack's height as the difference).
"""
import math

import bmesh
import bpy
import mathutils
from mathutils import noise

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from items import _cup_kit as cup
from items._cup_kit import shade
from table import _shade as sh

NAME = "TablePuddle"
SPILL = "Food.Models.Finish.Spill"
CELL = 0.006  # studs, the height field's grid
UNION_SMOOTH = 0.02  # studs, the smooth-union blend between the puddle's discs (a joined outline, no cusps)
WOBBLE = (0.018, 14.0)  # the outline's wander: studs, cycles per stud (a liquid's edge is never a clean arc)
MENISCUS = 2.5  # the meniscus's width over the puddle's thickness: how far in from the edge it reaches full height
DROP_RISE = 0.55  # a drop's dome height over its radius, before the puddle's thickness caps it
DROP_CAP = 1.6  # a drop's height cap over the puddle's thickness
DROP_RINGS = 6
DROP_SEGMENTS = 20
GLOSS = 0.02  # a liquid film's roughness: a wet, mirror-bright skin
RIPPLE_FREQ = 30.0
RIPPLE_DEPTH = 0.002  # studs, the film's ripple: enough to break up the highlights a wet surface shows
TINT_FREQ = 12.0
TINT_SPREAD = 0.06  # the colour's value swing either side of the finish
AMBER = ("Palette.Brass", 0.55)  # the deep middle of a spilled drink warms toward amber by this share
WARM = 0.25  # and the whole film by this share (a spilled drink, not water), the thin edge the palest
RIM = (0.25, 0.85, 0.45)  # the meniscus rim: from this share of the film's height down to this, its value lift
RIM_W = 0.02  # studs, the meniscus's width: the edge rounds over this, a visible bright rim
SWELL = 0.0025  # studs a spill's top swells unevenly (surface tension): the slopes catch a specular highlight
SWELL_FREQ = 8.0  # swells per stud
LIGHT = 1.1  # the clear film reads lighter than the finish's flat colour (it shows the light table under it)
COAT = 1.0  # a clear-coat layer in the renders (the bake carries colour and normal only; Roblox adds its own gloss)
SPECULAR = 1.0  # the renders' specular level: a liquid's sheen


def discs(ctx, name):
    """(x, y, r) in Blender plan axes (Roblox x, -z) of every piece called name."""
    return [(p["cf"]["pos"][0], -p["cf"]["pos"][2], p["size"][1] / 2) for p in ctx.find(name)]


def _smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k / 4


def sdf(blobs, x, y):
    d = None
    for bx, by, r in blobs:
        e = math.hypot(x - bx, y - by) - r
        d = e if d is None else _smin(d, e, UNION_SMOOTH)
    return d + WOBBLE[0] * noise.noise(mathutils.Vector((x * WOBBLE[1], y * WOBBLE[1], 0.5)))


def _height(t, d, meniscus=MENISCUS):
    """The puddle's height at signed distance d (negative inside): a rounded meniscus rising to t over t * meniscus."""
    w = t * meniscus
    s = min(max(-d / w, 0.0), 1.0)
    return t * math.sqrt(1 - (1 - s) ** 2)


def puddle(name, blobs, t, cell=CELL, meniscus=MENISCUS, swell=0.0):
    """A liquid film t thick over the smooth union of blobs [(x, y, r)], on a height-field grid `cell` studs apart,
    its edge rising over t * meniscus, its top swelling gently by up to `swell` studs (SWELL_FREQ)."""
    xs = [b[0] - b[2] for b in blobs] + [b[0] + b[2] for b in blobs]
    ys = [b[1] - b[2] for b in blobs] + [b[1] + b[2] for b in blobs]
    x0, x1, y0, y1 = min(xs) - cell, max(xs) + cell, min(ys) - cell, max(ys) + cell
    nx, ny = int((x1 - x0) / cell) + 1, int((y1 - y0) / cell) + 1
    bm = bmesh.new()
    grid, dist = {}, {}
    for i in range(nx + 1):
        for j in range(ny + 1):
            dist[i, j] = sdf(blobs, x0 + i * cell, y0 + j * cell)
    for i in range(nx):
        for j in range(ny):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            if all(dist[c] > 0 for c in corners):
                continue
            for c in corners:
                if c not in grid:
                    x, y, d = x0 + c[0] * cell, y0 + c[1] * cell, dist[c]
                    if d > 0:  # pull an outside corner onto the outline along the field's slope
                        e = cell * 0.25
                        gx = (sdf(blobs, x + e, y) - sdf(blobs, x - e, y)) / (2 * e)
                        gy = (sdf(blobs, x, y + e) - sdf(blobs, x, y - e)) / (2 * e)
                        g = math.hypot(gx, gy) or 1.0
                        x, y = x - gx / g * d, y - gy / g * d
                    z = _height(t, min(d, 0.0), meniscus)
                    if swell:
                        z += swell * (z / t) * (0.5 + 0.5 * noise.noise(mathutils.Vector((x, y, 2.5)) * SWELL_FREQ))
                    grid[c] = bm.verts.new((x, y, z))
            bm.faces.new([grid[c] for c in corners])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=cell * 0.2)
    face_up(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def face_up(bm):
    """Turns every face of a film lying on a surface to look up. A film is a height field, so up is its front: an
    open sheet's normals recalculated by Blender may all face down, and a MeshPart draws front faces only (a downward
    film renders as a dark slab or not at all)."""
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.z < 0])
    bm.normal_update()


def drop(bm, x, y, r, t):
    """A domed bead of liquid on the table at (x, y)."""
    h = min(r * DROP_RISE, t * DROP_CAP)
    rings = []
    for k in range(DROP_RINGS + 1):
        a = math.pi / 2 * k / DROP_RINGS
        rr, z = r * math.cos(a), h * math.sin(a)
        if k == DROP_RINGS:
            rings.append([bm.verts.new((x, y, h))])
        else:
            rings.append([bm.verts.new((x + rr * math.cos(2 * math.pi * s / DROP_SEGMENTS),
                                        y + rr * math.sin(2 * math.pi * s / DROP_SEGMENTS), z))
                          for s in range(DROP_SEGMENTS)])
    for a, b in zip(rings, rings[1:]):
        for s in range(DROP_SEGMENTS):
            s1 = (s + 1) % DROP_SEGMENTS
            if len(b) == 1:
                bm.faces.new((a[s], a[s1], b[0]))
            else:
                bm.faces.new((a[s], a[s1], b[s1], b[s]))


def liquid(ctx, t):
    """The spilled drink: the finish's colour warmed a little, to amber where the film is deepest, a thin bright rim
    where the meniscus catches the light, glossy, see-through at the finish's Transparency."""
    c = sh.blend(sh.tone(sh.rgb(ctx, SPILL), LIGHT), sh.rgb(ctx, AMBER[0]), WARM)
    mat = sh.new(NAME + "Film", c, GLOSS)
    coat = cup.principled(mat).inputs.get("Coat Weight")
    if coat is not None:
        coat.default_value = COAT
    spec = cup.principled(mat).inputs.get("Specular IOR Level")
    if spec is not None:
        spec.default_value = SPECULAR
    deep = sh.blend(c, sh.rgb(ctx, AMBER[0]), AMBER[1])
    sh.base(mat, sh.mix(mat, cup.height(mat, sh.UNIT, t * RIM[1], t), c, deep))
    cup.shift(mat, cup.height(mat, sh.UNIT, t * RIM[1], t * RIM[0]), value=RIM[2])
    cup.mottle(mat, sh.UNIT, TINT_FREQ, TINT_SPREAD, detail=3.0)
    cup.bump(mat, cup.noise(mat, sh.UNIT, RIPPLE_FREQ, detail=2.0), 1.0, RIPPLE_DEPTH, sh.UNIT)
    sh.see_through(mat, ctx.finishes[SPILL])
    return mat


def build(ctx):
    t = ctx.values["Models"]["Spill"]["T"]
    obj = puddle(NAME, discs(ctx, "Puddle"), t, meniscus=RIM_W / t, swell=SWELL)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for x, y, r in discs(ctx, "Drop"):
        drop(bm, x, y, r, t)
    face_up(bm)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.append(liquid(ctx, t))
    shade(obj)
    return [ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: GLOSS}, finish=SPILL)]
