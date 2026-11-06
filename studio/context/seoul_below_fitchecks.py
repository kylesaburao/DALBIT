#!/usr/bin/env python3
"""Seoul 2100 (brief 42), s5's Below section: the whole section's checks on the fit-out's rows (seoul_below.py is the
entry; seoul_below_checks holds the layout's).

`fit_checks(ctx, T, spans)` returns (passed, message) pairs over the Below table T (the layout's records and the
encoded rows, read back through seoul_rows.reader) and the fit-out's Parts spans per module (seoul_below_fitout):
- every Room record built by exactly one module (seoul_below_fitout.claims);
- no solid parts of two different modules overlap: a spatial hash of the parts' plan bounds (HASH_CELL studs a cell)
  gives the candidate pairs, the kit's oriented test (seoul_below_overlap) decides each;
- every part inside the levels' envelope: nothing under Lowest; nothing over the roof slab's top (Levels.RoofTop)
  but inside a space's interior zone, up to its roof (the zone's top, the lining and Levels.CorridorSlab), or inside a
  declared head, up to that head's top (a lift's: its shaft's; the TruckRamp: the dock's height bar; any other: the
  head's floor and the house's guard over it, BALUSTRADE_H and its cap rail), a riser well up to its top, the pit up to the deck's heads
  (zones and heads grown by a wall, the walls round them), or inside a Structure record's rect up to its own z1;
- nothing rises over s2's deck heads (the Heads wholly inside the Pit's ring) above the head's floor, grown by a wall,
  but the lift module's own parts (a head stop's landing and glass head): the stage spiral arrives through the deck
  and stops under it;
- every lift part at a deck stop (a Lift whose footprint, its shaft record's rect, lies inside a deck head, a stop at
  that head's floor) above the deck's floor inside the footprint grown by s2's deck trim (seoul_stadium_stage's
  TRIM_W): the deck's opening is the footprint and its trim, so nothing of the lift reaches s2's step-off lane;
- every lift's every stop has a walkable exit (exit_blockers): out of the door, a lane an aisle wide and an aisle deep
  (seoul_below_lifts.exit_lane, CLEAR_AISLE) with no collidable part of any section in it from a riser over the stop's
  floor to DOOR_H over it, and a floor at the stop's level at the lane's middle (a stop at the street excepted: its
  surface is its owner's, the street-surface check's, and the plaza's may be the district's plate, in no section);
- every model at most MODEL_CAP parts (its own parts, as SeoulRows yields after each);
- the part and light counts per module and in all against answer 39's PARTS_RANGE (under it a WARN, over it a FAIL);
- each PlateOpenings rect a kerb's width (GALLERY_GAP) clear of every tower gallery's footprint (ctx.footprints()'
  PART_GALLERY: the archive's podium galleries, none in iteration 2), and each head s4 owns inside a tower's footprint;
- every plate opening and the dock hall at least the district's SETBACK off every tower's footprint (ctx.footprints());
- every lift stop at the street flush with the surface its owner builds round the landing (the Towers' lobby floor,
  the Site's plaza): the topmost of the owner's parts under the landing's middle, within STREET_REACH of the stop.
- the dock's steps and trolley ramp at its platform's ends (seoul_below_dock.end_checks);
- every built flight's head meets a walking surface (any section's solid part whose top lies within FLUSH_TOL of the
  flight's top) at HEAD_GAP past its last riser line, at HEAD_SAMPLES points across its width (flight_head_gaps): a
  FAIL where the stair owns what it arrives on (a landing of its own at that height, or it arrives inside its well or
  under its head), a NOTE naming the flight where it arrives through its head on another section's floor;
- no two sign plates of one facing overlap, or stand within SIGN_GAP in front of each other (crowded_plates): a door
  has one plate;
- no two of the stairs' glass guards and cap rails show a face on the same plane that overlaps the other's
  (coplanar_guards: faces within PLANE_TOL of one plane, facing the same way, overlapping more than AREA_TOL);
- no stair core's block (seoul_below_pit's COMP_CORE rows) shows a face on the same plane as any section's part
  (coplanar_core, the same test).
The last four are pure (rows and records in), so the stair test drives the flights' and guards' on its own build and
the signs test the plates'.
"""
import collections
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
import seoul_below_fitout as fitout  # noqa: E402
import seoul_rows  # noqa: E402
import seoul_stadium_stage  # noqa: E402 (s2's deck: TRIM_W, the trim round each deck opening)
from seoul_below_base import AISLE, GALLERY_GAP, PARTS_RANGE, RAMP_HEAD, grow, sat_depth  # noqa: E402
from seoul_below_clear import inside  # noqa: E402
from seoul_below_overlap import OVERLAP_TOL, overlaps  # noqa: E402
from seoul_below_pit import COMP_CORE  # noqa: E402
from seoul_below_stair import (  # noqa: E402
    COMP_CAPRAIL, COMP_GUARD, FL_A, FL_B, FL_RISERS, FL_WIDTH, FL_Z1, FLIGHTS, KEY_HEAD,
)

