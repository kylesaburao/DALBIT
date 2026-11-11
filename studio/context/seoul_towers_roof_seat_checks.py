#!/usr/bin/env python3
"""The roof seat's checks (brief 42, s4; answers 127 and 142), for seoul_towers_roof_seat.checks: every spring has its
shoe in the rows; no shoe meets another Towers row or the facade rule's parts outside every window; each shoe seats on
an exposed rig member's face (its back wholly on the face, answer 142) or in the facade (its spring on or outside
face_band's stepped outline, a corner inside it, brief 46 item 15); every roof envelope clears every Towers row and the rule's
facade (touching a face is allowed: that is where a member lands on its shoe) but the kit's fin and pilaster stone
(STONE_THROUGH: it passes through the roof, which stops COPLANAR_SET off it, seoul_roof_checks' fin check), a kit
tower having no facade rule; where the roof's edge stands SLOT_W (a kit tower, with no slot glass, left out)
off the (stepped) outline through the roof's band below it (seoul_towers_roof_seat.slot_gap) and no spine passes, the
slot's lit glass follows it within SLOT_TOL (a sample within the fill's merge distance of a shoe's opening is at the
shoe, brief 46 item 15), in the recess fill's cuts or the seat's own windows, and no slot is left where the edge no
longer runs (brief 59 item 4); SKY GATE's tip bearer's checks (seoul_towers_roof_brace.checks). Pure Python on ctx
and the section's tables.

API
    corners_of(box) -> 8 plan corners of an upright box {ENV_C, ENV_S, ENV_YAW}, in seoul_rows.corners' box order
    overlap(a, b, tol) -> bool: two convex solids (a part's seoul_rows.corners: 8 for a box, 6 for a wedge) overlap by
        more than tol on every separating axis (the pattern of seoul_production_fixtures._separation, for wedges too)
    aabb(corners) -> (lo, hi); aabbs_meet(a, b, tol) -> bool: two such boxes overlap by more than tol on each axis
    rule_hits(tower, windows, box) -> [(k, z)]: the facets whose facade shell (seoul_towers_roof_seat.shell_cut) the
        box meets at a height the rule builds there (outside every window of windows holding k: the tower's, the
        recess's and the seat's), sampled every Z_STEP and at each ring
    plan_dist(poly, p) -> studs: plan point p's distance from the closed polygon's edges (seoul_towers_roof_seat's)
    tower_windows(tables, key) -> [window]: the tower's facade windows in the Facade table
    seat_of(shoe, faces) -> member face or None: the exposed member face the shoe's back sits on
    seats_wholly(shoe, face) -> bool: the shoe's whole back face lies on the face (between its ends and heights)
    slot_points(plan) -> [(x, y, z)]: the plan's lit slot points on the glass line (its own windows' and the recess's)
    check_slot_reach(ctx, roof, plans) -> [(passed, message)]: every slot point near the roof edge (none left where the
        edge no longer runs)
    checks(ctx, tables, roof, sources) -> [(passed, message)]
"""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_roof_fill as RF  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towerkit_fin as KFIN  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import View  # noqa: E402

# ---------------------------------------------------------------------------------------------------- decisions
TOUCH_TOL = ST.SET   # solids meeting by less than this touch (the house's coplanar step)
SLOT_TOL = 0.1       # studs: the slot's line off the roof edge's, along the facade (the edge is straight between its
                     # points, the slot's line straight on each facet)
SLOT_STEP = 1.0      # studs: the roof edge is sampled this often along its length
Z_STEP = 1.0         # rule_hits' height step (a stud: finer than any facade part's height)
FIT_TOL = 1e-3       # studs: a shoe's row against its box (the tables' places)
SQUARE_TOL = 1e-6    # a shoe seated on a member faces square to it within this (1 - cosine)
U_EPS = 1e-9         # a glass-line fraction's rounding: a sample on a slot line's end point reads on it
AXIS_EPS = 1e-9      # an axis this short (squared) gives no separating direction
BOX_CORNERS, WEDGE_CORNERS = 8, 6
META_SOURCE = 0      # a decoded Meta row's sourceId column
META_COMPONENT = 2   # a decoded Meta row's component column
STONE_THROUGH = frozenset((KFIN.COMPONENT, KFIN.COMPONENT_PILASTER))   # the kit's proud stone the roof passes and
                     # stops against (its fins and pilasters): the roof's own fin check keeps the roof off it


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


