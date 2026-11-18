"""setting_basket: the ssam basket (SettingModels.basket, recipe Basket), one stage: a round woven rattan basket with
green leaf lettuce and perilla leaves standing round its inside and leaning out over the rim, sliced garlic and green
chillies on its floor. The hand lifts a Leaf from it; nothing in it changes by stage.

Meshes:
- Basket: one turned body on the parts base, slats and rim: a woven wall flaring up to a thick rolled rim, a woven
  floor at the parts base's top (colour and normal maps: the over-under weave).
- Leaves: a leaf on each parts Lettuce and Perilla piece, its foot on the floor, the ring layered three deep so
  neighbours overlap without crossing, and three more lettuce leaves standing steeper inside it so the bunch reads
  full: lettuce obovate with soft scalloped, ruffled edges, cupped a little toward the basket's middle, a pale
  midrib; perilla ovate, flat, with a serrated edge and a net of veins (colour and normal maps; a matte leaf sheen).
- Garnish: the garlic slices on the parts Garlic discs and the chillies on the parts Chilli pieces: each chilli curved,
  tapering to a point, with its calyx and stem (colour).
"""
import math

import mathutils

from items import _chop_kit as C
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _setting as S

NAME = "SsamBasket"
SEG = 64
WEAVE_STAKES = 4  # upright stakes in the weave per parts slat
WEAVE_PITCH = 0.012  # studs: one weaver's height
WEAVE_RELIEF = 0.003  # studs of relief in the normal map
FOOT_EASE = 0.008  # studs: the basket's eased bottom edge
LEAF_T = 0.004  # studs: a leaf's sheet (the parts leaf's 0.012 slab reads as card)
LEAF_GRID = {"Lettuce": (20, 8), "Perilla": (28, 8)}  # a leaf's grid along and across: at least three stations per
# edge scallop or serration along it, so the edge reads as a wave, not a zigzag (9 lettuce and 3 perilla: about
# 9,900 triangles)
LETTUCE_CUP = 0.05  # how far a lettuce leaf's edges curl in, a share of its width: less than the ring's layering
LETTUCE_RUFFLE = (0.005, 4.0)  # its edge's ruffle out of the sheet: studs, waves along the leaf
LETTUCE_SCALLOP = (0.07, 4.0)  # its outline's soft scallops: a share of the half width, waves along the leaf
PERILLA_CUP = 0.03
PERILLA_TEETH = 9  # serrations down each side
LAYER = 0.012  # studs between the ring's three layers of leaves (each leaf in the layer after its neighbour's)
LAYERS = 3  # the ring's leaves cover its round about this many times over, so each layer's leaves don't meet
EDGE_THIN = (0.2, 0.25, 0.08)  # a leaf thins to this share of its sheet at its edges, over this share of its half width
# from the sides and of its length from the foot and the tip, so its rim and seams show no bright edge faces
TIP_ROWS = 1.6  # a leaf's rows crowd toward its tip by this power, so its rounded top keeps a round outline
TIP_CURL = 0.08  # a leaf's tip flops outward by this share of its width, so the ring's rim rolls over softly
INNER = 3  # lettuce leaves standing inside the ring, between the ring's leaves
INNER_LEAN = math.radians(12.0)  # their lean outward, steeper than the ring's
INNER_REACH = 0.9  # their feet's distance from the middle, a share of the ring leaves' they come from: steeper, they
# stay inside the ring above their feet
INNER_WIDTH = 0.6  # their width, a share of the ring leaf's, so the three don't meet across the middle
INNER_TOP = 0.9  # their tips' height over the floor, a share of the ring's: the pile sits inside the ring's rim
# a leaf's soft matte sheen, so a lit face keeps its green and a thinned edge shows no glint: 0.7, an existing shared
# swatch value (SwatchRoughness070), not the parts' SmoothPlastic gloss (judge round 4)
LEAF_ROUGH = 0.7
INNER_SHADE = 0.9  # the value of a leaf's face toward the basket's middle, a share of its outer face's: it lies in shade
EDGE_SHADE = 0.85  # a leaf's value at its very edge, a share of its middle's
PERILLA_TOOTH = 0.05  # a serration's depth, a share of the half width
VEIN_RELIEF = 0.0012  # studs of relief for the ribs and veins
SHEET = "Sheet"  # the leaves' point attribute: (along, across, face), _setting.grid_shell
RIB = (0.012, 0.03)  # the midrib's half width, full then fading out, as shares of the leaf's half width
VEIN_LIGHT = -0.05  # the veins' value over the blade's: a shade darker, so no line is brighter than the blade
VEIN_SAT = 0.95  # their saturation, a share of the blade's: still green
STEM_PALE = (0.0, 0.08)  # lettuce toward its stem: value up (none) and saturation down by these shares
LETTUCE_TONE = (0.85, 1.15)  # the lettuce blade's value and saturation over the parts' pale leaf green: a fresh, deeper
# green, not washed-out mint (hue unchanged); every other multiplier on a leaf's value stays at or under 1
LATERALS = (7, 10)  # lateral veins up a lettuce and a perilla leaf
VEIN_SLANT = 0.4  # a lateral vein runs this far toward the tip per unit out from the midrib (in u per s)
GARLIC_FLAT = 0.75  # a slice's width across, a share of its length (a clove is not round)
CHILLI_BEND = 0.25  # how far a chilli curves off straight, a share of its length
CHILLI_STEM = (0.12, 0.35)  # the stem's length (share of the chilli's) and radius (share of the chilli's)
CHILLI_SECTION = 10
STATION = 0.006