HASH_CELL = 16.0       # why: a cell about a room bay across, so a wall's parts share few cells and a slab spans several
MODEL_CAP = 1000       # why: the brief's "about 1,000" parts a model (seoul_plan's CHUNK)
SHOW = 6               # why: offending items a FAIL line names
TOL = 1e-3             # why: rows round to 3 decimals in SeoulPlan
NEEDLE_FOUNDATION = "skyscrapers.tower_foundation.001"   # NEEDLE's raft (tower A), the archive's id
FP_NAME, FP_PART, FP_POINTS, FP_TOWER = "name", "part", "points", "tower"   # ctx.footprints() fields (the core's)
DISTRICT_SETBACK = "SETBACK"                         # district_plan.py's plaza setback name
OWNER_S4 = "s4"
STREET_TOL = 0.01      # why: a street landing's floor and its surroundings' surface agree to a hundredth of a stud
STREET_REACH = 2.0     # why: an owner's part counts as the surface round a landing when its top is this near the stop
STREET_KEYS = {"LOBBY": "Towers", "PLAZA": "Site"}   # a street stop's key -> the section whose surface it meets
# the Below table's keys these checks read
LEVELS, LOWEST, HEADS, LIFTS, PLATE = "Levels", "Lowest", "Heads", "Lifts", "PlateOpenings"
RISERS, PIT, DOCK = "Risers", "Pit", "Dock"
ROOF_TOP, CORRIDOR_SLAB, ZONES = "RoofTop", "CorridorSlab", "Zones"
STRUCTURE, STRUCTURE_RECTS = "Structure", ("Footing", "Lintels", "Columns")   # the Structure records with a rect
STAIRS, LANDINGS, WELL_KEY = "Stairs", "landings", "well"   # the Below table's stairs and a Stair record's keys
BELOW = "Below"        # this section's key in ctx.tables (seoul_plan.SECTIONS)
HEAD_GAP = 0.05        # why: a flight's head meets its landing at the riser line; this allows the rows' rounding
HEAD_SAMPLES = 5       # why: points across a flight's width, its edges and middle at quarter steps
HEAD_INSET = 0.05      # why: the edge samples sit this far inside the flight, off its guards' and walls' faces
FLUSH_TOL = 0.01       # why: flush walking surfaces agree to a hundredth of a stud (as STREET_TOL)
PLANE_TOL = 0.005      # why: faces closer than this to one plane z-fight
SIGN_GAP = 1.0         # why: a plate this near in front of another is a door's plate shown twice
SIGN_FACING_TOL = 1.0  # why: plates whose yaw differs by less than this (degrees) face the same way
AREA_TOL = 1e-3        # why: overlaps under a thousandth of a square stud are corners touching, not shown faces
GUARD_COMPONENTS = (COMP_GUARD, COMP_CAPRAIL)
_P = {c: i for i, c in enumerate(seoul_rows.FIELDS[seoul_rows.KEY_PARTS])}
LIFTS_MODULE = next(key for key, mod in fitout.MODULES if mod is fitout.lifts)   # the lift module's spans key


def _module_of(spans, part):
    for key, (first, last) in spans.items():
        if first <= part <= last:
            return key
    return None


def _boxes(rows):
    """[(index, row, lo, hi)] for every part: its plan-space bounds from the writer's corners."""
    out = []
    for i, row in enumerate(rows, 1):
        pts = seoul_rows.corners(row)
        out.append((i, row, tuple(min(p[k] for p in pts) for k in range(3)),
                    tuple(max(p[k] for p in pts) for k in range(3))))
    return out


def check_rooms(T):
    claims = fitout.claims(T)
    bad = sorted(f"{n} ({len(ks)}: {', '.join(ks)})" for n, ks in claims.items() if len(ks) != 1)
    return (not bad, f"every room record built by exactly one module ({len(claims)} rooms)"
            + (f": {len(bad)} not, {bad[:SHOW]}" if bad else ""))


def check_cross_overlaps(boxes, spans):
    """Solid parts of different modules that intersect: candidates by a spatial hash, then the oriented test."""
    cells = collections.defaultdict(list)
    for i, row, lo, hi in boxes:
        if seoul_rows.FLAG_DECOR in row[_P["flags"]]:
            continue
        for cx in range(math.floor(lo[0] / HASH_CELL), math.floor(hi[0] / HASH_CELL) + 1):
            for cy in range(math.floor(lo[1] / HASH_CELL), math.floor(hi[1] / HASH_CELL) + 1):
                cells[(cx, cy)].append((i, _module_of(spans, i), row, lo, hi))
    seen, bad = set(), []
    for members in cells.values():
        for n, (i, mi, ra, la, ha) in enumerate(members):
            for j, mj, rb, lb, hb in members[n + 1:]:
                if mi == mj or (i, j) in seen:
                    continue
                seen.add((i, j))
                if any(min(ha[k], hb[k]) - max(la[k], lb[k]) <= OVERLAP_TOL for k in range(3)):
                    continue
                for _, _, d in overlaps([ra, rb]):
                    bad.append((d, i, mi, j, mj))
    bad.sort(reverse=True)
    pairs = collections.Counter(f"{mi}/{mj}" for _, _, mi, _, mj in bad)
    return (not bad, f"no solid parts of two modules overlap ({len(seen)} candidate pairs)"
            + (f": {len(bad)} overlap, by modules {dict(pairs)}; deepest "
               f"{[(round(d, 2), i, j) for d, i, _, j, _ in bad[:SHOW]]}" if bad else ""))


