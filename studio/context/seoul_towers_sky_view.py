#!/usr/bin/env python3
"""The sky floors' view (brief 42, s4; answer 27): seoul_towers_sky's plan bearings and its observatory, apart from the
floors' build so each module stays within the house's file size. Pure Python; rows through s1's writer.

- The towers in view from a floor (towers_in_view): context_plan's skyline (their designs' Korean and English names,
  skygarden_plan NAMES), Moonlight's own tower (on its plate's centre, named by the house's wordmark, Kit.Venues.Title)
  and the other Seoul towers (their records' names), each with its bearing and the elevation of its crown (top) from
  a telescope's eyepiece on the floor.
- Telescopes as the Sky Garden's observatory (skygarden_plan SCOPE, read, not retyped): the towers binned by
  SCOPE_STEP degrees of bearing (scope_slots), one telescope per occupied slot on the floor's scope runs (its
  guards', a design pod's end walls'; scope_spots: within the slot's arc, the spot nearest its mean bearing that
  leaves an aisle between the scope or its plate and the core, SCOPE_ROOM; else the roomiest in the arc; else the
  nearest in bearing; never within SCOPE_GAP of another; with no spot left the nearest scope serves the slot too),
  aimed at its towers' mean bearing and crown.
- A plate beside each telescope (scope_plate: the garden's post and tilted panel, PLATE_SET along the guard on the side
  away from the core) naming its towers, Korean on the upper panel and English on the lower (one Signs row each,
  NAME_JOIN between names, each name once).
A floor is any object with the sky module's Floor fields: z, key, centre, deck, scope_runs(), core_rect().

API
    sub, add, dot, norm, unit, bearing, direction, yaw_facing, angle_gap, rect_poly: plan (x, y) vector helpers
        (bearing: degrees clockwise from plan +y; yaw_facing(d): Kit.yaw's angle for a face looking along d)
    towers_in_view(ctx, floor, towers) -> [(bearing, ko, en, aim elevation, distance)], by bearing
    scope_slots(view) -> {slot: [tower, ...]}; mean_bearing(towers) -> degrees
    scope_spots(floor, view) -> [{at, inward, tangent, bearing, aim, towers}]
    cyl(rows, a, b, r, kw) -> Parts index: a cylinder from plan point a to b (x, y, z)
    telescope(rows, floor, spot, kw); scope_plate(rows, floor, spot, kw) -> (ko, en)

The suite: python3 studio/context/tests/seoul_towers_sky_test.py (through seoul_towers_sky)
"""
import math
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
from kit_source import kit_text  # noqa: E402

SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's scopes and plates
RP = LY.RP
CP = ST.CP
_WORDMARK = re.search(r'^\tTitle = "([^"]+)",\s+-- the directories\' heading', kit_text(), re.M)
if _WORDMARK is None:
    raise ValueError("seoul_towers_sky_view: Kit has no Kit.Venues.Title")

# ---------------------------------------------------------------------------------------------------- house values
MOON_KO, MOON_EN = _WORDMARK.group(1).split(" ", 1)     # the house's wordmark (Kit.Venues.Title)
PLATE_PLAN = CP["P"]["PLATE"]               # Moonlight's plate: its own tower stands on the plate's centre
OWN_TOP = CP["OWN"]["top"]                  # Moonlight's tower's top (world height, as the skyline's tops)
GROUND_Z = CP["GROUND_Z"]                   # the street's world height: a Seoul z is GROUND_Z + z
CLEAR_AISLE = RP["CLEAR_AISLE"]
RECESS = ST.kit_scalar("RECESS")
SET = ST.SET                                # Kit.Detail.COPLANAR_SET: the plate's two panels part by it
SHOE = SG["GUARD"]                          # the garden's guard shoe's width (the sky floors' guard)
SCOPE, SCOPE_SPOT = SG["SCOPE"], SG["SCOPE_SPOT"]
SCOPE_IN = SG["SCOPE_X"] - SG["GUARD"]      # the stand's centre in from the shoe's inner face
PLATE_SET, PLATE_PANEL = SG["PLATE_SET"], SG["PLATE_PANEL"]
NAMES = SG["NAMES"]                         # the skyline's designs, Korean and English

