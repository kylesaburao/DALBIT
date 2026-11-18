"""gift_card: the folded tent card (FoodDevices.giftCard, recipes GiftCard and KitchenCard), one stage: a heavy cream
card folded into a tent with a crisp fold along its top, its two feet held in thin brass strips.

Meshes:
- Card: the folded card as one piece, each side lying just inside its parts CardPanel's outer face (so the GiftFrom
  writing the panel carries draws on it), the fold where the panels meet (colour and normal maps: the card's fibre).
- Trim: the brass strip along each foot on the parts CardTrims, eased edges.
Kept parts: both CardPanels, invisible. Each carries a GiftFrom SurfaceGui (Kit.Food.Models.GiftCard.GuiName) on its
outer face (Right on the +x panel, Left on the -x one) that reads FROM over the name; the runtime keeps them as parts so
the writing shows on the mesh card."""
import math

import bmesh
import bpy
import mathutils

from items import _chop_kit as C
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID
from table import _setting as S

NAME = "TentCard"
PANEL = "CardPanel"
PAPER = "Palette.Ceramic"
BRASS = "Palette.Brass"
FACE_GAP = 0.0015  # studs the card lies inside the panel's outer face, under the writing
SHEET = 0.004  # studs: the card stock
TRIM_BEVEL = 0.003  # studs: the brass strips' eased edges
CARD_RELIEF = 0.0004  # studs of fibre relief
WIDTH_STEPS = 24  # the card's sections along its width

# close-ups from just off the card's -z end (azimuth 0 looks from -z, lib/render._aim), so the fold and the feet show
# in profile with the faces at a glancing angle, not square on to a plain white panel
DETAILS = (
    ("fold", (0.0, 0.155, -0.16), 0.1, 25, 25),
    ("foot and brass", (0.045, 0.012, -0.16), 0.08, 30, 20),
)


def _line(panel, offset):
    """The panel's outer-face line in the item's x-y plane, `offset` in from the face: (foot, top) points."""
    side = math.copysign(1.0, panel["cf"]["pos"][0])
    m = S.cf4(panel)
    half = panel["size"][1] / 2
    x = side * (panel["size"][0] / 2 - offset)
    foot, top = m @ mathutils.Vector((x, -half, 0.0)), m @ mathutils.Vector((x, half, 0.0))
    return side, (foot.x, foot.y), (top.x, top.y)


def _meet(a0, a1, b0, b1):
    """Where the lines a0-a1 and b0-b1 cross (x, y)."""
    d1 = (a1[0] - a0[0], a1[1] - a0[1])
    d2 = (b1[0] - b0[0], b1[1] - b0[1])
    den = d1[0] * d2[1] - d1[1] * d2[0]
    t = ((b0[0] - a0[0]) * d2[1] - (b0[1] - a0[1]) * d2[0]) / den
    return (a0[0] + d1[0] * t, a0[1] + d1[1] * t)


def card(ctx):
    panels = sorted(ctx.find(PANEL), key=lambda p: -p["cf"]["pos"][0])
    width = panels[0]["size"][2]
    lines = {}
    for p in panels:
        side, foot, top = _line(p, FACE_GAP)
        _, foot_in, top_in = _line(p, FACE_GAP + SHEET)
        lines[side] = (foot, top, foot_in, top_in)
    (fo_r, to_r, fi_r, ti_r), (fo_l, to_l, fi_l, ti_l) = lines[1.0], lines[-1.0]
    apex_in = _meet(fi_r, ti_r, fi_l, ti_l)
    # the fold's outside is the faces' lines cut level at the parts card's top: a tight rounded fold, no higher
    top = max((S.cf4(p) @ mathutils.Vector((sx * p["size"][0] / 2, p["size"][1] / 2, 0.0))).y for p in panels
              for sx in (-1, 1))
    fold_r = _meet(fo_r, to_r, (0.0, top), (1.0, top))
    fold_l = _meet(fo_l, to_l, (0.0, top), (1.0, top))
    section = [fo_r, fold_r, fold_l, fo_l, fi_l, apex_in, fi_r]  # the folded card's cross-section, round its outline
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, -width / 2 + width * k / WIDTH_STEPS)) for x, y in section]
             for k in range(WIDTH_STEPS + 1)]
    n = len(section)
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    for ring in (rings[0], rings[-1]):
        bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(ctx.mesh_name("Card"))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(obj)
    m, t = S.mat(ctx, PAPER, ctx.name + "Paper")
    S.paper(t, bump=CARD_RELIEF)
    S.finish(obj, [m], sharp_deg=20.0)
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, PAPER))


def trim(ctx):
    parts = [C.box(ctx, ctx.mesh_name("Strip", i), p, TRIM_BEVEL) for i, p in enumerate(ctx.find("CardTrim"))]
    obj = S.join(ctx.mesh_name("Trim"), parts)
    m, t = S.mat(ctx, BRASS, ctx.name + "Brass")
    S.brass(t)
    S.finish(obj, [m])
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, BRASS))


def build(ctx):
    ctx.keep_part(PANEL, show=False)
    return [card(ctx), trim(ctx)]