def _head_tops(T, kit, ramp_top):
    """[(name, plan poly, top)] for every declared head, grown by a wall (the walls round it): a lift's shaft head up
    to its shaft's top (any head meeting its shaft: the shaft's and its landing's), the TruckRamp up to the dock module's height bar over it, any other head its floor and the
    house guard over it (BALUSTRADE_H and its cap rail); each riser well up to its top; the pit up to the highest head inside it (s2's deck)."""
    lifts = fitout.lifts
    val = lifts.lift_values(kit.house())
    lift_top = {}
    for rec in T.get(LIFTS, []):
        g = lifts.check(rec, val)
        lift_top[rec["id"]] = (_box_poly(rec["shaft"]), g["roof"] + g["T"])
    out = []
    hs = kit.house()
    wall = max(hs["WALL_T"], hs["CORE_WALL"])
    for h in T.get(HEADS, []):
        poly = grow([tuple(p) for p in h["points"]], wall)
        top = h["z"] + (ramp_top if h["name"] == RAMP_HEAD else hs["BALUSTRADE_H"] + hs["CAP_RAIL_H"])
        for shaft, ztop in lift_top.values():   # a lift's shaft or landing head: up to its shaft's top
            if sat_depth(poly, shaft) > 0:
                top = max(top, ztop)
        out.append((h["name"], poly, top))
    for rz in T.get(RISERS, []):
        out.append((rz["vestibule"]["name"], grow(_box_poly(rz["well"]), wall), rz["well"]["z1"]))
    pit = T.get(PIT)
    if pit is not None:
        ro = pit["r"] + pit["t"] / 2
        ring = _box_poly(dict(cx=pit["cx"], cy=pit["cy"], yaw=0.0, w=2 * ro, d=2 * ro))
        tops = [top for _, poly, top in out if all(_inside(ring, q) for q in poly)]
        out.append((PIT, ring, max([pit["z1"]] + tops)))
    return out


def _box_poly(b):
    """A record's rect {cx, cy, yaw, w, d} as a counter-clockwise plan polygon."""
    c, s = math.cos(math.radians(b["yaw"])), math.sin(math.radians(b["yaw"]))
    return [(b["cx"] + u * c - v * s, b["cy"] + u * s + v * c)
            for u, v in ((-b["w"] / 2, -b["d"] / 2), (b["w"] / 2, -b["d"] / 2), (b["w"] / 2, b["d"] / 2),
                         (-b["w"] / 2, b["d"] / 2))]


def _inside(poly, p):
    """Inside a convex polygon of either winding."""
    sign = 0
    for a, b in zip(poly, poly[1:] + poly[:1]):
        c = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        if abs(c) <= TOL:
            continue
        s = 1 if c > 0 else -1
        if sign == 0:
            sign = s
        elif s != sign:
            return False
    return True


def _zone_tops(T, kit):
    """[(plan poly, top)] for every space's interior zone grown by a wall: its clear top, the lining and the corridor's
    roof slab over it (the thicker of the two roof slabs), so a space under s2's higher slab may rise past the plate's
    roof line."""
    hs = kit.house()
    over = T[LEVELS][CORRIDOR_SLAB] + hs["FINISH_T"]
    wall = max(hs["WALL_T"], hs["CORE_WALL"])
    return [(grow(_box_poly(z), wall), z["z1"] + over) for z in T.get(ZONES, [])]


def _structure_tops(T):
    """[(name, plan poly, top)] for every Structure record with a rect (the footing's segments, the lintels, the
    columns): its own z1, the record being the source of what the structure module builds there."""
    out = []
    for key in STRUCTURE_RECTS:
        for n, rec in enumerate(T.get(STRUCTURE, {}).get(key, []), 1):
            out.append((rec.get("name", f"{key} {n}"), _box_poly(rec), rec["z1"]))
    return out


def check_envelope(T, boxes, spans, kit, ramp_top):
    low, roof = T[LOWEST], T[LEVELS][ROOF_TOP]
    heads = _head_tops(T, kit, ramp_top) + [("zone", poly, top) for poly, top in _zone_tops(T, kit)]
    heads += _structure_tops(T)
    under, over = [], []
    for i, row, lo, hi in boxes:
        if lo[2] < low - TOL:
            under.append((i, _module_of(spans, i), round(lo[2], 2)))
        if hi[2] > roof + TOL:
            c = ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2)
            tops = [top for _, poly, top in heads if _inside(poly, c)]
            if not tops or hi[2] > max(tops) + TOL:
                over.append((i, _module_of(spans, i), round(hi[2], 2), [round(v, 1) for v in c]))
    by = collections.Counter(m for _, m, *_ in under + over)
    return (not under and not over, f"every part between Lowest {low:.2f} and the roof's top {roof:.2f}, or inside "
            f"a space's zone or a declared head under its top ({len(heads)} zones and heads)"
            + (f": {len(under)} under, {len(over)} over, by module {dict(by)}; {(under + over)[:SHOW]}"
               if under or over else ""))


def _deck_heads(T, kit):
    """[(name, plan poly grown by a wall, floor z)] for s2's deck heads: the Heads wholly inside the Pit's outer ring."""
    pit = T.get(PIT)
    if pit is None:
        return []
    ro = pit["r"] + pit["t"] / 2
    ring = _box_poly(dict(cx=pit["cx"], cy=pit["cy"], yaw=0.0, w=2 * ro, d=2 * ro))
    hs = kit.house()
    wall = max(hs["WALL_T"], hs["CORE_WALL"])
    return [(h["name"], grow([tuple(p) for p in h["points"]], wall), h["z"]) for h in T.get(HEADS, [])
            if all(_inside(ring, tuple(q)) for q in h["points"])]


