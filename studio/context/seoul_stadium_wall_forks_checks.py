"""The stadium wall's forks, the checks (brief 56 items 18, 21, 26, 40, 41 and 68): seoul_stadium_wall_forks.checks
and fork_clearances, on the built rows (the Stadium section's tables and, once they have run, the Roof's and the
Towers' in ctx.tables), never a rebuild of the rows. Plan studs.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_test.py (with the module's)

API
    checks(ctx, tables, lay) -> [(passed, message)]: seoul_stadium_wall_forks.checks' lines (its docstring), the tie's
        last (seoul_stadium_wall_forks_tie_checks.tie_lines).
    fork_clearances(ctx) -> {forks.RIB_CLEAR, forks.TOWER_EDGE_CLEAR}: seoul_stadium_wall_forks' (its docstring).
    The feet (item 68): every foot socket's base on its branch's axis within FIT_TOL; every bearing plate's corners on
    the ring beam's top inside its faces and within the pier's width either side of its bearing (the largest overhang
    reported); every plate cap's axis square to its plate, seated on its top and inside it.
    The tops (items 41 and 68): every top socket's base on its branch's axis within FIT_TOL (a socket's branch: the
    branch row it runs most nearly parallel to, within PARALLEL, and nearest; sockets and branches carry different
    source ids at the top); every top knuckle touching its shoe; every shoe's four caps square to its bottom, seated
    on it and inside a shoe row's bottom face; once the Roof section has run, every top shoe row's corners inside the
    plan of the edge beam rows it touches (the largest overhang reported).
    The towers: once the Towers section has run, every fork row but the tie's (the tie's own line,
    seoul_stadium_wall_forks_tie_checks) more than JOINT_TOL off every Towers row, the rows within it listed; PENDING
    before. tower_gap(ctx, dec, idx) -> TowerGap or None: that measurement for any rows idx (both checks call it), None
    before the Towers section has run; tower_lines(ctx, dec, idx) -> the fork rows' line.
    Pure parts, rows passed in: family_rows(dec) -> {component: [row index]}; socket_gaps(dec, fam) -> {source id
    stem: [each socket base's furthest end off its branch's axis]}; plan_hull(points) -> their plan's convex hull;
    overhang(points, hulls) -> how far plan points stand outside every hull (0 inside one);
    least_distance(solids_a, solids_b, reach) -> studs (reach when none is nearer); end_shoes(lay) -> the indices of
    each beam's first and last shoe; lowest_face(points) -> a box's most downward face; below(face, depth) -> that
    face swept depth straight down, as corners.
"""
from __future__ import annotations

import collections
import math
from typing import Any, NamedTuple, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_dims as sdims
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks as forks
import seoul_stadium_wall_forks_geom as geom

Check = tuple[bool, str]
INFO = True
F_MODEL = rows.FIELDS[rows.KEY_PARTS].index("model")
F_META = rows.FIELDS[rows.KEY_PARTS].index("meta")
F_SHAPE = rows.FIELDS[rows.KEY_PARTS].index("shape")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
META_SOURCE = rows.FIELDS[rows.KEY_META].index("sourceId")
META_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")
BEAM_COMPONENTS = (redges.C_BEAM, redges.C_CORE, redges.C_END, redges.C_SPRINGER)   # the edge beam itself
LINE_COMPONENTS = (redges.C_LINE, redges.C_LINE_FILL, redges.C_UPLIGHT)            # the shoes keep LINE_REVEAL off
L_PART, L_CLASS, L_FACE = (rows.FIELDS[rows.KEY_LIGHTS].index(f) for f in ("part", "class", "face"))
BOX_FACES = tuple((axis, sign) for axis in range(3) for sign in (0, 1))   # seoul_rows.corners' box: corner i has bit
                                                                         # (2 - axis) of i set on the sign 1 face
FORK_STEM = forks.FORK_ID.split("%")[0]       # a foot's rows' source ids start with this
SHOE_STEM = forks.SHOE_ID.split("%")[0]       # a top's (its shoe, caps, knuckle and sockets)
PARALLEL = redges.FIT_TOL                     # a socket runs along a branch row when 1 - |cos| between them is under
SHOE_CAPS = len(geom.CORNER_SIGNS)            # a top shoe's caps: one at each corner of its two ends' cheeks
PREFIX = "wall forks: "
MAX_LISTED = 5
TOWERS = "Towers"                             # seoul_plan.SECTIONS' key