# ---------------------------------------------------------------------------------------------------- decisions
SCOPE_STEP = 15.0           # degrees of bearing a telescope serves: at NEEDLE's radius a scope and its plate (PLATE_SET
                            # and half a panel) clear the next scope's base
SCOPE_GAP = PLATE_SET + PLATE_PANEL["w"] / 2 + SCOPE["base"]   # telescopes closer than this would meet (a scope's
                            # plate beside it and the next one's base)
SCOPE_ROOM = SCOPE["tube_l"] / 2 + SCOPE["eye_l"] + 2 * RECESS + CLEAR_AISLE   # a stand this far from the core
                            # leaves an aisle between its eyepiece and the core's brass ring
SPOT_STEP = 0.5             # the telescope search's step along the guard runs
NAME_JOIN = " / "           # between tower names on one plate row (never the middle dot)
EPS = 1e-6

# ---------------------------------------------------------------------------------------------------- names
P = SR.FINISH_PALETTE
FIN_SCOPE, FIN_SCOPE_STAND = P + "Brass", P + "Fin"   # the garden's scope (Brass on a Fin stand)
FIN_PLATE, FIN_PLATE_TEXT = P + "Hood", P + "Ceramic"  # the garden's plates
SIGN_FONT, SIGN_FACE = LY.SIGN_FONT, LY.SIGN_FACE
N = dict(scope_base="ScopeBase", scope_post="ScopePost", scope_yoke="ScopeYoke", scope_tube="ScopeTube",
         scope_obj="ScopeObjective", scope_eye="ScopeEyepiece", plate_post="PlatePost", plate="Plate")

inside, ccw, poly_dist = LY.inside, LY.ccw, LY.poly_dist


# ---------------------------------------------------------------------------------------------------- plan vectors
def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def add(a, b, k=1.0):
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def norm(a):
    return math.hypot(a[0], a[1])


def unit(a):
    n = norm(a)
    if n < EPS:
        raise ValueError("seoul_towers_sky_view: a zero-length direction")
    return (a[0] / n, a[1] / n)


def bearing(d):
    """A plan direction's compass bearing, degrees clockwise from plan +y (north), in [0, 360)."""
    return math.degrees(math.atan2(d[0], d[1])) % 360


def direction(bearing):
    return (math.sin(math.radians(bearing)), math.cos(math.radians(bearing)))


def yaw_facing(d):
    """Kit.yaw's angle for a sitter or a face looking along plan direction d."""
    return math.degrees(math.atan2(d[1], d[0])) - 90


def angle_gap(a, b):
    return abs((a - b + 180) % 360 - 180)


def rect_poly(r):
    x0, y0, x1, y1 = r
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


# ---------------------------------------------------------------------------------------------------- the view
def towers_in_view(ctx, fl, towers):
    """[(bearing, ko, en, aim elevation degrees, distance)] of every tower seen from the floor: the skyline
    (context_plan TOWERS), Moonlight's own tower and the other Seoul towers, each aimed at its crown."""
    eye = GROUND_Z + fl.z + SCOPE["post_h"] + SCOPE["lift"]
    items = [(t["c"], NAMES[t["design"]][0], NAMES[t["design"]][1], t["top"]) for t in CP["TOWERS"]]
    items.append(((PLATE_PLAN / 2, PLATE_PLAN / 2), MOON_KO, MOON_EN, OWN_TOP))
    items += [(t["centre"], t["nameKo"], t["nameEn"], GROUND_Z + t["top"]) for t in towers if t["key"] != fl.key]
    out = []
    for c, ko, en, top in items:
        d = sub(c, fl.centre)
        dist = norm(d)
        out.append((bearing(d), ko, en, math.degrees(math.atan2(top - eye, dist)), dist))
    return sorted(out)


