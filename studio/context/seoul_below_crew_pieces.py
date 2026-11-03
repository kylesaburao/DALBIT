#!/usr/bin/env python3
"""The crew rooms' pieces below the Seoul 2100 stadium (brief 42, builder s5): the furniture (chairs, stools, sofas,
tables, rugs, lamps, desks, monitors, consoles, lockers), the floating groups (Group: a footprint and its builder,
s at the group's centre) and the wall pieces (WallItem: bars, counters, lockers, racks, screens, shelves, fridges,
showers and the rest, s on the wall line). Each piece builds in its own Sub, b its front, through the room's Fit.
Python 3, stdlib only; not run by Rojo (.py). Imports seoul_below_crew_base and seoul_rows.

The suite: python3 studio/context/tests/seoul_below_crew_test.py
"""
import seoul_rows as SR
from seoul_below_crew_base import (
    BASIN, BENCH_D, BENCH_END, BENCH_L, BINDER_W, CABINET_D, CABINET_H, CABINET_W, CDJ_D, CDJ_H, CDJ_W, CLOCK_D,
    CLOCK_DIGITS, CLOCK_H, CLOCK_W, COAT_L, COAT_PITCH, COAT_RAIL_D, COAT_RAIL_H, COAT_RAIL_L, COAT_T, CONSOLE_H,
    COUCH_L, COUCH_W, CTRL_L, CUP_D, DECKS_D, DECKS_L, DESK_D, DESK_GAP, DESK_L, DINING_TABLE_D, DOWN_PITCH,
    FACE_FRONT, FADERS, FLOOR_BOX, FLOOR_BOX_T, FRIDGE_D, FRIDGE_H, FRIDGE_W, FULL_MIRROR_W, HWA_KINDS, ITEM_GAP,
    KEY_CAB_D, KEY_CAB_H, KEY_CAB_W, KEY_CAB_Z, LAMP_BASE, LAMP_H, LAMP_SHADE_D, LAMP_SHADE_H, LIGHT_PANEL,
    LIGHT_WALK, LOCKER_D, LOCKER_GAP, LOCKER_H, LOCKER_W, LOUNGE_SEAT_D, LOW_TABLE_D, LOW_TABLE_L, MAKEUP_MIRROR_W,
    MAKEUP_PITCH, MIRROR_GAP, MIRROR_H, MIXER_H, MIXER_W, MON_WALL_W, MONITOR_H, MONITOR_LIFT, MONITOR_T,
    MONITOR_W, PANEL_T, PLAN_TABLE_D, PLAN_TABLE_L, PLATE_T, PLATFORM_BACK, PLATTER_D, POST, PROUD, PULL_L, RACK_D,
    RACK_H, RACK_LEDS, RACK_W, RACKS, SCREEN_BEZEL, SCREEN_D, SCREENS, SEAT_GAP, SHELF_BOARDS, SHELF_D, SHELF_H,
    SHOWER_HEAD_OVER, SINK_L, SNEEZE_H, TABLE_INSET, TIER_GAP, VEND_D, VEND_H, VEND_W, WELL_W
)


# ---------------------------------------------------------------- pieces (each in its own Sub, b its front)
def chair(fx, s, model, seat="seat", frame="wood", back_top=None, office=False):
    """A chair CHAIR_W by CHAIR_DEPTH facing +b: a back, a base (or an office chair's plate and post) and the Seat."""
    H = fx.H
    W, D, bt, st, bi, sz = H["CHAIR_W"], H["CHAIR_DEPTH"], H["BACK_T"], H["SEAT_T"], H["BASE_INSET"], H["SEAT_Z"]
    top = H["CLUB_BACK_H"] if back_top is None else back_top
    m = fx.meta("chair")
    if office:
        p = H["PEDESTAL_W"] / 2
        fx.bx(s, -W / 2 + bi, -D / 2 + bi, W / 2 - bi, D / 2 - bi, 0, PLATE_T, "hood", m, model)
        fx.bx(s, -p / 2, -p / 2, p / 2, p / 2, PLATE_T, sz - st, "steel", m, model)
        fx.bx(s, -W / 2, -D / 2, W / 2, -D / 2 + bt, sz - st, top, frame, m, model)
    else:
        fx.bx(s, -W / 2, -D / 2, W / 2, -D / 2 + bt, 0, top, frame, m, model)
        fx.bx(s, -W / 2 + bi, -D / 2 + bt, W / 2 - bi, D / 2 - bi, 0, sz - st, frame, m, model)
    return fx.bx(s, -W / 2, -D / 2 + bt, W / 2, D / 2, sz - st, sz, seat, m, model, SR.FLAG_SEAT)


def stool(fx, s, model, z_seat, seat="seat", back=True):
    """A square stool STOOL_HALF each way facing +b: a foot plate, a post, the Seat and a low back."""
    H = fx.H
    hf, st, bi, p = H["STOOL_HALF"], H["SEAT_T"], H["BASE_INSET"], H["PEDESTAL_W"] / 2
    m = fx.meta("stool")
    fx.bx(s, -hf + bi, -hf + bi, hf - bi, hf - bi, 0, PLATE_T, "trim", m, model)
    fx.bx(s, -p / 2, -p / 2, p / 2, p / 2, PLATE_T, z_seat - st, "hood", m, model)
    seat_part = fx.bx(s, -hf, -hf, hf, hf, z_seat - st, z_seat, seat, m, model, SR.FLAG_SEAT)
    if back:
        fx.bx(s, -hf, -hf, hf, -hf + H["BACK_T"], z_seat, z_seat + H["STOOL_BACK_H"], "wood", m, model)
    return seat_part


