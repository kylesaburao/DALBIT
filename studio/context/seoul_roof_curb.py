"""The stadium roof's curb round a kit tower's fin (brief 60, the director's call: "the roof's skin is cut round its
faces"; b1's section `Roof`), run by seoul_roof.section in seoul_roof.MODULES' order: NEEDLE's drum-side fin rises
through the roof, the deck, skin and lattice leave out every part entering it (seoul_roof_fin_holes), and this stone
curb on the roof's top covers the ragged rim they leave. Pure Python 3, stdlib plus the house's row and check helpers;
`layout` reads only the Shell, dims and the parts the holes left out, so the suite drives it offline.
The suite: python3 studio/context/tests/seoul_roof_curb_test.py

What it builds (plan studs, z above the street)
- Per fin a hole left parts out of (each fin a seoul_roof_fin_holes.Dropped names), a curb as wide in plan as the
  largest plan extent of those parts (Dropped.extent), so it reaches over the furthest a removed part reached, along
  each of the fin's exposed faces (seoul_roof_fin_holes.KitFins: its footprint's edges, COPLANAR_SET off the fin's
  stone) where the face and the line the width out from it both lie over the roof (Shell.inside), out from the face;
  a run's end box whose corners (its top leans with the roof) leave the roof is shortened from that end until they
  don't (halving to SPAN_TOL), left out when none of it stays (WARN).
  At a square corner between two exposed faces the earlier face's run carries on the width past the corner, so the
  corner's square is covered and the two runs meet face to face.
- Each run in short boxes, as many as keep each at most the width long, Kit's band height tall (seoul_towerkit_values
  BAND_H), in the kit's band stone (seoul_towerkit_values.BAND). A box follows the shell: its bottom is the plane
  through its run's two stations, tilted across with S's slope over its width, every point of it at least
  COPLANAR_SET over the roof's top (S plus dims.skin_up() along S's normal, read plumb) and SKIN_STRAY more (the
  skin's plates stand up to that over it) at its corners, its edges' middles and its centre; a run's stations rise until every box clears (each rise only lifts the boxes beside it).
  Its inner side stays on the face at the box's own heights (the fin's footprint read at its bottom and its top, the
  further out), so no box enters the fin.
- Two boxes of a run, or a corner's carry and the next run, that meet past JOINT_TOL are each drawn back from the
  joint by what they meet (seoul_stadium_checks.solids), CURB_ROUNDS rounds at most; what still meets is printed
  (WARN).
- Two boxes of one tower's different fins that meet (GUST's two pilasters' curbs reach toward each other) are each
  narrowed from their outer side until no corner stands further from its fin than half the clear gap between the two
  fins' footprints less COPLANAR_SET; a pair that still meets (a corner's carry running into the other's) loses its
  shorter box (WARN).
- Every box is structural (locked, walkable). Models: CURB_MODEL (Atomic, parent 0); Meta: source id SOURCE % (tower,
  fin), group GROUP, component C_CURB.

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes the curb through w; curves (seoul_roof.spine_curves_of) read
        for the lattice's and the deck's left-out parts; without them nothing is written and a PENDING line is printed.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: the built rows hold the layout's boxes in order; no box
        meets another past JOINT_TOL; every box's bottom at least COPLANAR_SET (less JOINT_TOL) over the roof's top;
        the curb's widths and box count (INFO).
    layout(shell, dims, cut) -> Curb: the pure layout from the parts the holes left out (cut: [Dropped]).
    cut_of(shell, dims, curves) -> [Dropped]: what the lattice, the deck and the skin left out (their layouts' fin_cut).
    Curb(parts, widths, notes): the boxes (seoul_roof_ribs_layout.Part), each fin's width by (tower key, fin place), and
        the lines a run or corner left open prints.
    top_at(shell, dims, x, y) -> the roof's top over a plan point (S plus skin_up along S's normal, read plumb).
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_ribs_layout as rlay
import seoul_roof_skin as skin
import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_towerkit_values as V
import seoul_towers_values as TV

Vec = tuple[float, float, float]
Point2 = geom.Point2
Check = tuple[bool, str]
FinKey = tuple[str, int]

# --- names -----------------------------------------------------------------------------------------------------------
CURB_MODEL = "Curb"
GROUP = rlay.GROUP
SOURCE = "house.roof.fin_curb.%s.%d"     # tower key, fin place
C_CURB = "fin_curb"
PENDING, WARN, INFO = rlay.PENDING, rlay.WARN, rlay.INFO
F_NAME, F_MODEL = "name", "model"   # the Models rows' name field and the Parts rows' model field (seoul_rows.FIELDS)

# --- values ----------------------------------------------------------------------------------------------------------
JOINT_TOL = sc.kit_detail("JOINT_TOL")   # Kit.Detail.JOINT_TOL: the most two parts may overlap
CURB_ROUNDS = 8           # rounds of raising a run's stations, and of drawing two meeting boxes back from a joint
SQUARE_EPS = 1e-9         # two faces' directions whose dot is within this of 0 meet square
SPAN_TOL = 1e-3           # studs: a run's ends over the roof are found by halving to within this
SKIN_STRAY = skin.SAG_MAX   # a skin plate's corners stand at most this over the roof's top (seoul_roof_skin_checks' on-S
                            # bound), so the boxes clear it too
BOTTOM_CORNERS = tuple(k for k in range(8) if k not in rlay.TOP_CORNERS)   # a box's bottom face (seoul_rows.corners)


class Curb(NamedTuple):
    parts: list[rlay.Part]
    widths: dict[FinKey, float]
    notes: list[str]


class _Run(NamedTuple):
    """A run along one exposed face: its tower and fin, the footprint edge it follows, its stations along the edge
    (studs from the edge's first corner) and the curb's width."""
    key: str
    fin: int
    edge: int
    stations: list[float]
    width: float


# --------------------------------------------------------------------------------------------- vectors
def _sub(a: Sequence[float], b: Sequence[float]) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _unit(v: Sequence[float]) -> Vec:
    n = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (v[0] / n, v[1] / n, v[2] / n)


def _dot(a: Sequence[float], b: Sequence[float]) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Sequence[float], b: Sequence[float]) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _at(o: Sequence[float], *terms: tuple[Sequence[float], float]) -> Vec:
    x, y, z = o[0], o[1], o[2]
    for v, k in terms:
        x, y, z = x + v[0] * k, y + v[1] * k, z + v[2] * k
    return (x, y, z)


# --------------------------------------------------------------------------------------------- the roof's top
def top_at(shell: Any, dims: Any, x: float, y: float) -> float:
    return shell.height(x, y) + dims.skin_up() / shell.normal(x, y)[2]


def _seat(shell: Any, key: str) -> Any:
    return next(s for s in shell.seats if s.key == key)


def _edge(foot: Sequence[Point2], k: int) -> tuple[Point2, Point2, Point2, Point2, float]:
    """(a, b, t, n, length): footprint edge k, its unit direction and outward normal (CCW: n on the right)."""
    a, b = foot[k], foot[(k + 1) % len(foot)]
    length = math.dist(a, b)
    t = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    return a, b, t, (t[1], -t[0]), length


def _over(shell: Any, a: Point2, t: Point2, n: Point2, s: float, width: float) -> bool:
    """Whether the face's point s along it and the point the width out from it lie over the roof."""
    p = (a[0] + t[0] * s, a[1] + t[1] * s)
    return shell.inside(*p) and shell.inside(p[0] + n[0] * width, p[1] + n[1] * width)


def _flip(shell: Any, a: Point2, t: Point2, n: Point2, lo: float, hi: float, width: float) -> float:
    """Where _over turns between lo and hi (its value at lo kept), to within SPAN_TOL."""
    keep = _over(shell, a, t, n, lo, width)
    while hi - lo > SPAN_TOL:
        mid = (lo + hi) / 2
        if _over(shell, a, t, n, mid, width) == keep:
            lo = mid
        else:
            hi = mid
    return lo if keep else hi


def _span(shell: Any, a: Point2, t: Point2, n: Point2, length: float, width: float) -> Optional[tuple[float, float]]:
    """The stretch of the edge over the roof (with the line the width out): from a corner over it to where it leaves,
    or between its middle's two flips; None when neither end nor the middle is over it."""
    s0, s1 = _over(shell, a, t, n, 0.0, width), _over(shell, a, t, n, length, width)
    if s0 and s1:
        return 0.0, length
    if s0:
        return 0.0, _flip(shell, a, t, n, 0.0, length, width)
    if s1:
        return _flip(shell, a, t, n, 0.0, length, width), length
    if _over(shell, a, t, n, length / 2, width):
        return _flip(shell, a, t, n, 0.0, length / 2, width), _flip(shell, a, t, n, length / 2, length, width)
    return None


def _runs(shell: Any, key: str, fin: int, foot: Sequence[Point2], exposed: Sequence[int], width: float,
          notes: list[str]) -> list[_Run]:
    """The fin's runs, one per exposed face over the roof, an earlier face carried on past a square corner."""
    out = []
    for k in exposed:
        a, _, t, n, length = _edge(foot, k)
        span = _span(shell, a, t, n, length, width)
        if span is None:
            continue
        s0, s1 = span
        nxt = (k + 1) % len(foot)
        if s1 == length and nxt in exposed:
            t2 = _edge(foot, nxt)[2]
            if (abs(t[0] * t2[0] + t[1] * t2[1]) <= SQUARE_EPS
                    and _over(shell, a, t, n, length + width, width)):
                s1 = length + width
            else:
                notes.append("%s seoul_roof_curb: %s fin %d's corner after face %d left open (not square, or the "
                             "carry leaves the roof)" % (WARN, key, fin, k))
        count = max(1, math.ceil((s1 - s0) / width))
        out.append(_Run(key, fin, k, [s0 + (s1 - s0) * j / count for j in range(count + 1)], width))
    return out


# --------------------------------------------------------------------------------------------- boxes
def _frame(shell: Any, dims: Any, p0: Point2, p1: Point2, z0: float, z1: float, n: Point2, width: float
           ) -> tuple[Vec, Vec, Vec, float]:
    """(ex, ey, ez, length): a box from (p0, z0) to (p1, z1) along its inner bottom edge, tilted across with the
    roof's top over its width (ez, its across, square to ex; ey up)."""
    ex = _unit((p1[0] - p0[0], p1[1] - p0[1], z1 - z0))
    mid = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)
    out = (mid[0] + n[0] * width, mid[1] + n[1] * width)
    rise = top_at(shell, dims, *out) - top_at(shell, dims, *mid)
    e_n = (n[0] * width, n[1] * width, rise)
    ez = _unit(_at(e_n, (ex, -_dot(e_n, ex))))
    return ex, _cross(ez, ex), ez, math.dist((p0[0], p0[1], z0), (p1[0], p1[1], z1))


