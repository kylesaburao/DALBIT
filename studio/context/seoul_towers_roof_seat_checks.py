#!/usr/bin/env python3
"""The roof seat's checks (brief 42, s4; answer 127), for seoul_towers_roof_seat.checks: every spring has its shoe in
the rows; no shoe meets another Towers row or the facade rule's parts; every roof envelope clears every Towers row and
the rule's facade (touching a face is allowed: that is where a member lands on its shoe); the slot's lit glass follows
the roof's edge within SLOT_TOL, and the edge stands SLOT_W off the outline. Pure Python on ctx and the section's
tables.

API
    corners_of(box) -> 8 plan corners of an upright box {ENV_C, ENV_S, ENV_YAW}, in seoul_rows.corners' box order
    overlap(a, b, tol) -> bool: two convex solids (a part's seoul_rows.corners: 8 for a box, 6 for a wedge) overlap by
        more than tol on every separating axis (the pattern of seoul_production_fixtures._separation, for wedges too)
    rule_hits(tower, window, box) -> [(k, z)]: the facets whose facade shell (seoul_towers_roof_seat.shell_cut) the
        box meets at a height the rule builds there (outside the window where it holds k), sampled every Z_STEP and at
        each ring
    plan_dist(poly, p) -> studs: plan point p's distance from the closed polygon's edges
    checks(ctx, tables, roof, sources) -> [(passed, message)]
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_roof_fill as RF  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import View  # noqa: E402

# ---------------------------------------------------------------------------------------------------- decisions
TOUCH_TOL = ST.SET   # solids meeting by less than this touch (the house's coplanar step)
SLOT_TOL = 0.1       # studs: the slot's line off the roof edge's, along the facade (the edge is straight between its
                     # points, the slot's line straight on each facet)
SLOT_STEP = 1.0      # studs: the roof edge is sampled this often along its length
Z_STEP = 1.0         # rule_hits' height step (a stud: finer than any facade part's height)
FIT_TOL = 1e-3       # studs: a shoe's row against its box (the tables' places)
AXIS_EPS = 1e-9      # an axis this short (squared) gives no separating direction
BOX_CORNERS, WEDGE_CORNERS = 8, 6
META_SOURCE = 0      # a decoded Meta row's sourceId column


# ---------------------------------------------------------------------------------------------------- solids
def corners_of(box):
    (cx, cy, cz), (sa, sb, sc), yaw = box[RS.ENV_C], box[RS.ENV_S], math.radians(box[RS.ENV_YAW])
    u, v = (math.cos(yaw), math.sin(yaw)), (-math.sin(yaw), math.cos(yaw))
    out = []
    for i in (-1, 1):
        for j in (-1, 1):
            for k in (-1, 1):
                out.append((cx + u[0] * i * sa / 2 + v[0] * k * sb / 2, cy + u[1] * i * sa / 2 + v[1] * k * sb / 2,
                            cz + j * sc / 2))
    return out


def _axes(c):
    """A solid's face normals and edge directions from its corners (seoul_rows.corners' order)."""
    if len(c) == BOX_CORNERS:
        e = [TR.sub(c[4], c[0]), TR.sub(c[2], c[0]), TR.sub(c[1], c[0])]
        return e, e
    if len(c) == WEDGE_CORNERS:
        x, y, z, slope = TR.sub(c[2], c[0]), TR.sub(c[1], c[0]), TR.sub(c[0], c[4]), TR.sub(c[1], c[4])
        return [x, y, z, TR.cross(x, slope)], [x, y, z, slope]
    raise ValueError(f"seoul_towers_roof_seat_checks: a solid has {len(c)} corners")


def overlap(a, b, tol):
    na, ea = _axes(a)
    nb, eb = _axes(b)
    for axis in na + nb + [TR.cross(p, q) for p in ea for q in eb]:
        ln2 = TR.dot(axis, axis)
        if ln2 <= AXIS_EPS:
            continue
        pa, pb = [TR.dot(p, axis) for p in a], [TR.dot(p, axis) for p in b]
        if (min(max(pa), max(pb)) - max(min(pa), min(pb))) / math.sqrt(ln2) <= tol:
            return False
    return True


def _aabb(c):
    return [min(p[i] for p in c) for i in range(3)], [max(p[i] for p in c) for i in range(3)]


def _near(a, b, tol):
    return all(a[0][i] < b[1][i] - tol and b[0][i] < a[1][i] - tol for i in range(3))


def hits_rows(view, box_corners, skip=()):
    """The Parts indices (not in skip) the solid overlaps by more than TOUCH_TOL."""
    box = _aabb(box_corners)
    out = []
    for i in range(1, len(view.parts) + 1):
        if i in skip:
            continue
        c = view.corners(i)
        if _near(box, _aabb(c), TOUCH_TOL) and overlap(box_corners, c, TOUCH_TOL):
            out.append(i)
    return out


# ---------------------------------------------------------------------------------------------------- the rule
def rule_hits(tower, window, box):
    z0, z1 = RS.box_z(box)
    z0, z1 = max(z0, ST.LOBBY_TOP), min(z1, tower["top"])
    if z1 <= z0:
        return []
    zs = sorted(set(RS.levels(tower, z0, z1)) | {z0 + i * Z_STEP for i in range(1, int((z1 - z0) / Z_STEP) + 1)
                                                if z0 + i * Z_STEP < z1})
    rect = RS.box_rect(box)
    held = set() if window is None else {k - 1 for k in window[RS.W_FACETS]}
    out = []
    for k in range(tower["sides"]):
        for z in zs:
            if k in held and window[RS.W_Z0] <= z <= window[RS.W_Z1]:
                continue
            cut = RS.shell_cut(tower, k, z, rect)
            if len(cut) >= 3 and abs(_area(cut)) > TOUCH_TOL * TOUCH_TOL:
                out.append((k, z))
    return out


def _area(poly):
    n = len(poly)
    return sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n)) / 2


# ---------------------------------------------------------------------------------------------------- the checks
def _parts_by_source(view):
    out = {}
    for i in range(1, len(view.parts) + 1):
        m = view.col(i, "meta")
        if m > 0:
            out.setdefault(view.metas[m - 1][META_SOURCE], []).append(i)
    return out


def _same_box(row_corners, box):
    want = sorted(tuple(round(c, 3) for c in p) for p in corners_of(box))
    got = sorted(tuple(round(c, 3) for c in p) for p in row_corners)
    return len(want) == len(got) and all(math.dist(a, b) <= FIT_TOL * 10 for a, b in zip(want, got))


def check_shoes(ctx, roof, view, plans):
    out = []
    springs = list(roof.roof_springs(ctx))
    built = {s[RS.ENV_ID]: (s, sp, p) for p in plans for s, sp in p[RS.P_SHOES]}
    by_source = _parts_by_source(view)
    shoes = RS.shoes(ctx, roof)
    missing, misfit, off = [], [], []
    for shoe, spring in zip(shoes, springs):
        if shoe[RS.ENV_ID] not in built:
            missing.append(f"{spring[RS.SP_TOWER]} {spring[RS.SP_ROLE]}")
            continue
        parts = by_source.get(shoe[RS.ENV_ID], [])
        if len(parts) != 1 or not _same_box(view.corners(parts[0]), shoe):
            misfit.append(shoe[RS.ENV_ID])
        (px, py, pz), (dx, dy) = spring[RS.SP_POINT], spring[RS.SP_DIR]
        front = (shoe[RS.ENV_C][0] + dx * shoe[RS.ENV_S][0] / 2, shoe[RS.ENV_C][1] + dy * shoe[RS.ENV_S][0] / 2)
        if math.hypot(front[0] - px, front[1] - py) > FIT_TOL or abs(shoe[RS.ENV_C][2] - pz) > FIT_TOL:
            off.append(shoe[RS.ENV_ID])
    out.append((len(shoes) == len(springs) and not missing and not misfit and not off,
                f"roof seat: {len(springs)} springs, each with its shoe in the rows ({missing} without, {misfit} "
                f"not as shoe_box, {off} off the bearing face)"))
    shoe_parts = {i for p in plans for s, _ in p[RS.P_SHOES] for i in by_source.get(s[RS.ENV_ID], [])}
    for p in plans:
        tower = p[RS.P_TOWER]
        for shoe, spring in p[RS.P_SHOES]:
            rows = hits_rows(view, corners_of(shoe), skip=shoe_parts)
            rule = rule_hits(tower, p[RS.P_WINDOW], shoe)
            out.append((not rows and not rule, f"{tower['key']} {spring[RS.SP_ROLE]} shoe {shoe[RS.ENV_ID]}: meets "
                                               f"{len(rows)} Towers rows {rows[:5]} and the facade rule at "
                                               f"{len(rule)} facet heights {rule[:3]}"))
    return out


def check_envelopes(ctx, roof, view, plans, towers):
    out = []
    windows = {p[RS.P_TOWER]["key"]: p[RS.P_WINDOW] for p in plans}
    for env in roof.roof_envelopes(ctx):
        rows = hits_rows(view, corners_of(env))
        rule = []
        for t in towers:
            rule += [(t["key"], k, z) for k, z in rule_hits(t, windows.get(t["key"]), env)]
        out.append((not rows and not rule, f"roof envelope {env[RS.ENV_ID]} ({env[RS.ENV_ROLE]}): meets {len(rows)} "
                                           f"Towers rows {rows[:5]} and the facade rule at {len(rule)} facet "
                                           f"heights {rule[:3]} (touching allowed)"))
    return out


def _samples(edge):
    for a, b in zip(edge, edge[1:]):
        n = max(1, math.ceil(math.dist(a, b) / SLOT_STEP))
        for i in range(n):
            yield tuple(a[j] + (b[j] - a[j]) * i / n for j in range(3))
    yield tuple(edge[-1])


def plan_dist(poly, p):
    best = math.inf
    for k in range(len(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t))
    return best


def check_slot(ctx, roof, plans):
    out = []
    for p in plans:
        tower, w = p[RS.P_TOWER], p[RS.P_WINDOW]
        lines = RF.Lines(tower)
        edge = list(roof.roof_edge(ctx, tower["key"]))
        cells = {k: RF.cells(tower, lines, k, w[RS.W_Z0], w[RS.W_Z1], p[RS.P_HOLES].get(k, []),
                             p[RS.P_SLOT].get(k, []))
                 for k in p[RS.P_SLOT]}
        worst, lost, shod = 0.0, 0, 0
        for q in _samples(edge):
            k, u = RS.nearest(lines.at(q[2], RF.GLASS_IN), q)
            if any(h[0] <= u <= h[1] and h[2] <= q[2] <= h[3] for h in p[RS.P_HOLES].get(k, [])):
                shod += 1
                continue
            e = RF.slot_at(p[RS.P_SLOT].get(k, []), u)
            if e is None or not _in_slot_cell(cells.get(k, []), u, q[2]):
                lost += 1
                continue
            worst = max(worst, abs(e - q[2]))
        gaps = [plan_dist(ST.envelope(tower, q[2]), q) for q in edge]
        off = max(abs(g - RS.SLOT_W) for g in gaps) if gaps else 0.0
        out.append((lost == 0 and worst <= SLOT_TOL and off <= SLOT_TOL,
                    f"{tower['key']} slot: lit glass under every roof edge sample ({lost} without, {shod} at a shoe), "
                    f"its line at most {worst:.3f} off the edge's (SLOT_TOL {SLOT_TOL}); the edge's points "
                    f"{off:.3f} off SLOT_W {RS.SLOT_W} from the outline"))
    return out


def _in_slot_cell(cells, u, z):
    for kind, u0, u1, lo0, lo1, hi0, hi1 in cells:
        if kind == RF.SLOT and u0 <= u <= u1:
            t = 0.0 if u1 <= u0 else (u - u0) / (u1 - u0)
            if lo0 + (lo1 - lo0) * t - TR.MIN_LEG <= z <= hi0 + (hi1 - hi0) * t + TR.MIN_LEG:
                return True
    return False


def check_windows(tables, plans):
    out = []
    facade = {f["key"]: f for f in tables["Facade"]["towers"]}
    for p in plans:
        key, w = p[RS.P_TOWER]["key"], p[RS.P_WINDOW]
        f = facade.get(key, {})
        bands = [b for b in f.get("clearBands", []) if b["z0"] < w[RS.W_Z1] and b["z1"] > w[RS.W_Z0]]
        bend = RF.kink(p[RS.P_TOWER], w[RS.W_Z0], w[RS.W_Z1])
        out.append((w in f.get("windows", []) and not bands and bend <= RF.STRAIGHT_TOL,
                    f"{key} seat window {w}: in the Facade table, no clear band in it ({bands}), its straight glass "
                    f"{bend:.4f} off the loft's bend (STRAIGHT_TOL {RF.STRAIGHT_TOL})"))
    return out


def check_counts(view, plans):
    out = []
    for p in plans:
        t = p[RS.P_TOWER]
        model = view.model_named(RS.M_SEAT, view.model_named(t["key"], 0))
        parts = view.under(model) if model else []
        fins = sum(1 for i in parts if view.col(i, "finish") == ST.FIN_GLOW)
        out.append((model != 0 and fins > 0, f"INFO {t['key']} roof seat: {len(parts)} parts ({len(p[RS.P_SHOES])} "
                                             f"shoes, {fins} lit slot wedges) on facets "
                                             f"{p[RS.P_WINDOW][RS.W_FACETS]}, z {p[RS.P_WINDOW][RS.W_Z0]} to "
                                             f"{p[RS.P_WINDOW][RS.W_Z1]}"))
    return out


def checks(ctx, tables, roof, sources):
    roof = RS.load_roof() if roof is None else roof
    if roof is None:
        return [(True, f"NOTE roof seat: {RS.ROOF_MODULE}.py not yet written: no shoes or slot to check")]
    towers = ST.tower_records(ctx, sources=sources)
    plans = RS.seat_plans(ctx, roof, towers, note=False)
    view = View(tables)
    return (check_shoes(ctx, roof, view, plans) + check_envelopes(ctx, roof, view, plans, towers)
            + check_slot(ctx, roof, plans) + check_windows(tables, plans) + check_counts(view, plans))