class Decoded:
    """A section's encoded tables decoded once: parts, models, metas, lights."""

    def __init__(self, tables: dict[str, Any]):
        d = rows.reader(tables).decoded()
        self.parts, self.models, self.metas = d[rows.KEY_PARTS], d[rows.KEY_MODELS], d[rows.KEY_META]
        self.lights = d[rows.KEY_LIGHTS]

    def model_name(self, i: int) -> str:
        m = self.parts[i - 1][F_MODEL]
        return "" if m == 0 else self.models[m - 1][M_NAME]

    def meta(self, i: int) -> Sequence[Any]:
        return self.metas[self.parts[i - 1][F_META] - 1]

    def select(self, prefix: str) -> list[int]:
        return [i for i in range(1, len(self.parts) + 1) if self.model_name(i).startswith(prefix)]


def family_rows(dec: Decoded) -> dict[str, list[int]]:
    out: dict[str, list[int]] = collections.defaultdict(list)
    for i in dec.select(forks.FAMILY.MODEL_PREFIX):
        out[dec.meta(i)[META_COMPONENT]].append(i)
    return dict(out)


def _solids(dec: Decoded, idx: Sequence[int], owner: str) -> list[Any]:
    import seoul_roof_checks as rc  # loaded here: the roof's checks may import the forks module

    return [rc.solid_of(dec.parts[i - 1], owner, i) for i in idx]


def least_distance(a: Sequence[Any], b: Sequence[Any], reach: float) -> float:
    """The least exact distance between any solid of a and any of b (seoul_roof_checks.Solid), reach at most: b's
    solids found through the roof checks' cell hash round each of a's boxes, the pairs taken in their boxes' gap
    order, stopping once a box gap passes the best found."""
    import seoul_roof_checks as rc

    cells = rc.grid(b)
    cand = sorted((g, i, j) for i, sa in enumerate(a) for j in rc.near(cells, sa.box, reach)
                  if (g := rc.box_gap(sa.box, b[j].box)) < reach)
    best = reach
    for g, i, j in cand:
        if g >= best:
            break
        best = min(best, rc.convex_distance(a[i], b[j]))
    return best


def _near(a: Sequence[Any], b: Sequence[Any], reach: float) -> list[Any]:
    """The solids of b whose box comes within reach of a's boxes' overall box (a shoe's pieces)."""
    lo = [min(s.box[k] for s in a) - reach for k in range(3)]
    hi = [max(s.box[k + 3] for s in a) + reach for k in range(3)]
    return [s for s in b if all(s.box[k] <= hi[k] and s.box[k + 3] >= lo[k] for k in range(3))]


def end_shoes(lay: Any) -> set[int]:
    """The indices (into lay.shoes, in each beam's order) of the first and last shoe on every beam."""
    out: set[int] = set()
    for key in {s.key for s in lay.shoes}:
        mine = [k for k, s in enumerate(lay.shoes) if s.key == key]
        out |= {mine[0], mine[-1]}
    return out


def _face(points: Sequence[Any], axis: int, sign: int) -> list[Any]:
    return [p for i, p in enumerate(points) if (i >> (2 - axis)) & 1 == sign]


def _normal(points: Sequence[Any], face: Sequence[Any]) -> tuple[float, float, float]:
    """A box face's outward unit normal (from the box's centre to the face's)."""
    c = [sum(p[k] for p in points) / len(points) for k in range(3)]
    f = [sum(p[k] for p in face) / len(face) for k in range(3)]
    d = [f[k] - c[k] for k in range(3)]
    n = math.sqrt(sum(x * x for x in d))
    return (d[0] / n, d[1] / n, d[2] / n)


def lowest_face(points: Sequence[Any]) -> list[Any]:
    """A box's corners (seoul_rows.corners' order) on the face whose outward normal points most down (a line strip's
    Bottom face, its Soffit light's)."""
    return min((_face(points, a, s) for a, s in BOX_FACES), key=lambda f: _normal(points, f)[2])