DETAILS = (
    ("weave and rim", (0.3, 0.12, 0.15), 0.2, 30, 20),
    ("leaves", (0.0, 0.22, 0.0), 0.5, 30, 45),
    ("garlic and chilli under the leaves", (-0.03, 0.04, 0.02), 0.24, 0, 88),
)


def basket(ctx):
    base = ctx.piece("BasketBase")
    slats = ctx.find("BasketSlat")
    rims = ctx.find("BasketRim")
    slat_t = slats[0]["size"][0]
    r_slat = math.hypot(slats[0]["cf"]["pos"][0], slats[0]["cf"]["pos"][2])
    rim_h, rim_t = rims[0]["size"][1], rims[0]["size"][0]
    r_rim = math.hypot(rims[0]["cf"]["pos"][0], rims[0]["cf"]["pos"][2])
    wall_top = rims[0]["cf"]["pos"][1] - rim_h / 2
    floor = base["size"][0]
    rb = base["size"][1] / 2
    outside = [(0.0, 0.0), (rb - FOOT_EASE, 0.0), (rb, FOOT_EASE), (r_slat + slat_t / 2, wall_top)]
    inside = [(r_slat - slat_t / 2, wall_top), (rb - slat_t, floor + FOOT_EASE), (rb - slat_t - FOOT_EASE, floor),
              (0.0, floor)]
    roll = _ordered_roll(r_rim, wall_top, rim_h, rim_t)
    obj = S.lathe_y(ctx.mesh_name("Basket"), outside + roll + inside, SEG)
    m, t = S.mat(ctx, base["finish"], ctx.name + "Rattan")
    _weave(t, len(slats) * WEAVE_STAKES, rb - slat_t)
    S.finish(obj, [m])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, base["finish"]))


def _ordered_roll(r, y0, h, t, steps=16):
    """The rolled rim's profile, from its outer foot up over the top and down to its inner foot (the bottom quarter,
    where it sits on the wall, left out)."""
    cy = y0 + h / 2
    a0, a1 = -math.pi / 4, 5 * math.pi / 4
    return [(r + t / 2 * math.cos(a), cy + h / 2 * math.sin(a))
            for a in (a0 + (a1 - a0) * k / steps for k in range(steps + 1))]