def scope_slots(view):
    """{slot: [tower, ...]}: towers binned by SCOPE_STEP of bearing."""
    slots = {}
    for t in view:
        k = int(round(t[0] / SCOPE_STEP)) % int(round(360 / SCOPE_STEP))
        slots.setdefault(k, []).append(t)
    return slots


def _meanbearing(ts):
    x = sum(math.sin(math.radians(t[0])) for t in ts)
    y = sum(math.cos(math.radians(t[0])) for t in ts)
    return math.degrees(math.atan2(x, y)) % 360


def _scope_candidates(fl):
    """(stand point, inward, tangent) every SPOT_STEP along the floor's scope runs (its guards', a design pod's end
    walls'), SCOPE_IN in from the shoe."""
    out = []
    for a, c in fl.scope_runs():
        t = unit(sub(c, a))
        inward = (-t[1], t[0])
        if dot(inward, sub(fl.centre, add(a, sub(c, a), 0.5))) < 0:   # toward the floor's middle
            inward = (t[1], -t[0])
        length = norm(sub(c, a))
        steps = max(1, int(length / SPOT_STEP))
        for i in range(steps + 1):
            p = add(add(a, t, length * i / steps), inward, SHOE / 2 + SCOPE_IN)
            sides = [d for d in (t, (-t[0], -t[1])) if inside(fl.deck, add(p, d, PLATE_SET + PLATE_PANEL["w"] / 2))]
            if len(sides) > 0:               # the plate on the deck, on the side away from the core where it can be
                out.append((p, inward, max(sides, key=lambda d: norm(sub(add(p, d, PLATE_SET), fl.centre)))))
    return out


def scope_spots(fl, view):
    """One telescope per occupied slot, within the slot's arc of bearing from the floor's centre: the spot looking
    nearest the slot's mean bearing of those leaving an aisle between the scope (or its plate, on the side away from
    the core) and the core (SCOPE_ROOM), else the roomiest in the arc, else the nearest in bearing, never within
    SCOPE_GAP of a scope already placed (with no spot left, the nearest scope serves the slot too);
    [dict(at, inward, tangent, bearing, aim, towers)]."""
    out = []
    cands = _scope_candidates(fl)
    core = ccw(rect_poly(fl.core_rect()))
    for _, ts in sorted(scope_slots(view).items()):
        b = _meanbearing(ts)
        scored = [(angle_gap(bearing(sub(p, fl.centre)), b), min(poly_dist(core, p),
                   poly_dist(core, add(p, t, PLATE_SET + PLATE_PANEL["w"] / 2))), p, i, t) for p, i, t in cands
                  if all(norm(sub(p, o["at"])) >= SCOPE_GAP for o in out)]
        if len(scored) == 0:                # no free spot left: the nearest scope serves this slot too
            o = min(out, key=lambda o: angle_gap(o["bearing"], b))
            tw = o["towers"] + ts
            o.update(towers=tw, bearing=_meanbearing(tw), aim=sum(x[3] for x in tw) / len(tw))
            continue
        arc = [x for x in scored if x[0] <= SCOPE_STEP / 2]
        roomy = [x for x in arc if x[1] >= SCOPE_ROOM]
        if len(roomy) > 0:
            pick = min(roomy, key=lambda x: x[0])
        elif len(arc) > 0:
            pick = max(arc, key=lambda x: x[1])
        else:
            pick = min(scored, key=lambda x: x[0])
        _, _, at, inward, t = pick
        out.append(dict(at=at, inward=inward, tangent=t, bearing=b, aim=sum(x[3] for x in ts) / len(ts), towers=ts))
    return out