def aabb(c):
    return [min(p[i] for p in c) for i in range(3)], [max(p[i] for p in c) for i in range(3)]


def aabbs_meet(a, b, tol):
    return all(a[0][i] < b[1][i] - tol and b[0][i] < a[1][i] - tol for i in range(3))


def hits_rows(view, box_corners, skip=()):
    """The Parts indices (not in skip) the solid overlaps by more than TOUCH_TOL: the parts whose aabbs meet its
    (aabbs_meet's test on view.boxes(), every part at once), then overlap on those."""
    box = aabb(box_corners)
    out = []
    if len(view.parts) == 0:
        return out
    lo, hi = view.boxes()
    meet = np.ones(len(view.parts), dtype=bool)
    for k in range(3):
        meet &= (box[0][k] < hi[:, k] - TOUCH_TOL) & (lo[:, k] < box[1][k] - TOUCH_TOL)
    for j in np.flatnonzero(meet):
        i = int(j) + 1
        if i not in skip and overlap(box_corners, view.corners(i), TOUCH_TOL):
            out.append(i)
    return out


# ---------------------------------------------------------------------------------------------------- the rule
def rule_hits(tower, windows, box):
    z0, z1 = RS.box_z(box)
    z0, z1 = max(z0, ST.LOBBY_TOP), min(z1, tower["top"])
    if z1 <= z0:
        return []
    zs = sorted(set(RS.levels(tower, z0, z1)) | {z0 + i * Z_STEP for i in range(1, int((z1 - z0) / Z_STEP) + 1)
                                                if z0 + i * Z_STEP < z1})
    rect = RS.box_rect(box)
    polys = {}   # the loft's outline per height in zs, taken when a facet first needs it
    out = []
    for k in range(tower["sides"]):
        held = ST.window_holds(windows, k)
        for z in zs:
            if any(w[RS.W_Z0] <= z <= w[RS.W_Z1] for w in held):
                continue
            poly = polys.get(z)
            if poly is None:
                poly = polys[z] = ST.envelope(tower, z)
            if FC.shell_band_misses(poly, k, rect):
                continue
            cut = RS.loft_shell_cut(poly, k, rect)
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


def _shoe_built(view, parts, shoe, pieces):
    """The shoe's rows build its pieces (seoul_towers_roof_seat.shoe_pieces): a whole shoe one row as its box; a cut one
    its lower box and, over it, wedges inside the box up to the box's top."""
    if len(pieces) == 1:
        return len(parts) == 1 and _same_box(view.corners(parts[0]), shoe)
    (cx, cy, _), size, (rect, z0, z1) = shoe[RS.ENV_C], shoe[RS.ENV_S], pieces[0]
    lower = dict(shoe, **{RS.ENV_C: (cx, cy, (z0 + z1) / 2), RS.ENV_S: (size[0], size[1], z1 - z0)})
    rows = [view.corners(i) for i in parts]
    fits = [all(RS.plan_dist(rect, p[:2]) <= FIT_TOL * 10 or G.inside(p[:2], rect) for p in c) for c in rows]
    tops = max(p[2] for c in rows for p in c)
    return (sum(1 for c in rows if len(c) == BOX_CORNERS and _same_box(c, lower)) == 1 and all(fits)
            and abs(tops - RS.box_z(shoe)[1]) <= FIT_TOL * 10)


def tower_windows(tables, key):
    """The tower's facade windows in the section's Facade table (every module's)."""
    return next((f.get("windows", []) for f in tables.get("Facade", {}).get("towers", []) if f["key"] == key), [])


def _back(shoe):
    """(the shoe's back face's plan centre, its unit plan direction)."""
    yaw = math.radians(shoe[RS.ENV_YAW])
    d = (math.cos(yaw), math.sin(yaw))
    return (shoe[RS.ENV_C][0] - d[0] * shoe[RS.ENV_S][0] / 2, shoe[RS.ENV_C][1] - d[1] * shoe[RS.ENV_S][0] / 2), d


def seat_of(shoe, faces):
    """The member face (seoul_towers_roof_seat.member_sides' record) the shoe's back face sits on (answer 142: square
    to it, within FIT_TOL of its plane and its back's centre between its ends), or None: the shoe sits in the
    facade."""
    back, d = _back(shoe)
    for f in faces:
        a, b, n = f[RS.MF_A], f[RS.MF_B], f[RS.MF_OUT]
        ln = math.dist(a, b)
        t = ((back[0] - a[0]) * (b[0] - a[0]) + (back[1] - a[1]) * (b[1] - a[1])) / (ln * ln)
        on = abs((back[0] - a[0]) * n[0] + (back[1] - a[1]) * n[1]) <= FIT_TOL * 10
        if on and 0 <= t <= 1 and d[0] * n[0] + d[1] * n[1] >= 1 - SQUARE_TOL:
            return f
    return None


