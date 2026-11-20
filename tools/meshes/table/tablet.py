"""tablet: the table's ordering tablet (FoodDevices.tablet), one stage: a slim black-glass tablet leaning back on a small
brass stand (a foot plate, a lip under the slab's lower edge, a strut behind).

Meshes:
- Body: the slab on the parts Tablet's box with rounded corners and eased edges; a black glass front (the screen's
  area a shade deeper than its bezel, a camera dot in the top bezel), a satin graphite frame round its edge and a
  dark back. Its front sits on the parts slab's front, under the kept Screen part.
- Stand: the brass foot plate, lip and strut on the parts TabletFoot, TabletLip and TabletStrut, eased edges. These are
  three of the tablet's own parts; the separate FoodDevices.tabletStand (no caller) is out of brief 72 and has no item.
Kept parts (docs/detail-notes/72/mesh-contract.md section 4): Screen shown (TabletScreenClient draws on its top face;
brief 71's OrderRowClient finds it by name as a direct child of the model and floats its row over it, clear of the
model's bounding box, which the meshes keep to the parts box), Tablet hidden (the MENU ProximityPrompt hangs on it),
the three ScreenRow parts shown (FoodDevices.setNote finds them by name and hides them under a note)."""
import mathutils

from items import _chop_kit as C
from lib import materials
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS, ROLE_SOLID
from table import _setting as S

NAME = "OrderTablet"
GLASS = "Food.Models.Finish.TabletGlass"
BRASS = "Palette.Brass"
SLAB, SCREEN, ROW = "Tablet", "Screen", "ScreenRow"  # the parts FoodDevices.tablet names (FoodModelKit.PART)
CORNER = 0.035  # studs: a tablet's corner radius, about a twentieth of its width
EDGE = 0.006  # studs: the slab's eased front and back edges
FOOT_CORNER, FOOT_EDGE = 0.03, 0.005  # studs: the foot plate's corners and eased edges
BAR_BEVEL = 0.003  # studs: the lip's and strut's eased edges
FRAME_TONE = 3.2  # the edge frame's value over the glass black: satin graphite
BACK_TONE = 2.2  # the back's value over the glass black
SCREEN_TONE = 0.8  # the screen's area a shade deeper than its bezel
CAMERA_R = 0.004  # studs: the camera dot in the top bezel

DETAILS = (
    ("top bezel, camera", (0.0, 0.37, -0.03), 0.16, 180, 25),
    ("lip and foot", (0.2, 0.04, 0.14), 0.22, 220, 20),
    ("strut behind", (0.0, 0.15, -0.08), 0.3, 25, 15),
)


def body(ctx):
    slab = ctx.piece(SLAB)
    screen = ctx.piece(SCREEN)
    w, t, d = slab["size"]
    prof = [(dd, y - t / 2) for dd, y in S.round_profile(t, EDGE)]
    obj = S.rrect(ctx.mesh_name("Body"), w / 2, d / 2, CORNER, prof, cap_bottom=True, cap_top=True)
    m, tx = S.mat(ctx, GLASS, ctx.name + "Glass")
    y = tx.axis("Y")
    x = tx.math("ABSOLUTE", tx.axis("X"))
    z = tx.axis("Z")
    front = tx.remap(y, t / 2 - EDGE * 0.6, t / 2 - EDGE * 0.4, 0.0, 1.0)
    back = tx.remap(y, -t / 2 + EDGE * 0.6, -t / 2 + EDGE * 0.4, 1.0, 0.0)
    side = tx.math("SUBTRACT", tx.math("SUBTRACT", 1.0, front), back)
    in_screen = tx.mul(tx.remap(x, screen["size"][0] / 2, screen["size"][0] / 2 - 0.001, 0.0, 1.0),
                       tx.remap(tx.math("ABSOLUTE", z), screen["size"][2] / 2, screen["size"][2] / 2 - 0.001, 0.0, 1.0))
    bezel_mid = -(d / 2 + screen["size"][2] / 2) / 2  # local -z runs up the slab: the top bezel's middle
    dz = tx.math("SUBTRACT", z, bezel_mid)
    cam = tx.math("SQRT", tx.add(tx.mul(x, x), tx.mul(dz, dz)))
    lens = tx.remap(cam, CAMERA_R, CAMERA_R * 0.8, 0.0, 1.0)
    ring = tx.remap(tx.math("ABSOLUTE", tx.math("SUBTRACT", cam, CAMERA_R * 1.2)), 0.0008, 0.0003, 0.0, 1.0)
    sheen = tx.noise(tx.coords(offset=(2.0, 1.0, 3.0)), 6.0, 2.0, 0.5)
    glass_v = tx.mul(tx.math("MULTIPLY_ADD", in_screen, SCREEN_TONE - 1.0, 1.0), tx.remap(sheen, 0.3, 0.7, 0.96, 1.05))
    glass_v = tx.mul(glass_v, tx.math("MULTIPLY_ADD", lens, -0.5, 1.0))
    glass_v = tx.mul(glass_v, tx.math("MULTIPLY_ADD", ring, 0.8, 1.0))
    brushed = tx.noise(tx.coords((900.0, 1.0, 900.0)), 1.0, 2.0, 0.6)
    frame_v = tx.mul(FRAME_TONE, tx.remap(brushed, 0.3, 0.7, 0.92, 1.06))
    back_v = tx.mul(BACK_TONE, tx.remap(sheen, 0.3, 0.7, 0.95, 1.05))
    v = tx.add(tx.mul(front, glass_v), tx.mul(side, frame_v), tx.mul(back, back_v))
    tx.colour(v, 0.6)
    S.finish(obj, [m])
    S.place(obj, S.cf4(slab))
    # the front reads as glass: the house glass's roughness (lib/materials.SURFACE), not the parts' Slate
    uniform = {MAP_ROUGHNESS: materials.SURFACE["Glass"][0], MAP_METALNESS: 0.0}
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=uniform)


def stand(ctx):
    foot = ctx.piece("TabletFoot")
    fw, ft, fd = foot["size"]
    plate = S.rrect(ctx.mesh_name("Foot"), fw / 2, fd / 2, FOOT_CORNER, S.round_profile(ft, FOOT_EDGE),
                    cap_bottom=True, cap_top=True)
    S.to_world(plate, S.cf4(foot) @ _down(ft))
    parts = [plate, C.box(ctx, ctx.mesh_name("Lip"), ctx.piece("TabletLip"), BAR_BEVEL),
             C.box(ctx, ctx.mesh_name("Strut"), ctx.piece("TabletStrut"), BAR_BEVEL)]
    obj = S.join(ctx.mesh_name("Stand"), parts)
    m, tx = S.mat(ctx, BRASS, ctx.name + "Brass")
    S.brass(tx)
    S.finish(obj, [m])
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, BRASS))


def _down(h):
    return mathutils.Matrix.Translation((0.0, -h / 2, 0.0))


def build(ctx):
    ctx.keep_part(SCREEN, show=True)
    ctx.keep_part(SLAB, show=False)
    ctx.keep_part(ROW, show=True)
    return [body(ctx), stand(ctx)]