def _bottom_points(o: Vec, ex: Vec, ez: Vec, length: float, width: float) -> list[Vec]:
    """The bottom face's corners, its edges' middles and its centre, from its inner first corner o."""
    return [_at(o, (ex, length * i / 2), (ez, width * j / 2)) for i in range(3) for j in range(3)]


def _shortfall(shell: Any, dims: Any, pts: Sequence[Vec]) -> float:
    return max(top_at(shell, dims, p[0], p[1]) + SKIN_STRAY + TV.SET - p[2] for p in pts)


def _offset(fins: Any, fin: int, edge: int, foot: Sequence[Point2], z0: float, z1: float) -> float:
    """How far out past the reference footprint's edge the fin's footprint edge stands at z0 and z1, the further (a
    height the fin doesn't hold adds nothing)."""
    a, _, _, n, _ = _edge(foot, edge)
    best = 0.0
    for z in (z0, z1):
        at = fins.footprint(fin, z)
        if at is not None:
            q = at[edge]
            best = max(best, (q[0] - a[0]) * n[0] + (q[1] - a[1]) * n[1])
    return best


def _box(shell: Any, dims: Any, p0: Point2, p1: Point2, z0: float, z1: float, n: Point2, width: float
         ) -> tuple[Vec, Vec, Vec, Vec, float]:
    """(inner bottom first corner, ex, ey, ez, length) of a box from (p0, z0) to (p1, z1), its inner side pushed out
    along n (plan) until its top corners there stand no nearer the face than its bottom ones (a box tilted across leans
    its inner side over the face otherwise)."""
    ex, ey, ez, length = _frame(shell, dims, p0, p1, z0, z1, n, width)
    lean = max(0.0, -(ey[0] * n[0] + ey[1] * n[1]) * V.BAND_H)
    return (p0[0] + n[0] * lean, p0[1] + n[1] * lean, z0), ex, ey, ez, length


