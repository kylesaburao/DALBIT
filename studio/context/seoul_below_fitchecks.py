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
  head's floor and the house's BALUSTRADE_H over it), a riser well up to its top, the pit up to the deck's heads
  (zones and heads grown by a wall, the walls round them), or inside a Structure record's rect up to its own z1;
- nothing rises over s2's deck heads (the Heads wholly inside the Pit's ring) above the head's floor, grown by a wall,
  but the lift module's own parts (the stage lift's landing and glass head): the stage spiral arrives through the deck
  and stops under it;
- every model at most MODEL_CAP parts (its own parts, as SeoulRows yields after each);
- the part and light counts per module and in all against answer 39's PARTS_RANGE (under it a WARN, over it a FAIL);
- each PlateOpenings rect a kerb's width (GALLERY_GAP) clear of every podium gallery's outline, but the declared
  PODIUM_CROSSINGS (seoul_below_base), printed with their reason; and each head s4 owns inside its podium gallery's
  outline;
- every plate opening and the dock hall at least the district's SETBACK off every tower's footprint (ctx.footprints()).
"""
import collections
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
import seoul_below_fitout as fitout  # noqa: E402
import seoul_rows  # noqa: E402
from seoul_below_base import GALLERY_GAP, PARTS_RANGE, PODIUM_CROSSINGS, RAMP_HEAD, grow, sat_depth  # noqa: E402
from seoul_below_overlap import OVERLAP_TOL, overlaps  # noqa: E402

HASH_CELL = 16.0       # why: a cell about a room bay across, so a wall's parts share few cells and a slab spans several
MODEL_CAP = 1000       # why: the brief's "about 1,000" parts a model (seoul_plan's CHUNK)
SHOW = 6               # why: offending items a FAIL line names
TOL = 1e-3             # why: rows round to 3 decimals in SeoulPlan
ROLE_PODIUM = "podium_gallery"                       # the archive's podium galleries (s4's)
NEEDLE_FOUNDATION = "skyscrapers.tower_foundation.001"   # NEEDLE's raft (tower A), the archive's id
FP_NAME, FP_PART, FP_POINTS, FP_TOWER = "name", "part", "points", "tower"   # ctx.footprints() fields (the core's)
DISTRICT_SETBACK = "SETBACK"                         # district_plan.py's plaza setback name
OWNER_S4 = "s4"
# the Below table's keys these checks read
LEVELS, LOWEST, HEADS, LIFTS, PLATE = "Levels", "Lowest", "Heads", "Lifts", "PlateOpenings"
RISERS, PIT, DOCK = "Risers", "Pit", "Dock"
ROOF_TOP, CORRIDOR_SLAB, ZONES = "RoofTop", "CorridorSlab", "Zones"
STRUCTURE, STRUCTURE_RECTS = "Structure", ("Footing", "Lintels", "Columns")   # the Structure records with a rect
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
    house guard over it; each riser well up to its top; the pit up to the highest head inside it (s2's deck)."""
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
        top = h["z"] + (ramp_top if h["name"] == RAMP_HEAD else hs["BALUSTRADE_H"])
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


def check_galleries(ctx, T):
    """Each plate opening a kerb's width clear of every podium gallery's outline (but the declared PODIUM_CROSSINGS,
    printed with their reason); each of s4's heads inside one."""
    galleries = [(o["id"], [tuple(p) for p in ctx.outline(o)]) for o in ctx.role(ROLE_PODIUM)]
    hits, declared = [], []
    for p in T.get(PLATE, []):
        rect = [(p["x0"], p["y0"]), (p["x1"], p["y0"]), (p["x1"], p["y1"]), (p["x0"], p["y1"])]
        for gid, outline in galleries:
            d = sat_depth(grow(rect, GALLERY_GAP - TOL), outline)
            if d > 0:
                hit = f"{p['name']} / {gid} ({d:.2f})"
                if p["name"] in PODIUM_CROSSINGS:
                    declared.append(f"{hit}: {PODIUM_CROSSINGS[p['name']]}")
                else:
                    hits.append(hit)
    out = [(not hits, f"every plate opening ({len(T.get(PLATE, []))}) {GALLERY_GAP:g} clear of the podium galleries' "
            "outlines" + (f": {hits[:SHOW]}" if hits else "")
            + (f"; declared crossings {declared}" if declared else ""))]
    stray = [h["name"] for h in T.get(HEADS, []) if h["owner"] == OWNER_S4
             and not any(all(_inside(outline, q) for q in h["points"]) for _, outline in galleries)]
    out.append((not stray, "every head s4 owns inside its podium gallery's outline"
                + (f": {stray}" if stray else "")))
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


def fit_checks(ctx, T, spans, kit, ramp_top):
    """Every whole-section check as (passed, message)."""
    r = seoul_rows.reader({k: v for k, v in T.items() if k in fitout.ROW_KEYS})
    rows = r.decoded()[seoul_rows.KEY_PARTS]
    boxes = _boxes(rows)
    out = [check_rooms(T), check_cross_overlaps(boxes, spans), check_envelope(T, boxes, spans, kit, ramp_top),
           check_deck_heads(T, boxes, spans, kit), check_models(r, rows), check_counts(r, rows, spans)]
    out += check_galleries(ctx, T)
    out.append(check_setback(ctx, T))
    return out