def check_deck_heads(T, boxes, spans, kit):
    heads = _deck_heads(T, kit)
    over = []
    for i, row, lo, hi in boxes:
        module = _module_of(spans, i)
        if module == LIFTS_MODULE:
            continue
        rect = [(lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1])]
        for name, poly, floor in heads:
            if hi[2] > floor + TOL and sat_depth(rect, poly) > TOL:
                over.append((i, module, name, round(hi[2], 2)))
                break
    by = collections.Counter(m for _, m, _, _ in over)
    lost = T.get(PIT) is not None and not heads   # a pit with no deck heads: s2's cut never reached the table
    return (not over and not lost, f"nothing but the lifts' parts over s2's {len(heads)} deck heads above their "
            f"floor" + (f": {len(over)} over, by module {dict(by)}; {over[:SHOW]}" if over else "")
            + (": no deck heads inside the Pit" if lost else ""))


def _past(b, p):
    """How far plan point p lies outside a record's rect {cx, cy, yaw, w, d} (<= 0: inside)."""
    c, s = math.cos(math.radians(b["yaw"])), math.sin(math.radians(b["yaw"]))
    du, dv = p[0] - b["cx"], p[1] - b["cy"]
    return max(abs(du * c + dv * s) - b["w"] / 2, abs(-du * s + dv * c) - b["d"] / 2)


def check_deck_lifts(ctx, T, boxes, spans, kit):
    """Every lift part over a deck stop inside its footprint grown by s2's deck trim (the module docstring)."""
    heads = _deck_heads(T, kit)
    trim = ctx.studs(seoul_stadium_stage.TRIM_W)
    wall = max(kit.house()["WALL_T"], kit.house()["CORE_WALL"])
    over, seen = [], []
    for rec in T.get(LIFTS, []):
        foot = _box_poly(rec["shaft"])
        floors = [z for _, poly, z in heads if all(_inside(poly, q) for q in foot)
                  and any(abs(s["z"] - z) <= TOL for s in rec["stops"])]
        if not floors:
            continue
        seen.append(rec["id"])
        near, allowed = grow(foot, wall), grow(foot, trim)
        for i, _, lo, hi in boxes:
            rect = [(lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1])]
            if (_module_of(spans, i) != LIFTS_MODULE or hi[2] <= min(floors) + TOL or sat_depth(rect, near) <= TOL
                    or all(_inside(allowed, q) for q in rect)):
                continue
            over.append((rec["id"], i, round(max(_past(rec["shaft"], q) for q in rect), 3)))
    return (not over, f"every lift part over a deck stop ({', '.join(seen)}) inside its "
            f"footprint grown by s2's deck trim {trim:.2f}" + (f": {len(over)} out, {over[:SHOW]}" if over else ""))


def _plan_hull(row):
    return _hull([(p[0], p[1]) for p in seoul_rows.corners(row)])


def exit_blockers(rec, stop, boxes, house):
    """A lift stop's exit, pure (a Lift record, one of its stops, _boxes' rows): (the collidable parts in its lane from
    a riser over the stop's floor to DOOR_H over it, whether a floor stands at the stop's level at the lane's
    middle)."""
    lane = fitout.lifts.exit_lane(rec, AISLE, AISLE)
    xs, ys = [p[0] for p in lane], [p[1] for p in lane]
    mid = (sum(xs) / len(xs), sum(ys) / len(ys))
    z, riser = stop["z"], house["STAIR_RISER"]
    blockers, floored = [], False
    for box in boxes:
        _, row, lo, hi = box
        if (row[_P["flags"]].find(seoul_rows.FLAG_DECOR) >= 0 or hi[0] <= min(xs) or lo[0] >= max(xs)
                or hi[1] <= min(ys) or lo[1] >= max(ys)):
            continue
        hull = _plan_hull(row)
        if abs(hi[2] - z) <= riser and len(hull) >= 3 and _inside(hull, mid):
            floored = True
        if hi[2] > z + riser + TOL and lo[2] < z + house["DOOR_H"] - TOL and sat_depth(hull, lane) > TOL:
            blockers.append(box)
    return blockers, floored


def check_lift_exits(T, boxes, kit):
    """A line per stop of every lift: its exit clear of every section's parts, onto a floor (the module docstring)."""
    house, out = kit.house(), []
    for rec in T.get(LIFTS, []):
        for stop in rec["stops"]:
            blockers, floored = exit_blockers(rec, stop, boxes, house)
            shown = [tuple(round(v, 2) for k in range(3) for v in (lo[k], hi[k])) for _, _, lo, hi in blockers[:SHOW]]
            floored = floored or stop["key"] in STREET_KEYS
            out.append((not blockers and floored, f"lift {rec['id']} stop {stop['key']} z {stop['z']:.3f}: its exit "
                        f"{AISLE:g} wide and deep, clear to DOOR_H {house['DOOR_H']:g}, onto a floor"
                        + (f": {len(blockers)} parts in it (x, x, y, y, z, z) {shown}" if blockers else "")
                        + ("" if floored else ": no floor at its middle")))
    return out


def check_models(r, rows):
    per = collections.Counter(row[_P["model"]] for row in rows)
    names = r.decoded()[seoul_rows.KEY_MODELS]
    big = [(names[m - 1][0] if m > 0 else "(section)", n) for m, n in per.items() if n > MODEL_CAP]
    return (not big, f"every model at most {MODEL_CAP} parts ({len(names)} models; largest "
            f"{max(per.values()) if per else 0})" + (f": {big[:SHOW]}" if big else ""))


