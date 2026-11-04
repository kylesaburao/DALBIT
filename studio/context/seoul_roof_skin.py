"""The stadium roof's skin module (brief 42, answers 120, 122, 128, 130, 138; b1's section `Roof`), run by
seoul_roof.section in seoul_roof.MODULES' order: the pale Stainless shingle skin on top of the shell and its raised
tiles. Pure Python, stdlib plus the house's row and check helpers; `layout` reads only the Shell and dims, so the
suite drives it offline.
The suite: python3 studio/context/tests/seoul_roof_skin_test.py

What it owns
- The shingle courses, per lobe: the strips between neighbouring rays of seoul_roof_geom's course pencil (the lobe's
  first tower's family at d_alpha / dims.COURSE_DIV, so every COURSE_DIV-th seam lies over a rib), continued over the
  whole lobe (every ray from the focus that crosses it, also those entering by the mouth or the next tower's edge).
  Each strip is cut into shingles where the second family's rays cross its centre line, on every HEAD_STRIDE-th ray
  of that family's course pencil (still on every rib), so the head joints follow the second rib family. A shingle is
  at most PIECE_MAX_OF_PITCH rib pitches long and is halved (down to SAG_MIN_PIECE) while S's sagitta along it passes
  SAG_MAX. A strip with a stretch where an edge is never inside its lobe (a sliver along the boundary) is laid as its
  two halves, at most SPLIT_DEPTH times.
- The plates: each shingle is a flat plate on the plane through S's mean over its footprint (its ends, centre and edge
  midpoints), turned by the secants along and across it, raised along that plane's normal to its level, its x-axis
  over its strip's centre line. Each head joint is opened by what its two plates (turned a little apart on the curved
  shell) need to stop JOINT_GAP short of each other at their nearest corners, and at least JOINT_GAP past the turn
  of their thickness, so their side faces (in one plane) never overlap; a joint's widest opening is a hairline
  (Layout.joint_max, reported).
- The laps (dims' layers): courses alternate between two levels over the boards' line S + dims.DECK_T, even courses
  low (their underside on that line) and odd courses high (high_lift more), and each high course is dims.SHINGLE_LAP
  wider each side than its strip, so it laps both low neighbours; a high course's underside clears a low course's top
  by high_lift - SHINGLE_T.
- The ends: every strip runs to its lobe's boundary (the tower edges, the mouth, and spine_setback short of each
  spine's line, under its cap), so the skin stops on the tower edges' and edge beams' tops at the outline. Where the
  boundary crosses a strip at a slant the shingle stops square where both its edges are still inside and a wedge of
  the same plate fills the triangle to the boundary (a triangle longer than END_MAX_OF_PITCH rib pitches tapers in
  plates of that length, each on its own frame), so the skin closes (answer 120: no opening over the stage).
- The spine caps: a CAP_W cap along each spine's plan line over the seam where two lobes meet, cap_lift over the
  boards' line (clear of both course levels and their plates' sag), from the crown cap to the tower edge in pieces of
  at most CAP_SEG_OF_PITCH rib pitches; and the crown cap, a disc over the three caps' meeting at the root, crown_t
  thick up to the skin's top. The spines' top flange (on S along each spine's line) closes the setback under the caps.
- The raised tiles (answer 128): on each whole cell (a course's stretch between head joints on neighbouring rays)
  whose cell (course i, head ray j) is seoul_roof_geom.raised(i, j, TILE_A, TILE_B, TILE_MOD), on its longest plate, a
  plate dims.RAISED_PROUD thick on the shingle's top, inset RAISED_LIP from its edges (and SHINGLE_LAP more on a low
  course, clear of the high courses' laps), so the shingle shows as a lip round it; none under a cap or the crown.
- Every part is P:<dims.SKIN> (Stainless, answer 138). Shingles, their ends and the caps are structural (locked,
  walkable); raised tiles are trim (FLAG_DECOR). Every part lies on S: its underside DECK_T over S or more, its top
  dims.skin_up() at most.
- Models: SKIN_MODEL (stream default) holding the chunk models CHUNK_NAME % n (Atomic, at most seoul_plan.CHUNK parts
  each) in build order: lobe by lobe, course by course along each strip, then the spine caps and the crown. Meta: one
  per strip, kind and chunk (source ids SOURCE_COURSE % n, SOURCE_CAP % n, SOURCE_CROWN, numbered in build order).

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes the rows through w (the section's seoul_rows.RowWriter);
        curves (seoul_roof.spine_curves_of) is accepted and not read.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: the skin's checks on the Roof section's tables: the parts
        match the layout, every corner on S (square to its plate, ON_S_TOL), the outline covered (samples COVER_STEP
        apart, more than COVER_EDGE_TOL inside it), no coplanar overlap or interpenetration among the skin's parts
        (seoul_stadium_checks.coplanar and solids; the offenders' distances from the mouth springs reported), the
        raised tiles' count (COUNT_TOL of one in TILE_MOD) and spread (SPREAD_TOL per lobe and SPREAD_BAND radial
        band), every strip laid, the chunks at most seoul_plan.CHUNK, and the part count (INFO).
    layout(shell, dims) -> Layout: the pure plan of every part (SkinPart, in build order) and its cells.
    skin_rows(tables) -> the skin's decoded Parts rows, their kinds and parts per chunk.
    angles(x_axis, y_axis) -> (yaw, pitch, roll): the row angles (degrees) that turn a part's local X and its local Y
        (up) to these plan directions, by seoul_rows' exact transform.
    high_lift(dims), cap_lift(dims), crown_t(dims), spine_setback(dims): the levels and the setback (above).
"""
from __future__ import annotations

import math
from typing import Any, Callable, NamedTuple, Optional, Sequence

import seoul_roof_geom as geom
import seoul_rows as rows
import seoul_stadium_checks as sc

Vec = tuple[float, float, float]
Point2 = geom.Point2
Tag = tuple[str, int, int, int]       # (strip id, lobe, course, cell)

# --- names -----------------------------------------------------------------------------------------------------------
SKIN_MODEL = "Skin"
CHUNK_NAME = "Skin%02d"
GROUP = "roof"
SOURCE_COURSE = "house.roof.skin_course.%04d"
SOURCE_CAP = "house.roof.spine_cap.%03d"
SOURCE_CROWN = "house.roof.crown_cap.001"
K_SHINGLE, K_END, K_RAISED, K_CAP, K_CROWN = "shingle", "shingle_end", "raised_tile", "spine_cap", "crown_cap"
KINDS = (K_SHINGLE, K_END, K_RAISED, K_CAP, K_CROWN)
STRUCTURAL_KINDS = (K_SHINGLE, K_END, K_CAP, K_CROWN)
NO_INDEX = -1             # a tag's lobe, course or cell when the part has none

# --- the house's tolerance (Kit.Detail) ------------------------------------------------------------------------------
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")

# --- the skin's own values (plan studs) ------------------------------------------------------------------------------
CAP_W = 3.0               # the spine caps' width: over the seam where two lobes' courses meet on a spine's line
CAP_SEG_OF_PITCH = 1      # a spine cap's pieces are at most this many rib pitches long
HEAD_STRIDE = 2          # the head joints lie on every second ray of the second course pencil (still on every rib:
                          # COURSE_DIV is a multiple of it), so the skin keeps answer 130's part count