def below(face: Sequence[Any], depth: float) -> list[Any]:
    """A face (4 corners) swept depth straight down: the 8 corners of the space under it, within its own plan."""
    return list(face) + [(p[0], p[1], p[2] - depth) for p in face]


def fork_clearances(ctx: Any) -> dict[str, float]:
    """Without both sections' rows (the roof's checks run alone) nothing is measured: REACH each, the farthest looked."""
    tables = getattr(ctx, "tables", {})
    if not tables.get(forks.STADIUM) or not tables.get(forks.ROOF):
        return {forks.RIB_CLEAR: forks.REACH, forks.TOWER_EDGE_CLEAR: forks.REACH}
    st, rf = Decoded(tables[forks.STADIUM]), Decoded(tables[forks.ROOF])
    mine = _solids(st, st.select(forks.FAMILY.MODEL_PREFIX), forks.STADIUM)
    edges = _solids(rf, rf.select(forks.TOWER_EDGE_PREFIX), forks.ROOF)
    rest = [i for i in range(1, len(rf.parts) + 1)
            if not rf.model_name(i).startswith((forks.MOUTH_PREFIX, forks.TOWER_EDGE_PREFIX))]
    others = _solids(rf, rest, forks.ROOF)
    return {forks.RIB_CLEAR: least_distance(mine, others, forks.REACH),
            forks.TOWER_EDGE_CLEAR: least_distance(mine, edges, forks.REACH)}


# --- the checks -------------------------------------------------------------------------------------------------------
def checks(ctx: Any, tables: dict[str, Any], lay: Any) -> list[Check]:
    dec = Decoded(tables)
    fam = family_rows(dec)
    if not fam:
        return [(False, PREFIX + "no row in a %s model" % forks.FAMILY.MODEL_PREFIX)]
    gaps = socket_gaps(dec, fam)
    import seoul_stadium_wall_forks_tie_checks as tie_checks  # loaded here: it imports this module

    tied = set(tie_checks.tie_rows(dec, fam))
    ours = sorted(i for idx in fam.values() for i in idx if i not in tied)
    return (_count_lines(dec, fam, lay) + _chunk_lines(dec) + _foot_lines(ctx, dec, fam, lay, gaps.get(FORK_STEM, []))
            + _landing_lines(dec, fam, lay, gaps.get(SHOE_STEM, [])) + _top_cap_lines(dec, fam, lay)
            + _roof_lines(ctx, dec, fam) + tower_lines(ctx, dec, ours)
            + tie_checks.tie_lines(ctx, tables, lay))


def _count_lines(dec: Decoded, fam: dict[str, list[int]], lay: Any) -> list[Check]:
    total = sum(len(v) for v in fam.values())
    want = len(lay.branches)
    landed = sum(len(s.branches) for s in lay.shoes)
    out: list[Check] = [
        (INFO, PREFIX + "%d parts: %s" % (total, ", ".join("%s %d" % (k, len(v)) for k, v in sorted(fam.items())))),
        (INFO, PREFIX + "%d forks, %d branches, %d crossings, %d top shoes, %d tie pieces; %d branches not built "
         "(%s)" % (len(lay.forks), want, len(lay.pairs), len(lay.shoes), sum(len(t.pieces) for t in lay.ties),
                   len(lay.skipped), "; ".join("%s %.0f>%.0f" % (s.key, s.pier, s.to) for s in lay.skipped))),
        (landed == want and all(len(f.branches) > 0 for f in lay.forks),
         PREFIX + "every branch has a foot and a shoe (%d of %d land)" % (landed, want)),
        (INFO, PREFIX + "part count %d against item 18's %d to %d for the whole wall" % (
            total, forks.BRIEF_PARTS[0], forks.BRIEF_PARTS[1]))]
    return out


def _chunk_lines(dec: Decoded) -> list[Check]:
    import seoul_plan  # the core's chunk cap

    per = collections.Counter(dec.model_name(i) for i in dec.select(forks.FAMILY.MODEL_PREFIX))
    big = sorted((n, m) for m, n in per.items() if n > seoul_plan.CHUNK)
    return [(len(big) == 0, PREFIX + "%d models, every one at most %d parts (over: %s)" % (
        len(per), seoul_plan.CHUNK, big[:MAX_LISTED]))]


# --- the feet (item 68) -----------------------------------------------------------------------------------------------
Pt = tuple[float, float, float]