def _run_parts(shell: Any, dims: Any, run: _Run, fins: Any, foot: Sequence[Point2], notes: list[str]
               ) -> list[rlay.Part]:
    """The run's boxes: its stations raised until every box clears the roof's top (CURB_ROUNDS rounds at most), its
    inner side out at the fin's footprint at the box's heights, leaning off it, never over it."""
    a, _, t, n, _ = _edge(foot, run.edge)
    out = _offset(fins, run.fin, run.edge, foot, *_z_range(shell, dims, a, t, n, run))
    base = (a[0] + n[0] * out, a[1] + n[1] * out)
    pts = [(base[0] + t[0] * s, base[1] + t[1] * s) for s in run.stations]
    zs = [top_at(shell, dims, *p) + SKIN_STRAY + TV.SET for p in pts]
    for _ in range(CURB_ROUNDS):
        raised = False
        for j in range(len(pts) - 1):
            o, ex, _, ez, length = _box(shell, dims, pts[j], pts[j + 1], zs[j], zs[j + 1], n, run.width)
            lift = _shortfall(shell, dims, _bottom_points(o, ex, ez, length, run.width))
            if lift > 0.0:
                zs[j], zs[j + 1], raised = zs[j] + lift, zs[j + 1] + lift, True
        if not raised:
            break
    else:
        notes.append("%s seoul_roof_curb: %s fin %d face %d's stations still rising after %d rounds"
                     % (WARN, run.key, run.fin, run.edge, CURB_ROUNDS))
    parts = []
    sid = SOURCE % (run.key, run.fin)
    for j in range(len(pts) - 1):
        o, ex, ey, ez, length = _box(shell, dims, pts[j], pts[j + 1], zs[j], zs[j + 1], n, run.width)
        c = _at(o, (ex, length / 2), (ez, run.width / 2), (ey, V.BAND_H / 2))
        parts.append(rlay.Part(rows.SHAPE_BOX, c, length, run.width, V.BAND_H, ex, ey, V.BAND, rows.FLAG_STRUCTURAL,
                               C_CURB, sid, (C_CURB, run.fin, j)))
    return parts