def check_counts(r, rows, spans):
    lights = collections.Counter(_module_of(spans, lt[0]) for lt in r.decoded()[seoul_rows.KEY_LIGHTS])
    per = {k: f"{max(0, b - a + 1)} parts, {lights[k]} lights" for k, (a, b) in spans.items()}
    total, lo, hi = len(rows), PARTS_RANGE[0], PARTS_RANGE[1]
    note = f" WARN under {lo} (the budget is a cap; detail is welcome)" if total < lo else ""
    return (total <= hi, f"fit-out {total} parts and {sum(lights.values())} lights (answer 39: {lo}..{hi}){note}: "
            f"{per}")


def _footprints(ctx, part):
    return [(f[ctx.FP_NAME], [tuple(p) for p in f[ctx.FP_POINTS]]) for f in ctx.footprints() if f[ctx.FP_PART] == part]


def check_galleries(ctx, T):
    """Each plate opening a kerb's width clear of every tower gallery's footprint; each of s4's heads inside a tower's
    footprint."""
    galleries = _footprints(ctx, ctx.PART_GALLERY)
    hits = []
    for p in T.get(PLATE, []):
        rect = [(p["x0"], p["y0"]), (p["x1"], p["y0"]), (p["x1"], p["y1"]), (p["x0"], p["y1"])]
        for name, outline in galleries:
            d = sat_depth(grow(rect, GALLERY_GAP - TOL), outline)
            if d > 0:
                hits.append(f"{p['name']} / {name} gallery ({d:.2f})")
    out = [(not hits, f"every plate opening ({len(T.get(PLATE, []))}) {GALLERY_GAP:g} clear of the tower galleries' "
            f"footprints ({len(galleries)})" + (f": {hits[:SHOW]}" if hits else ""))]
    towers = _footprints(ctx, ctx.PART_TOWER)
    stray = [h["name"] for h in T.get(HEADS, []) if h["owner"] == OWNER_S4
             and not any(inside([tuple(q) for q in h["points"]], outline) for _, outline in towers)]
    out.append((not stray, "every head s4 owns inside a tower's footprint" + (f": {stray}" if stray else "")))
    return out


def _seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    L2 = dx * dx + dy * dy
    k = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / L2))
    return math.hypot(p[0] - a[0] - k * dx, p[1] - a[1] - k * dy)


def _in_poly(poly, p):
    """Whether p lies inside a simple polygon (either winding, convex or not), by the crossings of a ray to +x."""
    inside = False
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            inside = not inside
    return inside


def _poly_gap(P, Q):
    """The plan gap between two simple polygons (0 when one's vertex lies inside the other)."""
    if any(_in_poly(Q, p) for p in P) or any(_in_poly(P, q) for q in Q):
        return 0.0
    return min(min(_seg_dist(p, a, b) for p in P for a, b in zip(Q, Q[1:] + Q[:1])),
               min(_seg_dist(q, a, b) for q in Q for a, b in zip(P, P[1:] + P[:1])))


def _rect_pts(r):
    return [(r["x0"], r["y0"]), (r["x1"], r["y0"]), (r["x1"], r["y1"]), (r["x0"], r["y1"])]


def check_setback(ctx, T):
    """Every plate opening of mine and the dock hall at least the district's SETBACK off every tower's footprint
    (ctx.footprints(), the towers' ground polygons; NEEDLE's foundation, the archive's raft, when the core has none)."""
    setback = ctx.district()[DISTRICT_SETBACK]
    if hasattr(ctx, "footprints"):
        towers = [(f[FP_NAME], [tuple(q) for q in f[FP_POINTS]]) for f in ctx.footprints()
                  if f.get(FP_PART, FP_TOWER) == FP_TOWER]
    else:
        fx0, fy0, fx1, fy1 = ctx.bounds(ctx.objects[NEEDLE_FOUNDATION])
        towers = [(NEEDLE_FOUNDATION, _rect_pts(dict(x0=fx0, y0=fy0, x1=fx1, y1=fy1)))]
    mine = [(p["name"], _rect_pts(p)) for p in T.get(PLATE, [])]
    dock = T.get(DOCK)
    if dock is not None:
        mine.append((dock["hall"]["name"], _box_poly(dock["hall"])))
    if not any(n == RAMP_HEAD for n, _ in mine):
        return (False, f"no {RAMP_HEAD} plate opening to hold off the towers")
    gaps = sorted((min(_poly_gap(pl, q) for _, q in towers), n) for n, pl in mine)
    close = [f"{n} {g:.1f}" for g, n in gaps if g < setback - TOL]
    return (not close, f"{len(mine)} plate openings and the dock hall at least the district's SETBACK {setback:g} off "
            f"the {len(towers)} towers' footprints (the nearest {gaps[0][1]} {gaps[0][0]:.1f})"
            + (f": {close}" if close else ""))


def _section_rows(ctx, key, cache):
    """The section key's decoded Parts rows (once per check run), [] when it has none."""
    if key not in cache:
        table = ctx.tables.get(key) or {}
        cache[key] = (seoul_rows.reader({k: v for k, v in table.items() if k in fitout.ROW_KEYS})
                      .decoded()[seoul_rows.KEY_PARTS] if seoul_rows.KEY_PARTS in table else [])
    return cache[key]