def _weave(t, stakes, r_floor):
    """Over-under rattan weave in Roblox-local object coordinates (y up): rows of weavers up the wall and round the
    floor as rings, dipping under every other stake, staggered row to row; the gaps between weavers darker."""
    x, y, z = t.axis("X"), t.axis("Y"), t.axis("Z")
    radius = t.math("SQRT", t.add(t.mul(x, x), t.mul(z, z)))
    u = t.mul(t.math("ARCTAN2", z, x), stakes / (2 * math.pi))
    v = t.mul(t.add(y, t.math("MAXIMUM", t.math("SUBTRACT", r_floor, radius), 0.0)), 1.0 / WEAVE_PITCH)
    strand = t.math("POWER", t.math("ABSOLUTE", t.math("SINE", t.mul(v, math.pi))), 0.5)
    dip = t.math("COSINE", t.mul(t.add(u, t.math("FLOOR", v)), math.pi))
    height = t.mul(strand, t.math("MULTIPLY_ADD", dip, 0.25, 0.75))
    fibre = t.noise(t.coords((90.0, 900.0, 90.0)), 1.0, 3.0, 0.6)
    cloud = t.noise(t.coords(offset=(4.0, 2.0, 7.0)), 8.0, 2.0, 0.5)
    val = t.mul(t.mul(t.remap(height, 0.0, 1.0, 0.5, 1.08), t.remap(fibre, 0.3, 0.7, 0.9, 1.07)),
                t.remap(cloud, 0.3, 0.7, 0.92, 1.05))
    t.colour(val, t.remap(height, 0.0, 1.0, 1.15, 0.95))
    t.bump(height, WEAVE_RELIEF)


def _leaf(ctx, piece, kind, centre_dir):
    """A leaf on its parts piece: the piece's x its thickness, y its length (foot down), z its width."""
    L, W = piece["size"][1], piece["size"][2]
    rnd = kit.rng(ctx, "leaf", piece["cf"]["pos"][0], piece["cf"]["pos"][2])
    phase = rnd.uniform(0, 2 * math.pi)
    lettuce = kind == "Lettuce"

    def half_width(tt):
        if lettuce:
            w = 0.22 + 0.78 * math.sin(math.pi * min(0.12 + tt * 0.7, 0.5)) ** 0.8
            if tt > 0.7:
                w *= math.sqrt(max(1 - ((tt - 0.7) / 0.3) ** 2, 0.0))
            w *= 1 + LETTUCE_SCALLOP[0] * math.sin(2 * math.pi * LETTUCE_SCALLOP[1] * tt + phase)
        else:
            w = math.sin(math.pi * tt ** 0.75) ** 0.9 * (0.15 + 0.85 * min(tt / 0.15, 1.0))
            w *= 1 - PERILLA_TOOTH * ((tt * PERILLA_TEETH) % 1.0)
        return max(w, 0.02) * W / 2

    cup = (LETTUCE_CUP if lettuce else PERILLA_CUP) * W * centre_dir

    def along(uu):
        return 1 - (1 - uu) ** TIP_ROWS

    def point(uu, vv):
        tt = along(uu)
        s = 2 * vv - 1
        w = half_width(tt)
        x = cup * s * s - TIP_CURL * W * centre_dir * tt ** 3
        if lettuce:
            amp = LETTUCE_RUFFLE[0] * abs(s) ** 3 * (0.4 + 0.6 * tt)
            x += amp * math.sin(LETTUCE_RUFFLE[1] * 2 * math.pi * (tt + 0.15 * s) + phase)
        return (x, -L / 2 + tt * L, s * w)

    def thin(uu, vv):
        edge = min((1 - abs(2 * vv - 1)) / EDGE_THIN[1], uu / EDGE_THIN[2], (1 - uu) / EDGE_THIN[2], 1.0)
        return EDGE_THIN[0] + (1 - EDGE_THIN[0]) * edge

    obj = S.grid_shell(ctx.mesh_name(kind, round(piece["cf"]["pos"][0], 3), round(piece["cf"]["pos"][2], 3)),
                       LEAF_GRID[kind][0], LEAF_GRID[kind][1], point, LEAF_T, attr=SHEET, along=along, taper=thin)
    # the sheet's face component: +1 on the face toward the basket's middle (grid_shell's +1 face is the leaf's +x)
    face = obj.data.attributes[SHEET].data
    for d in face:
        d.vector = (d.vector[0], d.vector[1], d.vector[2] * centre_dir)
    S.to_world(obj, S.cf4(piece))
    return obj