PIECE_MAX_OF_PITCH = 1.5  # a shingle is at most this many rib pitches long (plan), so it stays on the curved shell
SAG_MAX = 4 * COPLANAR_SET   # a plate is halved while S's sagitta along it passes this (it strays half of it)
SAG_MIN_PIECE = 2.0       # but not below this long (where S creases, by the tower edges' corners, it stays off more)
JOINT_GAP = sc.COPLANAR_TOL  # every head joint opens at least this much (flush to the eye), so no two plates share a face
END_MAX_OF_PITCH = 0.5    # an end triangle longer than this many rib pitches tapers in plates of at most that length
SPLIT_DEPTH = 2           # a strip with an edge never inside the lobe (a sliver at the boundary) halves this often
RAISED_LIP = 0.15         # the shingle's margin left showing round a raised tile (half a stud): its lip
MIN_PLATE = 2 * RAISED_LIP   # a raised tile narrower or shorter than this is left out
CLIP_INSET = 1e-4         # a strip's edge is clipped this far inside it, so an edge on a spine's line counts as inside
MIN_PIECE = 0.05          # a cut closer than this to the last one is dropped (no sliver shingles)
WEDGE_MIN = COPLANAR_SET  # an end triangle whose legs are shorter than this is left out (under the house's step)
EPS = 1e-9

# --- the checks' values ----------------------------------------------------------------------------------------------
Check = tuple[bool, str]
INFO = True               # an information line always passes
COVER_STEP = 1.0          # the coverage check's sample spacing, studs
COVER_EDGE_TOL = 0.5      # samples this close to the outline are not counted: the tower edges and edge beams (the
                          # narrowest dims.TOWER_EDGE_W) close the roof under the skin's last half stud
COVER_HASH = 4.0          # the coverage check's footprint hash, studs
COVER_JOINT_TOL = 0.05    # a sample this close to a part counts as under it: a head joint's hairline (its widest
                          # opening, reported, at most twice this) is a seam, not an opening
ON_S_TOL = SAG_MAX        # a part's corners may sit this far off the skin's band (S strays half of it from a plate)
SPREAD_BAND = 48.0        # the raised tiles' spread is judged in radial bands this wide, per lobe
SPREAD_MIN_CELLS = 140    # a band with fewer whole cells than this (twenty times TILE_MOD) is too small to judge
SPREAD_TOL = 0.35         # a band's raised share stays within this fraction of one in TILE_MOD
COUNT_TOL = 0.1           # and the whole skin's within this fraction
HOLES_LISTED = 5          # offenders named per failing line
UP_CORNER = 2             # a box's or wedge's corner whose step from corner 0 is its plate's up (seoul_rows.corners'
                          # order: a box's local +Y, a wedge's local +X, both its plate's normal)


class SkinPart(NamedTuple):
    """One part of the plan: its kind (KINDS), shape (seoul_rows SHAPE_*), centre (plan x, y, z), size (sx along its
    local X, sy across along its local Z, sz up along its local Y: seoul_rows' order), its local X and Y in plan, and
    its tag: the strip it belongs to (its Meta's source id), its lobe, course and cell (NO_INDEX when it has none)."""
    kind: str
    shape: str
    centre: Vec
    size: Vec
    x_axis: Vec
    y_axis: Vec
    strip: str
    lobe: int
    course: int
    cell: int


class Cell(NamedTuple):
    """A whole cell: its lobe, its centre's distance from the root, whether geom.raised picks it and whether it got
    its tile (not under a cap)."""
    lobe: int
    r: float
    picked: bool
    tiled: bool


class Layout(NamedTuple):
    parts: list[SkinPart]
    cells: list[Cell]
    dropped: list[str]         # strip stretches left without a part (each named), reported by the checks
    hub_r: float               # the crown cap's radius
    joint_max: float           # the widest head joint opening (at a joint's farther corners)


# --------------------------------------------------------------------------------------------- vectors
def _add(a: Vec, b: Vec, k: float = 1.0) -> Vec:
    return (a[0] + k * b[0], a[1] + k * b[1], a[2] + k * b[2])


def _dot(a: Sequence[float], b: Sequence[float]) -> float:
    return sum(x * y for x, y in zip(a, b))


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Vec) -> Vec:
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


def _dir(a: float) -> Point2:
    return (math.cos(a), math.sin(a))


def angles(x_axis: Vec, y_axis: Vec) -> tuple[float, float, float]:
    """(yaw, pitch, roll) in degrees: seoul_rows' transform sends local X to plan (cos p cos y, cos p sin y, sin p) and,
    at roll 0, local Y to (-sin p cos y, -sin p sin y, cos p) and local Z to (sin y, -cos y, 0); roll turns Y toward Z."""
    x = _unit(x_axis)
    yaw = math.atan2(x[1], x[0])
    pitch = math.asin(max(-1.0, min(1.0, x[2])))
    y0 = (-math.sin(pitch) * math.cos(yaw), -math.sin(pitch) * math.sin(yaw), math.cos(pitch))
    z0 = (math.sin(yaw), -math.cos(yaw), 0.0)
    roll = math.atan2(_dot(y_axis, z0), _dot(y_axis, y0))
    return math.degrees(yaw), math.degrees(pitch), math.degrees(roll)


# --------------------------------------------------------------------------------------------- the levels
def high_lift(d: Any) -> float:
    """The high courses' underside over the low courses' (dims' layers: the shingles take SHINGLE_T + SHINGLE_LAP)."""
    return d.SHINGLE_LAP


def cap_lift(d: Any) -> float:
    """The spine caps' underside over the boards' line, clear of the high courses' top (both within SAG_MAX / 2 of
    their line)."""
    return high_lift(d) + d.SHINGLE_T + SAG_MAX + COPLANAR_SET


def spine_setback(d: Any) -> float:
    """How far each lobe's shingles stop short of a spine's line, under its cap: a plate's thickness, as far as a
    plate tilted up to 45 degrees on the shell reaches past its plan edge."""
    return d.SHINGLE_T


def crown_t(d: Any) -> float:
    """The crown cap's thickness: from the caps' top to the skin's top."""
    return d.skin_up() - d.DECK_T - cap_lift(d) - d.SHINGLE_T


def _mid(d: Any, lift: float) -> float:
    """The lift over S of a SHINGLE_T plate's mid-plane whose underside is lift over the boards' line."""
    return d.DECK_T + lift + d.SHINGLE_T / 2


# --------------------------------------------------------------------------------------------- plan helpers
def _spans(poly: Sequence[Point2], o: Point2, d: Point2) -> list[tuple[float, float]]:
    """The stretches (s0, s1), s >= 0, of the ray o + s d inside the polygon."""
    n = len(poly)
    ss = sorted({0.0} | {h[0] for k in range(n) for h in [geom.ray_hit(o, d, poly[k], poly[(k + 1) % n])]
                         if h is not None and h[0] > 0})
    out: list[tuple[float, float]] = []
    for s0, s1 in zip(ss, ss[1:]):
        mid = (o[0] + d[0] * (s0 + s1) / 2, o[1] + d[1] * (s0 + s1) / 2)
        if s1 - s0 > EPS and geom.point_in_polygon(poly, mid):
            if len(out) > 0 and abs(out[-1][1] - s0) < EPS:
                out[-1] = (out[-1][0], s1)
            else:
                out.append((s0, s1))
    return out