def seats_wholly(shoe, face):
    """The shoe's whole back face on the member face: both its plan ends between the face's ends and its heights
    within the face's, within FIT_TOL."""
    back, d = _back(shoe)
    a, b = face[RS.MF_A], face[RS.MF_B]
    ln = math.dist(a, b)
    half = shoe[RS.ENV_S][1] / 2
    ts = [((back[0] + d[1] * i * half - a[0]) * (b[0] - a[0]) + (back[1] - d[0] * i * half - a[1]) * (b[1] - a[1]))
          / (ln * ln) for i in (-1, 1)]
    z0, z1 = RS.box_z(shoe)
    return (all(-FIT_TOL / ln <= t <= 1 + FIT_TOL / ln for t in ts) and z0 >= face[RS.MF_Z0] - FIT_TOL
            and z1 <= face[RS.MF_Z1] + FIT_TOL)


def _in_facade(shoe, spring, outline):
    """(seated, off): a shoe off any member seats in the facade when its spring stands on or outside the outline (off
    studs out: an edge beam's end a slot off it, a spine's end plate set back to stay on an oblique face) and a corner
    of the shoe lies inside the outline (brief 46 item 15: a corner inside the outline counts as seated)."""
    px, py, _ = spring[RS.SP_POINT]
    off = plan_dist(outline, (px, py)) * (-1 if G.inside((px, py), outline) else 1)
    return off >= -FIT_TOL * 10 and any(G.inside(c, outline) for c in RS.box_rect(shoe)), off


def check_seats(ctx, plans):
    """Each shoe seats wholly on a member's face (its back on the face, any side of the member: seats_wholly) or in
    the facade (_in_facade, on face_band's stepped outline); a kit tower's on a member's face (seoul_towers_roof_seat
    .kit_band's members)."""
    out = []
    for p in plans:
        t = p[RS.P_TOWER]
        kit = ST.is_kit(t)   # a kit tower's shoes are only those on members: its stone takes no shoe box
        fb = RS.kit_band(ctx, t["key"]) if kit else RS.face_band(ctx, t["key"], ST.LOBBY_TOP, t["top"])
        seats, loose, offs = {}, [], {}
        for shoe, spring in p[RS.P_SHOES]:
            face = seat_of(shoe, fb[RS.FB_MEMBER_SIDES])
            seated, off = (False, 0.0) if kit else _in_facade(shoe, spring,
                                                               fb[RS.FB_OUTLINE_AT](spring[RS.SP_POINT][2]))
            if face is not None and not seats_wholly(shoe, face):
                loose.append(spring[RS.SP_ROLE])
            elif face is not None:
                seats[spring[RS.SP_ROLE]] = face[RS.MF_ID]
            elif not seated:
                loose.append(spring[RS.SP_ROLE])
            else:
                seats[spring[RS.SP_ROLE]] = "facade"
                offs[spring[RS.SP_ROLE]] = round(off, 3)
        out.append((not loose, f"{t['key']} shoes seat on {seats} (springs off the outline by {offs}, a corner of each "
                               f"shoe inside it); {loose} on neither a member's face (wholly) nor the "
                               f"(stepped) facade"))
    return out