def _surface(rows, x, y, z):
    """The top of the topmost of rows under plan point (x, y) whose top is within STREET_REACH of z, or None."""
    best = None
    for row in rows:
        if abs(row[_P["cx"]] - x) > max(row[_P["sx"]], row[_P["sy"]]) or \
                abs(row[_P["cy"]] - y) > max(row[_P["sx"]], row[_P["sy"]]):
            continue
        pts = seoul_rows.corners(row)
        top = max(p[2] for p in pts)
        if abs(top - z) > STREET_REACH or row[_P["flags"]].find(seoul_rows.FLAG_DECOR) >= 0:
            continue
        hull = [(p[0], p[1]) for p in pts]
        xs, ys = [p[0] for p in hull], [p[1] for p in hull]
        if min(xs) - TOL <= x <= max(xs) + TOL and min(ys) - TOL <= y <= max(ys) + TOL:
            best = top if best is None else max(best, top)
    return best


def check_street_surfaces(ctx, T):
    """Each lift stop at the street flush with its owner's surface round the landing (the module docstring)."""
    out, cache = [], {}
    for rec in T.get(LIFTS, []):
        for stop in rec["stops"]:
            key = STREET_KEYS.get(stop["key"])
            if key is None:
                continue
            a = math.radians(rec["door_yaw"])
            reach = rec["shaft"]["w"] / 2 + fitout.lifts.lift_values(fitout.kit.house())["FRONT_STEP"]
            x, y = rec["shaft"]["cx"] + reach * math.cos(a), rec["shaft"]["cy"] + reach * math.sin(a)
            top = _surface(_section_rows(ctx, key, cache), x, y, stop["z"])
            if top is None:
                out.append((True, f"lift {rec['id']} stop {stop['key']} z {stop['z']:.3f}: NOTE {key} builds no "
                            f"surface at the landing ({x:.1f}, {y:.1f}) yet"))
                continue
            out.append((abs(top - stop["z"]) <= STREET_TOL, f"lift {rec['id']} stop {stop['key']} z {stop['z']:.3f}: "
                        f"{key}'s surface at the landing ({x:.1f}, {y:.1f}) is z {top:.3f}"))
    return out


def _hull(pts):
    """The convex hull of plan points, counter-clockwise."""
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def _tops(rows, zs):
    """{z: [(plan top-face hull, row index)]} for every solid row whose top lies within FLUSH_TOL of one of zs and
    whose top is a face (three corners or more at it)."""
    out = collections.defaultdict(list)
    for i, row in enumerate(rows, 1):
        if seoul_rows.FLAG_DECOR in row[_P["flags"]]:
            continue
        r = math.sqrt(row[_P["sx"]] ** 2 + row[_P["sy"]] ** 2 + row[_P["sz"]] ** 2) / 2
        near = [z for z in zs if abs(row[_P["cz"]] - z) <= r + FLUSH_TOL]
        if not near:
            continue
        pts = seoul_rows.corners(row)
        top = max(p[2] for p in pts)
        face = [(round(p[0], 6), round(p[1], 6)) for p in pts if top - p[2] <= TOL]
        for z in near:
            if abs(top - z) <= FLUSH_TOL and len(face) >= 3:
                out[z].append((_hull(face), i))
    return out


def _arrives_on_own(st, fl, door_h):
    """Whether the stair builds what a flight arrives on: a landing of its own at the flight's top, or a top DOOR_H or
    more under its well's z1 or its head (else the upper floor, another section's)."""
    if any(abs(ld["z"] - fl[FL_Z1]) <= TOL for ld in st.get(LANDINGS, [])):
        return True
    well = st.get(WELL_KEY)
    head = well["z1"] if well is not None else st.get(KEY_HEAD)
    return head is None or fl[FL_Z1] + door_h <= head + TOL


def flight_head_gaps(stairs, rows, door_h):
    """[(stair, flight number, samples with no walking surface, whether the stair owns what it arrives on)] for every
    built flight (two risers or more) whose head misses a surface at its top HEAD_GAP past its last riser line at any
    of HEAD_SAMPLES points across it."""
    flights = [(st["name"], k, fl) for st in stairs for k, fl in enumerate(st[FLIGHTS], 1) if fl[FL_RISERS] > 1]
    tops = _tops(rows, sorted({round(fl[FL_Z1], 6) for _, _, fl in flights}))
    out = []
    for name, k, fl in flights:
        (ax, ay), (bx, by) = fl[FL_A], fl[FL_B]
        run = math.hypot(bx - ax, by - ay)
        du, dv = (bx - ax) / run, (by - ay) / run
        half = fl[FL_WIDTH] / 2 - HEAD_INSET
        miss = 0
        for j in range(HEAD_SAMPLES):
            v = -half + 2 * half * j / (HEAD_SAMPLES - 1)
            p = (bx + du * HEAD_GAP - dv * v, by + dv * HEAD_GAP + du * v)
            if not any(_inside(hull, p) for hull, _ in tops.get(round(fl[FL_Z1], 6), [])
                       if min(q[0] for q in hull) - TOL <= p[0] <= max(q[0] for q in hull) + TOL):
                miss += 1
        if miss:
            st = next(x for x in stairs if x["name"] == name)
            out.append((name, k, miss, _arrives_on_own(st, fl, door_h)))
    return out