def _leaf_mat(ctx, finish_name, name, lettuce):
    """A leaf's surface drawn in the leaf's own terms (the SHEET attribute: u along it, s across): a slim midrib and
    lateral veins running out and forward from it, a shade darker than the blade and still green, the blade puckered
    between them; lettuce a deeper green than the parts' (LETTUCE_TONE), a touch less saturated toward its stem,
    perilla with a fine net between its veins. No multiplier on a leaf's value goes over 1."""
    m, t = S.mat(ctx, finish_name, name)
    C.set_surface(m, LEAF_ROUGH, 0.0)  # the render shows what the uniform swatch bakes
    u, s, face = S.attribute(t, SHEET)
    a = t.math("ABSOLUTE", s)
    rib = t.mul(t.remap(a, RIB[0], RIB[1], 1.0, 0.0), t.remap(u, 0.85, 0.95, 1.0, 0.0))
    n = LATERALS[0] if lettuce else LATERALS[1]
    phase = t.mul(t.math("SUBTRACT", u, t.mul(a, VEIN_SLANT)), n)
    lateral = t.remap(t.math("ABSOLUTE", t.math("SUBTRACT", t.math("FRACT", phase), 0.5)), 0.0, 0.05, 1.0, 0.0)
    lateral = t.mul(lateral, t.remap(a, 0.85, 0.98, 1.0, 0.0))
    veins = t.math("MAXIMUM", rib, t.mul(lateral, 0.7))
    pucker = t.noise(t.coords(), 90.0, 3.0, 0.5)
    blotch = t.noise(t.coords(offset=(1.0, 4.0, 2.0)), 20.0, 2.0, 0.5)
    val = t.mul(t.remap(blotch, 0.3, 0.7, 0.92, 1.0), t.math("MULTIPLY_ADD", veins, VEIN_LIGHT, 1.0))
    sat = t.remap(veins, 0.0, 1.0, 1.0, VEIN_SAT)
    if lettuce:
        stem = t.remap(u, 0.0, 0.3, 1.0, 0.0)
        val = t.mul(val, t.math("MULTIPLY_ADD", stem, STEM_PALE[0], 1.0))
        sat = t.mul(sat, t.math("MULTIPLY_ADD", stem, -STEM_PALE[1], 1.0))
        val = t.mul(t.mul(val, t.remap(a, 0.6, 1.0, 1.0, EDGE_SHADE)), LETTUCE_TONE[0])
        sat = t.mul(sat, LETTUCE_TONE[1])
        height = t.add(t.mul(veins, 0.4), t.mul(pucker, 0.6))
    else:
        net = t.remap(t.voronoi(t.coords(), 700.0, "DISTANCE_TO_EDGE", "Distance"), 0.0, 0.08, 1.0, 0.0)
        val = t.mul(val, t.math("MULTIPLY_ADD", net, -0.06, 1.0))
        height = t.add(t.mul(veins, 0.7), t.mul(net, 0.15), t.mul(pucker, 0.15))
    val = t.mul(val, t.remap(face, -1.0, 1.0, 1.0, INNER_SHADE, smooth=False))
    t.colour(val, sat)
    t.bump(height, VEIN_RELIEF)
    return m