def sofa(fx, s, model, n, seat_w, up="seat", back_h=None):
    """A sofa (or with n 1, an armchair) facing +b, centred on s: a back, two arms, a walnut plinth, n Seats, brass
    piping on the back's top (Fitout.sofa and seatBlock's shape). Returns (length, depth)."""
    H = fx.H
    arm, sbt, ct, bi = H["SOFA_ARM_W"], H["SOFA_BACK_T"], H["CUSHION_T"], H["BASE_INSET"]
    L, D = n * seat_w + 2 * arm, sbt + LOUNGE_SEAT_D
    bh = H["LOUNGE_SOFA_H"] if back_h is None else back_h
    m = fx.meta("sofa" if n > 1 else "armchair")
    b0, b1 = -D / 2, D / 2
    fx.bx(s, -L / 2, b0, L / 2, b0 + sbt, 0, bh, up, m, model)
    fx.bx(s, -L / 2, b0 + sbt, -L / 2 + arm, b1, 0, H["SOFA_ARM_H"], up, m, model)
    fx.bx(s, L / 2 - arm, b0 + sbt, L / 2, b1, 0, H["SOFA_ARM_H"], up, m, model)
    fx.bx(s, -L / 2 + arm, b0 + sbt, L / 2 - arm, b1 - bi, 0, H["SEAT_Z"] - ct, "wood", m, model)
    for i in range(n):
        a0 = -L / 2 + arm + i * seat_w
        fx.bx(s, a0, b0 + sbt, a0 + seat_w, b1, H["SEAT_Z"] - ct, H["SEAT_Z"], up, m, model, SR.FLAG_SEAT)
    fx.bx(s, -L / 2, b0, L / 2, b0 + sbt, bh, bh + H["BRASS_LINE_D"], "trim", m, model, SR.FLAG_DECOR)
    return L, D


def low_table(fx, s, model, l, d):
    """A low table: a BlackStone top on a walnut plinth."""
    H = fx.H
    m = fx.meta("lowtable")
    z1 = H["LOUNGE_TABLE_H"]
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, z1 - H["TABLE_TOP_T"], z1, "floor", m, model)
    fx.bx(s, -l / 2 + TABLE_INSET, -d / 2 + TABLE_INSET, l / 2 - TABLE_INSET, d / 2 - TABLE_INSET, 0,
          z1 - H["TABLE_TOP_T"], "wood", m, model)


def table(fx, s, model, l, d, top="oak", z1=None):
    """A table l by d, its top at TABLE_TOP_Z + TABLE_TOP_T (or z1), on two pedestals with feet across it."""
    H = fx.H
    m = fx.meta("table")
    tt = H["TABLE_TOP_T"]
    zt = H["TABLE_TOP_Z"] + tt if z1 is None else z1
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, zt - tt, zt, top, m, model)
    p = H["PEDESTAL_W"] / 2
    for k in (-1, 1):
        a = k * (l / 2 - TABLE_INSET - p)
        fx.bx(s, a - p, -d / 2 + TABLE_INSET, a + p, d / 2 - TABLE_INSET, 0, PLATE_T, "hood", m, model)
        fx.bx(s, a - p / 2, -p / 2, a + p / 2, p / 2, PLATE_T, zt - tt, "hood", m, model)


def rug(fx, s, model, a0, b0, a1, b1):
    """A rug (decor, walkable): an oatmeal border round a charcoal wool field."""
    H = fx.H
    m = fx.meta("rug")
    t, band = H["RUG_T"], H["RUG_BAND"]
    fx.bx(s, a0, b0, a1, b1, 0, t, "linen", m, model, SR.FLAG_DECOR)
    fx.bx(s, a0 + band, b0 + band, a1 - band, b1 - band, t, 2 * t, "seat", m, model, SR.FLAG_DECOR)


def lamp(fx, s, model):
    m = fx.meta("lamp")
    hb = LAMP_BASE / 2
    fx.bx(s, -hb, -hb, hb, hb, 0, PLATE_T, "trim", m, model)
    fx.post(s, 0, 0, PLATE_T, LAMP_H - LAMP_SHADE_H, fx.H["ROD"], "trim", m, model)
    fx.post(s, 0, 0, LAMP_H - LAMP_SHADE_H, LAMP_H, LAMP_SHADE_D, "linen", m, model)


def desk(fx, s, model, l, d, top="wood", body="wood"):
    """A desk facing +b (its user at +b): top, two end panels and a modesty panel at -b. Returns the top's z."""
    H = fx.H
    m = fx.meta("desk")
    tt = H["TABLE_TOP_T"]
    z1 = H["TABLE_TOP_Z"] + tt
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, z1 - tt, z1, top, m, model)
    for k in (-1, 1):
        fx.bx(s, min(k * l / 2, k * (l / 2 - PANEL_T)), -d / 2, max(k * l / 2, k * (l / 2 - PANEL_T)), d / 2, 0,
              z1 - tt, body, m, model)
    fx.bx(s, -l / 2 + PANEL_T, -d / 2, l / 2 - PANEL_T, -d / 2 + PANEL_T, H["SEAT_Z"], z1 - tt, body, m, model)
    return z1


def monitor(fx, s, model, z0):
    """A monitor standing at z0 facing +b: foot, neck, a Black body and a dark glass face (decor)."""
    H = fx.H
    m = fx.meta("monitor")
    fx.bx(s, -MONITOR_W / 4, -MONITOR_T * 2, MONITOR_W / 4, MONITOR_T * 2, z0, z0 + PLATE_T / 2, "hood", m, model)
    fx.bx(s, -POST / 2, -MONITOR_T * 2, POST / 2, -MONITOR_T, z0 + PLATE_T / 2, z0 + MONITOR_LIFT + MONITOR_H / 2,
          "hood", m, model)
    z = z0 + MONITOR_LIFT
    fx.bx(s, -MONITOR_W / 2, -MONITOR_T, MONITOR_W / 2, 0, z, z + MONITOR_H, "black", m, model)
    bz = SCREEN_BEZEL / 2
    fx.bx(s, -MONITOR_W / 2 + bz, 0, MONITOR_W / 2 - bz, H["DIFFUSER_T"], z + bz, z + MONITOR_H - bz, "screen", m,
          model, SR.FLAG_DECOR)


# ---------------------------------------------------------------- floating groups (s at the group's centre, +b open)
class Group:
    """A floating group's footprint (gw along a, gd along b) and its builder fn(fx, s, model)."""

    def __init__(self, name, gw, gd, fn, turn=True):
        self.name, self.gw, self.gd, self.fn, self.turn = name, gw, gd, fn, turn