def _on_roof(shell: Any, p: rlay.Part) -> bool:
    return all(shell.inside(q[0], q[1]) for q in rows.corners(rlay.part_row(p)))


def _trim(shell: Any, p: rlay.Part, at_end: bool) -> Optional[rlay.Part]:
    """The longest of the part shortened from one end (at_end: its last) that stays over the roof, or None."""
    lo, hi = 0.0, p.sx
    if not _on_roof(shell, _draw_back(p, p.sx - SPAN_TOL, at_end)):
        return None
    while hi - lo > SPAN_TOL:
        mid = (lo + hi) / 2
        if _on_roof(shell, _draw_back(p, mid, at_end)):
            hi = mid
        else:
            lo = mid
    return _draw_back(p, hi, at_end)


def _trimmed(shell: Any, parts: list[rlay.Part], notes: list[str]) -> list[rlay.Part]:
    """A run's boxes with its end boxes shortened to stay over the roof, a box left out whole (module docstring)."""
    out = list(parts)
    for at_end in (False, True):
        while len(out) > 0 and not _on_roof(shell, out[-1 if at_end else 0]):
            k = -1 if at_end else 0
            got = _trim(shell, out[k], at_end)
            if got is not None:
                out[k] = got
                break
            notes.append("%s seoul_roof_curb: a box at %s leaves the roof whole; left out"
                         % (WARN, tuple(round(v, 1) for v in out[k].c)))
            out.pop(k)
    return out