def _axes(dec: Decoded, i: int) -> tuple[Pt, list[Pt], list[float]]:
    """A box or cylinder row's centre, its local X, Y and Z unit axes and its sizes along them (seoul_rows.corners'
    order: corner k has bit (2 - axis) of k set on the axis' far face)."""
    c = rows.corners(dec.parts[i - 1])
    centre = tuple(sum(p[k] for p in c) / len(c) for k in range(3))
    out, size = [], []
    for step in (4, 2, 1):
        d = [c[step][k] - c[0][k] for k in range(3)]
        n = math.sqrt(sum(x * x for x in d))
        out.append((d[0] / n, d[1] / n, d[2] / n))
        size.append(n)
    return centre, out, size


def _dot(a: Sequence[float], b: Sequence[float]) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _off_line(p: Sequence[float], centre: Sequence[float], d: Sequence[float]) -> float:
    q = [p[k] - centre[k] for k in range(3)]
    t = _dot(q, d)
    return math.sqrt(max(0.0, _dot(q, q) - t * t))


def socket_gaps(dec: Decoded, fam: dict[str, list[int]]) -> dict[str, list[float]]:
    """Per socket base, by its source id's stem (FORK_STEM, SHOE_STEM): how far its axis (its two end faces' centres)
    stands off its branch's axis (the branch row it runs most nearly parallel to, within PARALLEL, and nearest; inf
    when none runs along it)."""
    lines = [_axes(dec, i) for i in fam.get(forks.FAMILY.BRANCH, [])]
    out: dict[str, list[float]] = collections.defaultdict(list)
    for i in fam.get(forks.FAMILY.SOCKET, []):
        c, ax, size = _axes(dec, i)
        ends_ = [[c[k] + s * ax[0][k] * size[0] / 2 for k in range(3)] for s in (-1.0, 1.0)]
        along = [line for line in lines if 1.0 - abs(_dot(line[1][0], ax[0])) <= PARALLEL]
        gap = min((max(_off_line(e, bc, bax[0]) for e in ends_) for bc, bax, _ in along), default=math.inf)
        sid = dec.meta(i)[META_SOURCE]
        out[SHOE_STEM if sid.startswith(SHOE_STEM) else FORK_STEM].append(gap)
    return dict(out)


def _past_top(ctx: Any, lay: Any, p: Sequence[float], bearing: float) -> float:
    """How far a plan point stands outside the ring beam's top (a dims.RING_FACETS-gon ring on dims.RING_PHASE) or the
    pier's head's width either side of its bearing (0 inside)."""
    a0, a1 = wd.ring_beam_r(ctx)
    facet = geom.FULL_TURN / sdims.RING_FACETS
    deg = geom.bearing_of(lay.frame, p)
    mid = sdims.RING_PHASE + (math.floor((deg - sdims.RING_PHASE) / facet) + 0.5) * facet
    r = math.hypot(p[0] - lay.frame.root[0], p[1] - lay.frame.root[1])
    proj = r * math.cos(math.radians(deg - mid))
    along = abs(r * math.sin(math.radians(geom.wrap(deg - bearing))))
    return max(0.0, a0 - proj, proj - a1, along - wd.PIER_W / 2)