def check_shoes(ctx, roof, view, plans, tables):
    out = []
    built = {s[RS.ENV_ID]: (s, sp, p) for p in plans for s, sp in p[RS.P_SHOES]}
    pieces = {i: piece for p in plans for i, piece in p[RS.P_PIECES].items()}
    by_source = _parts_by_source(view)
    missing, misfit, off = [], [], []
    pairs = RS.shoe_pairs(ctx, roof)
    for shoe, spring in pairs:
        if shoe[RS.ENV_ID] not in built:
            missing.append(f"{spring[RS.SP_TOWER]} {spring[RS.SP_ROLE]}")
            continue
        parts = by_source.get(shoe[RS.ENV_ID], [])
        if not _shoe_built(view, parts, shoe, pieces[shoe[RS.ENV_ID]]):
            misfit.append(shoe[RS.ENV_ID])
        (px, py, pz), (dx, dy) = spring[RS.SP_POINT], spring[RS.SP_DIR]
        front = (shoe[RS.ENV_C][0] + dx * shoe[RS.ENV_S][0] / 2, shoe[RS.ENV_C][1] + dy * shoe[RS.ENV_S][0] / 2)
        if math.hypot(front[0] - px, front[1] - py) > FIT_TOL or abs(shoe[RS.ENV_C][2] - pz) > FIT_TOL:
            off.append(shoe[RS.ENV_ID])
    out.append((not missing and not misfit and not off,
                f"roof seat: {len(pairs)} shoes (a kit tower's stone takes the rest of the springs), each in the "
                f"rows ({missing} without, {misfit} "
                f"not as shoe_box and its cut, {off} off the bearing face)"))
    for p in plans:
        tower = p[RS.P_TOWER]
        for shoe, spring in p[RS.P_SHOES]:
            rows = hits_rows(view, corners_of(shoe), skip=set(by_source.get(shoe[RS.ENV_ID], [])))
            rule = rule_hits(tower, tower_windows(tables, tower["key"]), shoe)
            out.append((not rows and not rule, f"{tower['key']} {spring[RS.SP_ROLE]} shoe {shoe[RS.ENV_ID]}: meets "
                                               f"{len(rows)} Towers rows {rows[:5]} and the facade rule at "
                                               f"{len(rule)} facet heights {rule[:3]}"))
    return out


def _rows_of(view, components):
    """The Parts indices whose Meta component is one of components."""
    metas = {m for m, row in enumerate(view.metas, start=1) if row[META_COMPONENT] in components}
    return {i for i in range(1, len(view.parts) + 1) if view.col(i, "meta") in metas}


def check_envelopes(ctx, roof, view, tables, towers):
    out = []
    through = _rows_of(view, STONE_THROUGH)
    for env in roof.roof_envelopes(ctx):
        rows = hits_rows(view, corners_of(env), skip=through)
        rule = []
        for t in towers:
            if not ST.is_kit(t):   # a kit tower has no loft facade rule: its face is stone (the roof's fin check)
                rule += [(t["key"], k, z) for k, z in rule_hits(t, tower_windows(tables, t["key"]), env)]
        out.append((not rows and not rule, f"roof envelope {env[RS.ENV_ID]} ({env[RS.ENV_ROLE]}): meets {len(rows)} "
                                           f"Towers rows {rows[:5]} and the facade rule at {len(rule)} facet "
                                           f"heights {rule[:3]} (touching allowed; the kit's fin and pilaster "
                                           f"stone, {len(through)} rows, the roof's fin check measures)"))
    return out


def _samples(edge):
    for a, b in zip(edge, edge[1:]):
        n = max(1, math.ceil(math.dist(a, b) / SLOT_STEP))
        for i in range(n):
            yield tuple(a[j] + (b[j] - a[j]) * i / n for j in range(3))
    yield tuple(edge[-1])


plan_dist = RS.plan_dist   # re-exported (API)


def _fill_cells(tower, plain, fills, k):
    """The seat's own windows' cells on facet k: (cells, holes, slot) over every window holding it."""
    cells, holes, slot = [], [], []
    for f in fills:
        w = f[RS.P_WINDOW]
        if k + 1 in w[RS.W_FACETS]:
            hs, line = f[RS.P_HOLES].get(k, []), f[RS.P_SLOT].get(k, [])
            cells += RF.cells(tower, plain, k, w[RS.W_Z0], w[RS.W_Z1], hs, line)
            holes, slot = holes + hs, slot or line
    return cells, holes, slot


def _layers(p):
    """[(z0, z1, lines, {edge: (cells, holes, slot)})]: the facade the seat's cuts lie on, by heights: each recess
    row's stepped outline (its held edges the recess fill's cuts, cells over the row's heights; the rest the seat's
    own windows'), and the loft's own outline outside the recess window (the seat's own windows')."""
    tower, rec, plan = p[RS.P_TOWER], p[RS.P_RECESS] or {}, p[RS.P_PLAN]
    plain = RC.Lines(tower, {})
    own = {}
    for f in p[RS.P_FILLS]:
        for k in f[RS.P_WINDOW][RS.W_FACETS]:
            own[k - 1] = _fill_cells(tower, plain, p[RS.P_FILLS], k - 1)
    if plan is None:
        return [(-math.inf, math.inf, plain, own)]
    w0, w1 = plan["window"][RS.W_Z0], plan["window"][RS.W_Z1]
    out = [(-math.inf, w0, plain, own), (w1, math.inf, plain, own)]
    held = set(plan["held"])
    for row, r in enumerate(plan["rows"]):
        lines = RC.Lines(tower, r["profile"])
        cells = {}
        for i, (k, depth) in enumerate(lines.edges):
            if k in held and i in rec.get(row, {}):
                holes, slot = rec[row][i]
                chord = min(lines.chord(i, z) for z in (r["z0"], r["z1"]))
                cells[i] = (FC.cells(chord, r["z0"], r["z1"], holes, slot), holes, slot)
            elif k not in held and depth == 0.0 and k in own:
                cells[i] = own[k]
        out.append((r["z0"], r["z1"], lines, cells))
    return out