def check_flight_heads(T, rows, kit):
    gaps = flight_head_gaps(T.get(STAIRS, []), rows, kit.house()["DOOR_H"])
    own = [g[:3] for g in gaps if g[3]]
    other = [g[:3] for g in gaps if not g[3]]
    n = sum(1 for st in T.get(STAIRS, []) for fl in st[FLIGHTS] if fl[FL_RISERS] > 1)
    out = [(not own, f"every flight's head ({n}) meets a walking surface within {HEAD_GAP:g} of its last riser line"
            + (f": {len(own)} not (stair, flight, samples missed) {own[:SHOW]}" if own else ""))]
    if other:
        out.append((True, f"NOTE {len(other)} flights arrive through their heads where the upper floor's section "
                    f"leaves a gap at the last riser line (stair, flight, samples missed): {other[:SHOW]}"))
    return out


_FACES = {seoul_rows.SHAPE_BOX: ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)),
          seoul_rows.SHAPE_WEDGE: ((0, 1, 3, 2), (0, 2, 5, 4), (1, 4, 5, 3), (0, 4, 1), (2, 3, 5))}


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross3(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _faces(row):
    """[(outward unit normal, plane offset, corner points)] of a box's or wedge's faces."""
    pts = seoul_rows.corners(row)
    c = tuple(sum(p[k] for p in pts) / len(pts) for k in range(3))
    out = []
    for idx in _FACES.get(row[_P["shape"]], ()):
        f = [pts[i] for i in idx]
        n = _cross3(_sub(f[1], f[0]), _sub(f[2], f[0]))
        ln = math.sqrt(_dot(n, n))
        if ln <= TOL * TOL:
            continue
        n = (n[0] / ln, n[1] / ln, n[2] / ln)
        if _dot(n, _sub(c, f[0])) > 0:
            n = (-n[0], -n[1], -n[2])
        out.append((n, _dot(n, f[0]), f))
    return out


def _clip(subject, clipper):
    """Sutherland-Hodgman: the part of convex polygon subject inside convex counter-clockwise polygon clipper."""
    out = subject
    for i in range(len(clipper)):
        a, b = clipper[i], clipper[(i + 1) % len(clipper)]
        side = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for p in out]
        nxt = []
        for j in range(len(out)):
            p, q, sp, sq = out[j], out[(j + 1) % len(out)], side[j], side[(j + 1) % len(out)]
            if sp >= 0:
                nxt.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                nxt.append((p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1])))
        out = nxt
        if not out:
            break
    return out


def _area(poly):
    return 0.5 * sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
                     for i in range(len(poly)))


def _in_plane(n, pts):
    """A face's corners in 2D coordinates on its plane (normal n), counter-clockwise."""
    a = (1.0, 0.0, 0.0) if abs(n[0]) < 0.9 else (0.0, 1.0, 0.0)
    e1 = _cross3(n, a)
    l1 = math.sqrt(_dot(e1, e1))
    e1 = (e1[0] / l1, e1[1] / l1, e1[2] / l1)
    e2 = _cross3(n, e1)
    poly = [(_dot(p, e1), _dot(p, e2)) for p in pts]
    return poly if _area(poly) > 0 else poly[::-1]


def coplanar_guards(rows, component_of):
    """[(row i, row j, overlap area)] for the guard and cap rail rows (component_of(row) in GUARD_COMPONENTS) with a
    face on one plane (PLANE_TOL), facing the same way, overlapping more than AREA_TOL."""
    faces = collections.defaultdict(list)
    for i, row in enumerate(rows, 1):
        if component_of(row) not in GUARD_COMPONENTS:
            continue
        for n, d, pts in _faces(row):
            faces[(round(n[0], 3), round(n[1], 3), round(n[2], 3))].append((d, i, n, pts))
    out = []
    for group in faces.values():
        group.sort()
        for k, (d, i, n, pts) in enumerate(group):
            for d2, j, n2, pts2 in group[k + 1:]:
                if d2 - d > PLANE_TOL:
                    break
                if i == j or _dot(n, n2) < 1 - PLANE_TOL:
                    continue
                area = _shared_area(n, pts, pts2)
                if area > AREA_TOL:
                    out.append((i, j, round(area, 3)))
    return out


def _shared_area(n, pts, pts2):
    """The overlap's area of two faces on one plane (normal n)."""
    ov = _clip(_in_plane(n, pts), _in_plane(n, pts2))
    return abs(_area(ov)) if len(ov) >= 3 else 0.0


def _reach(row):
    """A radius round a row's centre that holds the whole part."""
    return math.sqrt(row[_P["sx"]] ** 2 + row[_P["sy"]] ** 2 + row[_P["sz"]] ** 2) / 2


def coplanar_core(core_rows, rows):
    """[(index in core_rows, 1-based index in rows, overlap area)] for each core block with a face on one plane
    (PLANE_TOL) with a face of another of rows, facing the same way, overlapping more than AREA_TOL."""
    out = []
    for i, core in enumerate(core_rows):
        faces, r = _faces(core), _reach(core)
        for j, row in enumerate(rows, 1):
            d = (row[_P["cx"]] - core[_P["cx"]], row[_P["cy"]] - core[_P["cy"]], row[_P["cz"]] - core[_P["cz"]])
            if row is core or math.sqrt(_dot(d, d)) > r + _reach(row):
                continue
            for n2, d2, pts2 in _faces(row):
                for n, d1, pts in faces:
                    if abs(d1 - d2) <= PLANE_TOL and _dot(n, n2) >= 1 - PLANE_TOL:
                        area = _shared_area(n, pts, pts2)
                        if area > AREA_TOL:
                            out.append((i, j, round(area, 3)))
    return out


