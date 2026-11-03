#!/usr/bin/env python3
"""The crew rooms below the Seoul 2100 stadium (brief 42 answers 23 and 33, builder s5): the show control room under
NEEDLE's podium, the headliner's suite and the DJs' green room, the wardrobe and the artist lounge in lower HWA's
language (walnut, charcoal wool, cognac leather, brass, a Charcoal ceiling with coves), and the staff rooms (lounge,
canteen, changing, first aid, security, crew office). Python 3, stdlib only; not run by Rojo (.py). The contract: s5's
contract.md and the kit it names (seoul_below_kit.py); every helper the kit has is the kit's.

API
    ROOM_KINDS                  the Room kinds this module fits out (every other kind is skipped)
    SIGNS                       each kind's door plate, (Korean, English)
    build(ctx, layout, w, kit)  for each of layout["Rooms"] whose kind is one of ROOM_KINDS: a model named for the
                                room, kit.room_shell, then the fit-out rows into the writer w. Returns None.
    rooms_of(layout)            the layout's Room records (the one place the layout's key is read)

Files (this module is the facade the section calls; each sibling is loaded by import with this folder on sys.path)
    seoul_below_crew_base.py    the name tables, the house values read, the crew sizes, Sub and Fit
    seoul_below_crew_pieces.py  the furniture, the floating groups and the wall pieces
    seoul_below_crew_plan.py    the recipes and the planner (step 1 below)
    this file                   building a room (step 2): the shell, the pieces, the WC, coves and plates

How a room is fitted
    1. A plan (pure, room-local u, v; class Plan): the show control's screen wall, the headliner's WC in a corner,
       then the wall pieces (counters, lockers, racks, shelves, fridges, showers), each where it leaves the most for
       the seating (every candidate scored by a trial packing of the group slots), clear of every door's approach;
       then the floating groups (lounges, tables, desks, benches, the show control's tiers with the producer's
       booth) packed from the front wall, CLEAR_AISLE from every wall piece, door approach and other group,
       SPACE_BEHIND off bare walls, and moved together toward the room's middle. A required piece or group that
       finds no room warns; optional pieces (opt) and fill slots take what room is left, silently: the room's
       capacity at CLEAR_AISLE.
    2. The shell (kit.room_shell; floor cuts under the WC's partitions), then each piece's rows, the coves, the
       downlights over the seats and a bilingual plate beside every door on its corridor face.
Lights: the shell's glow lines carry HwaWalkDown; HwaDown over every seating group, bar and bench; Cove in each cove
run; Panel on each screen of a screen wall.
Seats are "S" rows where a player sits. Heights are the kit's: relative to the room's finished floor.

The suite: python3 studio/context/tests/seoul_below_crew_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)  # the sibling seoul_below_crew_* modules
import seoul_rows as SR  # noqa: E402
from seoul_below_crew_base import (  # noqa: E402
    DETAIL_KEYS, F_FRAME, F_GLOW, FACE_UP, Fit, HWA_KINDS, KIND_ARTIST, KIND_CANTEEN, KIND_CHANGING,
    KIND_FIRST_AID, KIND_GREEN, KIND_HEADLINER, KIND_OFFICE, KIND_SECURITY, KIND_SHOW, KIND_STAFF_LOUNGE,
    KIND_WARDROBE, LAYOUT_ROOMS, LIGHT_COVE, LIGHT_DOWN, LIGHT_PANEL, LIGHT_WALK, MODEL_FIT, MODEL_WALLS,
    PLAN_KEYS, R_KIND, R_NAME, ROOM_KINDS, SIDES, SIGNS, SINK_L, Sub
)
from seoul_below_crew_pieces import sink_item  # noqa: E402
from seoul_below_crew_plan import Plan, recipe  # noqa: E402

__all__ = (  # the API (module docstring) and the names its suite reads
    "build", "rooms_of", "ROOM_KINDS", "SIGNS", "HWA_KINDS", "LAYOUT_ROOMS", "KIND_SHOW", "KIND_HEADLINER",
    "KIND_GREEN", "KIND_WARDROBE", "KIND_ARTIST", "KIND_STAFF_LOUNGE", "KIND_CANTEEN", "KIND_CHANGING",
    "KIND_FIRST_AID", "KIND_SECURITY", "KIND_OFFICE", "LIGHT_DOWN", "LIGHT_WALK", "LIGHT_COVE", "LIGHT_PANEL",
)


def rooms_of(layout):
    return layout[LAYOUT_ROOMS]


def _house(kit):
    """kit.house(), which carries every house value this module reads (PLAN_KEYS, DETAIL_KEYS); a missing one is a
    kit fault, raised."""
    h = kit.house()
    missing = [n for n in PLAN_KEYS + DETAIL_KEYS if n not in h]
    if missing:
        raise KeyError("seoul_below_crew: kit.house() lacks %s" % ", ".join(missing))
    return h


# ---------------------------------------------------------------- building a room
def build(ctx, layout, w, kit):
    """Every crew room of the layout into w (module docstring)."""
    H = _house(kit)
    ids = {}
    rooms = rooms_of(layout)
    mine = [room for room in rooms if room[R_KIND] in ROOM_KINDS]
    for room in mine:
        build_room(w, kit, H, room, ids)
    if rooms and not mine:
        print("seoul_below_crew: WARN none of the layout's %d rooms has a crew kind (%s); kinds seen: %s"
              % (len(rooms), ", ".join(ROOM_KINDS), ", ".join(sorted({r[R_KIND] for r in rooms}))))


def build_room(w, kit, H, room, ids):
    """One room: its plan, shell, pieces, coves, plates. Returns the room's model index."""
    fx = Fit(w, kit, H, room, ids)
    plan = Plan(room, H)
    plan.plan(recipe(room[R_KIND], H))
    for name in plan.dropped:
        print("seoul_below_crew: WARN %s (%s): no room for %s" % (room[R_NAME], room[R_KIND], name))
    rm = w.model(room[R_NAME])
    staff = room[R_KIND] not in HWA_KINDS and room[R_KIND] != KIND_SHOW
    shell = kit.room_shell(w, room, model=rm, finishes={"wall": kit.FIN["wall"]} if staff else None,
                           lights=LIGHT_WALK, floor_cuts=plan.floor_cuts())
    fx.f = shell[F_FRAME]
    fx.glow = shell[F_GLOW]
    walls_m = w.model(MODEL_WALLS, parent=rm)
    fit_m = w.model(MODEL_FIT, parent=rm)
    for s, it in plan.walls:
        it.fn(fx, s, walls_m)
    for s, g in plan.groups:
        g.fn(fx, s, fit_m)
    for bl in plan.blocks:
        _wc(fx, plan, bl, walls_m)
    if room[R_KIND] in HWA_KINDS:
        _coves(fx, plan, shell, rm)
    _plates(fx, plan, rm)
    return rm