def check_slot(ctx, roof, plans):
    out = []
    spines = RS.spine_boxes(ctx, roof)
    for p in plans:
        tower = p[RS.P_TOWER]
        if ST.is_kit(tower):   # a kit tower has no slot glass (seoul_towers_roof_seat._kit_plan): its face is stone
            out.append((True, f"INFO {tower['key']} slot: a kit tower's face is stone, no slot glass to measure"))
            continue
        layers = _layers(p)
        reach = RS.band_reach(p[RS.P_SHOES])
        edge = list(roof.roof_edge(ctx, tower["key"]))
        worst, lost, shod, front, cut, spined = 0.0, 0, 0, 0, 0, 0
        for a, b in zip(edge, edge[1:]):
            if not (RS.on_glass(_layer(layers, a[2])[0], a, reach) and RS.on_glass(_layer(layers, b[2])[0], b, reach)):
                front += 1
                continue
            if not RS.slot_clear(a, b, spines):
                spined += 1
                continue
            for q in _samples([a, b]):
                lines, cells = _layer(layers, q[2])
                if abs(RS.slot_gap(lines, q, reach) - RS.SLOT_W) > SLOT_TOL:
                    cut += 1     # the edge's straight run between its points cuts a corner of the outline here
                    continue
                i, u = RS.nearest(lines.at(q[2], RF.GLASS_IN), q)
                spots = _spots(i, u, len(lines.edges))
                if _at_shoe(cells, spots, q[2], FC.MERGE / lines.chord(i, q[2], RF.GLASS_IN)):
                    shod += 1
                    continue
                e = _slot_z(cells, spots, q[2])
                if e is None:
                    lost += 1
                    continue
                worst = max(worst, abs(e - q[2]))
        on = [(q, _layer(layers, q[2])[0]) for q in edge if RS.on_glass(_layer(layers, q[2])[0], q, reach)]
        off = max((min(abs(RS.slot_gap(ln, q, reach) - RS.SLOT_W), abs(RS.bridged_gap(ln, q, reach) - RS.SLOT_W))
                   for q, ln in on), default=0.0)   # SLOT_W off the outline, or off its pockets' straight line
        out.append((lost == 0 and worst <= SLOT_TOL and off <= SLOT_TOL,
                    f"{tower['key']} slot: lit glass under every roof edge sample on the glass ({lost} without, "
                    f"{shod} at a shoe, {cut} where its straight runs cut a corner off SLOT_W; {front} edge spans in "
                    f"front of a rig member and {spined} where a spine passes, no slot), its line at most "
                    f"{worst:.3f} off the edge's (SLOT_TOL {SLOT_TOL}); the edge's points on the glass {off:.3f} off "
                    f"SLOT_W {RS.SLOT_W} from the outline or, passing a pocket, its bridged line (brief 43 answer 11: \"Run "
                    f"straight past\"), the least over the roof's band {reach:.2f} below "
                    f"the edge"))
    return out


def _chain_dist(chain, p):
    """Plan point p's distance from the open chain of plan points."""
    best = math.inf
    for a, b in zip(chain, chain[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln2 = dx * dx + dy * dy
        t = 0.0 if ln2 == 0.0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / ln2))
        best = min(best, math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t))
    return best


def slot_points(p):
    """The plan's lit slot points (x, y, z) on the glass line: its own windows' lines and the recess fill's."""
    tower, plain = p[RS.P_TOWER], RC.Lines(p[RS.P_TOWER], {})
    out = [plain.point(k, u, z) for f in p[RS.P_FILLS] for k, line in f[RS.P_SLOT].items() for u, z in line
           if z is not FC.SLOT_GAP]
    for row, cuts in (p[RS.P_RECESS] or {}).items():
        lines = RC.Lines(tower, p[RS.P_PLAN]["rows"][row]["profile"])
        out += [lines.point(i, u, z) for i, (_, line) in cuts.items() for u, z in line if z is not FC.SLOT_GAP]
    return out