def _moved(piece, pos, rot):
    """A copy of a dumped piece at another cf (pos a Vector, rot a 3x3 Matrix)."""
    q = dict(piece)
    q["cf"] = {"pos": list(pos), "rot": [list(r) for r in rot]}
    return q


def _outward(piece):
    """+1 when the piece's x axis (the leaf's face normal) points away from the basket's middle, else -1."""
    x = mathutils.Matrix(piece["cf"]["rot"]).col[0]
    p = piece["cf"]["pos"]
    return 1.0 if x.x * p[0] + x.z * p[2] > 0 else -1.0


def _inner(piece, centre, turn, reach, top):
    """A lettuce leaf standing inside the ring: the ring leaf `piece` turned by `turn` about the basket's middle,
    its foot `reach` times as far out, leaning INNER_LEAN and sized so its tip stands at `top`."""
    rot = mathutils.Matrix(piece["cf"]["rot"])
    size = list(piece["size"])
    y, z = rot.col[1], rot.col[2]
    foot = mathutils.Vector(piece["cf"]["pos"]) - y * size[1] / 2
    spin = mathutils.Matrix.Rotation(turn, 3, "Y")
    out = spin @ mathutils.Vector((y.x, 0.0, y.z)).normalized()
    y2 = mathutils.Vector((out.x * math.sin(INNER_LEAN), math.cos(INNER_LEAN), out.z * math.sin(INNER_LEAN)))
    z2 = spin @ z
    x2 = y2.cross(z2)
    r = foot - centre
    foot2 = centre + spin @ mathutils.Vector((r.x * reach, 0.0, r.z * reach))
    foot2.y = foot.y
    length = (top - foot.y) / math.cos(INNER_LEAN)
    size[1], size[2] = length, size[2] * INNER_WIDTH
    q = _moved(piece, foot2 + y2 * length / 2, mathutils.Matrix((x2, y2, z2)).transposed())
    q["size"] = size
    return q


def leaves(ctx):
    lettuce = ctx.find("Lettuce")
    perilla = ctx.find("Perilla")
    base = ctx.piece("BasketBase")
    centre = mathutils.Vector((base["cf"]["pos"][0], 0.0, base["cf"]["pos"][2]))
    m_let = _leaf_mat(ctx, lettuce[0]["finish"], ctx.name + "Lettuce", True)
    m_per = _leaf_mat(ctx, perilla[0]["finish"], ctx.name + "Perilla", False)

    def angle(p):
        return math.atan2(p["cf"]["pos"][2] - centre.z, p["cf"]["pos"][0] - centre.x)

    ring = sorted([("Lettuce", p, m_let) for p in lettuce] + [("Perilla", p, m_per) for p in perilla],
                  key=lambda e: angle(e[1]))
    placed = []
    for k, (kind, p, m) in enumerate(ring):
        # each leaf a layer further out than the one before it round the ring, so neighbours overlap like shingles
        out = mathutils.Matrix(p["cf"]["rot"]).col[0] * _outward(p) * LAYER * (k % LAYERS)
        placed.append((kind, _moved(p, mathutils.Vector(p["cf"]["pos"]) + out, mathutils.Matrix(p["cf"]["rot"])), m))
    top = max(p["cf"]["pos"][1] + mathutils.Matrix(p["cf"]["rot"]).col[1].y * p["size"][1] / 2 for p in lettuce)
    ring_lettuce = [p for kind, p, _ in ring if kind == "Lettuce"]
    gap = math.pi / len(ring)  # half the ring's spacing: an inner leaf stands between two ring leaves
    for i in range(INNER):
        p = ring_lettuce[i * len(ring_lettuce) // INNER]
        foot_y = p["cf"]["pos"][1] - mathutils.Matrix(p["cf"]["rot"]).col[1].y * p["size"][1] / 2
        placed.append(("Lettuce", _inner(p, centre, gap, INNER_REACH, foot_y + (top - foot_y) * INNER_TOP), m_let))
    parts = []
    for kind, p, m in placed:
        leaf = _leaf(ctx, p, kind, -_outward(p))  # curl toward the basket's middle
        leaf.data.materials.append(m)
        parts.append(leaf)
    obj = S.join(ctx.mesh_name("Leaves"), parts)
    S.finish(obj, [], sharp_deg=80.0)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: LEAF_ROUGH, MAP_METALNESS: 0.0})