def _foot_lines(ctx: Any, dec: Decoded, fam: dict[str, list[int]], lay: Any, gaps: list[float]) -> list[Check]:
    """Each foot socket on its branch's axis; each bearing plate on the ring beam's top inside it and the pier's
    width; each plate cap square to its plate, on its top, inside it."""
    bearing = {forks.FORK_ID % f.n: f.bearing for f in lay.forks}
    top = wd.ring_beam_z(ctx)[1]
    plates = _by_source(dec, fam.get(forks.FAMILY.BASE, []))
    caps = _by_source(dec, fam.get(forks.FAMILY.BOLT, []))
    over, seat, tilt, cap_off, n_caps = 0.0, 0.0, 0.0, 0.0, 0
    for sid, i in ((sid, i) for sid, idx in plates.items() for i in idx):
        pts = rows.corners(dec.parts[i - 1])
        over = max([over] + [_past_top(ctx, lay, q, bearing[sid]) for q in pts])
        seat = max(seat, abs(min(q[2] for q in pts) - top))
        c, ax, size = _axes(dec, i)
        k = min(range(3), key=lambda j: size[j])
        normal = ax[k] if ax[k][2] > 0 else tuple(-x for x in ax[k])
        face = _dot(c, normal) + size[k] / 2
        for j in caps.get(sid, []):
            cc, cax, csize = _axes(dec, j)
            n_caps += 1
            tilt = max(tilt, 1.0 - abs(_dot(cax[0], normal)))
            low = _dot(cc, normal) - csize[0] / 2
            inside = max(abs(_dot([cc[m] - c[m] for m in range(3)], ax[q])) + csize[1] / 2 - size[q] / 2
                         for q in range(3) if q != k)
            cap_off = max(cap_off, abs(low - face), inside)
    worst = max(gaps, default=math.inf)
    want = sum(len(f.branches) for f in lay.forks)
    return [(len(gaps) == want and worst <= redges.FIT_TOL,
             PREFIX + "every foot socket on its branch's axis: %d of %d, the furthest off %.4f (at most FIT_TOL %g)"
             % (len(gaps), want, worst, redges.FIT_TOL)),
            (len(plates) == len(lay.forks) and over <= redges.FIT_TOL and seat <= redges.FIT_TOL,
             PREFIX + "every bearing plate on the ring beam's top (furthest off %.4f), inside it and the pier's width "
             "either side of its bearing: the largest overhang %.4f (at most FIT_TOL %g)" % (seat, over,
                                                                                           redges.FIT_TOL)),
            (n_caps == 4 * len(plates) and tilt <= redges.FIT_TOL and cap_off <= redges.FIT_TOL,
             PREFIX + "every plate's %d bolt caps square to it (the most tilted %.2e), seated on its top and inside it "
             "(furthest off %.4f)" % (n_caps, tilt, cap_off))]


def _by_source(dec: Decoded, idx: Sequence[int]) -> dict[str, list[int]]:
    out: dict[str, list[int]] = collections.defaultdict(list)
    for i in idx:
        out[dec.meta(i)[META_SOURCE]].append(i)
    return out


def plan_hull(points: Sequence[Sequence[float]]) -> list[tuple[float, float]]:
    """The convex hull of the points' plan, counter-clockwise (monotone chain)."""
    pts = sorted({(p[0], p[1]) for p in points})

    def turn(o: Sequence[float], a: Sequence[float], b: Sequence[float]) -> float:
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower: list[tuple[float, float]] = []
    upper: list[tuple[float, float]] = []
    for chain, seq in ((lower, pts), (upper, pts[::-1])):
        for p in seq:
            while len(chain) >= 2 and turn(chain[-2], chain[-1], p) <= 0:
                chain.pop()
            chain.append(p)
    return lower[:-1] + upper[:-1]


def overhang(points: Sequence[Sequence[float]], hulls: Sequence[Sequence[tuple[float, float]]]) -> float:
    """How far the plan points stand outside every hull (each counter-clockwise), the worst point's least: 0 when
    every point lies inside one."""
    worst = 0.0
    for p in points:
        worst = max(worst, min((_beyond(p, h) for h in hulls), default=math.inf))
    return worst


def _beyond(p: Sequence[float], hull: Sequence[tuple[float, float]]) -> float:
    """How far p stands past a counter-clockwise hull's furthest edge line (at most 0 inside)."""
    out = -math.inf
    for a, b in zip(hull, list(hull[1:]) + [hull[0]]):
        n = math.hypot(b[0] - a[0], b[1] - a[1])
        out = max(out, ((p[0] - a[0]) * (b[1] - a[1]) - (p[1] - a[1]) * (b[0] - a[0])) / n)
    return out