def check_slot_reach(ctx, roof, plans):
    """No lit slot is left where the roof's edge no longer runs (brief 59 item 4: SKY GATE's edge starts at the
    return's root J): every slot point lies within SLOT_W, the glass's depth and SLOT_ON_TOL of the roof edge."""
    out = []
    for p in plans:
        key = p[RS.P_TOWER]["key"]
        edge = [(q[0], q[1]) for q in roof.roof_edge(ctx, key)]
        pts = slot_points(p)
        far = max((_chain_dist(edge, q) for q in pts), default=0.0)
        bound = RS.SLOT_W + RF.GLASS_IN + RS.SLOT_ON_TOL
        out.append((far <= bound, f"{key} slot: its {len(pts)} lit points at most {far:.3f} off the roof edge's line "
                                  f"(SLOT_W {RS.SLOT_W} + the glass's depth {RF.GLASS_IN} + SLOT_ON_TOL "
                                  f"{RS.SLOT_ON_TOL}): none where the edge doesn't run"))
    return out


NO_CELLS = ((), (), ())   # an edge without the seat's cuts: no cells, holes or slot


def _at_shoe(cells, spots, z, near=0.0):
    """Whether a glass-line point (its spots) at z lies in a shoe's hole, or within near of its sides (brief 46 item 15:
    a sample within the fill's merge distance of a shoe's opening counts as at the shoe)."""
    return any(h[0] - near <= u <= h[1] + near and h[2] <= z <= h[3]
               for i, u in spots for h in cells.get(i, NO_CELLS)[1])


def _slot_z(cells, spots, z):
    """The slot's line z where a glass-line point (its spots) at z lies in a lit slot cell, or None."""
    for i, u in spots:
        got = cells.get(i, NO_CELLS)
        for v in (u, u - U_EPS, u + U_EPS):
            e = FC.slot_at(got[2], v)
            if e is not None and _in_slot_cell(got[0], v, z):
                return e
    return None


def _layer(layers, z):
    """(lines, cells) of the layer (_layers) holding height z."""
    return next((lines, cells) for z0, z1, lines, cells in layers if z0 <= z <= z1)


def _spots(i, u, n):
    """Where a glass-line point (edge i, u) lies: the edge, and at a corner the next edge's end there too."""
    out = [(i, u)]
    if u <= 0:
        out.append(((i - 1) % n, 1.0))
    if u >= 1:
        out.append(((i + 1) % n, 0.0))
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
    for p, w in [(p, fill[RS.P_WINDOW]) for p in plans for fill in p[RS.P_FILLS]]:
        key = p[RS.P_TOWER]["key"]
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
        ws, rec = [f[RS.P_WINDOW] for f in p[RS.P_FILLS]], p[RS.P_RECESS] or {}
        where = "no window of its own" if not ws else "windows " + ", ".join(
            f"facets {w[RS.W_FACETS]} z {w[RS.W_Z0]} to {w[RS.W_Z1]}" for w in ws)
        cut = {row: {i: (len(h), len(sl)) for i, (h, sl) in cuts.items()} for row, cuts in rec.items()}
        out.append((model != 0 and (fins > 0 or not ws or len(rec) > 0),
                    f"INFO {t['key']} roof seat: {len(parts)} parts ({len(p[RS.P_SHOES])} shoes, {fins} lit slot "
                    f"wedges) on {where}; the recess fill takes its cuts {{row: {{edge: (holes, slot points)}}}} "
                    f"{cut}"))
    return out


def checks(ctx, tables, roof, sources):
    roof = RS.load_roof() if roof is None else roof
    if roof is None:
        return [(True, f"NOTE roof seat: {RS.ROOF_MODULE}.py not yet written: no shoes or slot to check")]
    towers = ST.tower_records(ctx, sources=sources)
    plans = RS.seat_plans(ctx, roof, towers, note=False)
    view = View(tables)
    import seoul_towers_roof_brace as RB   # lazily: it imports this module at its top level
    return (check_shoes(ctx, roof, view, plans, tables) + check_seats(ctx, plans)
            + check_envelopes(ctx, roof, view, tables, towers) + check_slot(ctx, roof, plans)
            + check_slot_reach(ctx, roof, plans)
            + check_windows(tables, plans) + check_counts(view, plans) + RB.checks(ctx, tables, roof, view, plans))