def _z_range(shell: Any, dims: Any, a: Point2, t: Point2, n: Point2, run: _Run) -> tuple[float, float]:
    """The run's lowest roof top and its highest plus the band, over its stations on the face and the width out."""
    tops = [top_at(shell, dims, a[0] + t[0] * s + n[0] * w, a[1] + t[1] * s + n[1] * w)
            for s in run.stations for w in (0.0, run.width)]
    return min(tops), max(tops) + V.BAND_H


def _draw_back(p: rlay.Part, by: float, at_end: bool) -> rlay.Part:
    """The part shortened by `by` at its end (at_end) or its start, its other end kept."""
    shift = -by / 2 if at_end else by / 2
    return p._replace(c=_at(p.c, (p.ex, shift)), sx=p.sx - by)


def _resolve(parts: list[rlay.Part], joints: Sequence[tuple[int, int]], notes: list[str]) -> list[rlay.Part]:
    """Each joint's two boxes (the earlier's end, the later's start) drawn back by what they meet, CURB_ROUNDS
    rounds at most (module docstring)."""
    for _ in range(CURB_ROUNDS):
        met = False
        for i, j in joints:
            found = sc.solids([rlay.part_row(parts[i]), rlay.part_row(parts[j])], rows.corners, tol=JOINT_TOL)
            for _, _, depth in found["offenders"]:
                parts[i], parts[j] = _draw_back(parts[i], depth, True), _draw_back(parts[j], depth, False)
                met = True
        if not met:
            return parts
    left = [(i, j) for i, j in joints if len(sc.solids([rlay.part_row(parts[i]), rlay.part_row(parts[j])],
                                                        rows.corners, tol=JOINT_TOL)["offenders"]) > 0]
    if len(left) > 0:
        notes.append("%s seoul_roof_curb: %d joints still meet after %d rounds" % (WARN, len(left), CURB_ROUNDS))
    return parts


# --------------------------------------------------------------------------------------------- layout
def _widths(cut: Sequence[fin_holes.Dropped]) -> dict[FinKey, float]:
    out: dict[FinKey, float] = {}
    for d in cut:
        out[(d.key, d.fin)] = max(out.get((d.key, d.fin), 0.0), d.extent)
    return out


def _fin_parts(shell: Any, dims: Any, fk: FinKey, width: float, cut: Sequence[fin_holes.Dropped],
               notes: list[str]) -> tuple[list[rlay.Part], list[tuple[int, int]], list[Point2]]:
    """One fin's boxes in run order, its joints (consecutive boxes of a run, a corner's carry and the next run's
    first box) and the footprint they stand on, read at the left-out parts' middle height."""
    key, fin = fk
    fins = _seat(shell, key).fins
    mine = [d for d in cut if (d.key, d.fin) == fk]
    z = (min(d.z0 for d in mine) + max(d.z1 for d in mine)) / 2
    places = fins.places(z)
    if fin not in places:
        notes.append("%s seoul_roof_curb: %s has no fin %d at z %.2f; its curb is left out" % (WARN, key, fin, z))
        return [], [], []
    at = places.index(fin)
    foot, exposed = fins.footprints(z)[at], fins.exposed(z)[at]
    parts: list[rlay.Part] = []
    joints: list[tuple[int, int]] = []
    ends: dict[int, tuple[int, int]] = {}   # an edge's run -> its first and last box
    for run in _runs(shell, key, fin, foot, exposed, width, notes):
        got = _trimmed(shell, _run_parts(shell, dims, run, fins, foot, notes), notes)
        first = len(parts)
        parts += got
        joints += [(first + j, first + j + 1) for j in range(len(got) - 1)]
        ends[run.edge] = (first, len(parts) - 1)
    for k, (_, last) in ends.items():
        nxt = (k + 1) % len(foot)
        if nxt in ends:
            joints.append((last, ends[nxt][0]))
    return parts, joints, foot