def cyl(rows, a, b, r, kw):
    """A cylinder from plan point a to b (x, y, z), radius r."""
    d = TR.sub(b, a)
    length = TR.length(d)
    c = TR.scale(TR.add(a, b), 0.5)
    yaw = math.degrees(math.atan2(d[1], d[0]))
    pitch = math.degrees(math.asin(max(-1.0, min(1.0, d[2] / length))))
    return rows.cyl(c[0], c[1], c[2], length, 2 * r, 2 * r, yaw, pitch, **kw)


def telescope(rows, fl, spot, kw):
    """The garden's pedestal telescope at spot, its tube along the slot's bearing raised to its towers' crowns."""
    x, y = spot["at"]
    z = fl.z
    sc = dict(kw, finish=FIN_SCOPE_STAND, flags="")
    rows.name(rows.box(x, y, z + SCOPE["base_t"] / 2, SCOPE["base"], SCOPE["base"], SCOPE["base_t"], **sc),
              N["scope_base"])
    rows.name(cyl(rows, (x, y, z + SCOPE["base_t"]), (x, y, z + SCOPE["post_h"]), SCOPE["post_r"], sc),
              N["scope_post"])
    yk = SCOPE["yoke"]
    rows.name(rows.box(x, y, z + SCOPE["post_h"] + yk[2] / 2, yk[0], yk[1], yk[2],
                       yaw_facing(direction(spot["bearing"])), finish=FIN_SCOPE, flags="", **kw), N["scope_yoke"])
    h = direction(spot["bearing"])
    e = math.radians(spot["aim"])
    A = (h[0] * math.cos(e), h[1] * math.cos(e), math.sin(e))
    cz = z + SCOPE["post_h"] + SCOPE["lift"]
    half = SCOPE["tube_l"] / 2
    a = (x - A[0] * half, y - A[1] * half, cz - A[2] * half)
    b = (x + A[0] * half, y + A[1] * half, cz + A[2] * half)
    rows.name(cyl(rows, a, b, SCOPE["tube_r"], dict(kw, finish=FIN_SCOPE, flags="")), N["scope_tube"])
    rows.name(cyl(rows, TR.sub(b, TR.scale(A, SCOPE["ring_l"])), b, SCOPE["ring_r"], sc), N["scope_obj"])
    rows.name(cyl(rows, TR.sub(a, TR.scale(A, SCOPE["eye_l"])), a, SCOPE["eye_r"], sc), N["scope_eye"])


def scope_plate(rows, fl, spot, kw):
    """The garden's plate on its post beside the telescope (PLATE_SET along the guard), tilted up toward the reader
    who stands inward of it; the Korean row on the upper panel, the English on the lower."""
    pp = PLATE_PANEL
    c = add(spot["at"], spot["tangent"], PLATE_SET)
    t = math.radians(pp["tilt"])
    n = spot["inward"]
    zc = fl.z + pp["top"] - math.sin(t) * pp["h"] / 2
    rows.name(rows.box(c[0], c[1], (fl.z + zc - pp["t"]) / 2, pp["post"], pp["post"], zc - pp["t"] - fl.z,
                       finish=FIN_SCOPE_STAND, flags="", **kw), N["plate_post"])
    yaw = yaw_facing(n)
    roll = 90 - pp["tilt"]
    up = (-n[0] * math.cos(t), -n[1] * math.cos(t), math.sin(t))    # the panel's local +Y, tilted away from the reader
    ko = NAME_JOIN.join(dict.fromkeys(x[1] for x in spot["towers"]))   # a name once (the twin towers share one)
    en = NAME_JOIN.join(dict.fromkeys(x[2] for x in spot["towers"]))
    for text, k in ((ko, 1), (en, -1)):
        off = k * pp["h"] / 4
        part = rows.box(c[0] + up[0] * off, c[1] + up[1] * off, zc + up[2] * off, pp["w"], pp["t"], pp["h"] / 2 - SET,
                        yaw, 0.0, roll, finish=FIN_PLATE, flags="", **kw)
        rows.name(part, N["plate"])
        rows.sign(part, SIGN_FACE, text, SIGN_FONT, FIN_PLATE_TEXT)
    return ko, en
