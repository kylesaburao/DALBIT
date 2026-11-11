"""TERRACE UMBRELLA (HAND): a furled black umbrella carried as a cane: a walnut crook and grip, a brass collar, the black
cloth rolled into soft hand-folded pleats that twist and narrow to the tip, tied by a black cloth strap whose tab
buttons over it with a brass snap, a dark ferrule and a brass tip. Three meshes.

TerraceCloth (colour; uniform roughness and metalness of Fabric): the furled canopy, the strap and its tab. The colour
map stays at or under the finish's value: soft mottling, a faint twill drift and shadowed fold valleys, so the cloth
reads deep black. TerraceWood (colour; uniform values of Wood): the crook, the grip and the ferrule; walnut figure
along the grain (round the bend on the crook), pores, a polished swell and knob. TerraceBrass (colour; uniform values
of Metal): the collar, the snap and the tip; brushed, a soft patina, rubbed edges bright, recesses dark.

The umbrella hangs along the item's Y axis with the grip at the origin, like its parts version; the shared furled
umbrella (crook, grip, collar, canopy, strap, tip) comes from items/_hand_kit.py."""
import math

import bmesh
import mathutils

from items import _hand_kit as kit
from items._batch3_common import deep_black, render_rim
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "hand_terrace_umbrella"
CLOTH_NAME = "TerraceCloth"
WOOD_NAME = "TerraceWood"
BRASS_NAME = "TerraceBrass"

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crook and grip", (0.0, 0.07, -0.07), 0.42, 40, 20),
    ("strap, tab and snap", (0.0, -0.7, 0.0), 0.3, 25, 10),
    ("collar and folds", (0.0, -0.2, 0.0), 0.3, 35, 20),
    ("ferrule and tip", (0.0, -1.5, 0.0), 0.3, 40, 10),
)

CANOPY = dict(flutes=12, samples=4, rows=52, depth=0.26, fade=0.12, twist=1.1, pinch=(0.12, 0.02), jitter_depth=0.18,
              jitter_width=0.3, tip_frac=1.0)  # tip_frac 1: the cloth meets the ferrule at the last step's width
TAB_ARC = (76.0, 160.0)  # degrees round the strap (Blender, from +X; the front is 90): the tab's free end over the snap
TAB_LIFT = 0.008  # item units the tab sits proud of the strap
TAB_HEIGHT = 0.72  # the tab's height over the strap's
TAB_STEPS, TAB_SIDES = 14, 10
SNAP_DOME = 0.45  # the snap button's height over its radius


def _tab(ctx, pieces, material):
    """The strap's tab: a band lapping over the strap from the side round to the front, its free end rounded."""
    u = ctx.unit
    s = pieces["Strap"][0]
    outer = (abs(s["cf"]["pos"][0]) + s["size"][0] / 2) * u
    h, y = s["size"][1] * u / 2 * TAB_HEIGHT, s["cf"]["pos"][1] * u
    r_in, r_out = outer - 0.001 * u, outer + TAB_LIFT * u
    bm = bmesh.new()
    rings = []
    a0, a1 = (math.radians(a) for a in TAB_ARC)
    for i in range(TAB_STEPS + 1):
        t = i / TAB_STEPS
        a = a0 + (a1 - a0) * t
        end = math.sqrt(max(0.0, 1 - max(0.0, (0.22 - t) / 0.22) ** 2))  # the free end rounds off in height
        hh = h * max(end, 0.08)
        ring = []
        for k in range(TAB_SIDES):
            b = 2 * math.pi * k / TAB_SIDES
            c, sn = math.cos(b), math.sin(b)
            rr = (r_in + r_out) / 2 + (r_out - r_in) / 2 * math.copysign(abs(c) ** 0.4, c)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), y + hh * math.copysign(abs(sn) ** 0.4, sn))))
        rings.append(ring)
    for i in range(TAB_STEPS):
        for k in range(TAB_SIDES):
            k2 = (k + 1) % TAB_SIDES
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])).smooth = True
    bm.faces.new(rings[0][::-1]).smooth = True
    bm.faces.new(rings[-1]).smooth = True
    obj = kit.obj_from_bm("Tab", bm, [material])
    kit.write_attrs(obj, mask=lambda c: 0.3 if math.hypot(c.x, c.y) < r_in + 0.002 * u else 0.0)
    return obj, r_out