def lounge_group(H, n, arms, with_lamp=True):
    """A sofa of n seats facing +b across a low table, `arms` (0 or 2) armchairs at the table's ends facing in, a rug
    under the seats' fronts and (with_lamp) a floor lamp by the sofa's end."""
    arm = H["SOFA_ARM_W"]
    sl, sd = n * H["SEAT_PITCH"] + 2 * arm, H["SOFA_BACK_T"] + LOUNGE_SEAT_D
    aw, ad = H["CHAIR_W"] + 2 * arm, sd
    tl = max(LOW_TABLE_L, (n - 1) * H["SEAT_PITCH"])
    bs = -(LOW_TABLE_D / 2 + SEAT_GAP + sd / 2)
    ax = tl / 2 + SEAT_GAP + ad / 2
    half = max(sl / 2 + (LAMP_BASE + ITEM_GAP if with_lamp else 0), ax + ad / 2 if arms else 0)
    front = aw / 2 if arms else LOW_TABLE_D / 2
    gd = front - (bs - sd / 2)
    b_mid = (front + bs - sd / 2) / 2

    def fn(fx, s, model):
        c = s.sub(0, -b_mid)  # the table's centre
        low_table(fx, c, model, tl, LOW_TABLE_D)
        sofa(fx, c.sub(0, bs), model, n, H["SEAT_PITCH"])
        if arms:
            for k in (-1, 1):
                sofa(fx, c.sub(k * ax, 0, 90 if k > 0 else -90), model, 1, H["CHAIR_W"], "leather", H["CLUB_BACK_H"])
        ra = ax if arms else sl / 2
        rug(fx, c, model, -ra, bs, ra, front)
        if with_lamp:
            lamp(fx, c.sub(sl / 2 + ITEM_GAP / 2 + LAMP_BASE / 2, bs - sd / 2 + LAMP_BASE / 2), model)
        fx.downlight(c, 0, 0, model)
        if n > 2:
            fx.downlight(c, 0, bs, model)

    return Group("lounge%d_%d%s" % (n, arms, "" if with_lamp else "c"), 2 * half, gd, fn)


def dining_group(H, k, top="oak"):
    """A table with k chairs a side facing it across its long sides."""
    cw, cg, cd = H["CHAIR_W"], H["CHAIR_GAP"], H["CHAIR_DEPTH"]
    tl = k * cw + (k + 1) * cg
    gd = DINING_TABLE_D + 2 * (cg + cd)

    def fn(fx, s, model):
        table(fx, s, model, tl, DINING_TABLE_D, top)
        for side in (-1, 1):
            for i in range(k):
                a = -tl / 2 + cg + cw / 2 + i * (cw + cg)
                b = side * (DINING_TABLE_D / 2 + cg + cd / 2)
                chair(fx, s.sub(a, b, 0 if side < 0 else 180), model, back_top=H["SEAT_Z"] + H["STOOL_BACK_H"] * 2)
        fx.downlight(s, 0, 0, model)

    return Group("dining%d" % k, tl, gd, fn)


def changing_group(H, n):
    """A double-sided row of n lockers a side, back to back along a, with a bench on each side facing it."""
    gd = 2 * (LOCKER_D + LOCKER_GAP + BENCH_D)
    gw = n * LOCKER_W

    def fn(fx, s, model):
        for side in (-1, 1):
            row = s.sub(0, side * LOCKER_D / 2, 0 if side > 0 else 180)
            lockers(fx, row.sub(0, -LOCKER_D / 2), model, gw, "wood")
            bench = s.sub(0, side * (LOCKER_D + LOCKER_GAP + BENCH_D / 2), 180 if side > 0 else 0)
            _bench(fx, bench, model, gw - 2 * BENCH_END)
            fx.downlight(s, 0, side * (LOCKER_D + LOCKER_GAP), model)

    return Group("changing%d" % n, gw, gd, fn)


def bench_group(H, double):
    """A free-standing changing bench BENCH_L long (two back to back when double) between locker rows."""
    gd = BENCH_D * (2 if double else 1)

    def fn(fx, s, model):
        if double:
            for k in (-1, 1):
                _bench(fx, s.sub(0, k * BENCH_D / 2, 0 if k > 0 else 180), model, BENCH_L)
        else:
            _bench(fx, s, model, BENCH_L)
        fx.downlight(s, 0, 0, model)

    return Group("bench%d" % (2 if double else 1), BENCH_L, gd, fn)