def _landing_lines(dec: Decoded, fam: dict[str, list[int]], lay: Any, gaps: list[float]) -> list[Check]:
    """Each top socket on its branch's axis; each top knuckle touching its shoe; every shoe within its reach along the
    beam."""
    shoes = _by_source(dec, fam.get(forks.FAMILY.TOP_SHOE, []))
    knuckles = _by_source(dec, fam.get(forks.FAMILY.KNUCKLE, []))
    want = sum(len(s.branches) for s in lay.shoes)
    loose, gap = [], 0.0
    for k in range(1, len(lay.shoes) + 1):
        sid = forks.SHOE_ID % k
        pieces = _solids(dec, shoes.get(sid, []), forks.STADIUM)
        d = least_distance(_solids(dec, knuckles.get(sid, []), forks.STADIUM), pieces, 1.0)
        gap = max(gap, d)
        if d > forks.JOINT_TOL:
            loose.append(sid)
    worst = max(gaps, default=math.inf)
    tips = end_shoes(lay)
    reach = [max(-s.shoe.along[0], s.shoe.along[1]) for s in lay.shoes]
    mid = max((r for k, r in enumerate(reach) if k not in tips), default=0.0)
    tip = max((r for k, r in enumerate(reach) if k in tips), default=0.0)
    return [(len(gaps) == want and worst <= redges.FIT_TOL,
             PREFIX + "every top socket on its branch's axis: %d of %d, the furthest off %.4f (at most FIT_TOL %g)"
             % (len(gaps), want, worst, redges.FIT_TOL)),
            (len(loose) == 0 and len(shoes) == len(lay.shoes),
             PREFIX + "every top knuckle hangs from its shoe: %d shoes, the widest gap %.4f (at most %g; %d apart: %s)"
             % (len(shoes), gap, forks.JOINT_TOL, len(loose), sorted(loose)[:MAX_LISTED])),
            (mid <= forks.SHOE_REACH and tip <= forks.SHOE_END_REACH,
             PREFIX + "every shoe within seoul_stadium_wall_dims.SHOE_REACH_ALONG %.2f of its landing along the beam "
             "(the longest %.2f), the first and last on each beam within SHOE_END_REACH_ALONG %.2f (the longest %.2f): "
             "the roof slides its uplight housings clear by these (item 41)" % (
                 forks.SHOE_REACH, mid, forks.SHOE_END_REACH, tip))]


def _top_cap_lines(dec: Decoded, fam: dict[str, list[int]], lay: Any) -> list[Check]:
    """Each shoe's four caps square to its level bottom, seated on it, each inside a shoe row's bottom face."""
    shoes = _by_source(dec, fam.get(forks.FAMILY.TOP_SHOE, []))
    caps = _by_source(dec, fam.get(forks.FAMILY.BOLT, []))
    n_caps, short, tilt, off = 0, [], 0.0, 0.0
    for k in range(1, len(lay.shoes) + 1):
        sid = forks.SHOE_ID % k
        idx = shoes.get(sid, [])
        bottom = min((q[2] for i in idx for q in rows.corners(dec.parts[i - 1])), default=0.0)
        faces = [f for f in (_bottom_face(dec, i) for i in idx if dec.parts[i - 1][F_SHAPE] == rows.SHAPE_BOX)
                 if abs(f[0][2] - f[2] / 2 - bottom) <= redges.FIT_TOL]
        mine = caps.get(sid, [])
        if len(mine) != SHOE_CAPS:
            short.append(sid)
        for j in mine:
            cc, cax, csize = _axes(dec, j)
            n_caps += 1
            tilt = max(tilt, 1.0 - abs(cax[0][2]))
            seat = abs(cc[2] + csize[0] / 2 - bottom)
            inside = min((max(abs(_dot([cc[m] - c[m] for m in range(3)], ax)) + csize[1] / 2 - size / 2
                              for ax, size in flat) for c, flat, _ in faces), default=math.inf)
            off = max(off, seat, inside)
    return [(len(short) == 0 and tilt <= redges.FIT_TOL and off <= redges.FIT_TOL,
             PREFIX + "every top shoe's %d bolt caps (%d) square to its bottom (the most tilted %.2e), seated on it "
             "and inside a cheek (furthest off %.4f; %d short: %s)" % (SHOE_CAPS, n_caps, tilt, off, len(short),
                                                                      sorted(short)[:MAX_LISTED]))]


def _bottom_face(dec: Decoded, i: int) -> tuple[Pt, list[tuple[Pt, float]], float]:
    """A level box row's centre, its two level axes with their sizes, and its height."""
    c, ax, size = _axes(dec, i)
    up = max(range(3), key=lambda q: abs(ax[q][2]))
    return c, [(ax[q], size[q]) for q in range(3) if q != up], size[up]


