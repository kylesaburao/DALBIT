"""BLACK CAP (HEAD): a six-panel baseball cap in deep black cloth. One mesh, BlackCap (colour map; uniform roughness
and metalness): a hollow cloth shell (band with a rolled hem, a dome of six panels pressed in along their seams, a
cloth-covered button), the curved bill (a thick sheet with a rounded edge and two rows of stitching), the thread
cords laid in the seams and a stitched hem line, and six eyelets. Seams, cords, stitching and eyelets use the dumped
Seam finish (Hood, a touch lighter); the cloth is the dumped BlackCloth.

Modelled in item units (the head's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
from items import _batch3_common
import math

from mathutils import Vector as V

from items import _hat_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

MESH_NAME = "BlackCap"
CLOTH, THREAD = 0, 1  # material slots
PANELS = 6
PHIS = [math.radians(a) for a in (6, 13, 20, 27, 34, 41, 48, 55, 62, 69, 75, 80, 84)]  # dome rows, up from the band top
FRONT_THETA = -math.pi / 2  # the angle of the wearer's front (-Z) when thetas run from +X toward +Z
SHELL = 0.03  # cloth thickness
HEAD_R = 0.5  # the head's radius: the inside of the band
HEM_R = 0.004  # how far the rolled hem stands out of the band
GROOVE_DEPTH = 0.012  # how far a seam presses into the dome
GROOVE_ARC = 0.02  # half-width of a seam groove along the surface
CORD_R = 0.0075  # thread cord radius
CORD_LIFT = 0.003  # the cord's centre stands this far outside the dome
EYELET_PHI = math.radians(44)  # eyelet height on the dome (angle up from the band top)
EYELET_R, EYELET_TUBE = 0.017, 0.0045
BILL_THICK = 0.034
BILL_ROUND = 0.012  # the bill's rounded edge stands this far out
BILL_POWER = 1.45  # how the bill's dip grows along its length (1 = straight)
BILL_STITCH = (0.032, 0.066)  # stitch rows, this far in from the bill edge
BILL_STITCH_R = 0.0038
BILL_HEAD_R = 0.512  # the bill begins where it meets the cap's band
# the parts' bill() helper (Catalogue.luau): a fan of strips from (0, y, BILL_FAN_Z) out BILL_REACH to a D, dipping
# (BILL_DROOP * (x / reach)^2 + BILL_DIP) toward the front
BILL_FAN_Z, BILL_REACH, BILL_DROOP, BILL_DIP = -0.45, 0.5, 0.09, 0.13
BILL_ANGLES = (-20.0, 200.0)
BILL_ROWS, BILL_COLS = 46, 12
THETA_SEAM_OFFSETS = (-0.09, -0.06, -0.038, -0.02, 0.0, 0.02, 0.038, 0.06, 0.09)
THETA_PANEL_FILL = (0.2, 0.32, 0.45, 0.58, 0.71, 0.82)  # between seams, as a fraction of a seam gap

DETAILS = (
    ("front panels and bill", (0.0, -0.05, -0.55), 0.95, 12, 18),
    ("button and seams", (0.0, 0.3, -0.1), 0.6, 20, 45),
    ("bill edge and stitching", (0.2, -0.33, -0.7), 0.5, -35, 35),
    ("eyelet", (0.31, 0.12, 0.15), 0.3, 50, 15),
)

RENDER_LIGHTS = ((1.6, 50, 200), (0.7, 25, 60))
# a broad mottle varies the black's value, as a dyed cloth does (colour map only: a weave normal on a fully rough
# near-black reads as nothing in game, and object-space bands ring round a dome instead of reading as twill)
MOTTLE_SCALE, MOTTLE_AMOUNT = 5.0, 0.2
THREAD_SCALE, THREAD_AMOUNT = 40.0, 0.15


def seam_thetas():
    gap = 2 * math.pi / PANELS
    out = []
    for i in range(PANELS):
        s = FRONT_THETA + gap * i
        out += [s + o for o in THETA_SEAM_OFFSETS]
        out += [s + gap * f for f in THETA_PANEL_FILL]
    return sorted(out)


def seam_dist(theta):
    gap = 2 * math.pi / PANELS
    d = (theta - FRONT_THETA) % gap
    return min(d, gap - d)


def build(ctx):
    kit.render_lights("CapRim", RENDER_LIGHTS)
    pcs = kit.pieces_by_name(ctx)
    crown, band, button = pcs["Crown"][0], pcs["Band"][0], pcs["Button"][0]
    R = crown["size"][0] / 2
    y0 = crown["cf"]["pos"][1]  # the dome's centre: the band's top
    band_h = band["size"][0]
    band_y = band["cf"]["pos"][1]
    y_bottom = band_y - band_h / 2
    btn_r, btn_h = button["size"][1] / 2, button["size"][0]
    btn_top = button["cf"]["pos"][1] + btn_h / 2
    seam_p = pcs["Seam"][0]
    bill_pieces = pcs["Bill"]

    cloth = ctx.material("BlackCloth")
    _batch3_common.deep_black(cloth)  # render-only: no grey sheen, so the cloth reads deep black (the user's rule)
    thread = ctx.material(seam_p["finish"])
    kit.vary_value(cloth, MOTTLE_SCALE, MOTTLE_AMOUNT)
    kit.vary_value(thread, THREAD_SCALE, THREAD_AMOUNT, detail=6.0)
    mb = kit.MB()
    ri = R - SHELL

    # ---- the shell as one profile: from the axis down the inside to the hem, then up the outside to the button
    inner = [(0.0, y0 + ri)]
    for ph in reversed(PHIS):
        inner.append((ri * math.cos(ph), y0 + ri * math.sin(ph)))
    inner += [(ri, y0), (ri, y_bottom + 0.04), (HEAD_R - 0.002, y_bottom + 0.012)]
    prof = [(HEAD_R, y_bottom), (HEAD_R + 0.014, y_bottom - 0.004), (R + HEM_R, y_bottom + 0.012),
            (R + HEM_R * 0.6, y_bottom + 0.03), (R, y_bottom + 0.05), (R, y0)]
    dome_lo = len(inner) + len(prof)  # the first dome row
    for ph in PHIS:
        prof.append((R * math.cos(ph), y0 + R * math.sin(ph)))
    foot_r = btn_r * 1.2
    prof.append((foot_r, y0 + math.sqrt(max(R * R - foot_r * foot_r, 0.0))))
    dome_hi = len(inner) + len(prof) - 1  # the last row the seams press
    prof += [(btn_r * 1.05, btn_top - btn_h * 0.6), (btn_r * 0.9, btn_top - 0.006), (btn_r * 0.5, btn_top - 0.001),
             (0.0, btn_top)]
    shell = inner + prof
    thetas = seam_thetas()

    def mod(k, r, h, theta):
        # only the dome's outer rows are pressed in along the seams
        if not dome_lo <= k <= dome_hi:
            return r, h
        rho = math.hypot(r, h - y0)
        sig = min(GROOVE_ARC / max(r, 0.05), math.pi / PANELS * 0.9)
        press = GROOVE_DEPTH * math.exp(-(seam_dist(theta) / sig) ** 2) * min(1.0, r / 0.15)
        return r - r / rho * press, h - (h - y0) / rho * press  # toward the dome's centre

    kit.revolve(mb, shell, thetas, mat=CLOTH, mod=mod)

    # ---- cords laid in the seams
    for i in range(PANELS):
        th = FRONT_THETA + 2 * math.pi / PANELS * i
        path, ups = [], []
        for ph in [math.radians(a) for a in (2, 8, 15, 22, 29, 36, 43, 50, 57, 64, 70, 76, 81)]:
            pos = V((math.cos(th), 0, math.sin(th))) * (R + CORD_LIFT - GROOVE_DEPTH * 0.55) * math.cos(ph)
            pos.y = y0 + (R + CORD_LIFT - GROOVE_DEPTH * 0.55) * math.sin(ph)
            path.append(pos)
            ups.append(V((math.cos(th) * math.cos(ph), math.sin(ph), math.sin(th) * math.cos(ph))))
        kit.sweep(mb, path, ups, kit.circle_section(CORD_R, 6), mat=THREAD,
                  scales=kit.end_scales(len(path), 0, 2))

    # ---- stitched hem line round the band, and the eyelets
    hem_path = []
    for k in range(72):
        t = 2 * math.pi * k / 72
        hem_path.append(V((math.cos(t) * (R + HEM_R * 0.5), y_bottom + 0.075, math.sin(t) * (R + HEM_R * 0.5))))
    kit.sweep(mb, hem_path, [V((math.cos(2 * math.pi * k / 72), 0, math.sin(2 * math.pi * k / 72))) for k in range(72)],
              kit.circle_section(0.0035, 5), mat=THREAD, closed=True)
    gap = 2 * math.pi / PANELS
    for i in range(PANELS):
        th = FRONT_THETA + gap * (i + 0.5)
        nrm = V((math.cos(th) * math.cos(EYELET_PHI), math.sin(EYELET_PHI), math.sin(th) * math.cos(EYELET_PHI)))
        centre = V((0, y0, 0)) + nrm * (R - 0.001)
        e1 = nrm.cross(V((0, 1, 0))).normalized()
        e2 = nrm.cross(e1)
        ring_pts = [centre + (e1 * math.cos(2 * math.pi * k / 14) + e2 * math.sin(2 * math.pi * k / 14)) * EYELET_R
                    for k in range(14)]
        kit.sweep(mb, ring_pts, [nrm] * 14, kit.circle_section(EYELET_TUBE, 6), mat=THREAD, closed=True)

    # ---- the bill
    fan_c = V((0, bill_pieces[0]["cf"]["pos"][1], BILL_FAN_Z))
    base_y = fan_c.y
    reach, drop_side, drop_front = BILL_REACH, BILL_DROOP, BILL_DIP
    a0, a1 = (math.radians(a) for a in BILL_ANGLES)
    top, bot = [], []
    for i in range(BILL_ROWS):
        a = a0 + (a1 - a0) * i / (BILL_ROWS - 1)
        ca, sa = math.cos(a), math.sin(a)
        s_in = fan_c.z * sa + math.sqrt(max(BILL_HEAD_R ** 2 - (fan_c.z * ca) ** 2, 0.0))
        drop = (drop_side * ca * ca + drop_front) * max(0.0, sa)
        rt, rb = [], []
        for j in range(BILL_COLS):
            f = j / (BILL_COLS - 1)
            s = s_in + (reach - s_in) * f
            xz = V((s * ca, 0.0, fan_c.z - s * sa))
            y = base_y - drop * (s / reach) ** BILL_POWER
            rt.append(V((xz.x, y + BILL_THICK / 2, xz.z)))
            rb.append(V((xz.x, y - BILL_THICK / 2, xz.z)))
        top.append(rt)
        bot.append(rb)
    kit.thick_sheet(mb, top, bot, BILL_ROUND, mat=CLOTH)
    for inset in BILL_STITCH:
        path, ups = [], []
        for i in range(2, BILL_ROWS - 2):
            a = a0 + (a1 - a0) * i / (BILL_ROWS - 1)
            ca, sa = math.cos(a), math.sin(a)
            s_in = fan_c.z * sa + math.sqrt(max(BILL_HEAD_R ** 2 - (fan_c.z * ca) ** 2, 0.0))
            s = reach - inset * (1.0 if sa > 0.2 else 1.0)
            drop = (drop_side * ca * ca + drop_front) * max(0.0, sa)
            y = base_y - drop * (s / reach) ** BILL_POWER + BILL_THICK / 2 + BILL_STITCH_R * 0.3
            path.append(V((s * ca, y, fan_c.z - s * sa)))
            ups.append(V((0, 1, 0)))
        kit.sweep(mb, path, ups, kit.circle_section(BILL_STITCH_R, 5), mat=THREAD,
                  scales=kit.end_scales(len(path), 0, 2))

    obj = kit.to_object(ctx, MESH_NAME, mb, [cloth, thread])
    bsdf = cloth.node_tree.nodes["Principled BSDF"]
    return [ctx.tag(obj, KIND_TEXTURED, uniform={MAP_ROUGHNESS: bsdf.inputs["Roughness"].default_value,
                                                 MAP_METALNESS: bsdf.inputs["Metallic"].default_value})]