def _wc(fx, plan, bl, model):
    """The headliner's WC in its corner: two partitions RR_WALL thick to under the services (kit.wall, on the slab
    through the floor cut), its door (kit.door), and inside the house's WC (cistern, pan, seat ring), a vanity with a
    basin, tap and mirror, and a downlight."""
    H, kit = fx.H, fx.kit
    t = H["RR_WALL"]
    top = fx.h - H["RECESS"] * 3  # why: under the ceiling services' deepest piece, a shadow gap at the lining
    assert top > H["DOOR_OPENING_H"] + H["CASING_W"], "seoul_below_crew: %s is too low for its WC's door" % fx.name
    parts = plan.partitions(bl, t)
    ws = plan.wall_sub(bl.along)
    m = fx.meta("wc")
    for i, (line, _) in enumerate(parts):
        u0, v0, u1, v1 = line
        ops = []
        if i == 0:
            L = math.hypot(u1 - u0, v1 - v0)
            du = plan.a_of(ws, (u0, v0))
            s_open = abs(bl.door_a - du)
            ops = [(s_open, H["DOOR_W_SINGLE"], H["DOOR_OPENING_H"] + H["FINISH_T"])]
            assert 0 < s_open - H["DOOR_W_SINGLE"] / 2 and s_open + H["DOOR_W_SINGLE"] / 2 < L
        kit.wall(fx.w, fx.f, u0, v0, u1, v1, -H["FINISH_T"], top + H["FINISH_T"], t, finish=kit.FIN["wall_dark"],
                 model=model, openings=ops, meta=m)
    du, dv = ws.at(bl.door_a, bl.depth - t / 2)
    kit.door(fx.w, fx.f, du, dv, 0, H["DOOR_W_SINGLE"], ws.face - 90, model=model, wall_t=t, meta=m)
    k = 1 if bl.end < 0 else -1
    corner = bl.a0 if bl.end < 0 else bl.a1
    zf = 0.0  # the WC stands on the finished floor
    wc_s = Sub(*ws.at(corner + k * plan.off, plan.off + 2 * H["WC_W"]), (ws.face - 90 * k) % 360)
    hwc = H["WC_W"] / 2
    fx.bx(wc_s, -hwc, 0, hwc, H["WC_CISTERN_D"], zf, H["WC_CISTERN_H"], "ceramic", m, model)
    fx.bx(wc_s, -hwc, H["WC_CISTERN_D"], hwc, H["WC_D"], zf, H["SEAT_Z"] - H["WC_SEAT_T"], "ceramic", m, model)
    fx.bx(wc_s, -hwc, H["WC_CISTERN_D"], hwc, H["WC_D"], H["SEAT_Z"] - H["WC_SEAT_T"], H["SEAT_Z"], "ceramic", m,
          model)
    van = Sub(*ws.at(corner + k * plan.off, bl.depth - t - plan.off - SINK_L / 2), (ws.face - 90 * k) % 360)
    sink_item(H).fn(fx, van, model)
    fx.downlight(ws, (bl.a0 + bl.a1) / 2 - k * H["DOOR_W_SINGLE"] / 2, bl.depth / 2, model, LIGHT_WALK)