def _meet(a: rlay.Part, b: rlay.Part) -> bool:
    return len(sc.solids([rlay.part_row(a), rlay.part_row(b)], rows.corners, tol=JOINT_TOL)["offenders"]) > 0


def _gap(a: Sequence[Point2], b: Sequence[Point2]) -> float:
    """The clear plan gap between two disjoint convex footprints (a corner of one to an edge of the other)."""
    def one_way(p: Sequence[Point2], q: Sequence[Point2]) -> float:
        return min(geom._point_segment(v, q[k], q[(k + 1) % len(q)]) for v in p for k in range(len(q)))

    return min(one_way(a, b), one_way(b, a))


def _narrowed(p: rlay.Part, foot: Sequence[Point2], reach: float) -> Optional[rlay.Part]:
    """The box narrowed from its outer side (its inner side, on the fin's face, kept) until no corner stands further
    than reach in plan from the fin's footprint (its lean across included; CURB_ROUNDS rounds at most, a corner
    reading off the footprint's corner moves in less than the cut); None when no width is left."""
    ez = _cross(p.ex, p.ey)   # across, out from the face (_frame: ey = ez x ex)
    for _ in range(CURB_ROUNDS):
        far = max(geom.polygon_distance(foot, (q[0], q[1])) for q in rows.corners(rlay.part_row(p)))
        cut = (far - reach) / max(math.hypot(ez[0], ez[1]), SQUARE_EPS)
        if cut <= 0.0:
            return p
        width = p.sy - cut
        if width <= SPAN_TOL:
            return None
        p = p._replace(c=_at(p.c, (ez, -cut / 2)), sy=width)
    return p


def _between_fins(parts: list[rlay.Part], fin_of: Sequence[int], foot_of: Sequence[Sequence[Point2]],
                  notes: list[str]) -> list[rlay.Part]:
    """One tower's boxes with each pair of different fins' boxes that meet narrowed to half the fins' clear gap less
    COPLANAR_SET, the shorter of a pair that still meets left out (module docstring); foot_of: each box's fin's
    footprint as its runs read it (_fin_parts)."""
    out: list[Optional[rlay.Part]] = list(parts)
    for i in range(len(parts)):
        for j in range(i + 1, len(parts)):
            a, b = out[i], out[j]
            if a is None or b is None or fin_of[i] == fin_of[j] or not _meet(a, b):
                continue
            half = _gap(foot_of[i], foot_of[j]) / 2 - TV.SET
            a, b = _narrowed(a, foot_of[i], half), _narrowed(b, foot_of[j], half)
            if a is not None and b is not None and _meet(a, b):
                a, b = (None, b) if a.sx < b.sx else (a, None)
            for k, got in ((i, a), (j, b)):
                if got is None:
                    notes.append("%s seoul_roof_curb: a box at %s meets another fin's curb; left out"
                                 % (WARN, tuple(round(v, 1) for v in parts[k].c)))
                out[k] = got
    return [p for p in out if p is not None]


def layout(shell: Any, dims: Any, cut: Sequence[fin_holes.Dropped]) -> Curb:
    widths = _widths(cut)
    notes: list[str] = []
    parts: list[rlay.Part] = []
    for key in sorted({k for k, _ in widths}):
        mine: list[rlay.Part] = []
        fin_of: list[int] = []
        foot_of: list[list[Point2]] = []
        for fk in sorted(fk for fk in widths if fk[0] == key):
            got, joints, foot = _fin_parts(shell, dims, fk, widths[fk], cut, notes)
            got = _resolve(got, joints, notes)
            mine += got
            fin_of += [fk[1]] * len(got)
            foot_of += [foot] * len(got)
        parts += _between_fins(mine, fin_of, foot_of, notes)
    return Curb(parts, widths, notes)