def _depth_gap(a, b):
    """How far apart (in the first's frame: x along, y out, z up) two parts' boxes stand out of the face, when their
    faces overlap in x and z (one plate shown in front of the other); None when the faces don't overlap. The boxes are
    taken as aligned, which holds for plates of one facing."""
    c, s = math.cos(math.radians(a[_P["yaw"]])), math.sin(math.radians(a[_P["yaw"]]))
    dx, dy, dz = b[_P["cx"]] - a[_P["cx"]], b[_P["cy"]] - a[_P["cy"]], b[_P["cz"]] - a[_P["cz"]]
    along, out = abs(dx * c + dy * s), abs(dy * c - dx * s)
    if along >= (a[_P["sx"]] + b[_P["sx"]]) / 2 or abs(dz) >= (a[_P["sz"]] + b[_P["sz"]]) / 2:
        return None
    return max(0.0, out - (a[_P["sy"]] + b[_P["sy"]]) / 2)


def crowded_plates(rows, signs):
    """[(plate i, plate j, gap)] for sign plates (a Signs row's part; a plate is a consecutive pair of rows, Korean
    over English) of one facing (SIGN_FACING_TOL) that overlap along the wall and in height with one
    standing within SIGN_GAP of the other out of the wall, apart from one plate's own two lines. Plates are numbered
    from 0 in Signs order."""
    parts = [rows[sg[0] - 1] for sg in signs]
    out = {}
    for i, a in enumerate(parts):
        for j in range(i + 1, len(parts)):
            b = parts[j]
            if i // 2 == j // 2 or abs(((a[_P["yaw"]] - b[_P["yaw"]] + 180.0) % 360.0) - 180.0) >= SIGN_FACING_TOL:
                continue
            gap = _depth_gap(a, b)
            if gap is not None and gap < SIGN_GAP:
                key = (i // 2, j // 2)
                out[key] = min(gap, out.get(key, gap))
    return [(i, j, round(g, 2)) for (i, j), g in sorted(out.items())]


def check_plates(r, rows):
    bad = crowded_plates(rows, r.decoded()[seoul_rows.KEY_SIGNS])
    return (not bad, "no two sign plates of one facing overlap or stand within %s studs in front of each other"
            % SIGN_GAP + (": %d pairs (plates, gap) %s" % (len(bad), bad[:SHOW]) if bad else ""))


def check_coplanar_guards(r, rows):
    def component(row):
        return r.meta(row[_P["meta"]])["component"] if row[_P["meta"]] > 0 else None
    bad = coplanar_guards(rows, component)
    return (not bad, f"no two stair guards or cap rails show coplanar overlapping faces"
            + (f": {len(bad)} pairs (rows, area) {bad[:SHOW]}" if bad else ""))


def without_interiors(r, rows):
    """A section's rows less its interior zones, the invisible boxes that show no face."""
    zones = {z[0] for z in r.decoded()[seoul_rows.KEY_INTERIORS]}
    return [row for i, row in enumerate(rows, 1) if i not in zones]


def check_coplanar_core(r, rows, all_rows):
    def is_core(row):
        return row[_P["meta"]] > 0 and r.meta(row[_P["meta"]])["component"] == COMP_CORE
    cores = [row for row in rows if is_core(row)]
    bad = coplanar_core(cores, without_interiors(r, rows) + all_rows[len(rows):])
    return (bool(cores) and not bad, f"no face of the {len(cores)} stair core block(s) on one plane with another part"
            + (f": {len(bad)} pairs (core, row, area) {bad[:SHOW]}" if bad else ""))


def _all_rows(ctx, rows):
    """The Below rows and every other section's in ctx.tables (a flight may arrive on another section's floor)."""
    cache, out = {}, list(rows)
    for key in getattr(ctx, "tables", {}):
        if key != BELOW:
            out += _section_rows(ctx, key, cache)
    return out


def fit_checks(ctx, T, spans, kit, ramp_top):
    """Every whole-section check as (passed, message)."""
    r = seoul_rows.reader({k: v for k, v in T.items() if k in fitout.ROW_KEYS})
    rows = r.decoded()[seoul_rows.KEY_PARTS]
    boxes = _boxes(rows)
    all_rows = _all_rows(ctx, rows)
    out = [check_rooms(T), check_cross_overlaps(boxes, spans), check_envelope(T, boxes, spans, kit, ramp_top),
           check_deck_heads(T, boxes, spans, kit),
           check_deck_lifts(ctx, T, boxes, spans, kit), check_models(r, rows), check_counts(r, rows, spans)]
    out += check_galleries(ctx, T)
    out.append(check_setback(ctx, T))
    out += check_street_surfaces(ctx, T)
    out += check_flight_heads(T, all_rows, kit)
    out += check_lift_exits(T, _boxes(all_rows), kit)
    out.append(check_coplanar_guards(r, rows))
    out.append(check_coplanar_core(r, rows, all_rows))
    out.append(check_plates(r, rows))
    if T.get(DOCK) is not None:
        out += fitout.dock.end_checks(T[DOCK], kit.house())
    return out