def _coves(fx, plan, shell, model):
    """HWA's coves: a Charcoal ledge COVE_DROP under the ceiling, COVE_D out from each wall, a lip rising half the drop
    at its edge, a Glow strip behind the lip with a Cove light shining up; broken at doors and blocks."""
    H = fx.H
    zl, ct, cd = fx.h - H["COVE_DROP"], H["COVE_T"], H["COVE_D"]
    for side in SIDES:
        ws = plan.wall_sub(side)
        L = plan.wall_len(side)
        inset = plan.off if side[0] == "v" else plan.off + cd + H["RECESS"]
        spans = [(-L / 2 + inset, L / 2 - inset)]
        for dside, a, wd in plan.doors:
            if dside == side:
                spans = _cut_spans(spans, a - wd / 2 - H["CASING_W"] * 2, a + wd / 2 + H["CASING_W"] * 2)
        for bl in plan.blocks:
            if bl.along == side:
                spans = _cut_spans(spans, bl.a0, bl.a1)
            elif bl.across == side:
                a_end = plan.a_of(ws, plan.wall_sub(bl.along).at(bl.end, 0))
                k = 1 if a_end < 0 else -1
                spans = _cut_spans(spans, *sorted((a_end, a_end + k * (bl.depth + cd))))
        for a0, a1 in spans:
            if a1 - a0 < 2 * cd:
                continue
            m = fx.meta("cove")
            o = plan.off + H["RECESS"]
            fx.bx(ws, a0, o, a1, o + cd - ct, zl, zl + ct, "wall_dark", m, model)
            fx.bx(ws, a0, o + cd - ct, a1, o + cd, zl, zl + H["COVE_DROP"] / 2, "wall_dark", m, model)
            strip = fx.bx(ws, a0 + ct, o + cd - ct - H["RECESS"] - H["GLOW_W"], a1 - ct, o + cd - ct - H["RECESS"],
                          zl + ct, zl + ct + H["DIFFUSER_T"], "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
            fx.light(strip, LIGHT_COVE, FACE_UP)


def _cut_spans(spans, a, b):
    out = []
    for x0, x1 in spans:
        if b <= x0 or a >= x1:
            out.append((x0, x1))
            continue
        if a > x0:
            out.append((x0, a))
        if b < x1:
            out.append((b, x1))
    return out


def _plates(fx, plan, model):
    """A bilingual plate beside each door on the wall's corridor face, at the house's plaque height, on the side with
    more wall."""
    H = fx.H
    ko, en = SIGNS[fx.kind]
    for side, a, wd in plan.doors:
        ws = plan.wall_sub(side)
        L = plan.wall_len(side)
        k = -1 if a > 0 else 1
        if abs(a + k * (wd / 2 + 2 * H["CASING_W"] + H["SIGN_WIDE_W"])) > L / 2:
            k = -k
        ac = a + k * (wd / 2 + 2 * H["CASING_W"] + H["CASING_D"] + H["SIGN_WIDE_W"] / 2)
        u, v = ws.at(ac, -H["WALL_T"])
        fx.kit.sign(fx.w, fx.f, u, v, H["PLAQUE_Z"], (ws.face + 180) % 360, ko, en, model=model,
                    width=H["SIGN_WIDE_W"], off=H["RECESS"], meta=fx.meta("plate"))