def cut_of(shell: Any, dims: Any, curves: Sequence[dict[str, Any]]) -> list[fin_holes.Dropped]:
    import seoul_roof_deck as deck   # the layouts, memoized on the shell (built already when the section runs them)
    import seoul_roof_ribs as ribs
    import seoul_roof_skin as skin
    spines = ribs.sections(curves)
    return (list(ribs.lattice(shell, dims, spines).fin_cut) + list(deck.deck(shell, dims, spines, curves).fin_cut)
            + list(skin.layout(shell, dims).fin_cut))


# --------------------------------------------------------------------------------------------- build
def build(w: Any, shell: Any, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s seoul_roof_curb: build(w, shell, dims) carries no spine curves (the lattice's and deck's holes need "
              "them); the curb is not written" % PENDING)
        return None
    curb = layout(shell, dims, cut_of(shell, dims, curves))
    for line in curb.notes:
        print(line)
    if len(curb.parts) == 0:
        return None
    model = w.model(CURB_MODEL, stream=rows.STREAM_ATOMIC)
    for p in curb.parts:
        yaw, pitch, roll = rlay.angles(p.ex, p.ey)
        w.box(p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll, finish=p.finish,
              meta=w.meta(p.sid, GROUP, p.component, CURB_MODEL), flags=p.flags, model=model)
    return None


# --------------------------------------------------------------------------------------------- checks
def _built(tables: dict[str, Any]) -> list[list[Any]]:
    """The curb's built rows: the Parts rows in its model."""
    dec = rows.reader(tables).decoded()
    names = [m[rows.FIELDS[rows.KEY_MODELS].index(F_NAME)] for m in dec[rows.KEY_MODELS]]
    if CURB_MODEL not in names:
        return []
    model = names.index(CURB_MODEL) + 1
    col = rows.FIELDS[rows.KEY_PARTS].index(F_MODEL)
    return [r for r in dec[rows.KEY_PARTS] if r[col] == model]


def check_rows(shell: Any, dims: Any, curb: Curb, got: Sequence[Sequence[Any]]) -> list[Check]:
    """The checks on built rows against the layout (module docstring)."""
    want = [rlay.part_row(p) for p in curb.parts]
    same = len(got) == len(want) and all(abs(a - b) <= JOINT_TOL for g, x in zip(got, want)
                                         for a, b in zip(g[1:7], x[1:7]))
    deep = sc.solids(list(got), rows.corners, tol=JOINT_TOL)["offenders"]
    low = []
    for i, r in enumerate(got, start=1):
        cs = rows.corners(r)
        miss = max(top_at(shell, dims, cs[k][0], cs[k][1]) + TV.SET - cs[k][2] for k in BOTTOM_CORNERS)
        if miss > JOINT_TOL:
            low.append((i, round(miss, 3)))
    return [(same, "roof curb: the rows hold the layout's %d boxes in order (%d rows)" % (len(want), len(got))),
            (len(deep) == 0, "roof curb: no box into another past %g (%d: %s)" % (JOINT_TOL, len(deep), deep[:6])),
            (len(low) == 0, "roof curb: every box's bottom at least COPLANAR_SET over the roof's top (%d under: %s)"
             % (len(low), low[:6])),
            (INFO, "roof curb: %d boxes; widths %s" % (len(want), ", ".join(
                "%s fin %d %.2f" % (k, f, wd) for (k, f), wd in sorted(curb.widths.items()))))]


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list[Check]:
    import seoul_roof as roof   # the facade, loaded before its modules
    curves = roof.spine_curves_of(roof.inputs(ctx))
    curb = layout(shell, dims, cut_of(shell, dims, curves))
    return check_rows(shell, dims, curb, _built(tables))