def _snap(ctx, pieces, material, base_r):
    """A domed brass snap button on the tab's free end (item -Z): a rim and a domed top, seated on the tab."""
    u = ctx.unit
    sn = pieces["Snap"][0]
    r, h = sn["size"][1] * u / 2, sn["size"][0] * u
    dome = r * SNAP_DOME
    prof = [(0, -h / 2), (r, -h / 2), (r, h / 2 - dome * 0.3), (r * 0.9, h / 2 + dome * 0.2), (r * 0.82, h / 2 + dome * 0.25),
            (r * 0.78, h / 2 + dome * 0.45), (r * 0.6, h / 2 + dome * 0.8), (r * 0.25, h / 2 + dome), (0, h / 2 + dome)]
    obj = geometry.lathe("Snap", prof, segments=24, axis="Z", closed=False)
    # the lathe's +Z turns to face the item front (Blender +Y); the rim's back sits on the tab
    m = (mathutils.Matrix.Translation((sn["cf"]["pos"][0] * u, base_r + h / 2 - 0.001 * u, sn["cf"]["pos"][1] * u))
         @ mathutils.Matrix.Rotation(-math.pi / 2, 4, "X"))
    kit.transform(obj, m)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.append(material)
    kit.write_attrs(obj, mask=lambda c: 0.9 if c.y > base_r + h * 0.8 else -0.6)
    return obj


def _ferrule(ctx, pieces, material):
    u = ctx.unit
    s = pieces["Shaft"][0]
    h, r, y = s["size"][0] * u / 2, s["size"][1] * u / 2, s["cf"]["pos"][1] * u
    prof = [(0, y + h), (r * 0.85, y + h), (r, y + h * 0.7), (r, y + h * 0.1), (r * 0.94, y), (r, y - h * 0.1),
            (r, y - h * 0.7), (r * 0.85, y - h), (0, y - h)]
    return kit.turned("Ferrule", prof, material, bevel=r * 0.03,
                      mask=lambda c: -0.6 if abs(c.z - y) < h * 0.08 else 0.0)


def build(ctx):
    pieces = kit.piece_map(ctx)
    mat = {n: ctx.material(pieces[piece][0]["finish"]) for n, piece in
           (("wood", "Grip"), ("brass", "Collar"), ("cloth", "Canopy"), ("hood", "Shaft"))}
    deep_black(mat["cloth"])
    render_rim()
    kit.cloth(mat["cloth"])
    kit.wood(mat["wood"])
    kit.metal(mat["brass"])
    kit.plain(mat["hood"])

    canopy = kit.Canopy(ctx, pieces, **CANOPY)
    tab, tab_r = _tab(ctx, pieces, mat["cloth"])
    cloth = [canopy.mesh("Paper", mat["cloth"]), kit.strap_ring(ctx, pieces, mat["cloth"]), tab]
    wood = [kit.grip(ctx, pieces, mat["wood"]), *kit.crook(ctx, pieces, mat["wood"]), _ferrule(ctx, pieces, mat["hood"])]
    brass = [kit.collar(ctx, pieces, mat["brass"]), _snap(ctx, pieces, mat["brass"], tab_r),
             kit.tip(ctx, pieces, mat["brass"])]

    out = []
    for name, objs, finishes in ((CLOTH_NAME, cloth, ("Canopy",)), (WOOD_NAME, wood, ("Grip",)),
                                 (BRASS_NAME, brass, ("Collar", "Tip"))):
        mesh = kit.finish_mesh(name, objs)
        rough, metal = kit.mean_surface(ctx, [pieces[n][0]["finish"] for n in finishes])
        out.append(ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: rough, MAP_METALNESS: metal}))
    return out