class _Pencil(NamedTuple):
    focus: Point2
    a0: float        # the bearing of ray 0 (along the spine's line, inward)
    sign: float      # rays turn this way from a0 into the lobe
    step: float
    first: int
    last: int

    def bearing(self, i: float) -> float:
        return self.a0 + self.sign * i * self.step


def _pencil(shell: geom.Shell, poly: Sequence[Point2], tower: int, sign: float, step: float) -> _Pencil:
    """Tower's pencil at step, its rays numbered as seoul_roof_geom.pencil's, over every bearing that sees the lobe."""
    f = geom.focus(shell, tower)
    a0 = shell.seats[tower].spine_angle + math.pi
    offs = [sign * math.remainder(math.atan2(p[1] - f[1], p[0] - f[0]) - a0, geom.TURN) for p in poly]
    return _Pencil(f, a0, sign, step, math.floor(min(offs) / step), math.ceil(max(offs) / step))


def _hits(o: Point2, d: Point2, pen: _Pencil) -> list[tuple[float, int]]:
    """(t, j): where each ray j of the pencil crosses the line o + t d, in t order."""
    out = []
    w = (pen.focus[0] - o[0], pen.focus[1] - o[1])
    for j in range(pen.first, pen.last + 1):
        e = _dir(pen.bearing(j))
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < EPS:
            continue
        t, s = (w[0] * e[1] - w[1] * e[0]) / den, (w[0] * d[1] - w[1] * d[0]) / den
        if s > 0:
            out.append((t, j))
    return sorted(out)


# --------------------------------------------------------------------------------------------- the plate frame
class _Plate(NamedTuple):
    """A plate's frame on S: its centre (mid-plane), unit axes x (along), y (up), z (across), the plan direction d it
    runs along, the plan unit v across it, its half length and S's sagitta along it (_plate)."""
    o: Vec
    x: Vec
    y: Vec
    z: Vec
    d: Point2
    v: Point2
    half: float
    sag: float

    def at(self, px: float, pz: float) -> Vec:
        return _add(_add(self.o, self.x, px), self.z, pz)

    def plan(self, px: float, pz: float) -> Point2:
        p = self.at(px, pz)
        return (p[0], p[1])

    def coords(self, q: Point2) -> Point2:
        """The plate's (x, z) whose plan point is q."""
        r = (q[0] - self.o[0], q[1] - self.o[1])
        det = self.x[0] * self.z[1] - self.x[1] * self.z[0]
        return ((r[0] * self.z[1] - r[1] * self.z[0]) / det, (self.x[0] * r[1] - self.x[1] * r[0]) / det)

    def plane_x(self, q: Point2, pz: float) -> float:
        """The plate's x of the plan point q on its line at across coordinate pz."""
        r = (q[0] - self.o[0] - pz * self.z[0], q[1] - self.o[1] - pz * self.z[1])
        return _dot(r, self.d) / _dot(self.x[:2], self.d)

    def half_across(self, hp: float) -> float:
        """The across half-width whose plan extent square to d is hp."""
        return hp / abs(_dot(self.z[:2], self.v))

    def side(self, q: Point2) -> float:
        """+1 when the plan point q lies on the plate's +z side, else -1."""
        return 1.0 if self.coords(q)[1] > 0 else -1.0