def garnish(ctx):
    garlic = ctx.find("Garlic")
    chillies = ctx.find("Chilli")
    m_g, t = S.mat(ctx, garlic[0]["finish"], ctx.name + "Garlic")
    core = t.noise(t.coords(), 300.0, 3.0, 0.5)
    t.colour(t.remap(core, 0.3, 0.7, 0.93, 1.04), 1.1)
    m_c, t = S.mat(ctx, chillies[0]["finish"], ctx.name + "Chilli")
    shine = t.noise(t.coords((1.0, 40.0, 40.0)), 20.0, 3.0, 0.5)
    t.colour(t.mul(t.remap(shine, 0.3, 0.7, 0.88, 1.08), t.math("MULTIPLY_ADD", t.wear(), 0.15, 1.0)))
    parts = []
    for i, g in enumerate(garlic):
        r, th = g["size"][1] / 2, g["size"][0]
        n = 36
        outline = []
        for k in range(n):
            a = 2 * math.pi * k / n
            flat = GARLIC_FLAT if math.sin(a) < 0 else 1.0  # the clove's inner side flatter
            outline.append((r * math.cos(a), r * math.sin(a) * flat * (1 - 0.15 * math.cos(a) ** 2)))
        sl = S.shell(ctx.mesh_name("Garlic", i), outline, th, 0.6)
        yaw = kit.rng(ctx, "garlic", i).uniform(0, 2 * math.pi)
        p = g["cf"]["pos"]
        sl.data.transform(mathutils.Matrix.Translation((p[0], p[1] - th / 2, p[2])) @ mathutils.Matrix.Rotation(yaw, 4, "Y"))
        sl.data.materials.append(m_g)
        parts.append(sl)
    for i, c in enumerate(chillies):
        length, rr = c["size"][0], c["size"][1] / 2
        n = int(round(length / STATION))
        rows = []
        for k in range(n + 1):
            u = k / n
            x0 = -length / 2 + u * length
            prof_r = rr * (math.sqrt(min(u / 0.06, 1.0)) if u < 0.06 else (1.0 if u < 0.55 else
                                                                                math.sqrt(max(1 - (u - 0.55) / 0.45, 0.0)) ** 0.8))
            bend = CHILLI_BEND * length * (u - 0.5) ** 2
            rows.append((x0, bend, max(prof_r * 2, 1e-4), max(prof_r * 2, 1e-4), -prof_r))
        body = S.strip(ctx.mesh_name("Chilli", i), rows, lambda w, h, x: C.rounded_profile(w, h, 0.5, CHILLI_SECTION // 4))
        sl_len, sr = length * CHILLI_STEM[0], rr * CHILLI_STEM[1]
        stem = S.strip(ctx.mesh_name("Stem", i), [(-length / 2 - sl_len, 0.0, sr * 2, sr * 2, -sr),
                                                  (-length / 2 + 0.004, 0.0, sr * 2.6, sr * 2.6, -sr * 1.3)],
                       lambda w, h, x: C.rounded_profile(w, h, 0.5, 2))
        chilli = S.join(ctx.mesh_name("ChilliWhole", i), [body, stem])
        chilli.data.transform(S.cf4(c))
        chilli.data.materials.append(m_c)
        S.to_world(chilli)
        parts.append(chilli)
    for sl in parts[:len(garlic)]:
        S.to_world(sl)
    obj = S.join(ctx.mesh_name("Garnish"), parts)
    S.finish(obj, [])
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, chillies[0]["finish"]))


def build(ctx):
    return [basket(ctx), leaves(ctx), garnish(ctx)]
