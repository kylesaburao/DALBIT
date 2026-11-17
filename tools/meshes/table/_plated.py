"""The plated family's shared forms (not an item): the house plate every plated dish and the bare place plate sit on,
and the pile helpers the plated foods build their stages from. Blender axes (z up), studs, origin at the foot centre.

    house_plate(ctx) -> (plate, well)   the house plate, built and tagged (role solid, every stage, own_maps, colour and
                                        normal maps, a uniform roughness swatch); append `plate` to build()'s
                                        list. well: {top, r, rim_r, lip, outer_r, inner}: the well top the food lands
                                        on, the flat well's radius, where the rim starts rising, the lip's height, the
                                        outer radius, and the inside profile [(r, h)] from the centre out to the lip
                                        (for _kit.radius_at).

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
THROW_DEPTH = 0.0006  # their relief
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
    wave = nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "SPHERICAL"
    wave.inputs["Scale"].default_value = 1.0 / THROW_PERIOD
    wave.inputs["Distortion"].default_value = 1.5
    wave.inputs["Detail"].default_value = 1.0
    links.new(comb.outputs["Vector"], wave.inputs["Vector"])
    in_well = cup.remap(mat, ln.outputs["Value"], d["rim_r"], d["well_r"], 0.0, 1.0, smooth=True)
    cup.bump(mat, cup.math_op(mat, "MULTIPLY", wave.outputs["Fac"], in_well), 1.0, THROW_DEPTH, 1.0)
    cup.bump(mat, cup.noise(mat, 1.0, PEEL_FREQ, detail=2.0), 1.0, PEEL_DEPTH, 1.0)
    return mat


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
            own_maps=True)
    well = {"top": d["top"], "r": d["well_r"], "rim_r": d["rim_r"], "lip": d["lip"], "outer_r": d["R"],
            "inner": [(r, h) for r, h in inside]}
    return plate, well