def _bench(fx, s, model, l):
    """A backless bench l long facing +b: a walnut plinth and Seats SEAT_PITCH long."""
    H = fx.H
    m = fx.meta("bench")
    n = max(1, int(l // H["SEAT_PITCH"]))
    sz, ct, bi = H["SEAT_Z"], H["CUSHION_T"], H["BASE_INSET"]
    fx.bx(s, -l / 2 + bi, -BENCH_D / 2 + bi, l / 2 - bi, BENCH_D / 2 - bi, 0, sz - ct, "wood", m, model)
    for i in range(n):
        a0 = -l / 2 + i * l / n
        fx.bx(s, a0, -BENCH_D / 2, a0 + l / n, BENCH_D / 2, sz - ct, sz, "seat", m, model, SR.FLAG_SEAT)


def tiers_group(H, n):
    """The show control's tiered consoles, facing the screens at +b: a row of n console desks (two monitors each,
    office chairs), a TIER_GAP walkway, then a tier one riser up holding the lighting desk and the sound desk (faders,
    two operators each) and the producer's glazed booth at its end (glass on its front and both sides in Black
    mullions, open at the back onto the tier's walkway; a console, its chair)."""
    pitch = DESK_L + DESK_GAP
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    mu = H["MULLION"]
    row1 = n * pitch - DESK_GAP
    ctrl = 2 * CTRL_L + DESK_GAP
    booth = DESK_L + 2 * DESK_GAP + 2 * mu
    row2 = ctrl + DESK_GAP + booth
    gw = max(row1, row2)
    r1, r2 = DESK_D + zone, DESK_D + zone + PLATFORM_BACK
    gd = r1 + TIER_GAP + r2

    def fn(fx, s, model):
        for i in range(n):
            a = -row1 / 2 + DESK_L / 2 + i * pitch
            _console(fx, s.sub(a, gd / 2 - DESK_D / 2), model, DESK_L, 2)
            chair(fx, s.sub(a, gd / 2 - r1 + H["CHAIR_DEPTH"] / 2), model, office=True)
            if i % 2 == 0:
                fx.downlight(s, a + pitch / 2 if i + 1 < n else a, gd / 2 - DESK_D, model)
        p = s.sub(0, -gd / 2 + r2 / 2)
        _platform(fx, p, model, gw, r2)
        top = p.sub(0, 0, 0, H["STAIR_RISER"])
        x0 = -row2 / 2
        for k in range(2):
            a = x0 + CTRL_L / 2 + k * (CTRL_L + DESK_GAP)
            _console(fx, top.sub(a, r2 / 2 - DESK_D / 2), model, CTRL_L, 2, faders=FADERS)
            for j in (-1, 1):
                chair(fx, top.sub(a + j * CTRL_L / 4, r2 / 2 - DESK_D - zone + H["CHAIR_DEPTH"] / 2), model,
                      office=True)
            fx.downlight(top, a, r2 / 2 - DESK_D, model)
        _glazed_booth(fx, top, model, x0 + ctrl + DESK_GAP, booth, r2)

    return Group("tiers%d" % n, gw, gd, fn, turn=False)


def _glazed_booth(fx, s, model, a0, bw, depth):
    """The producer's booth on the tier from a0, bw wide, filling the tier's depth less its back walkway: glass
    panes (GLASS_T) on the front and both sides between Black mullions, to under the ceiling services; a console
    behind the front glass facing the screens and its chair; a downlight."""
    H = fx.H
    mu, gt = H["MULLION"], H["GLASS_T"]
    top = fx.h - s.z - H["RECESS"] * 3  # why: under the ceiling services' deepest piece, a shadow gap at the lining
    m = fx.meta("booth")
    a1, bf, bb = a0 + bw, depth / 2, -depth / 2 + PLATFORM_BACK
    for a in (a0, a1 - mu):
        for b in (bf - mu, bb):
            fx.bx(s, a, b, a + mu, b + mu, 0, top, "black", m, model)
        fx.bx(s, a + (mu - gt) / 2, bb + mu, a + (mu + gt) / 2, bf - mu, 0, top, "glass", m, model)
    fx.bx(s, a0 + mu, bf - (mu + gt) / 2, a1 - mu, bf - (mu - gt) / 2, 0, top, "glass", m, model)
    ac = (a0 + a1) / 2
    _console(fx, s.sub(ac, bf - mu - DESK_GAP / 2 - DESK_D / 2), model, DESK_L, 2)
    chair(fx, s.sub(ac, bf - mu - DESK_GAP / 2 - DESK_D - H["CHAIR_GAP"] - H["CHAIR_DEPTH"] / 2), model,
          office=True)
    fx.downlight(s, ac, (bf + bb) / 2, model)


def _platform(fx, s, model, gw, gd):
    """A tier one riser high over the group's footprint, a glow nosing along its front and back edges."""
    H = fx.H
    m = fx.meta("tier")
    r = H["STAIR_RISER"]
    fx.bx(s, -gw / 2, -gd / 2, gw / 2, gd / 2, 0, r, "floor", m, model)
    for k in (-1, 1):
        b = k * (gd / 2 + H["DIFFUSER_T"] / 2)
        fx.bx(s, -gw / 2, b - H["DIFFUSER_T"] / 2, gw / 2, b + H["DIFFUSER_T"] / 2, r - H["GLOW_W"], r, "glow", m,
              model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)


def _console(fx, s, model, l, monitors, faders=0):
    """A console desk centred on s, its operator at -b: the desk (modesty panel toward +b), a sloped control surface
    rising to +b, an LED line before it, monitors at its far edge, a floor box under it; `faders` caps in a bank."""
    H = fx.H
    ds = s.sub(0, 0, 180)  # the desk's own frame faces its operator
    z1 = desk(fx, ds, model, l, DESK_D, "black", "black")
    m = fx.meta("console")
    far = DESK_D / 2
    mon_b = far - MONITOR_T * 2
    fx.wedge(s, -l / 2 + PANEL_T, -far + PANEL_T, l / 2 - PANEL_T, mon_b - MONITOR_T * 3, z1, z1 + CONSOLE_H, "hood",
             m, model, high_front=True)
    fx.bx(s, -l / 2 + PANEL_T, -far, l / 2 - PANEL_T, -far + PANEL_T, z1, z1 + H["DIFFUSER_T"], "led", m, model,
          SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
    for i in range(monitors):
        a = -l / 2 + (i + 0.5) * l / monitors
        monitor(fx, s.sub(a, mon_b, 180), model, z1)
    for i in range(faders):
        a = -l / 2 + PANEL_T + (i + 0.5) * (l - 2 * PANEL_T) / faders
        fx.bx(s, a - H["RECESS"], -far + PANEL_T * 2, a + H["RECESS"], -far + PANEL_T * 3, z1 + CONSOLE_H / 3,
              z1 + CONSOLE_H / 3 + H["RECESS"], "led", m, model, SR.FLAG_DECOR)
    fx.bx(s, -FLOOR_BOX / 2, -FLOOR_BOX / 2, FLOOR_BOX / 2, FLOOR_BOX / 2, 0, FLOOR_BOX_T, "steel", m, model,
          SR.FLAG_DECOR)


def office_group(H, n):
    """n pairs of desks face to face, each with its chair and a monitor."""
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    pitch = DESK_L + DESK_GAP
    gw = n * pitch - DESK_GAP
    gd = 2 * (DESK_D + zone)

    def fn(fx, s, model):
        for i in range(n):
            a = -gw / 2 + DESK_L / 2 + i * pitch
            for k in (-1, 1):
                side = s.sub(a, k * (DESK_D / 2), 0 if k > 0 else 180)
                z1 = desk(fx, side, model, DESK_L, DESK_D)
                monitor(fx, side.sub(0, -DESK_D / 2 + MONITOR_T * 3), model, z1)
                chair(fx, side.sub(0, DESK_D / 2 + zone - H["CHAIR_DEPTH"] / 2, 180), model, office=True)
            fx.downlight(s, a, 0, model)

    return Group("office%d" % n, gw, gd, fn)


def security_item(H, places):
    """The security desk against its monitor wall: `places` positions DESK_L each, a monitor per half position on
    the desk, an office chair each facing the wall, and the wall of screens (Panel lights) above."""
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    l = places * DESK_L
    wall = screens_item(H, l, H["AVATAR_H"], MON_WALL_W, 2)

    def fn(fx, s, model):
        wall.fn(fx, s, model)
        d = s.sub(0, DESK_D / 2)
        z1 = desk(fx, d, model, l, DESK_D, "floor")
        n = 2 * places
        for i in range(n):
            monitor(fx, d.sub(-l / 2 + (i + 0.5) * l / n, -DESK_D / 2 + MONITOR_T * 3), model, z1)
        for i in range(places):
            chair(fx, s.sub(-l / 2 + (i + 0.5) * DESK_L, DESK_D + zone - H["CHAIR_DEPTH"] / 2, 180), model,
                  office=True)
        fx.downlight(s, 0, DESK_D + zone / 2, model)

    return WallItem(SCREENS, l, DESK_D + zone, fn)


def couch_group(H, with_stool=True):
    """The examination couch, with a stool beside its head end (with_stool)."""
    gw = COUCH_L + (ITEM_GAP + 2 * H["STOOL_HALF"] if with_stool else 0)

    def fn(fx, s, model):
        c = s.sub(-gw / 2 + COUCH_L / 2, 0)
        m = fx.meta("couch")
        zs, ct, bi = H["BAR_SEAT_Z"], H["CUSHION_T"], H["BASE_INSET"]
        fx.bx(c, -COUCH_L / 2 + bi, -COUCH_W / 2 + bi, COUCH_L / 2 - bi, COUCH_W / 2 - bi, 0, zs - ct, "steel", m,
              model)
        cw = H["CHAIR_W"]
        fx.bx(c, -COUCH_L / 2, -COUCH_W / 2, -cw / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model)
        fx.bx(c, -cw / 2, -COUCH_W / 2, cw / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model, SR.FLAG_SEAT)
        fx.bx(c, cw / 2, -COUCH_W / 2, COUCH_L / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model)
        fx.wedge(c, -COUCH_L / 2, -COUCH_W / 2, -COUCH_L / 2 + cw, COUCH_W / 2, zs, zs + ct, "linen", m, model,
                 SR.FLAG_DECOR)
        if with_stool:
            stool(fx, s.sub(gw / 2 - H["STOOL_HALF"], 0, 90), model, H["SEAT_Z"], back=False)
        fx.downlight(s, 0, 0, model)

    return Group("couch" if with_stool else "couchonly", gw, COUCH_W, fn)


def plan_table_group(H):
    def fn(fx, s, model):
        table(fx, s, model, PLAN_TABLE_L, PLAN_TABLE_D, "oak", H["COUNTER_Z"])
        m = fx.meta("drawing")
        z = H["COUNTER_Z"]
        fx.bx(s, -PLAN_TABLE_L / 3, -PLAN_TABLE_D / 3, PLAN_TABLE_L / 3, PLAN_TABLE_D / 3, z, z + H["RUG_T"],
              "ceramic", m, model, SR.FLAG_DECOR)
        fx.downlight(s, 0, 0, model, LIGHT_WALK)

    return Group("plantable", PLAN_TABLE_L, PLAN_TABLE_D, fn)


# ---------------------------------------------------------------- wall pieces (s at the piece's middle on the wall
# line, FIT_OFF out from the face; b from 0 at the wall side to `depth` into the room)
class WallItem:
    def __init__(self, name, length, depth, fn):
        self.name, self.length, self.depth, self.fn = name, length, depth, fn
        self.optional = False


def opt(item):
    """A wall piece the room takes only where a wall already in use has room (never opening a bare wall)."""
    item.optional = True
    return item


def lockers(fx, s, model, l, fin="steel"):
    """A run of lockers l long, LOCKER_D deep (b 0 to LOCKER_D): bodies, a brass pull and a grate vent each."""
    H = fx.H
    n = max(1, int(round(l / LOCKER_W)))
    lw = l / n
    top = min(LOCKER_H, fx.top)
    m = fx.meta("lockers")
    for i in range(n):
        a0 = -l / 2 + i * lw
        fx.bx(s, a0, 0, a0 + lw, LOCKER_D, 0, top, fin, m, model)
        fx.bx(s, a0 + lw - 3 * H["RECESS"], LOCKER_D, a0 + lw - 2 * H["RECESS"], LOCKER_D + H["RECESS"],
              H["COUNTER_Z"] - H["BRASS_LINE"], H["COUNTER_Z"] + H["BRASS_LINE"], "trim", m, model, SR.FLAG_DECOR)
        fx.bx(s, a0 + 2 * H["RECESS"], LOCKER_D, a0 + lw - 4 * H["RECESS"], LOCKER_D + H["RECESS"] / 2,
              top - 2 * H["BRASS_LINE"], top - H["BRASS_LINE"], "grate", m, model, SR.FLAG_DECOR)


def bar_item(H, l):
    depth = H["BAR_DEPTH"] + H["BAR_STOOL_SET"] + H["STOOL_HALF"]

    def fn(fx, s, model):
        H = fx.H
        bd, tt, cz = H["BAR_DEPTH"], H["TABLE_TOP_T"], H["COUNTER_Z"]
        over = H["KICK_D"] * 2
        m = fx.meta("bar")
        fx.bx(s, -l / 2, 0, l / 2, bd - over - H["KICK_D"], 0, H["KICK_H"], "hood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd - over, H["KICK_H"], cz - tt, "wood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, cz - tt, cz, "floor", m, model)
        fx.bx(s, -l / 2, bd - over, l / 2, bd - over + H["BRASS_LINE_D"], cz - tt - 2 * H["BRASS_LINE"],
              cz - tt - H["BRASS_LINE"], "trim", m, model, SR.FLAG_DECOR)
        fx.rail(s, -l / 2, l / 2, bd - over / 2, H["FOOTREST_Z"], H["ROD"], "trim", m, model, SR.FLAG_DECOR)
        _mirror_run(fx, s, model, l, cz + MIRROR_GAP)
        n = max(1, int(l // H["STOOL_PITCH"]))
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            stool(fx, s.sub(a, bd + H["BAR_STOOL_SET"], 180), model, H["BAR_SEAT_Z"])
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, bd + H["BAR_STOOL_SET"], model)

    return WallItem("bar", l, depth, fn)


def _pitch_points(l, pitch):
    n = max(1, int(round(l / pitch)))
    return [-l / 2 + (i + 0.5) * l / n for i in range(n)]


def _mirror_run(fx, s, model, l, z0):
    """A mirror (decor, Water) along the wall over a counter, MIRROR_H high under the coves."""
    H = fx.H
    m = fx.meta("mirror")
    z1 = min(z0 + MIRROR_H, fx.top)
    fx.bx(s, -l / 2, 0, l / 2, H["MIRROR_T"], z0, z1, "mirror", m, model, SR.FLAG_DECOR)


def makeup_item(H, l):
    depth = H["RR_VANITY_D"] + H["CHAIR_GAP"] + 2 * H["STOOL_HALF"]

    def fn(fx, s, model):
        H = fx.H
        vd, tt = H["RR_VANITY_D"], H["TABLE_TOP_T"]
        z1 = H["TABLE_TOP_Z"] + tt
        m = fx.meta("makeup")
        fx.bx(s, -l / 2, 0, l / 2, vd - H["KICK_D"], 0, z1 - tt, "wood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, vd, z1 - tt, z1, "floor", m, model)
        n = max(1, int(l // MAKEUP_PITCH))
        mt, gw = H["MIRROR_T"], H["GLOW_W"]
        z0, zt = z1 + MIRROR_GAP, min(z1 + MIRROR_GAP + MIRROR_H, fx.top)
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            fx.bx(s, a - MAKEUP_MIRROR_W / 2, 0, a + MAKEUP_MIRROR_W / 2, mt, z0, zt, "mirror", m, model,
                  SR.FLAG_DECOR)
            for k in (-1, 1):  # the bulbs: a Glow strip each side, proud of the glass
                c = a + k * (MAKEUP_MIRROR_W / 2 + H["RECESS"] + gw / 2)
                fx.bx(s, c - gw / 2, 0, c + gw / 2, 2 * mt, z0, zt, "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
            stool(fx, s.sub(a, vd + H["CHAIR_GAP"] + H["STOOL_HALF"], 180), model, H["SEAT_Z"])
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, vd + H["CHAIR_GAP"] + H["STOOL_HALF"], model)

    return WallItem("makeup", l, depth, fn)


def fridge_item(vending=False):
    w_, d_, h_ = (VEND_W, VEND_D, VEND_H) if vending else (FRIDGE_W, FRIDGE_D, FRIDGE_H)

    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("vending" if vending else "fridge")
        top = min(h_, fx.top)
        fx.bx(s, -w_ / 2, 0, w_ / 2, d_, 0, top, "black" if vending else "steel", m, model)
        b = SCREEN_BEZEL
        fx.bx(s, -w_ / 2 + b, d_, w_ / 2 - b, d_ + H["DIFFUSER_T"], H["KICK_H"] + b, top - b, "led" if vending else
              "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
        fx.bx(s, -w_ / 2 + b, d_ + H["DIFFUSER_T"], w_ / 2 - b, d_ + H["DIFFUSER_T"] + H["GLASS_T"], H["KICK_H"] + b,
              top - b, "glass", m, model, SR.FLAG_DECOR)
        fx.bx(s, w_ / 2 - 2 * b, d_ + H["DIFFUSER_T"] + H["GLASS_T"], w_ / 2 - b,
              d_ + H["DIFFUSER_T"] + H["GLASS_T"] + H["RECESS"], H["COUNTER_Z"] - PULL_L / 2,
              H["COUNTER_Z"] + PULL_L / 2, "trim", m,
              model, SR.FLAG_DECOR)

    return WallItem("vending" if vending else "fridge", w_, d_ + PROUD, fn)


def coat_rail_item(l=COAT_RAIL_L):
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("coatrail")
        b = COAT_RAIL_D / 2
        top = min(COAT_RAIL_H, fx.top)
        for k in (-1, 1):
            a = k * (l / 2 - POST / 2)
            fx.bx(s, a - POST / 2, 0, a + POST / 2, COAT_RAIL_D, 0, POST, "trim", m, model)
            fx.bx(s, a - POST / 2, b - POST / 2, a + POST / 2, b + POST / 2, POST, top, "trim", m, model)
        fx.rail(s, -l / 2 + POST, l / 2 - POST, b, top - POST, H["ROD"] / 2, "trim", m, model)
        n = int((l - 4 * POST) // COAT_PITCH)
        tones = ("seat", "leather", "linen")
        for i in range(n):
            a = -l / 2 + 2 * POST + (i + 0.5) * (l - 4 * POST) / n
            fx.bx(s, a - COAT_T / 2, b - COAT_RAIL_D / 2 + POST, a + COAT_T / 2, b + COAT_RAIL_D / 2 - POST,
                  top - POST - H["ROD"] / 4 - COAT_L, top - POST - H["ROD"] / 4, tones[i % len(tones)], m, model,
                  SR.FLAG_DECOR)

    return WallItem("coatrail", l, COAT_RAIL_D, fn)


def decks_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("decks")
        cz, tt = H["COUNTER_Z"], H["TABLE_TOP_T"]
        fx.bx(s, -DECKS_L / 2, 0, DECKS_L / 2, DECKS_D - H["KICK_D"], 0, cz - tt, "black", m, model)
        fx.bx(s, -DECKS_L / 2, 0, DECKS_L / 2, DECKS_D, cz - tt, cz, "floor", m, model)
        bc = DECKS_D / 2
        for k in (-1, 1):  # two decks, each with its platter
            a = k * (MIXER_W / 2 + H["RECESS"] + CDJ_W / 2)
            fx.bx(s, a - CDJ_W / 2, bc - CDJ_D / 2, a + CDJ_W / 2, bc + CDJ_D / 2, cz, cz + CDJ_H, "hood", m, model,
                  SR.FLAG_DECOR)
            fx.post(s, a, bc, cz + CDJ_H, cz + CDJ_H + H["RECESS"], PLATTER_D, "grate", m, model, SR.FLAG_DECOR)
        fx.bx(s, -MIXER_W / 2, bc - CDJ_D / 2, MIXER_W / 2, bc + CDJ_D / 2, cz, cz + MIXER_H, "hood", m, model,
              SR.FLAG_DECOR)
        for k in (-1, 1):
            fx.bx(s, k * MIXER_W / 4 - H["RECESS"], bc, k * MIXER_W / 4 + H["RECESS"], bc + 2 * H["RECESS"],
                  cz + MIXER_H, cz + MIXER_H + H["RECESS"], "led", m, model, SR.FLAG_DECOR)
        # headphones on the table's end: a band and two cups
        hx = DECKS_L / 2 - CDJ_W / 2
        fx.rail(s, hx - CDJ_W / 3, hx + CDJ_W / 3, bc, cz + CDJ_H, H["ROD"] / 2, "hood", m, model, SR.FLAG_DECOR)
        for k in (-1, 1):
            fx.post(s, hx + k * CDJ_W / 3, bc, cz, cz + CDJ_H, CUP_D, "hood", m, model, SR.FLAG_DECOR)

    return WallItem("decks", DECKS_L, DECKS_D, fn)


def mirror_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("fullmirror")
        z0, z1 = H["KICK_H"], min(H["KICK_H"] + 2 * MIRROR_H, fx.top)
        fx.bx(s, -FULL_MIRROR_W / 2, 0, FULL_MIRROR_W / 2, POST, z0, z1, "wood", m, model)
        fx.bx(s, -FULL_MIRROR_W / 2 + POST, POST, FULL_MIRROR_W / 2 - POST, POST + H["MIRROR_T"], z0 + POST, z1 - POST,
              "mirror", m, model, SR.FLAG_DECOR)
        for k in (-1, 1):
            a = k * (FULL_MIRROR_W / 2 - POST / 2)
            fx.bx(s, a - H["GLOW_W"] / 2, POST, a + H["GLOW_W"] / 2, POST + 2 * H["MIRROR_T"], z0 + POST, z1 - POST,
                  "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)

    return WallItem("fullmirror", FULL_MIRROR_W, POST + PROUD, fn)


def shelves_item(l):
    def fn(fx, s, model):
        m = fx.meta("shelves")
        top = min(SHELF_H, fx.top)
        for k in (-1, 1):
            a = k * (l / 2 - POST / 2)
            fx.bx(s, a - POST / 2, 0, a + POST / 2, SHELF_D, 0, top, "wood", m, model)
        step = top / SHELF_BOARDS
        for i in range(SHELF_BOARDS):
            z = i * step + POST
            fx.bx(s, -l / 2 + POST, 0, l / 2 - POST, SHELF_D, z - POST, z, "wood", m, model)
            if i > 0:
                tones = ("black", "linen", "leather")
                n = int((l - 2 * POST) // (BINDER_W * 3))
                for j in range(0, n, 2):
                    a = -l / 2 + POST + (j + 0.5) * BINDER_W * 3
                    fx.bx(s, a - BINDER_W, POST, a + BINDER_W, SHELF_D - POST, z, z + step * 2 / 3,
                          tones[(i + j) % len(tones)], m, model, SR.FLAG_DECOR)

    return WallItem("shelves", l, SHELF_D, fn)


def cabinets_item(l):
    def fn(fx, s, model):
        H = fx.H
        n = max(1, int(round(l / CABINET_W)))
        cw = l / n
        top = min(CABINET_H, fx.top)
        m = fx.meta("cabinets")
        for i in range(n):
            a0 = -l / 2 + i * cw
            fx.bx(s, a0, 0, a0 + cw, CABINET_D, 0, top, "ceramic", m, model)
            fx.bx(s, a0 + POST, CABINET_D, a0 + cw - POST, CABINET_D + H["GLASS_T"], H["COUNTER_Z"], top - POST,
                  "glass", m, model, SR.FLAG_DECOR)
            fx.bx(s, a0 + cw - 2 * POST, CABINET_D + H["GLASS_T"], a0 + cw - POST,
                  CABINET_D + H["GLASS_T"] + H["RECESS"], H["COUNTER_Z"] - PULL_L / 2, H["COUNTER_Z"] + PULL_L / 2,
                  "trim", m, model,
                  SR.FLAG_DECOR)

    return WallItem("cabinets", l, CABINET_D + PROUD, fn)


def sink_item(H):
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("sink")
        vd, vz, tt = H["RR_VANITY_D"], H["RR_VANITY_Z"], H["TABLE_TOP_T"]
        fx.bx(s, -SINK_L / 2, 0, SINK_L / 2, vd - H["KICK_D"], 0, vz - tt, "ceramic", m, model)
        fx.bx(s, -SINK_L / 2, 0, SINK_L / 2, vd, vz - tt, vz, "floor", m, model)
        fx.bx(s, -BASIN / 2, vd / 2 - BASIN / 2 + H["TAP"] / 2, BASIN / 2, vd / 2 + BASIN / 2 - H["TAP"] / 2, vz,
              vz + H["RECESS"], "steel", m, model, SR.FLAG_DECOR)
        fx.bx(s, -H["TAP"] / 2, H["RECESS"], H["TAP"] / 2, H["RECESS"] + H["TAP"], vz, vz + H["TAP_H"], "steel", m,
              model, SR.FLAG_DECOR)
        _mirror_run(fx, s, model, SINK_L, vz + MIRROR_GAP + H["TAP_H"])

    return WallItem("sink", SINK_L, H["RR_VANITY_D"] + PROUD, fn)


def key_cabinet_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("keycabinet")
        fx.bx(s, -KEY_CAB_W / 2, 0, KEY_CAB_W / 2, KEY_CAB_D, KEY_CAB_Z, KEY_CAB_Z + KEY_CAB_H, "steel", m, model)
        fx.bx(s, -KEY_CAB_W / 2 + POST, KEY_CAB_D, KEY_CAB_W / 2 - POST, KEY_CAB_D + H["GLASS_T"], KEY_CAB_Z + POST,
              KEY_CAB_Z + KEY_CAB_H - POST, "glass", m, model, SR.FLAG_DECOR)

    return WallItem("keycabinet", KEY_CAB_W, KEY_CAB_D + PROUD, fn)


def screens_item(H, l, z0, cols_w, rows, with_clock=False):
    """A wall of screens l long from z0 to the top: rows of dark glass panels in Black frames with an LED line on each
    lower bezel and a Panel light on each face; a show clock at the run's end when with_clock."""
    def fn(fx, s, model):
        H = fx.H
        top = fx.top
        run = l - (CLOCK_W + ITEM_GAP if with_clock else 0)
        n = max(1, int(run // cols_w))
        pw, ph = run / n, (top - z0) / rows
        bz = SCREEN_BEZEL
        a_first = -l / 2
        for r in range(rows):
            for c in range(n):
                m = fx.meta("screen")
                a0, z = a_first + c * pw, z0 + r * ph
                fx.bx(s, a0, 0, a0 + pw, SCREEN_D, z, z + ph, "black", m, model)
                face = fx.bx(s, a0 + bz, SCREEN_D, a0 + pw - bz, SCREEN_D + H["DIFFUSER_T"], z + bz, z + ph - bz,
                             "screen", m, model, SR.FLAG_DECOR)
                fx.light(face, LIGHT_PANEL, FACE_FRONT)
                fx.bx(s, a0 + bz, SCREEN_D, a0 + pw - bz, SCREEN_D + H["DIFFUSER_T"] / 2, z + bz / 4, z + bz * 3 / 4,
                      "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
        if with_clock:
            _clock(fx, s.sub(l / 2 - CLOCK_W / 2, 0), model, z0 + (top - z0) / 2)

    return WallItem(SCREENS, l, SCREEN_D + PROUD, fn)


def _clock(fx, s, model, zc):
    """The show clock: a Black housing with four LED digit blocks and a colon."""
    H = fx.H
    m = fx.meta("clock")
    fx.bx(s, -CLOCK_W / 2, 0, CLOCK_W / 2, CLOCK_D, zc - CLOCK_H / 2, zc + CLOCK_H / 2, "black", m, model)
    dw = (CLOCK_W - 2 * SCREEN_BEZEL) / (CLOCK_DIGITS + 1)
    for i in range(CLOCK_DIGITS):
        k = i if i < CLOCK_DIGITS // 2 else i + 1
        a = -CLOCK_W / 2 + SCREEN_BEZEL + (k + 0.5) * dw
        fx.bx(s, a - dw / 3, CLOCK_D, a + dw / 3, CLOCK_D + H["DIFFUSER_T"], zc - CLOCK_H / 3, zc + CLOCK_H / 3, "led",
              m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
    for k in (-1, 1):
        fx.bx(s, -H["RECESS"], CLOCK_D, H["RECESS"], CLOCK_D + H["DIFFUSER_T"], zc + k * CLOCK_H / 6 - H["RECESS"],
              zc + k * CLOCK_H / 6 + H["RECESS"], "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)


def racks_item(l):
    def fn(fx, s, model):
        H = fx.H
        n = max(1, int(l // RACK_W))
        top = min(RACK_H, fx.top)
        for i in range(n):
            m = fx.meta("rack")
            a0 = -l / 2 + i * l / n
            a1 = a0 + l / n
            fx.bx(s, a0, 0, a1, RACK_D, 0, top, "black", m, model)
            fx.bx(s, a0 + POST, RACK_D, a1 - POST, RACK_D + H["DIFFUSER_T"], POST, top - POST, "grate", m, model,
                  SR.FLAG_DECOR)
            for r in range(RACK_LEDS):
                z = top - POST - (r + 1) * (top - 2 * POST) / (RACK_LEDS + 1)
                fx.bx(s, a0 + 2 * POST, RACK_D + H["DIFFUSER_T"], a1 - 2 * POST, RACK_D + 2 * H["DIFFUSER_T"], z,
                      z + H["DIFFUSER_T"], "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)

    return WallItem(RACKS, l, RACK_D + PROUD, fn)


def servery_item(H, l):
    def fn(fx, s, model):
        H = fx.H
        bd, cz, tt = H["BAR_DEPTH"], H["COUNTER_Z"], H["TABLE_TOP_T"]
        m = fx.meta("servery")
        fx.bx(s, -l / 2, 0, l / 2, bd - H["KICK_D"], 0, H["KICK_H"], "hood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, H["KICK_H"], cz - tt, "steel", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, cz - tt, cz, "steel", m, model)
        n = max(1, int(l // (WELL_W + ITEM_GAP)))
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            fx.bx(s, a - WELL_W / 2, bd / 4, a + WELL_W / 2, bd * 3 / 4, cz, cz + H["RECESS"], "grate", m, model,
                  SR.FLAG_DECOR)
        fx.bx(s, -l / 2 + POST, bd - POST, l / 2 - POST, bd - POST + H["GLASS_T"], cz + SNEEZE_H - POST,
              cz + SNEEZE_H, "glass", m, model, SR.FLAG_DECOR)
        for a in (-l / 2 + POST / 2, l / 2 - POST / 2):
            fx.bx(s, a - POST / 2, bd - POST, a + POST / 2, bd, cz, cz + SNEEZE_H, "steel", m, model, SR.FLAG_DECOR)
        fx.rail(s, -l / 2, l / 2, bd + H["ROD"], cz - tt - H["ROD"], H["ROD"], "steel", m, model, SR.FLAG_DECOR)
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, bd, model)

    return WallItem("servery", l, H["BAR_DEPTH"] + 2 * H["ROD"], fn)


def showers_item(H, n):
    sw, sd = H["RR_STALL_W"], H["RR_STALL_D"]
    l = n * sw

    def fn(fx, s, model):
        H = fx.H
        t, gap, top = H["RR_STALL_T"], H["RR_STALL_GAP"], min(H["RR_STALL_TOP"], fx.top)
        m = fx.meta("showers")
        for i in range(n + 1):
            a = -l / 2 + i * sw
            a0, a1 = max(-l / 2, a - t / 2), min(l / 2, a + t / 2)
            fx.bx(s, a0, 0, a1, sd, gap, top, "floor", m, model)
        head_z = H["AVATAR_H"] + SHOWER_HEAD_OVER
        for i in range(n):
            a = -l / 2 + (i + 0.5) * sw
            fx.bx(s, a - sw / 2 + t, 0, a + sw / 2 - t, sd, 0, H["RUG_T"], "floor", m, model, SR.FLAG_DECOR)
            fx.bx(s, a - H["TAP"], 0, a + H["TAP"], H["TAP"], head_z, head_z + H["TAP"], "steel",
                  m, model, SR.FLAG_DECOR)
            fx.bx(s, a - H["TAP"] / 2, 0, a + H["TAP"] / 2, H["TAP"] / 2, H["COUNTER_Z"], H["COUNTER_Z"] + H["TAP"],
                  "trim", m, model, SR.FLAG_DECOR)
            fx.rail(s, a - sw / 2 + t, a + sw / 2 - t, sd - H["ROD"], top - H["ROD"], H["ROD"] / 2, "steel", m, model,
                    SR.FLAG_DECOR)
            fx.bx(s, a - sw / 2 + t, sd - H["ROD"] * 1.5, a - sw / 6, sd - H["ROD"] / 2, gap, top - 2 * H["ROD"],
                  "linen", m, model, SR.FLAG_DECOR)
            fx.downlight(s, a, sd / 2, model, LIGHT_WALK)

    return WallItem("showers", l, sd, fn)


def lockers_item(n):
    def fn(fx, s, model):
        lockers(fx, s, model, n * LOCKER_W, "wood" if fx.kind in HWA_KINDS else "steel")

    return WallItem("lockers", n * LOCKER_W, LOCKER_D + PROUD, fn)