def _roof_lines(ctx: Any, dec: Decoded, fam: dict[str, list[int]]) -> list[Check]:
    """Each shoe against its mouth's edge beam rows: touching, reaching in at most JOINT_TOL, inside their plan; the
    rest of each top (its caps, knuckle and sockets) more than JOINT_TOL off them; every top row LINE_REVEAL off the
    light line's, fills' and housings' rows, and off the space under each Soffit-lit face."""
    import seoul_roof_checks as rc

    roof_tables = getattr(ctx, "tables", {}).get(forks.ROOF, {})
    if not roof_tables:
        return [(True, PREFIX + "%s the shoes against the edge beams: the Roof section hasn't run" % forks.PENDING)]
    rf = Decoded(roof_tables)
    mouth = rf.select(forks.MOUTH_PREFIX)
    beam = _solids(rf, [i for i in mouth if rf.meta(i)[META_COMPONENT] in BEAM_COMPONENTS], forks.ROOF)
    line = _solids(rf, [i for i in mouth if rf.meta(i)[META_COMPONENT] in LINE_COMPONENTS], forks.ROOF)
    shoes = _by_source(dec, fam.get(forks.FAMILY.TOP_SHOE, []))
    apart, deep, worst, over = [], [], 0.0, 0.0
    for sid, idx in shoes.items():
        pieces = _solids(dec, idx, forks.STADIUM)
        near = _near(pieces, beam, forks.JOINT_TOL)
        over = max(over, overhang([q for p in pieces for q in p.points], [plan_hull(b.points) for b in near]))
        if least_distance(pieces, near, 1.0) > forks.JOINT_TOL:
            apart.append(sid)
        d = max((rc.penetration(p, b) for p in pieces for b in near), default=0.0)
        worst = max(worst, d)
        if d > forks.JOINT_TOL:
            deep.append(sid)
    tops = [i for idx in fam.values() for i in idx if dec.meta(i)[META_SOURCE].startswith(SHOE_STEM)]
    every = _solids(dec, tops, forks.STADIUM)
    hung = _solids(dec, [i for i in tops if dec.meta(i)[META_COMPONENT] != forks.FAMILY.TOP_SHOE], forks.STADIUM)
    off_beam = least_distance(hung, beam, forks.REACH)
    off_line = least_distance(every, line, forks.REACH)
    lit = _fronts(rf, set(mouth))
    off_front = least_distance(every, lit, forks.REACH)
    top_set = set(tops)
    under = collections.Counter(c for c, idx in fam.items() for i in idx if i not in top_set
                                and least_distance(_solids(dec, [i], forks.STADIUM), lit, forks.LINE_REVEAL)
                                < forks.LINE_REVEAL)
    need = forks.LINE_REVEAL - redges.FIT_TOL   # the reveal less only the rows' rounding
    return [(len(apart) == 0, PREFIX + "every shoe touches its mouth's edge beam (%d of %d apart: %s)" % (
                len(apart), len(shoes), sorted(apart)[:MAX_LISTED])),
            (len(deep) == 0, PREFIX + "no shoe reaches into the edge beam past %g (deepest %.4f; %d over: %s)" % (
                forks.JOINT_TOL, worst, len(deep), sorted(deep)[:MAX_LISTED])),
            (over <= redges.FIT_TOL, PREFIX + "every top shoe row inside the edge beam over it: each corner within the "
             "plan of a beam row it touches, %g wide (the largest overhang %.4f, at most FIT_TOL %g)" % (
                 rdims.EDGE_W, over, redges.FIT_TOL)),
            (off_beam > forks.JOINT_TOL, PREFIX + "only the shoes touch the edge beams: every top knuckle, socket and "
             "cap more than JOINT_TOL %g off them (least %.4f over %d rows)" % (forks.JOINT_TOL, off_beam, len(hung))),
            (off_line >= need, PREFIX + "every top row (shoe, caps, knuckle, sockets) clear of the edge beams' light "
             "line, its fills and the uplight housings by LINE_REVEAL %g, less the rows' rounding %g (least %.4f over "
             "%d line rows): the line runs on through each shoe's slot (item 41)" % (
                 forks.LINE_REVEAL, redges.FIT_TOL, off_line, len(line))),
            (off_front >= need, PREFIX + "no top row in front of a line light: each LINE_REVEAL %g, less the rows' "
             "rounding %g, off the space %g under each Soffit-lit strip's lit face (least %.4f over %d lit strips)" % (
                 forks.LINE_REVEAL, redges.FIT_TOL, forks.FRONT_DEPTH, off_front, len(lit))),
            (INFO, PREFIX + "other fork rows under a line light within that space: %s" % (
                ", ".join("%s %d" % kv for kv in sorted(under.items())) or "none"))]