def _plate(shell: geom.Shell, a: Point2, b: Point2, c: float, hp: float) -> _Plate:
    """The plate over plan a to b, hp each side across, its mid-plane c over S along its normal: the plane through
    S's mean over the footprint (its ends, centre and two edge midpoints), turned by the secants along and across it
    (so it follows S over its own size, not S's normal at one point), raised c along that plane's normal. Its x-axis
    stands over a to b, and sag is S's sagitta along it (its centre off the chord between its ends)."""
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    d = geom.unit2((b[0] - a[0], b[1] - a[1]))
    v = (-d[1], d[0])
    e1, e2 = (m[0] - v[0] * hp, m[1] - v[1] * hp), (m[0] + v[0] * hp, m[1] + v[1] * hp)
    pts = [shell.point(*q) for q in (a, b, m, e1, e2)]
    n = _unit(_cross(_add(pts[1], pts[0], -1.0), _add(pts[4], pts[3], -1.0)))
    if n[2] < 0:
        n = (-n[0], -n[1], -n[2])
    q = tuple(sum(p[k] for p in pts) / len(pts) for k in range(3))
    mid = ((pts[0][0] + pts[1][0]) / 2, (pts[0][1] + pts[1][1]) / 2, (pts[0][2] + pts[1][2]) / 2)
    sag = abs(_dot(_add(pts[2], mid, -1.0), n))

    def over(r: Point2) -> Vec:
        z = q[2] - (n[0] * (r[0] - q[0]) + n[1] * (r[1] - q[1])) / n[2]
        return (r[0], r[1], z + c / n[2])

    pa, pb = over(a), over(b)
    x = _unit(_add(pb, pa, -1.0))
    centre = ((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2)
    return _Plate(centre, x, n, _cross(x, n), d, v, math.dist(pa, pb) / 2, sag)


def _box(out: list[SkinPart], kind: str, pl: _Plate, xs: tuple[float, float], zs: tuple[float, float], t: float,
         up: float, tag: Tag) -> None:
    """The plate's box over x xs[0]..xs[1] and z zs[0]..zs[1], t thick, its mid-plane up over the plate's; none when
    a side is under WEDGE_MIN (a sliver the house's step can't see)."""
    size = (abs(xs[1] - xs[0]), abs(zs[1] - zs[0]), t)
    if min(size) < WEDGE_MIN:
        return
    c = _add(pl.at((xs[0] + xs[1]) / 2, (zs[0] + zs[1]) / 2), pl.y, up)
    out.append(SkinPart(kind, rows.SHAPE_BOX, c, size, pl.x, pl.y, *tag))


def _wedge(pl: _Plate, c: Point2, p: Point2, q: Point2, t: float, tag: Tag) -> Optional[SkinPart]:
    """The plate's right triangle with the right angle at c and legs to p and q (plate coordinates (x, z)) as a wedge
    row: its local X the plate's up, its local Y along one leg and its local Z back along the other, right-handed (the
    WedgePart's right angle is at local (-Y, +Z), seoul_rows.corners)."""
    cc, pp, qq = pl.at(*c), pl.at(*p), pl.at(*q)
    lp, lq = math.dist(cc, pp), math.dist(cc, qq)
    if lp < WEDGE_MIN or lq < WEDGE_MIN:
        return None
    ly, lz = _unit(_add(pp, cc, -1.0)), _unit(_add(cc, qq, -1.0))
    if _dot(_cross(pl.y, ly), lz) < 0:
        pp, qq, lp, lq = qq, pp, lq, lp
        ly, lz = _unit(_add(pp, cc, -1.0)), _unit(_add(cc, qq, -1.0))
    centre = _add(_add(cc, ly, lp / 2), lz, -lq / 2)
    return SkinPart(K_END, rows.SHAPE_WEDGE, centre, (t, lq, lp), pl.y, ly, *tag)


# --------------------------------------------------------------------------------------------- strips
Line = tuple[Point2, Point2]     # (origin, unit direction)


class _Strip(NamedTuple):
    """A strip to lay between its two edge lines (the clip's; the plates span them): its plates' underside lift over
    the boards' line, the least t it starts at (square there), its tag, its kind, whether its shingles make cells, and
    how to halve it (None when it can't) for a sliver at the boundary."""
    edges: tuple[Line, Line]
    lift: float
    t_min: float
    tag: Tag
    kind: str
    whole: bool
    halves: Optional[Callable[[], tuple["_Strip", "_Strip"]]]

    @property
    def o(self) -> Point2:
        (o0, _), (o1, _) = self.edges
        return ((o0[0] + o1[0]) / 2, (o0[1] + o1[1]) / 2)

    @property
    def d(self) -> Point2:
        (_, e0), (_, e1) = self.edges
        return geom.unit2((e0[0] + e1[0], e0[1] + e1[1]))

    def point(self, t: float) -> Point2:
        o, d = self.o, self.d
        return (o[0] + d[0] * t, o[1] + d[1] * t)

    def t_of(self, p: Point2) -> float:
        return _dot((p[0] - self.o[0], p[1] - self.o[1]), self.d)

    def half(self, t: float) -> float:
        """Half the plan distance between the edges at t, plus the clip's inset on both."""
        p = self.point(t)
        return sum(abs(e[0] * (p[1] - o[1]) - e[1] * (p[0] - o[0])) for o, e in self.edges) / 2 + CLIP_INSET


def _edge_ends(strip: _Strip, poly: Sequence[Point2], k: int, c0: float, c1: float) -> Optional[tuple[Point2, Point2]]:
    """Edge k's first entry and last exit (plan points) over its stretches inside the polygon that overlap the centre's
    stretch c0..c1 (in the centre's t)."""
    o, e = strip.edges[k]
    found = []
    for s0, s1 in _spans(poly, o, e):
        p0, p1 = (o[0] + e[0] * s0, o[1] + e[1] * s0), (o[0] + e[0] * s1, o[1] + e[1] * s1)
        if strip.t_of(p1) >= c0 and strip.t_of(p0) <= c1:
            found += [p0, p1]
    if len(found) == 0:
        return None
    return min(found, key=strip.t_of), max(found, key=strip.t_of)


def _cuts(t0: float, t1: float, joints: Sequence[tuple[float, int]], piece_max: float
          ) -> list[tuple[float, Optional[int]]]:
    """t0, the head joints strictly inside (MIN_PIECE apart), t1, each with its head ray (None at an end or a split);
    a stretch longer than piece_max is split evenly."""
    out: list[tuple[float, Optional[int]]] = [(t0, None)]
    for t, j in joints:
        if t0 + MIN_PIECE < t < t1 - MIN_PIECE and t - out[-1][0] > MIN_PIECE:
            out.append((t, j))
    out.append((t1, None))
    split: list[tuple[float, Optional[int]]] = [out[0]]
    for (ta, _), (tb, jb) in zip(out, out[1:]):
        n = max(1, math.ceil((tb - ta) / piece_max - EPS))
        split += [(ta + (tb - ta) * m / n, None) for m in range(1, n)]
        split.append((tb, jb))
    return split


class _Lay(NamedTuple):
    """What laying needs beside the strip: the shell, dims, the head joints, the pick (None for a cap) and where a
    raised tile may go, and the outputs."""
    shell: geom.Shell
    d: Any
    joints: Sequence[tuple[float, int]]
    pick: Optional[Callable[[int, int], bool]]
    clear: Callable[[Point2, float], bool]
    out: list[SkinPart]
    cells: list[Cell]
    dropped: list[str]
    gaps: list[float]


Ends = tuple[tuple[Point2, Point2], tuple[Point2, Point2]]   # each edge's (entry, exit), plan


class _Spec(NamedTuple):
    """A shingle before it is written: its plate, x range and across half-width, and the cell it belongs to (the
    head rays at its cell's two ends, None at a strip's end)."""
    pl: _Plate
    x0: float
    x1: float
    hz: float
    cell: tuple[Optional[int], Optional[int]]


def _refine(lay: _Lay, strip: _Strip, cuts: list[tuple[float, Optional[int]]]
            ) -> list[tuple[float, Optional[int], tuple[Optional[int], Optional[int]]]]:
    """Every cut with its piece's cell, pieces bisected (to SAG_MIN_PIECE) while S's sagitta along them passes
    SAG_MAX (the plate, through S's mean, lies within half of it)."""
    out = [(cuts[0][0], cuts[0][1], (None, None))]
    for (ta, ja), (tb, jb) in zip(cuts, cuts[1:]):
        stack = [(ta, tb)]
        while len(stack) > 0:
            a, b = stack.pop()
            if _plate(lay.shell, strip.point(a), strip.point(b), 0.0, strip.half(b)).sag > SAG_MAX \
                    and b - a > 2 * SAG_MIN_PIECE:
                stack += [((a + b) / 2, b), (a, (a + b) / 2)]
                continue
            out.append((b, jb if b == tb else None, (ja, jb)))
    return out


def _stretches(strip: _Strip, poly: Sequence[Point2]) -> list[tuple[float, float, Optional[Ends]]]:
    """The stretches of the strip's centre inside the polygon (from t_min), each with its edges' entries and exits
    (None when an edge is never inside over it)."""
    out: list[tuple[float, float, Optional[Ends]]] = []
    for c0, c1 in _spans(poly, strip.o, strip.d):
        c0 = max(c0, strip.t_min)
        if c1 - c0 < MIN_PIECE:
            continue
        e0, e1 = (_edge_ends(strip, poly, k, c0, c1) for k in (0, 1))
        out.append((c0, c1, None if e0 is None or e1 is None else (e0, e1)))
    return out


def _lay(lay: _Lay, strip: _Strip, poly: Sequence[Point2]) -> None:
    """Lays one strip's plates over every stretch of its centre inside the polygon; a strip with a stretch where an
    edge is never inside (a sliver along the boundary) is laid as its two halves instead."""
    found = _stretches(strip, poly)
    if strip.halves is not None and any(ends is None for _, _, ends in found):
        for half in strip.halves():
            _lay(lay, half, poly)
        return
    for c0, c1, ends in found:
        if ends is None:
            lay.dropped.append("%s %s: an edge is never inside over t %.1f to %.1f" % (strip.kind, strip.tag[0], c0, c1))
            continue
        e0, e1 = ends
        t0 = max(strip.t_of(e0[0]), strip.t_of(e1[0]), strip.t_min)
        t1 = min(strip.t_of(e0[1]), strip.t_of(e1[1]))
        if t1 - t0 < MIN_PIECE:
            lay.dropped.append("%s %s: no full-width stretch at t %.1f" % (strip.kind, strip.tag[0], c0))
            continue
        cuts = _refine(lay, strip, _cuts(t0, t1, lay.joints, PIECE_MAX_OF_PITCH * lay.d.RIB_PITCH))
        last = len(cuts) - 2
        specs = [_piece(lay, strip, ends, (ta, tb), (n == 0 and t0 > strip.t_min, n == last), cell)
                 for n, ((ta, _, _), (tb, _, cell)) in enumerate(zip(cuts, cuts[1:]))]
        specs = _joints(lay, specs)
        for sp in specs:
            _box(lay.out, strip.kind, sp.pl, (sp.x0, sp.x1), (-sp.hz, sp.hz), lay.d.SHINGLE_T, 0.0, strip.tag)
        if strip.whole and lay.pick is not None:
            _cells(lay, strip, specs)


def _reaches(a: _Spec, b: _Spec, t: float) -> list[float]:
    """How far each of a's end corners reaches past b's start face and each of b's start corners back past a's end
    face (negative: short of it)."""
    sa, sb = a.pl.at(a.x1, 0.0), b.pl.at(b.x0, 0.0)
    out = []
    for zs in (-1.0, 1.0):
        for ys in (-t / 2, t / 2):
            pa = _add(a.pl.at(a.x1, zs * a.hz), a.pl.y, ys)
            pb = _add(b.pl.at(b.x0, zs * b.hz), b.pl.y, ys)
            out += [_dot(_add(pa, sb, -1.0), b.pl.x), -_dot(_add(pb, sa, -1.0), a.pl.x)]
    return out


def _joints(lay: _Lay, specs: list[_Spec]) -> list[_Spec]:
    """Each head joint opened so its two plates (on frames turned a little apart on the curved shell) stop JOINT_GAP
    short of each other at their nearest corners, and at least JOINT_GAP past the turn of their thickness (so their
    side faces, in one plane, never overlap); the opening is shared between the two ends and its widest is recorded."""
    out = list(specs)
    t = lay.d.SHINGLE_T
    for k in range(len(out) - 1):
        a, b = out[k], out[k + 1]
        turn = math.sqrt(max(0.0, 1.0 - _dot(a.pl.x, b.pl.x) ** 2))      # the sine of the angle between them
        s = max(JOINT_GAP + t * turn, max(_reaches(a, b, t)) + JOINT_GAP) / 2
        out[k], out[k + 1] = a._replace(x1=a.x1 - s), b._replace(x0=b.x0 + s)
        lay.gaps.append(-min(_reaches(out[k], out[k + 1], t)))
    return out


def _end_xs(pl: _Plate, ends: Ends, zs: Sequence[float], at: int) -> list[float]:
    return [pl.plane_x(ends[k][at], zs[k]) for k in (0, 1)]


def _far(xs: Sequence[float], at: int) -> int:
    """The edge reaching farther out at that end (0 the start, 1 the end)."""
    if at == 0:
        return 0 if xs[0] < xs[1] else 1
    return 0 if xs[0] > xs[1] else 1


def _frame(lay: _Lay, strip: _Strip, ends: Ends, ts: tuple[float, float], at_ends: tuple[bool, bool]
           ) -> tuple[_Plate, float, list[float], list[bool]]:
    """The piece's plate (over its own stretch and every short end triangle beyond it), across half-width, the edges'
    sides and which ends taper (a triangle longer than END_MAX_OF_PITCH rib pitches)."""
    end_max = END_MAX_OF_PITCH * lay.d.RIB_PITCH
    lift = _mid(lay.d, strip.lift)
    ext = list(ts)
    tapers = [False, False]
    pl = _plate(lay.shell, strip.point(ts[0]), strip.point(ts[1]), lift, strip.half(ts[1]))
    zs = [pl.side(ends[k][0]) * pl.half_across(strip.half(ts[1])) for k in (0, 1)]
    for at in (0, 1):
        if at_ends[at]:
            xs = _end_xs(pl, ends, zs, at)
            if abs(xs[0] - xs[1]) > end_max:
                tapers[at] = True
            else:
                reach = [strip.t_of(ends[k][at]) for k in (0, 1)]
                ext[at] = min(reach) if at == 0 else max(reach)
    if ext != list(ts):
        pl = _plate(lay.shell, strip.point(ext[0]), strip.point(ext[1]), lift, strip.half(max(ext)))
    hz = pl.half_across(strip.half(max(ext)))
    return pl, hz, [pl.side(ends[k][0]) * hz for k in (0, 1)], tapers


def _piece(lay: _Lay, strip: _Strip, ends: Ends, ts: tuple[float, float], at_ends: tuple[bool, bool],
           cell: tuple[Optional[int], Optional[int]]) -> _Spec:
    """One plate over ts on the strip's centre, squared off where it meets the boundary at a slant and finished there
    with a wedge (or a taper); the plate itself is written after the joints are opened."""
    pl, hz, zs, tapers = _frame(lay, strip, ends, ts, at_ends)
    x = [pl.plane_x(strip.point(ts[0]), 0.0), pl.plane_x(strip.point(ts[1]), 0.0)]
    for at in (0, 1):
        if not at_ends[at]:
            continue
        xs = _end_xs(pl, ends, zs, at)
        k = _far(xs, at)
        x[at] = xs[1 - k]
        if tapers[at]:
            _taper(lay, strip, pl, (xs[1 - k], xs[k]), (zs[1 - k], zs[k]))
            continue
        w = _wedge(pl, (x[at], zs[k]), (xs[k], zs[k]), (x[at], zs[1 - k]), lay.d.SHINGLE_T, strip.tag)
        if w is not None:
            lay.out.append(w)
    return _Spec(pl, x[0], x[1], hz, cell)


def _taper(lay: _Lay, strip: _Strip, pl: _Plate, xs: tuple[float, float], zs: tuple[float, float]) -> None:
    """A long end triangle (in pl's coordinates: the right angle at (xs[0], zs[1]), the square end's far corner at
    (xs[0], zs[0]), the tip at (xs[1], zs[1])) in plates of at most END_MAX_OF_PITCH rib pitches, each on its own frame
    on S: a box along the far edge and a wedge to the boundary, each plate JOINT_GAP clear of the last and of the
    shingle it continues."""
    n = math.ceil(abs(xs[1] - xs[0]) / (END_MAX_OF_PITCH * lay.d.RIB_PITCH))
    lift = _mid(lay.d, strip.lift)
    gap = math.copysign(JOINT_GAP, xs[1] - xs[0])
    for m in range(n):
        xa, xb = xs[0] + (xs[1] - xs[0]) * m / n + gap, xs[0] + (xs[1] - xs[0]) * (m + 1) / n
        za, zb = zs[1] + (zs[0] - zs[1]) * (1 - m / n), zs[1] + (zs[0] - zs[1]) * (1 - (m + 1) / n)
        if m < n - 1:
            xb -= gap
        zc = (zs[1] + za) / 2
        lo, hi = (xa, xb) if xa < xb else (xb, xa)
        sub = _plate(lay.shell, pl.plan(lo, zc), pl.plan(hi, zc), lift, abs(za - zs[1]) / 2)
        ca, cb = sub.coords(pl.plan(xa, zs[1])), sub.coords(pl.plan(xb, zb))
        cz, cw = sub.coords(pl.plan(xa, zb)), sub.coords(pl.plan(xa, za))
        if m < n - 1:
            _box(lay.out, strip.kind, sub, (ca[0], cb[0]), (ca[1], cz[1]), lay.d.SHINGLE_T, 0.0, strip.tag)
        w = _wedge(sub, cz, (cb[0], cz[1]), (cz[0], cw[1]), lay.d.SHINGLE_T, strip.tag)
        if w is not None:
            lay.out.append(w)


def _cells(lay: _Lay, strip: _Strip, specs: Sequence[_Spec]) -> None:
    """The strip's whole cells (between head joints on neighbouring rays), each recorded once and raised on its
    longest plate when geom.raised picks it and no cap lies over it."""
    groups: dict[tuple[Optional[int], Optional[int]], list[_Spec]] = {}
    for s in specs:
        ja, jb = s.cell
        if ja is not None and jb is not None and abs(ja - jb) == 1:
            groups.setdefault(s.cell, []).append(s)
    d, course = lay.d, strip.tag[2]
    for (ja, jb), group in groups.items():
        cell = min(ja, jb)
        s = max(group, key=lambda g: g.x1 - g.x0)
        picked = lay.pick is not None and lay.pick(course, cell)
        inset = s.pl.half_across(RAISED_LIP + (0.0 if course % 2 == 1 else d.SHINGLE_LAP))
        length, half_w = s.x1 - s.x0 - 2 * RAISED_LIP, s.hz - inset
        centre = s.pl.at((s.x0 + s.x1) / 2, 0.0)
        tiled = (picked and length >= MIN_PLATE and 2 * half_w >= MIN_PLATE
                 and lay.clear((centre[0], centre[1]), math.hypot(length / 2, half_w)))
        lay.cells.append(Cell(strip.tag[1], math.dist(centre[:2], lay.shell.root), picked, tiled))
        if tiled:
            _box(lay.out, K_RAISED, s.pl, (s.x0 + RAISED_LIP, s.x1 - RAISED_LIP), (-half_w, half_w), d.RAISED_PROUD,
                 (d.SHINGLE_T + d.RAISED_PROUD) / 2, (strip.tag[0], strip.tag[1], course, cell))


# --------------------------------------------------------------------------------------------- the layout
def _course_strip(pen: _Pencil, lo: float, hi: float, laps: tuple[float, float], lift: float, tag: Tag,
                  depth: int) -> _Strip:
    """The strip between rays lo and hi of the pencil, laps[0] wider past ray lo and laps[1] past ray hi; halved at
    most SPLIT_DEPTH times, the halves keeping the outer laps (they make no cells), each second half COPLANAR_SET off
    its first (up on a low course, down on a high one, the other way at the next depth) so no two share a plane."""
    edges = []
    for b, side, lap in ((lo, -1.0, laps[0]), (hi, 1.0, laps[1])):
        e = _dir(pen.bearing(b))
        off = side * pen.sign * (lap - CLIP_INSET)       # outward from the strip by the lap, in by the clip's inset
        edges.append(((pen.focus[0] - e[1] * off, pen.focus[1] + e[0] * off), e))

    def halves() -> tuple[_Strip, _Strip]:
        mid = (lo + hi) / 2
        step = COPLANAR_SET * (1.0 if tag[2] % 2 == 0 else -1.0) * (1.0 if depth % 2 == 0 else -1.0)
        return (_course_strip(pen, lo, mid, (laps[0], -JOINT_GAP / 2), lift, tag, depth + 1),
                _course_strip(pen, mid, hi, (-JOINT_GAP / 2, laps[1]), lift + step, tag, depth + 1))

    return _Strip((edges[0], edges[1]), lift, 0.0, tag, K_SHINGLE, depth == 0, halves if depth < SPLIT_DEPTH else None)


class _Crown(NamedTuple):
    start: float     # the spine caps start this far from the root
    hub_r: float     # the crown cap's radius
    spines: list[tuple[Point2, Point2]]

    def clear(self, p: Point2, reach: float) -> bool:
        """Whether a raised tile at p, reach round, stays off the caps and the crown."""
        if math.dist(p, self.spines[0][0]) < self.hub_r + reach:
            return False
        return all(abs(geom.polygon_distance(seg, p)) >= CAP_W / 2 + reach for seg in self.spines)


def _crown(shell: geom.Shell) -> _Crown:
    """Where the caps start (clear of each other at the root) and the crown's radius (over their square ends)."""
    n = len(shell.seats)
    bearings = sorted(geom.wrap(s.spine_angle) for s in shell.seats)
    least = min(geom.ccw_from(bearings[m], bearings[(m + 1) % n]) for m in range(n))
    start = CAP_W / 2 / math.tan(least / 2) + COPLANAR_SET
    return _Crown(start, math.hypot(start, CAP_W / 2) + COPLANAR_SET,
                  [(shell.root, shell.spine_foot(i)) for i in range(n)])


def _clip(poly: Sequence[Point2], o: Point2, e: Point2, off: float) -> list[Point2]:
    """The polygon's part at least off to the left of the line o + s e."""
    def f(p: Point2) -> float:
        return e[0] * (p[1] - o[1]) - e[1] * (p[0] - o[0]) - off

    out: list[Point2] = []
    for p, q in zip(poly, list(poly[1:]) + [poly[0]]):
        fp, fq = f(p), f(q)
        if fp >= 0:
            out.append(p)
        if (fp >= 0) != (fq >= 0):
            u = fp / (fp - fq)
            out.append((p[0] + u * (q[0] - p[0]), p[1] + u * (q[1] - p[1])))
    return out


def _lobe_poly(shell: geom.Shell, k: int, d: Any) -> list[Point2]:
    """Lobe k's outline (seoul_roof_geom.lobe_bounds) less spine_setback along both its spines' lines."""
    poly = [b.a for b in geom.lobe_bounds(shell, k, d.EDGE_SAMPLES)]
    for i, side in ((k, 1.0), ((k + 1) % len(shell.seats), -1.0)):
        e = geom.unit2((shell.spine_foot(i)[0] - shell.root[0], shell.spine_foot(i)[1] - shell.root[1]))
        poly = _clip(poly, shell.root, (side * e[0], side * e[1]), spine_setback(d))
    return poly


def _lobe(lay: _Lay, k: int, count: list[int]) -> None:
    shell, d = lay.shell, lay.d
    poly = _lobe_poly(shell, k, d)
    step = geom.rib_step(shell.params) / d.COURSE_DIV
    courses = _pencil(shell, poly, k, -1.0, step)
    heads = _pencil(shell, poly, (k + 1) % len(shell.seats), 1.0, step * HEAD_STRIDE)
    for i in range(courses.first, courses.last):
        count[0] += 1
        lap = d.SHINGLE_LAP if i % 2 == 1 else 0.0
        laps = (-spine_setback(d) if i == 0 else lap, lap)    # course 0's edge is ray 0, the spine's own line
        strip = _course_strip(courses, i, i + 1, laps, high_lift(d) if i % 2 == 1 else 0.0,
                              (SOURCE_COURSE % count[0], k, i, NO_INDEX), 0)
        _lay(lay._replace(joints=_hits(strip.o, strip.d, heads)), strip, poly)


def _caps(lay: _Lay, crown: _Crown) -> None:
    shell, d = lay.shell, lay.d
    hc = CAP_W / 2
    outline = shell.outline(d.EDGE_SAMPLES)
    seg = CAP_SEG_OF_PITCH * d.RIB_PITCH
    for i, (root, foot) in enumerate(crown.spines):
        dd = geom.unit2((foot[0] - root[0], foot[1] - root[1]))
        edges = tuple(((root[0] - dd[1] * s * (hc - CLIP_INSET), root[1] + dd[0] * s * (hc - CLIP_INSET)), dd)
                      for s in (-1.0, 1.0))
        strip = _Strip((edges[0], edges[1]), cap_lift(d), crown.start, (SOURCE_CAP % (i + 1), NO_INDEX, NO_INDEX,
                                                                            NO_INDEX), K_CAP, False, None)
        length = math.dist(root, foot) - crown.start
        m = math.ceil(length / seg)
        _lay(lay._replace(joints=[(crown.start + length * j / m, NO_INDEX) for j in range(1, m)], pick=None), strip,
             outline)
    t = crown_t(d)
    z = shell.height(*shell.root) + d.DECK_T + cap_lift(d) + d.SHINGLE_T + t / 2
    lay.out.append(SkinPart(K_CROWN, rows.SHAPE_CYL, (shell.root[0], shell.root[1], z),
                            (t, 2 * crown.hub_r, 2 * crown.hub_r), (0.0, 0.0, 1.0), (-1.0, 0.0, 0.0), SOURCE_CROWN,
                            NO_INDEX, NO_INDEX, NO_INDEX))


def layout(shell: geom.Shell, d: Any) -> Layout:
    if crown_t(d) <= 0 or high_lift(d) <= d.SHINGLE_T:
        raise ValueError("seoul_roof_skin: dims' layers leave no room for the laps and the caps under skin_up()")
    crown = _crown(shell)

    def pick(course: int, cell: int) -> bool:
        return geom.raised(course, cell, d.TILE_A, d.TILE_B, d.TILE_MOD)

    lay = _Lay(shell, d, [], pick, crown.clear, [], [], [], [])
    count = [0]
    for k in range(len(shell.seats)):
        _lobe(lay, k, count)
    _caps(lay, crown)
    return Layout(lay.out, lay.cells, lay.dropped, crown.hub_r, max(lay.gaps, default=0.0))


# --------------------------------------------------------------------------------------------- build
def chunk_cap() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (seoul_stadium_drum_checks does the same)
    return seoul_plan.CHUNK


def flags(kind: str) -> str:
    return rows.FLAG_STRUCTURAL if kind in STRUCTURAL_KINDS else rows.FLAG_DECOR


def build(w: Any, shell: Any, dims: Any, curves: Any = None) -> None:
    """curves (the facade's spine curves) is not read: the skin runs over the spines' top flange on S."""
    lay = layout(shell, dims)
    for line in lay.dropped:
        print("seoul_roof_skin: %s" % line)
    cap = chunk_cap()
    finish = rows.FINISH_PALETTE + dims.SKIN
    skin = w.model(SKIN_MODEL, stream=rows.STREAM_DEFAULT)
    chunk, name, n = 0, "", 0
    writers = {rows.SHAPE_BOX: w.box, rows.SHAPE_WEDGE: w.wedge, rows.SHAPE_CYL: w.cyl}
    for p in lay.parts:
        if chunk == 0 or w.parts_in(chunk) >= cap:
            n += 1
            name = CHUNK_NAME % n
            chunk = w.model(name, parent=skin, stream=rows.STREAM_ATOMIC)
        yaw, pitch, roll = angles(p.x_axis, p.y_axis)
        writers[p.shape](p.centre[0], p.centre[1], p.centre[2], p.size[0], p.size[1], p.size[2], yaw, pitch, roll,
                         finish=finish, meta=w.meta(p.strip, GROUP, p.kind, name), flags=flags(p.kind), model=chunk)


# --------------------------------------------------------------------------------------------- checks
class _Rows(NamedTuple):
    """The skin's rows in the Roof section's tables: the decoded Parts rows, their kinds (their Meta's component) and
    parts per chunk model."""
    parts: list[list[Any]]
    kinds: list[str]
    chunks: dict[str, int]


def skin_rows(tables: dict[str, Any]) -> _Rows:
    rd = rows.reader(tables)
    dec = rd.decoded()
    mf, pf = rows.FIELDS[rows.KEY_MODELS], rows.FIELDS[rows.KEY_PARTS]
    models = dec[rows.KEY_MODELS]
    name, parent, model, meta = mf.index("name"), mf.index("parent"), pf.index("model"), pf.index("meta")
    skin = {m + 1 for m, row in enumerate(models) if row[name] == SKIN_MODEL and row[parent] == 0}
    chunks = {m + 1: row[name] for m, row in enumerate(models) if row[parent] in skin}
    parts = [row for row in dec[rows.KEY_PARTS] if row[model] in chunks]
    per = {label: 0 for label in chunks.values()}
    for row in parts:
        per[chunks[row[model]]] += 1
    return _Rows(parts, [rd.meta(row[meta])["component"] for row in parts], per)


def _matches(lay: Layout, got: _Rows) -> list[Check]:
    want = [p.kind for p in lay.parts]
    counts = {k: (want.count(k), got.kinds.count(k)) for k in KINDS}
    ok = want == got.kinds
    return [(ok, "roof skin: the tables hold the layout's parts in order (%s)"
             % ", ".join("%s %d of %d" % (k, g, w_) for k, (w_, g) in counts.items()))]


def _springs(shell: geom.Shell) -> list[Point2]:
    """The mouths' springs: each tower edge's two ends."""
    return [q for i in range(len(shell.seats)) for q in (shell.tower_edge(i)[0], shell.tower_edge(i)[-1])]


def _where(shell: geom.Shell, pts: Sequence[Point2]) -> str:
    """How far the points lie from the nearest mouth spring (least, median, most) and from the root (least)."""
    if len(pts) == 0:
        return ""
    springs = _springs(shell)
    ds = sorted(min(math.dist(p, q) for q in springs) for p in pts)
    r = min(math.dist(p, shell.root) for p in pts)
    return "; %.1f, %.1f and %.1f studs from the nearest mouth spring, at least %.1f from the root" % (
        ds[0], ds[len(ds) // 2], ds[-1], r)


def _centre(row: Sequence[Any]) -> Point2:
    f = rows.FIELDS[rows.KEY_PARTS]
    return (row[f.index("cx")], row[f.index("cy")])


def _on_s(shell: geom.Shell, d: Any, got: _Rows) -> list[Check]:
    """Every corner's height over S, square to the part's own plate, between the boards' line and the skin's top."""
    lo, hi, worst = d.DECK_T - ON_S_TOL, d.skin_up() + ON_S_TOL, (math.inf, -math.inf)
    bad: list[Point2] = []
    shape = rows.FIELDS[rows.KEY_PARTS].index("shape")
    for row in got.parts:
        if row[shape] == rows.SHAPE_CYL:
            continue                # the crown: level at the root (its corners are its bounding box's)
        cs = rows.corners(row)
        nz = abs(_unit(_add(cs[UP_CORNER], cs[0], -1.0))[2])
        offs = [(p[2] - shell.height(p[0], p[1])) * nz for p in cs]
        worst = (min(worst[0], min(offs)), max(worst[1], max(offs)))
        if min(offs) < lo or max(offs) > hi:
            bad.append(_centre(row))
    return [(len(bad) == 0, "roof skin on S: every part between %.2f and %.2f over S (the boards' line and skin_up, %g "
             "tolerance): %d off, the least %.3f, the most %.3f%s"
             % (d.DECK_T, d.skin_up(), ON_S_TOL, len(bad), worst[0], worst[1], _where(shell, bad)))]


class _Cover:
    """The skin's plan footprints (each part's corners' hull; the crown its disc) hashed COVER_HASH apart; a point within
    COVER_JOINT_TOL of a hull is under it."""

    def __init__(self, got: _Rows):
        self.cells: dict[tuple[int, int], list[list[Point2]]] = {}
        self.discs: list[tuple[Point2, float]] = []
        shape, cx, cy, sy = (rows.FIELDS[rows.KEY_PARTS].index(f) for f in ("shape", "cx", "cy", "sy"))
        for row in got.parts:
            if row[shape] == rows.SHAPE_CYL:
                self.discs.append(((row[cx], row[cy]), row[sy] / 2))
                continue
            hull = sc.hull([(p[0], p[1]) for p in rows.corners(row)])
            xs, ys = [p[0] for p in hull], [p[1] for p in hull]
            for i in range(math.floor(min(xs) / COVER_HASH), math.floor(max(xs) / COVER_HASH) + 1):
                for j in range(math.floor(min(ys) / COVER_HASH), math.floor(max(ys) / COVER_HASH) + 1):
                    self.cells.setdefault((i, j), []).append(hull)

    def covered(self, p: Point2) -> bool:
        if any(math.dist(p, c) <= r for c, r in self.discs):
            return True
        for hull in self.cells.get((math.floor(p[0] / COVER_HASH), math.floor(p[1] / COVER_HASH)), []):
            n = len(hull)
            if all((hull[(k + 1) % n][0] - hull[k][0]) * (p[1] - hull[k][1])
                   - (hull[(k + 1) % n][1] - hull[k][1]) * (p[0] - hull[k][0])
                   >= -COVER_JOINT_TOL * math.dist(hull[k], hull[(k + 1) % n]) for k in range(n)):
                return True
        return False


def _coverage(shell: geom.Shell, d: Any, got: _Rows, lay: Layout) -> list[Check]:
    """Samples COVER_STEP apart over the outline (more than COVER_EDGE_TOL inside it), each under a part (within
    COVER_JOINT_TOL), and the head joints' widest opening at most twice that."""
    cover = _Cover(got)
    outline = shell.outline(d.EDGE_SAMPLES)
    x0, x1 = min(p[0] for p in outline), max(p[0] for p in outline)
    y0, y1 = min(p[1] for p in outline), max(p[1] for p in outline)
    holes: list[Point2] = []
    n = 0
    for i in range(math.ceil((x1 - x0) / COVER_STEP)):
        for j in range(math.ceil((y1 - y0) / COVER_STEP)):
            p = (x0 + (i + 0.5) * COVER_STEP, y0 + (j + 0.5) * COVER_STEP)
            r = math.dist(p, shell.root)
            if r > shell.edge_radius(shell.bearing(p)) - COVER_EDGE_TOL:
                continue
            n += 1
            if not cover.covered(p):
                holes.append(p)
    where = ", ".join("(%.1f, %.1f)" % p for p in holes[:HOLES_LISTED])
    return [(len(holes) == 0, "roof skin closes the outline: %d of %d samples %g apart uncovered (more than %g inside "
             "the outline, %g from a part)%s" % (len(holes), n, COVER_STEP, COVER_EDGE_TOL, COVER_JOINT_TOL,
                                                "" if where == "" else ": " + where)),
            (lay.joint_max <= 2 * COVER_JOINT_TOL, "roof skin head joints: the widest opens %.3f studs (at most %g)"
             % (lay.joint_max, 2 * COVER_JOINT_TOL))]


def _faces(shell: geom.Shell, got: _Rows) -> list[Check]:
    flat = sc.coplanar(got.parts, rows.corners)
    deep = sc.solids(got.parts, rows.corners)
    at = [_centre(got.parts[i - 1]) for i, _, _ in deep["offenders"]]
    most = max([dd for _, _, dd in deep["offenders"]], default=0.0)
    return [(len(flat["offenders"]) == 0, "roof skin: no coplanar overlap among its %d parts (%d pairs, the first %s)"
             % (flat["checked"], len(flat["offenders"]), flat["offenders"][:HOLES_LISTED])),
            (len(deep["offenders"]) == 0, "roof skin: no part in another past %g studs (%d pairs, the deepest %.3f, the "
             "first %s%s)" % (sc.PENETRATION_TOL, len(deep["offenders"]), most, deep["offenders"][:HOLES_LISTED],
                              _where(shell, at)))]


def _tiles(d: Any, lay: Layout, got: _Rows) -> list[Check]:
    """The raised tiles' share of the whole cells, overall and per lobe and SPREAD_BAND radial band."""
    share = 1.0 / d.TILE_MOD
    tiled = sum(c.tiled for c in lay.cells)
    whole = len(lay.cells)
    overall = tiled / whole if whole > 0 else 0.0
    bands: dict[tuple[int, int], list[int]] = {}
    for c in lay.cells:
        b = bands.setdefault((c.lobe, int(c.r // SPREAD_BAND)), [0, 0])
        b[0] += 1
        b[1] += c.tiled
    judged = {k: v[1] / v[0] for k, v in bands.items() if v[0] >= SPREAD_MIN_CELLS}
    off = sorted((abs(f - share) / share, k) for k, f in judged.items())
    worst = off[-1] if len(off) > 0 else (0.0, (NO_INDEX, NO_INDEX))
    return [(abs(overall - share) <= COUNT_TOL * share and got.kinds.count(K_RAISED) == tiled,
             "roof skin raised tiles: %d on %d whole cells (%.4f, one in %d is %.4f, within %g of it)"
             % (tiled, whole, overall, d.TILE_MOD, share, COUNT_TOL)),
            (len(judged) > 0 and worst[0] <= SPREAD_TOL,
             "roof skin raised tiles spread evenly: %d bands (lobe and %g radial studs) of at least %d cells, the "
             "farthest lobe %d band %d at %.0f%% off one in %d (at most %.0f%%)"
             % (len(judged), SPREAD_BAND, SPREAD_MIN_CELLS, worst[1][0], worst[1][1], 100 * worst[0], d.TILE_MOD,
                100 * SPREAD_TOL))]


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list:
    got = skin_rows(tables)
    if len(got.parts) == 0:
        return [(False, "roof skin: no %s parts in the Roof tables" % SKIN_MODEL)]
    lay = layout(shell, dims)
    cap = chunk_cap()
    big = max(got.chunks.values())
    counts = ", ".join("%d %s" % (got.kinds.count(k), k) for k in KINDS)
    return (_matches(lay, got) + _on_s(shell, dims, got) + _coverage(shell, dims, got, lay) + _faces(shell, got)
            + _tiles(dims, lay, got)
            + [(len(lay.dropped) == 0, "roof skin: every strip stretch laid (%d left: %s)"
                % (len(lay.dropped), "; ".join(lay.dropped[:HOLES_LISTED]))),
               (big <= cap, "roof skin: %d chunk models, the largest %d parts (at most %d)" % (len(got.chunks), big, cap)),
               (INFO, "roof skin parts: %d (%s)" % (len(got.parts), counts))])
