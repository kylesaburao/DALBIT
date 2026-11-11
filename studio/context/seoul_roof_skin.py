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
  of that family's course pencil (still on every rib), so the head joints follow the second rib family; a cut that
  would leave an end piece shorter than END_PIECE_MIN is dropped when the neighbouring shingle then grows by less
  than half the strip's width (_end_pieces), and cuts stay MIN_PIECE apart. A shingle
  is at most PIECE_MAX_OF_PITCH rib pitches long and is halved (down to SAG_MIN_PIECE) while S's sagitta along it
  passes SAG_MAX. A strip with a stretch where an edge is never inside its lobe (a sliver along the boundary) is laid
  as its two halves, at most SPLIT_DEPTH times.
- The plates: a strip's plates are a chain of chords: each plate's centre line runs between joint points over the
  strip's centre line, its mid-plane's level over S along S's normal there, raised by the two plates' rise (S's mean
  over a plate's footprint, its ends, centre and edge midpoints, over the chord at its middle): the larger on a high
  course, their mean on a low one, so the laps stay clear. A chain's free ends are where its end plate, fitted to S's
  mean over its own footprint, ends. So neighbours meet in line. Each plate is turned about its centre line to S's
  secant across its middle, except at a joint the joints gate reads as turned (a crease in S), where both plates fold
  in one plane (_folds), and is as wide as its strip at the stretch's wider end, or on a high course or a split half
  at its narrower end, so on a tapering strip it never reaches past its laps or into its other half. Each head joint
  is opened at its joint point by the mean of how far each plate's end face, turned a little from the other's,
  reaches back past it, and JOINT_HAIR more; a joint's widest opening, at its farther corners, is a hairline
  (Layout.joint_max, reported).
- The laps (dims' layers): courses alternate between two levels over the boards' line S + dims.DECK_T (the top of
  seoul_roof_deck's boards, which that module owns and builds; this module builds none), even courses low (their
  underside on that line) and odd courses high (high_lift more), and each high course is dims.SHINGLE_LAP wider each
  side than its strip (at its plates' narrower ends), so it laps both low neighbours; a high course's underside clears
  a low course's top by high_lift - SHINGLE_T.
- The ends: every strip runs to its lobe's boundary (tower_set short of the tower edges, the mouth, and spine_setback
  short of each spine's line, under its cap), so the skin stops on the tower edges' and edge beams' tops at the outline. Where the
  boundary crosses a strip at a slant the shingle stops square where both its edges are still inside and a wedge of
  the same plate fills the triangle to the boundary (a triangle longer than END_MAX_OF_PITCH rib pitches tapers in
  plates of that length, each on its own frame), so the skin closes (answer 120: no opening over the stage). Where
  the boundary turns one corner between the two edges' exits, deeper than the coverage's edge band, the end's plane
  carries on out to it (seoul_roof_skin_corner: the return's end at J).
- The spine caps: a CAP_W cap along each spine's plan line over the seam where two lobes meet, cap_lift over the
  boards' line (clear of both course levels and their plates' sag), from the crown cap to the tower edge in pieces of
  at most CAP_SEG_OF_PITCH rib pitches; and the crown cap, a disc over the three caps' meeting at the root, crown_t
  thick up to the skin's top. The spines' top flange (on S along each spine's line) closes the setback under the caps.
- The raised tiles (answer 128): on each whole cell (a course's stretch between head joints on neighbouring rays)
  whose cell (course i, head ray j) is seoul_roof_lattice.raised(i, j, TILE_A, TILE_B, TILE_MOD), on its longest
  plate, a plate dims.RAISED_PROUD thick on the shingle's top, inset RAISED_LIP from its edges (and SHINGLE_LAP more on
  a low course, clear of the high courses' laps), so the shingle shows as a lip round it; none under a cap or the
  crown.
- The fins' holes: a part entering a kit tower's fin (NEEDLE's drum-side fin rises through the roof) is left out, so
  the skin stops COPLANAR_SET off its faces (seoul_roof_fin_holes; seoul_roof_curb covers the rim).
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
        band), no two plates the joints gate reads as meeting unjoined, every strip laid, the chunks at most
        seoul_plan.CHUNK, and the part count (INFO); written in
        seoul_roof_skin_checks (with skin_rows(tables) and the checks' values).
    layout(shell, dims) -> Layout: the pure plan of every part (SkinPart, in build order) and its cells, built once per
        shell and dims (seoul_memo.on_object): the build and its checks read the same plan.
    angles(x_axis, y_axis) -> (yaw, pitch, roll): the row angles (degrees) that turn a part's local X and its local Y
        (up) to these plan directions, by seoul_rows' exact transform.
    high_lift(dims), cap_lift(dims), crown_t(dims), spine_setback(dims): the levels and the setback (above).
"""
from __future__ import annotations

import math
from typing import Any, Callable, NamedTuple, Optional, Sequence

import seoul_memo
import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_ribs_layout as rlay   # its WARN level
import seoul_roof_skin_corner as corner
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
JOINT_GAP = sc.COPLANAR_TOL  # an end triangle's tapered plates stand this far apart, so no two share a face
JOINT_TOL = sc.kit_detail("JOINT_TOL")    # the joints gate's tolerance
JOINT_HAIR = JOINT_TOL / 2   # a head joint opens this much past its plates' end faces' overhang:
                                              # flush to the eye, and the joints gate's end gap within its tolerance
END_MAX_OF_PITCH = 0.5    # an end triangle longer than this many rib pitches tapers in plates of at most that length
SPLIT_DEPTH = 4           # a strip with an edge never inside the lobe (a sliver at the boundary) halves this often,
                          # down to a sixteenth of a course, where the mouth's edge runs along a course
RAISED_LIP = 0.15         # the shingle's margin left showing round a raised tile (half a stud): its lip
MIN_PLATE = 2 * RAISED_LIP   # a raised tile narrower or shorter than this is left out
CLIP_INSET = 1e-4         # a strip's edge is clipped this far inside it, so an edge on a spine's line counts as inside
JOINT_ASPECT = sc.kit_detail("JOINT_ASPECT")   # the joints gate reads a block this many times as long as wide as a bar
END_PIECE_MIN = 1.0       # a strip's end piece shorter than this has its cut dropped, when the neighbouring shingle
                          # then grows by less than half the strip's width (the user, brief 50 item 34: "Allow it")
MIN_PIECE = 0.5           # a cut closer than this to the last one is dropped: no sliver shingle, shorter than a head
                          # joint's opening, whose ends would cross
WEDGE_MIN = COPLANAR_SET  # an end triangle whose legs are shorter than this is left out (under the house's step)
MIN_STRETCH = 0.05        # a strip's whole stretch shorter than this is left out: under a head joint's seam, nothing opens
EPS = 1e-9
LAYOUT_MEMO = "roof_skin_layout"   # seoul_memo.on_object's name for layout's plan on its shell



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
    """A whole cell: its lobe, its centre's distance from the root, whether lattice.raised picks it and whether it got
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
    joints: list[tuple[float, Point2]]   # every head joint's opening and plan point
    fin_cut: tuple[fin_holes.Dropped, ...] = ()   # the parts a fin's hole left out (seoul_roof_fin_holes)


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


def tower_set(d: Any) -> float:
    """How far the skin stops short of a tower edge: half a plate's thickness, as far as its corners lean past their
    mid-plane on the steepest shell, and twice COPLANAR_SET more for the tower's lean over a plate's height, so the slot
    to the tower's glass stays whole."""
    return d.SHINGLE_T / 2 + 2 * COPLANAR_SET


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
    """Tower's pencil at step, its rays numbered as seoul_roof_lattice.pencil's, over every bearing that sees the
    lobe."""
    f = lattice.focus(shell, tower)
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


def _sagitta(shell: geom.Shell, a: Point2, b: Point2, hp: float) -> float:
    """How far S's mean over the footprint of a plate from plan a to b, hp each side across (its ends, centre and two
    edge midpoints), stands over the chord between S at a and at b at its middle (vertical, signed)."""
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    d = geom.unit2((b[0] - a[0], b[1] - a[1]))
    pts = (a, b, m, (m[0] + d[1] * hp, m[1] - d[0] * hp), (m[0] - d[1] * hp, m[1] + d[0] * hp))
    return sum(shell.height(*q) for q in pts) / len(pts) - (shell.height(*a) + shell.height(*b)) / 2


def _joint_point(shell: geom.Shell, p: Point2, c: float, raise_: float) -> Vec:
    """The point over plan p where a chain's plates meet: c over S along S's normal there, raised raise_ more."""
    return (p[0], p[1], shell.height(*p) + c / shell.normal(*p)[2] + raise_)


def _chord(shell: geom.Shell, ja: Vec, jb: Vec, hp: float) -> _Plate:
    """The plate whose centre line is the chord from ja to jb (a chain's joint points), hp each side across in plan,
    turned about that line to S's secant across it at its middle."""
    a, b = (ja[0], ja[1]), (jb[0], jb[1])
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    d = geom.unit2((b[0] - a[0], b[1] - a[1]))
    v = (-d[1], d[0])
    e1, e2 = shell.point(m[0] - v[0] * hp, m[1] - v[1] * hp), shell.point(m[0] + v[0] * hp, m[1] + v[1] * hp)
    x = _unit(_add(jb, ja, -1.0))
    n = _unit(_cross(x, _add(e2, e1, -1.0)))
    if n[2] < 0:
        n = (-n[0], -n[1], -n[2])
    centre = ((ja[0] + jb[0]) / 2, (ja[1] + jb[1]) / 2, (ja[2] + jb[2]) / 2)
    return _Plate(centre, x, n, _cross(x, n), d, v, math.dist(ja, jb) / 2, abs(_sagitta(shell, a, b, 0.0)))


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
    the boards' line, the least t it starts at (square there), its tag, its kind, whether it is whole (not a split
    half: its shingles make cells), and how to halve it (None when it can't) for a sliver at the boundary."""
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


def _edge_ends(strip: _Strip, poly: Sequence[Point2], k: int, c: tuple[float, float], near: tuple[float, float]
               ) -> Optional[tuple[Point2, Point2]]:
    """Edge k's first entry and last exit (plan points) over its stretches inside the polygon that overlap the centre's
    stretch c (in the centre's t), clamped to c where the edge runs on past near (the centre's stretches before and
    after: it left the polygon and came back while the edge stayed in), so no end lies over the other's plates."""
    o, e = strip.edges[k]
    found = []
    for s0, s1 in _spans(poly, o, e):
        ta, tb = strip.t_of((o[0] + e[0] * s0, o[1] + e[1] * s0)), strip.t_of((o[0] + e[0] * s1, o[1] + e[1] * s1))
        if tb >= c[0] and ta <= c[1]:
            s0, s1 = (s0 + (c[0] - ta) / _dot(e, strip.d) if ta < near[0] else s0,
                      s1 - (tb - c[1]) / _dot(e, strip.d) if tb > near[1] else s1)
            found += [(o[0] + e[0] * s0, o[1] + e[1] * s0), (o[0] + e[0] * s1, o[1] + e[1] * s1)]
    if len(found) == 0:
        return None
    return min(found, key=strip.t_of), max(found, key=strip.t_of)


def _end_pieces(strip: _Strip, t0: float, t1: float) -> tuple[float, float]:
    """The shortest end piece kept at each end of the stretch t0..t1: a shorter one's cut is dropped only when it is
    under END_PIECE_MIN and its neighbour grows by less than half the strip's width there (brief 50 item 34)."""
    return min(END_PIECE_MIN, strip.half(t0)), min(END_PIECE_MIN, strip.half(t1))


def _cuts(t0: float, t1: float, joints: Sequence[tuple[float, int]], piece_max: float, ends: tuple[float, float]
          ) -> list[tuple[float, Optional[int]]]:
    """t0, the head joints strictly inside (MIN_PIECE apart, and the end pieces at least ends[0] and ends[1] long), t1,
    each with its head ray (None at an end or a split); a stretch longer than piece_max is split evenly."""
    out: list[tuple[float, Optional[int]]] = [(t0, None)]
    for t, j in joints:
        if t - t0 >= ends[0] and t1 - t >= ends[1] and t - out[-1][0] > MIN_PIECE:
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
    gaps: list[tuple[float, Point2]]
    filled: list[Point2]      # the boundary corners a strip's end has carried out to (seoul_roof_skin_corner)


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
            if (_plate(lay.shell, strip.point(a), strip.point(b), 0.0, strip.half(b)).sag > SAG_MAX
                    and b - a > 2 * SAG_MIN_PIECE):
                stack += [((a + b) / 2, b), (a, (a + b) / 2)]
                continue
            out.append((b, jb if b == tb else None, (ja, jb)))
    return out


def _stretches(strip: _Strip, poly: Sequence[Point2]) -> list[tuple[float, float, Optional[Ends]]]:
    """The stretches of the strip's centre inside the polygon (from t_min), each with its edges' entries and exits
    (None when an edge is never inside over it)."""
    out: list[tuple[float, float, Optional[Ends]]] = []
    spans = [(max(c0, strip.t_min), c1) for c0, c1 in _spans(poly, strip.o, strip.d)]
    spans = [(-math.inf, -math.inf)] + [c for c in spans if c[1] - c[0] >= MIN_STRETCH] + [(math.inf, math.inf)]
    for n, (c0, c1) in enumerate(spans[1:-1], 1):
        near = (spans[n - 1][1], spans[n + 1][0])
        e0, e1 = (_edge_ends(strip, poly, k, (c0, c1), near) for k in (0, 1))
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
        if t1 - t0 < MIN_STRETCH:
            lay.dropped.append("%s %s: no full-width stretch at t %.1f" % (strip.kind, strip.tag[0], c0))
            continue
        cuts = _refine(lay, strip, _cuts(t0, t1, lay.joints, PIECE_MAX_OF_PITCH * lay.d.RIB_PITCH,
                                         _end_pieces(strip, t0, t1)))
        specs = _joints(lay, _chain(lay, strip, ends, cuts, t0))
        for sp in specs:
            _box(lay.out, strip.kind, sp.pl, (sp.x0, sp.x1), (-sp.hz, sp.hz), lay.d.SHINGLE_T, 0.0, strip.tag)
        corner.fill(lay, strip, poly, ends, specs, t0)   # past the end wedges, out to the boundary's corners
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


def _overhang(a: _Spec, b: _Spec, t: float) -> float:
    """How far b's end face, turned a little from a's on the chain, reaches back along a's x past its own centre:
    the plate's half thickness and half width each times the turn's share along a's x."""
    return t / 2 * abs(_dot(b.pl.y, a.pl.x)) + b.hz * abs(_dot(b.pl.z, a.pl.x))


def _joints(lay: _Lay, specs: list[_Spec]) -> list[_Spec]:
    """Each head joint, where two plates of a chain meet with their centre lines through one joint point, opened at
    that point by the mean of how far each plate's end face reaches back past the other's (_overhang, so their faces
    neither cross nor overlap) and JOINT_HAIR more, shared between the two ends; the opening at the joint's
    farther corners is recorded."""
    out = list(specs)
    t = lay.d.SHINGLE_T
    for k in range(len(out) - 1):
        a, b = out[k], out[k + 1]
        s = ((_overhang(a, b, t) + _overhang(b, a, t)) / 2 + JOINT_HAIR) / 2
        out[k], out[k + 1] = a._replace(x1=a.x1 - s), b._replace(x0=b.x0 + s)
        at = out[k].pl.at(out[k].x1, 0.0)
        lay.gaps.append((-min(_reaches(out[k], out[k + 1], t)), (at[0], at[1])))
    return out


def _end_xs(pl: _Plate, ends: Ends, zs: Sequence[float], at: int) -> list[float]:
    return [pl.plane_x(ends[k][at], zs[k]) for k in (0, 1)]


def _far(xs: Sequence[float], at: int) -> int:
    """The edge reaching farther out at that end (0 the start, 1 the end)."""
    if at == 0:
        return 0 if xs[0] < xs[1] else 1
    return 0 if xs[0] > xs[1] else 1


def _reach(lay: _Lay, strip: _Strip, ends: Ends, ts: tuple[float, float], at_ends: tuple[bool, bool]
           ) -> tuple[tuple[float, float], list[bool]]:
    """The piece's stretch (its own, and every short end triangle beyond it at the strip's ends) and which ends taper
    (a triangle longer than END_MAX_OF_PITCH rib pitches), judged on the plate fitted over its own stretch."""
    end_max = END_MAX_OF_PITCH * lay.d.RIB_PITCH
    ext = list(ts)
    tapers = [False, False]
    pl = _plate(lay.shell, strip.point(ts[0]), strip.point(ts[1]), _mid(lay.d, strip.lift), strip.half(ts[1]))
    zs = [pl.side(ends[k][0]) * pl.half_across(strip.half(ts[1])) for k in (0, 1)]
    for at in (0, 1):
        if at_ends[at]:
            xs = _end_xs(pl, ends, zs, at)
            if abs(xs[0] - xs[1]) > end_max:
                tapers[at] = True
            else:
                reach = [strip.t_of(ends[k][at]) for k in (0, 1)]
                ext[at] = min(reach) if at == 0 else max(reach)
    return (ext[0], ext[1]), tapers


def _chain(lay: _Lay, strip: _Strip, ends: Ends, cuts: Sequence[tuple[float, Optional[int], Any]], t0: float
           ) -> list[_Spec]:
    """A stretch's plates as one chain of chords: each plate's centre line runs between joint points over the
    strip's centre line, so neighbours meet in line. The chain's two free ends are where the plate fitted to S over its
    own footprint (_plate) ends; each joint between two plates lies over S at the plates' mid-plane (_joint_point),
    raised by _joint_raise of the two plates' rise (_sagitta: S's mean over a plate's footprint over its chord)."""
    last = len(cuts) - 2
    pieces = []
    for n, ((ta, _, _), (tb, _, cell)) in enumerate(zip(cuts, cuts[1:])):
        at_ends = (n == 0 and t0 > strip.t_min, n == last)
        ext, tapers = _reach(lay, strip, ends, (ta, tb), at_ends)
        pieces.append((ext, at_ends, tapers, cell))
    c = _mid(lay.d, strip.lift)
    sags = [_sagitta(lay.shell, strip.point(ext[0]), strip.point(ext[1]), _half_width(strip, ext))
            for ext, _, _, _ in pieces]
    first, end = (_plate(lay.shell, strip.point(ext[0]), strip.point(ext[1]), c, _half_width(strip, ext))
                  for ext in (pieces[0][0], pieces[-1][0]))
    joints = ([_add(first.o, first.x, -first.half)]
              + [_joint_point(lay.shell, strip.point(pieces[n][0][0]), c, _joint_raise(strip, sags[n - 1], sags[n]))
                 for n in range(1, len(pieces))]
              + [_add(end.o, end.x, end.half)])
    hps = [_half_width(strip, ext) for ext, _, _, _ in pieces]
    plates = [_chord(lay.shell, joints[n], joints[n + 1], hps[n]) for n in range(len(pieces))]
    _folds(lay, joints, plates, hps)
    specs = []
    for n, ((ta, _, _), (tb, _, _)) in enumerate(zip(cuts, cuts[1:])):
        ext, at_ends, tapers, cell = pieces[n]
        pl = plates[n]
        spec = _piece(lay, strip, ends, (pl, pl.half_across(hps[n])), (ta, tb), (at_ends, tapers), cell)
        specs.append(spec)
    return specs


def _half_along(pl: _Plate, hz: float, t: float, u: Vec) -> float:
    """A plate box's half extent along u (its half length, t / 2 up and hz across): the joints gate's halfAlong."""
    return abs(_dot(pl.x, u)) * pl.half + abs(_dot(pl.y, u)) * t / 2 + abs(_dot(pl.z, u)) * hz


def _reads_turned(a: _Plate, b: _Plate, hz: tuple[float, float], t: float) -> bool:
    """Whether the joints gate reads two chained plates as turned (a corner) rather than straight on: both are bars to
    it (JOINT_ASPECT), and their centre lines turn apart by more than JOINT_TOL over the larger half extent square to
    both lines' normal (its lines rule)."""
    cr = _cross(a.x, b.x)
    sn = math.sqrt(_dot(cr, cr))
    if sn < EPS or min(a.half / hz[0], b.half / hz[1]) < JOINT_ASPECT:
        return False
    n = (cr[0] / sn, cr[1] / sn, cr[2] / sn)
    wide = max(_half_along(a, hz[0], t, _cross(n, a.x)), _half_along(b, hz[1], t, _cross(n, b.x)))
    return wide * sn > JOINT_TOL * (1 + abs(_dot(a.x, b.x)))


def _framed(pl: _Plate, ja: Vec, jb: Vec, z: Vec) -> _Plate:
    """pl's plate on the centre line ja to jb, turned about it so its across axis is z (square to that line)."""
    x = _unit(_add(jb, ja, -1.0))
    centre = ((ja[0] + jb[0]) / 2, (ja[1] + jb[1]) / 2, (ja[2] + jb[2]) / 2)
    return pl._replace(o=centre, x=x, y=_cross(z, x), z=z, half=math.dist(ja, jb) / 2)


def _folds(lay: _Lay, joints: list[Vec], plates: list[_Plate], hps: Sequence[float]) -> None:
    """Each joint the gate reads as turned (where S creases under the chain) made a fold, in place: both plates take
    one across axis (their mean, square to the line between their far joint points) and the joint point moves
    sideways into their common plane, so the gate reads them straight on (their end faces turn only in that plane, and
    _joints opens the joint by that turn). A plate folded at its start keeps that frame at its end."""
    t = lay.d.SHINGLE_T
    last = 0       # the last fold's joint (none at 0, a chain's free start)
    for k in range(1, len(plates)):
        a, b = plates[k - 1], plates[k]
        if last == k - 1 > 0 or not _reads_turned(a, b, (a.half_across(hps[k - 1]), b.half_across(hps[k])), t):
            continue
        ja, jb = joints[k - 1], joints[k + 1]
        span = _unit(_add(jb, ja, -1.0))
        z = _add(a.z, b.z)
        z = _unit(_add(z, span, -_dot(z, span)))
        joints[k] = _add(joints[k], z, -_dot(_add(joints[k], ja, -1.0), z))
        plates[k - 1], plates[k] = _framed(a, ja, joints[k], z), _framed(b, joints[k], jb, z)
        last = k


def _joint_raise(strip: _Strip, sag_a: float, sag_b: float) -> float:
    """How far a joint between plates of rise sag_a and sag_b stands over S's level: on a high course the larger rise,
    so neither plate sinks toward the low courses it laps; on a low course their mean, so neither rises into the high
    courses' laps over it."""
    return max(sag_a, sag_b) if strip.lift > 0 else (sag_a + sag_b) / 2


def _half_width(strip: _Strip, ext: tuple[float, float]) -> float:
    """A plate's plan half-width over its stretch ext of the strip: the strip's at the stretch's wider end, or on a
    lifted strip (a high course, which laps its low neighbours) or a split half (which meets its other half on one
    level) at its narrower end, so on a tapering strip it never reaches past its laps toward the next high course or
    into its other half."""
    return strip.half(min(ext) if strip.lift > 0 or not strip.whole else max(ext))


def _piece(lay: _Lay, strip: _Strip, ends: Ends, frame: tuple[_Plate, float], ts: tuple[float, float],
           at: tuple[tuple[bool, bool], list[bool]], cell: tuple[Optional[int], Optional[int]]) -> _Spec:
    """One plate (its frame and across half-width) over ts on the strip's centre, squared off where it meets the
    boundary at a slant and finished there with a wedge (or a taper); the plate itself is written after the joints are
    opened."""
    pl, hz = frame
    at_ends, tapers = at
    zs = [pl.side(ends[k][0]) * hz for k in (0, 1)]
    x = [pl.plane_x(strip.point(ts[0]), 0.0), pl.plane_x(strip.point(ts[1]), 0.0)]
    for e in (0, 1):
        if not at_ends[e]:
            continue
        xs = _end_xs(pl, ends, zs, e)
        k = _far(xs, e)
        x[e] = xs[1 - k]
        if tapers[e]:
            _taper(lay, strip, pl, (xs[1 - k], xs[k]), (zs[1 - k], zs[k]))
            continue
        w = _wedge(pl, (x[e], zs[k]), (xs[k], zs[k]), (x[e], zs[1 - k]), lay.d.SHINGLE_T, strip.tag)
        if w is not None:
            lay.out.append(w)
    return _Spec(pl, x[0], x[1], hz, cell)


def _taper(lay: _Lay, strip: _Strip, pl: _Plate, xs: tuple[float, float], zs: tuple[float, float]) -> None:
    """A long end triangle (in pl's coordinates: the right angle at (xs[0], zs[1]), the square end's far corner at
    (xs[0], zs[0]), the tip at (xs[1], zs[1])) in plates of at most END_MAX_OF_PITCH rib pitches, each on its own frame
    on S: a box along the far edge and a wedge to the boundary, each plate JOINT_GAP clear of the last and of the
    shingle it continues. The wedge's leg across stops where the end line crosses it (corner.leg_end), so on its own
    frame it never passes that line."""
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
        w = _wedge(sub, cz, (cb[0], cz[1]), (cz[0], corner.leg_end(cz, cb, cw)), lay.d.SHINGLE_T, strip.tag)
        if w is not None:
            lay.out.append(w)


def _cells(lay: _Lay, strip: _Strip, specs: Sequence[_Spec]) -> None:
    """The strip's whole cells (between head joints on neighbouring rays), each recorded once and raised on its
    longest plate when lattice.raised picks it and no cap lies over it."""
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


def _off_towers(shell: geom.Shell, d: Any, poly: Sequence[Point2], feet: Sequence[Point2] = ()) -> list[Point2]:
    """The points on a tower edge moved tower_set(d) in toward the root, the mouths' points and those within twice CAP_W of
    one of the feet (spine feet, where a course's end triangle would otherwise cut the corner open beside the cap) as
    they are."""
    set_back = tower_set(d)
    out: list[Point2] = []
    for p in poly:
        r = math.dist(p, shell.root)
        if (r > EPS and shell.sector(shell.bearing(p))[0] == geom.TOWER_KIND
                and all(math.dist(p, f) > 2 * CAP_W for f in feet)):
            k = set_back / r
            out.append((p[0] + (shell.root[0] - p[0]) * k, p[1] + (shell.root[1] - p[1]) * k))
        else:
            out.append(p)
    return out


def _lobe_poly(shell: geom.Shell, k: int, d: Any) -> list[Point2]:
    """Lobe k's outline (seoul_roof_lattice.lobe_bounds) off the tower edges (tower_set) and less spine_setback along
    both its spines' lines."""
    feet = [shell.spine_foot(i) for i in range(len(shell.seats))]
    poly = _off_towers(shell, d, [b.a for b in lattice.lobe_bounds(shell, k, d.EDGE_SAMPLES)], feet)
    for i, side in ((k, 1.0), ((k + 1) % len(shell.seats), -1.0)):
        e = geom.unit2((shell.spine_foot(i)[0] - shell.root[0], shell.spine_foot(i)[1] - shell.root[1]))
        poly = _clip(poly, shell.root, (side * e[0], side * e[1]), spine_setback(d))
    return poly


def _courses(lay: _Lay, k: int, count: list[int]) -> None:
    shell, d = lay.shell, lay.d
    poly = _lobe_poly(shell, k, d)
    step = lattice.rib_step(shell.params) / d.COURSE_DIV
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
    outline = _off_towers(shell, d, shell.outline(d.EDGE_SAMPLES))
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
    """The skin's plan (built once per shell and dims, seoul_memo.on_object, LAYOUT_MEMO: the build and its checks
    read the same one)."""
    return seoul_memo.on_object(shell, LAYOUT_MEMO, lambda: _layout(shell, d), (d,))


def _layout(shell: geom.Shell, d: Any) -> Layout:
    if crown_t(d) <= 0 or high_lift(d) <= d.SHINGLE_T:
        raise ValueError("seoul_roof_skin: dims' layers leave no room for the laps and the caps under skin_up()")
    crown = _crown(shell)

    def pick(course: int, cell: int) -> bool:
        return lattice.raised(course, cell, d.TILE_A, d.TILE_B, d.TILE_MOD)

    lay = _Lay(shell, d, [], pick, crown.clear, [], [], [], [], [])
    count = [0]
    for k in range(len(shell.seats)):
        _courses(lay, k, count)
    _caps(lay, crown)
    kept, cut = fin_holes.cut(fin_holes.of(shell, d.TOWER_SAMPLES), lay.out, part_corners)
    if len(cut) > 0:
        print("%s %s" % (rlay.WARN, fin_holes.warn_line("seoul_roof_skin", cut)))
    return Layout(kept, lay.cells, lay.dropped, crown.hub_r, max((g for g, _ in lay.gaps), default=0.0), lay.gaps,
                  tuple(cut))


def part_corners(p: SkinPart) -> list[Vec]:
    """A part's corners (x, y, z) as build writes it (seoul_rows.corners)."""
    yaw, pitch, roll = angles(p.x_axis, p.y_axis)
    return rows.corners([p.shape, p.centre[0], p.centre[1], p.centre[2], p.size[0], p.size[1], p.size[2], yaw, pitch,
                         roll, "", 0, "", 0])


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
Check = tuple[bool, str]


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list[Check]:
    """seoul_roof_skin_checks.checks (loaded here: it reads this module)."""
    import seoul_roof_skin_checks as skin_checks
    return skin_checks.checks(ctx, tables, shell, dims)