def _fronts(rf: Decoded, mine: set[int]) -> list[Any]:
    """The space under each Soffit-lit line strip's lit face among the rows mine (the face swept FRONT_DEPTH straight
    down), as solids."""
    import seoul_roof_checks as rc

    out = []
    for row in rf.lights:
        i = row[L_PART]
        if i not in mine or row[L_CLASS] != redges.LINE_LIGHT_KIND or row[L_FACE] != redges.LINE_LIGHT_FACE:
            continue
        pts = rows.corners(rf.parts[i - 1])
        sweep = tuple(below(lowest_face(pts), forks.FRONT_DEPTH))
        box = tuple(min(p[k] for p in sweep) for k in range(3)) + tuple(max(p[k] for p in sweep) for k in range(3))
        out.append(rc.Solid(rows.SHAPE_BOX, forks.ROOF, i, sweep, box))
    return out


# --- the towers -------------------------------------------------------------------------------------------------------
class TowerGap(NamedTuple):
    """Rows against the built Towers rows: their least distance to any (REACH at most), the Towers rows looked at, and
    each row within JOINT_TOL of one (its index, the nearest Towers row's model, the distance)."""
    least: float
    towers: int
    near: list[tuple[int, str, float]]


def tower_gap(ctx: Any, dec: Decoded, idx: Sequence[int]) -> TowerGap | None:
    """How far the rows idx of dec stand off every built Towers row (ctx.tables); None before the Towers section has
    run."""
    import seoul_roof_checks as rc

    tw_tables = getattr(ctx, "tables", {}).get(TOWERS, {})
    if not tw_tables:
        return None
    tw = Decoded(tw_tables)
    towers = _solids(tw, range(1, len(tw.parts) + 1), TOWERS)
    ours = _solids(dec, idx, forks.STADIUM)
    least = least_distance(ours, towers, forks.REACH)
    near: list[tuple[int, str, float]] = []
    if least <= forks.JOINT_TOL:
        cells = rc.grid(towers)
        for i, s in zip(idx, ours):
            found = [(rc.convex_distance(s, towers[j]), j) for j in rc.near(cells, s.box, forks.JOINT_TOL)
                     if rc.box_gap(s.box, towers[j].box) <= forks.JOINT_TOL]
            d, j = min(found, default=(math.inf, -1))
            if d <= forks.JOINT_TOL:
                near.append((i, tw.model_name(j + 1), d))
    return TowerGap(least, len(towers), near)


def tower_lines(ctx: Any, dec: Decoded, idx: Sequence[int]) -> list[Check]:
    """The rows idx (every fork row but the tie's) more than JOINT_TOL off every Towers row, those within it listed by
    component and nearest first; PENDING before the Towers section has run."""
    gap = tower_gap(ctx, dec, idx)
    if gap is None:
        return [(True, PREFIX + "%s the fork rows against the towers' rows: the %s section hasn't run" % (
            forks.PENDING, TOWERS))]
    per = collections.Counter(dec.meta(i)[META_COMPONENT] for i, _, _ in gap.near)
    listed = ["%s %s / %s %.4f" % (dec.meta(i)[META_COMPONENT], dec.meta(i)[META_SOURCE], model, d)
              for i, model, d in sorted(gap.near, key=lambda r: r[2])[:MAX_LISTED]]
    return [(gap.least > forks.JOINT_TOL,
             PREFIX + "against the towers' rows: every fork row but the tie's more than JOINT_TOL %g off them (least "
             "%.4f, %d fork rows against %d %s rows; %d within: %s; nearest: %s)" % (
                 forks.JOINT_TOL, gap.least, len(idx), gap.towers, TOWERS, len(gap.near),
                 ", ".join("%s %d" % kv for kv in sorted(per.items())) or "none", listed))]
