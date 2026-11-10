"""The joints gate's corner measure, mirrored, and the mitre that closes a turn under it (brief 50 items 9 and
23; b1's section `Roof`): pure geometry, values passed in, no rows and no ctx. The lattice's mitres
(seoul_roof_ribs_wedge), the mouths' light-line bends (seoul_roof_edges) and the deck's board turns
(seoul_roof_deck_joints) read it.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it mirrors (Kit.Joint.audit's "corner", studio/build/Kit.luau)
- Two members meeting at an angle, M's end E and N's nearer end EN at the crossing P of their centre lines (the middle
  of their closest points). Across M toward N's body runs iM, across N toward M's runs iN; each member's half reach
  along that direction is its box's support (hwM, hwN), so where the box is turned about its run against the pair's
  normal the reach lies off its faces. The outer corner O is where the outer faces meet, the inner corner I where the
  inner faces meet.
- The gap is open where an end stops short of I's line across it (probed half way along the shortfall on the end's
  centre line), or where O or I lies more than JOINT_TOL from both members; a probe point inside another part is met.
  Its plane reading is the poke: how far either end's corners stand past the other's outer face.
- A turn whose reach square to the run in the pair's plane, times its sine, is within JOINT_TOL (1 + cos) is no corner
  (snaps): the gate reads the two as one straight run, end to end.
- So a turn whose pieces are boxes keeping their own ups (S's roll) has O and I off both members wherever the turn is
  not about either piece's own axes, and I's line moves along the run by the two reaches' difference over the turn's
  sine: the draw-backs and the mitre wedges below are set by these same points.

What it shapes
- A turn's draw-backs (backs): each end stands back from the crossing so its end plane passes through I, the gate's
  inner corner: (hwN - cos hwM) / sin for M, (hwM - cos hwN) / sin for N. Their sum is the symmetric mitre's, and each
  end's furthest corner then lies on the other's end plane, so the two touch and never overlap. On a turn barely past
  the gate's straight-on snap the line moves far (the reaches' difference over a small sine): where either draw-back
  would cut either piece back past BACK_SHARE of its length, both stand back the symmetric mitre's (their mean)
  rather than run one piece on through the next.
- A turn's caps (caps): an end standing through I whose reach across the turn is the larger pokes past the other's
  outer face by twice the reaches' difference. It draws back by its poke over the turn's sine, so its corners stand on
  that face, and a cap of its own section (seoul_roof_ribs_wedge) fills the length drawn back: not a member to the gate
  (short of JOINT_ASPECT times its section), it holds the end's shortfall probe, and the rib reads unchanged.
- A turn's mitre wedge (wedge): one, on the end that stands further back, filling the notch between its end plane and
  the other's in the gate's own frame: its right angle on its end plane at the outer side, one leg across the end to
  I (2 hwM), the other along its outer line to the other's end plane (seoul_rows' wedge: local +Y leg, local -Z leg,
  local +X its thickness, along the pair's normal), its slope on that end plane. So I is its corner and O lies on its
  outer leg, it touches both ends and overlaps neither, and the turn reads as one mitred rib. Its thickness (thick)
  and its legs' reach across (stopping at the rib's top and underside) keep it inside the rib's depth, clear of the
  deck on it and a node's plate under it.
- A turn's pad (pad): O or I left off both pieces and the wedge (past the wedge's reach over the rib's top or under
  its underside, or, where the draw-backs differ in sign, beside the piece that runs past the crossing) gets a small
  wedge standing on the nearer piece's face under it: its underside on the face, its full face's top edge through
  the point, pad_size across, so on the top it stands in the deck's seam over the rib. Under the rib at a node, where
  the pad would meet the plate, the resolve pass leaves it out: the plate, COPLANAR_SET under the rib, holds the point.
  It stands on the nearest of the pieces and the turn's caps, along the first of its face's PAD_WAYS that meets none
  of the turn's parts (the caller's clear test), at most PAD_REACH of the piece's thinner side tall. No wedge longer
  than either piece is laid (a turn at a sliver of a piece is no mitre).

API
    Box(c, axes, size): a block as the gate reads it (axes unit, size along each), its first axis its run (a bar's
        longest; a piece shorter than its section is measured on its run all the same). box(c, ex, ey, sx, sy, sz) -> Box
        from a part's centre, local +X and +Y and its sizes along X, Z and Y (seoul_rows' order); from_corners(pts, sx,
        sy, sz) -> Box from its corners. Callers lay closers on the boxes as written (their numbers rounded, read back
        through from_corners): the gate measures the rounded numbers, and a slight turn's corner points move by the
        rounding over its sine. read(row, corners, digits) -> Box: a box row as the plan holds it (rounded).
    corner(M, N, tol, section) -> Optional[Corner]: the gate's corner between M and N, measured from whichever end of M
        lies at the crossing; None when they run straight on (the gate's snap), have no crossing at an end of M, or
        differ in depth there by more than section (one dies into the other). Corner.gap(solids) -> the open gap with
        solids (Boxes, or (Box, True) for a wedge) filling probe points; Corner.points: every probe point.
    snaps(M, N, tol) -> bool: whether the gate reads M and N as one straight run. straight(t1, axes1, t2, axes2, w, h,
        tol) -> bool: the same from two pieces' runs and axes.
    pokes(g) -> (poke M, poke N, sine): the gate's poke of each end at corner g, and the turn's sine.
    caps(M, N, tol, section) -> (cut M, cut N): how far each end draws back so neither pokes past tol (0 where it
        doesn't).
    backs(t1, axes1, len1, t2, axes2, len2, w, h) -> (back1, back2): how far piece 1's end (running along t1 into the
        turn) and piece 2's (running from it along t2) stand back from the crossing; axes each piece's (b, up) for its w
        and h, len each piece's length. reach_backs(t1, axes1, t2, axes2, w, h) -> Optional[(back1, back2)]: the same
        through I, before BACK_SHARE (None for no turn).
    wedge(g, thick) -> Optional[(c, ex, ey, size)]: the mitre wedge on M's end at corner g, size along (X, Z, Y) as a
        part's; None when its run to N's end plane is under tol. thick(g) -> float: the thickest it may be (inside M's
        top and underside). back(g) -> float: how far M's end stands back from the crossing.
    pad(b, p, size, tol, way) -> Optional[(c, ex, ey, size)]: the pad holding p off box b's nearest face, size along
        one of the face's axes (way) and across it; None when p lies within tol of b.
    closers(M, N, tol, section, pad_size, written, held, clear, pad_reach) -> [(c, ex, ey, size)]: the mitre wedge
        and pads closing a turn, the wedge shaped on M and N at their full ends, the pads laid where the gate finds O
        and I on the pieces as written with the caps (held) as solids; clear(pad, laid) -> whether a pad meets none of
        the turn's parts; pad_reach the share of a piece's thinner side a pad may stand off it (PAD_REACH).
    dist_to(b, p, wedge) -> float: Kit.Joint's distance from a point to a box or wedge (0 inside).
"""
from __future__ import annotations

import math
from typing import Any, Callable, NamedTuple, Optional, Sequence, Union

Vec = tuple[float, float, float]

BACK_SHARE = 0.5   # a construction parameter: a turn whose draw-back cuts a piece back past this share of its length
                   # keeps them even (below), since past half the piece the turn would take more of it than it leaves


def _add(a: Vec, b: Vec) -> Vec:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a: Vec, k: float) -> Vec:
    return (a[0] * k, a[1] * k, a[2] * k)


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _len(a: Vec) -> float:
    return math.sqrt(_dot(a, a))


def _unit(a: Vec) -> Vec:
    return _mul(a, 1.0 / _len(a))


def _across(a: Vec, u: Vec) -> Vec:
    """Kit's across: a's part square to u, unit."""
    return _unit(_sub(a, _mul(u, _dot(a, u))))


class Box(NamedTuple):
    c: Vec
    axes: tuple[Vec, Vec, Vec]
    size: tuple[float, float, float]


def box(c: Vec, ex: Vec, ey: Vec, sx: float, sy: float, sz: float) -> Box:
    """A part as the gate reads it: local X ex (sx), Y ey (sz), Z = X x Y (sy)."""
    return Box(c, (ex, ey, _cross(ex, ey)), (sx, sz, sy))


def from_corners(pts: Sequence[Vec], sx: float, sy: float, sz: float) -> Box:
    """A box from its eight corners in seoul_rows.corners' order (local X, Y, Z each -1 then 1, Z fastest), its sizes
    along X, Z and Y (seoul_rows' order)."""
    c = _mul(_add(pts[0], pts[7]), 0.5)
    return box(c, _unit(_sub(pts[4], pts[0])), _unit(_sub(pts[2], pts[0])), sx, sy, sz)


ROW_NUMBERS = 10   # a Parts row's shape then its nine numbers (centre, sizes, angles: seoul_rows FIELDS)
SIZE_X, SIZE_Y, SIZE_Z = 4, 5, 6   # a Parts row's sizes along local X, Z and Y (seoul_rows FIELDS sx, sy, sz)


def read(row: Sequence[Any], corners: Callable[[Sequence[Any]], Sequence[Vec]], digits: int) -> Box:
    """A box row as the plan holds it (its numbers rounded to digits) and the gate reads it; corners: seoul_rows.corners."""
    written = list(row[:1]) + [round(v, digits) for v in row[1:ROW_NUMBERS]] + list(row[ROW_NUMBERS:])
    return from_corners(corners(written), written[SIZE_X], written[SIZE_Y], written[SIZE_Z])


def half_along(b: Box, d: Vec) -> float:
    return sum(abs(_dot(d, a)) * s / 2 for a, s in zip(b.axes, b.size))


def dist_to(b: Box, p: Vec, wedge: bool = False) -> float:
    """Kit.Joint's distTo: from p to the box (0 inside); a wedge its box under the slope from top back to bottom front."""
    q = _sub(p, b.c)
    loc = [_dot(q, a) for a in b.axes]
    d = math.sqrt(sum(max(0.0, abs(v) - s / 2) ** 2 for v, s in zip(loc, b.size)))
    if wedge:
        y, z = b.size[1], b.size[2]
        d = max(d, (loc[1] * z - loc[2] * y) / math.sqrt(y * y + z * z))
    return d


def _bar(b: Box) -> tuple[Vec, float]:
    """The piece's run (its first axis: a bar's longest, the gate's run) and half length."""
    return b.axes[0], b.size[0] / 2


Solid = Union[Box, tuple[Box, bool]]


class Corner(NamedTuple):
    M: Box
    N: Box
    tol: float
    P: Vec
    O: Vec
    I: Vec
    ends: tuple[tuple[Vec, Vec, float], tuple[Vec, Vec, float]]   # (end point, its outward run, how far it shorts I)
    u: Vec                  # M's run into the turn
    i_m: Vec                # across M toward N's body
    hw_m: float             # M's half reach along i_m
    n: Vec                  # the pair's normal

    @property
    def points(self) -> list[Vec]:
        out = [self.O, self.I]
        for e, u, short in self.ends:
            if short > self.tol:
                out.append(_add(e, _mul(u, short / 2)))
        return out

    def gap(self, solids: Sequence[Solid] = ()) -> float:
        """The gate's open gap: each end's shortfall and O's and I's distance, less what solids fill."""
        def filled(p: Vec) -> bool:
            for s in solids:
                b, w = (s, False) if isinstance(s, Box) else s
                if dist_to(b, p, w) <= self.tol:
                    return True
            return False
        g = 0.0
        for e, u, short in self.ends:
            if short > self.tol and not filled(_add(e, _mul(u, short / 2))):
                g = max(g, short)
        for X in (self.O, self.I):
            d = min(dist_to(self.M, X), dist_to(self.N, X))
            if d > self.tol and not filled(X):
                g = max(g, d)
        return g


def pokes(g: Corner) -> tuple[float, float, float]:
    """The gate's poke at corner g (its plane reading): how far M's end corners stand past N's outer face, and N's
    past M's (each the larger of an end's two corners across the turn), and the turn's sine, the rate at which an end's
    poke falls as it draws back."""
    e_m, _, _ = g.ends[0]
    e_n, u_n, _ = g.ends[1]
    i_n = _across(_mul(g.u, -1.0), u_n)
    hw_n = half_along(g.N, i_n)
    p_m = max(-_dot(_sub(_add(e_m, _mul(g.i_m, sg * g.hw_m)), g.P), i_n) - hw_n for sg in (-1.0, 1.0))
    p_n = max(-_dot(_sub(_add(e_n, _mul(i_n, sg * hw_n)), g.P), g.i_m) - g.hw_m for sg in (-1.0, 1.0))
    return p_m, p_n, -_dot(g.u, i_n)


def caps(M: Box, N: Box, tol: float, section: float) -> tuple[float, float]:
    """How far M's end and N's end at their turn draw back so that neither pokes past the other's outer face under the
    gate (pokes): 0 where an end pokes no more than tol, else its whole poke over the turn's sine. A cap of the piece's
    own section fills the length drawn back, so the rib reads unchanged and the cap holds the end's shortfall probe."""
    g = corner(M, N, tol, section)
    if g is None:
        return 0.0, 0.0
    p_m, p_n, sine = pokes(g)
    if sine <= 0.0:
        return 0.0, 0.0
    return tuple(0.0 if p <= tol else p / sine for p in (p_m, p_n))   # type: ignore[return-value]


def _closest(M: Box, a: Vec, N: Box, b: Vec) -> tuple[float, float, Vec, Vec]:
    w0 = _sub(M.c, N.c)
    B, Dm, En = _dot(a, b), _dot(a, w0), _dot(b, w0)
    den = 1 - B * B
    t, r = (B * En - Dm) / den, (En - B * Dm) / den
    return t, r, _add(M.c, _mul(a, t)), _add(N.c, _mul(b, r))


def snaps(M: Box, N: Box, tol: float) -> bool:
    """Whether the gate reads M and N as one straight run (its snap): neither box's reach square to its run in the
    pair's plane turns past tol over the turn. It reads the boxes' axes and sections alone, never where their ends lie."""
    a, b = _bar(M)[0], _bar(N)[0]
    x = _cross(a, b)
    sn, c = _len(x), abs(_dot(a, b))
    if sn == 0.0:
        return True
    n = _mul(x, 1.0 / sn)
    return max(half_along(M, _cross(n, a)), half_along(N, _cross(n, b))) * sn <= tol * (1 + c)


def corner(M: Box, N: Box, tol: float, section: float) -> Optional[Corner]:
    """The gate's corner from M's end at the crossing (module docstring)."""
    a, hl_m = _bar(M)
    b, hl_n = _bar(N)
    x = _cross(a, b)
    sn, c = _len(x), abs(_dot(a, b))
    if sn == 0.0 or snaps(M, N, tol):
        return None
    n = _mul(x, 1.0 / sn)
    dm, dn = 2 * half_along(M, n), 2 * half_along(N, n)
    if abs(dm - dn) > section * max(dm, dn):
        return None
    t, r, pm, pn = _closest(M, a, N, b)
    s = 1.0 if t > 0 else -1.0
    u = _mul(a, s)
    E = _add(M.c, _mul(u, hl_m))
    P = _mul(_add(pm, pn), 0.5)
    d_m = hl_m - s * t
    u_n = _mul(b, 1.0 if r >= 0 else -1.0)
    E_n = _add(N.c, _mul(u_n, hl_n))
    d_n = hl_n - abs(r)
    i_m, i_n = _across(_mul(u_n, -1.0), u), _across(_mul(u, -1.0), u_n)
    hw_m, hw_n = half_along(M, i_m), half_along(N, i_n)
    k, m = _dot(u, i_n), _dot(i_m, i_n)
    O = _add(P, _add(_mul(u, (m * hw_m - hw_n) / k), _mul(i_m, -hw_m)))
    I = _add(P, _add(_mul(u, (hw_n - m * hw_m) / k), _mul(i_m, hw_m)))
    ends = tuple((e, uu, _dot(_sub(I, P), uu) - dd) for e, uu, dd in ((E, u, d_m), (E_n, u_n, d_n)))
    return Corner(M, N, tol, P, O, I, ends, u, i_m, hw_m, n)   # type: ignore[arg-type]


def reach_backs(t1: Vec, axes1: tuple[Vec, Vec], t2: Vec, axes2: tuple[Vec, Vec], w: float, h: float
         ) -> Optional[tuple[float, float]]:
    x = _cross(t1, t2)
    sn, c = _len(x), _dot(t1, t2)
    if sn == 0.0:
        return None
    hw1 = _reach(axes1, _across(t2, t1), w, h)
    hw2 = _reach(axes2, _across(_mul(t1, -1.0), t2), w, h)
    return (hw2 - c * hw1) / sn, (hw1 - c * hw2) / sn


def straight(t1: Vec, axes1: tuple[Vec, Vec], t2: Vec, axes2: tuple[Vec, Vec], w: float, h: float, tol: float) -> bool:
    """Whether the gate reads two pieces running along t1 then t2 (axes and w, h as backs') as straight on (its snap):
    neither section's reach square to its run in the pair's plane turns past tol over the turn."""
    x = _cross(t1, t2)
    sn, c = _len(x), abs(_dot(t1, t2))
    if sn == 0.0:
        return True
    n = _mul(x, 1.0 / sn)
    return max(_reach(axes1, _cross(n, t1), w, h), _reach(axes2, _cross(n, t2), w, h)) * sn <= tol * (1 + c)


def backs(t1: Vec, axes1: tuple[Vec, Vec], len1: float, t2: Vec, axes2: tuple[Vec, Vec], len2: float, w: float, h: float
          ) -> tuple[float, float]:
    """Each end's draw-back from the crossing (module docstring)."""
    got = reach_backs(t1, axes1, t2, axes2, w, h)
    if got is None:
        return 0.0, 0.0
    b1, b2 = got
    if max(b1 / len1, b2 / len2) > BACK_SHARE:
        return (b1 + b2) / 2, (b1 + b2) / 2
    return b1, b2


def _reach(axes: tuple[Vec, Vec], d: Vec, w: float, h: float) -> float:
    """A section's half reach along d: w across axes[0], h along axes[1]."""
    return abs(_dot(d, axes[0])) * w / 2 + abs(_dot(d, axes[1])) * h / 2


def _slabs(b: Box) -> list[tuple[Vec, float]]:
    """A piece's section as two slabs: each cross axis and its half size."""
    return [(a, s / 2) for a, s in zip(b.axes[1:], b.size[1:])]


def thick(g: Corner) -> float:
    """M's mitre wedge's thickness at corner g: the most that keeps its full reach across (hwM either side of the centre
    line) inside the slab of M's section standing nearest square to the pair's normal (its top and underside on a turn
    in plan), and at least half M's chord along the normal, so a turn about neither axis still takes a wedge."""
    a, half = max(_slabs(g.M), key=lambda x: abs(_dot(g.n, x[0])))
    chord = min(h / abs(_dot(g.n, ax)) for ax, h in _slabs(g.M) if _dot(g.n, ax) != 0.0)
    return max(2 * (half - g.hw_m * abs(_dot(g.i_m, a))) / abs(_dot(g.n, a)), chord)


def back(g: Corner) -> float:
    """How far M's end stands back from the crossing."""
    return _dot(_sub(g.P, g.ends[0][0]), g.u)


def _within(g: Corner, thickness: float) -> float:
    """How far the wedge may reach across M along i_m either side and keep its edges (thickness along the pair's
    normal) inside M's section."""
    lims = [(h - thickness / 2 * abs(_dot(g.n, a))) / abs(_dot(g.i_m, a)) for a, h in _slabs(g.M) if _dot(g.i_m, a) != 0.0]
    return min(lims, default=math.inf)


def wedge(g: Corner, thickness: float) -> Optional[tuple[Vec, Vec, Vec, Vec]]:
    """The turn's mitre wedge on M's end at corner g (module docstring): (centre, local +X, local +Y, size along X, Z,
    Y); None when its run to N's end plane is JOINT_TOL or less."""
    lim = _within(g, thickness)
    lo, hi = max(-g.hw_m, -lim), min(g.hw_m, lim)       # across M along i_m, from the outer side toward I
    if hi - lo <= g.tol:
        return None
    corner_a = _add(g.I, _mul(g.i_m, lo - g.hw_m))     # the right angle, on M's end plane
    e_n, u_n, _ = g.ends[1]
    fill = _dot(_sub(e_n, corner_a), u_n) / _dot(g.u, u_n)   # along M's outer line to N's end plane
    if fill <= g.tol:
        return None
    c = _add(corner_a, _add(_mul(g.i_m, (hi - lo) / 2), _mul(g.u, fill / 2)))
    return c, _cross(g.i_m, _mul(g.u, -1.0)), g.i_m, (thickness, fill, hi - lo)


PAD_REACH = 0.5   # a pad stands at most this share of its piece's thinner side off its face (past it the point is no
                  # corner of the turn's to hold)
PAD_WAYS = 4   # a pad's ways on its face: along either of the face's two axes, either way


def pad(b: Box, p: Vec, size: float, tol: float, way: int = 0) -> Optional[tuple[Vec, Vec, Vec, Vec]]:
    """A pad holding point p off b's face (module docstring): (centre, local +X, local +Y, size along X, Z, Y); None
    when p lies within tol of b. way (below PAD_WAYS): which of the face's axes the pad's full face runs along from p
    (b's run first, else its next axis), and which way."""
    if dist_to(b, p) <= tol:
        return None
    q = _sub(p, b.c)
    out = [abs(_dot(q, a)) - s / 2 for a, s in zip(b.axes, b.size)]
    k = max(range(3), key=lambda i: out[i])
    up = _mul(b.axes[k], 1.0 if _dot(q, b.axes[k]) > 0 else -1.0)
    along = [b.axes[i] for i in range(3) if i != k]
    run = _mul(along[way // 2], 1.0 if way % 2 == 0 else -1.0)
    c = _add(p, _add(_mul(up, -out[k] / 2), _mul(run, size / 2)))   # p on the top edge of its full face
    return c, _cross(run, up), up, (size, size, out[k])


Shape = tuple[Vec, Vec, Vec, Vec]


def _fills(s: Solid, p: Vec, tol: float) -> bool:
    b, w = (s, False) if isinstance(s, Box) else s
    return dist_to(b, p, w) <= tol


def closers(M: Box, N: Box, tol: float, section: float, pad_size: float,
            written: Optional[tuple[Box, Box]] = None, held: Sequence[Box] = (),
            clear: Optional[Callable[[Shape, Sequence[Shape]], bool]] = None,
            pad_reach: float = PAD_REACH) -> list[Shape]:
    """The wedges closing the turn between bars M and N under the gate's corner measure: the mitre wedge (wedge) between
    the two end planes, and the pads (pad) for O or I where the gate finds them off both pieces and the wedge; none
    when the gate reads no corner there. written: M and N as the plan holds them (rounded), where the gate's points
    are found (the end planes are the same to the rounding). pad_reach: the share of a piece's thinner side a pad may
    stand off its face (PAD_REACH unless the caller's thin pieces take more)."""
    got = [g for g in (corner(M, N, tol, section), corner(N, M, tol, section)) if g is not None]
    if len(got) == 0:
        return []
    thickness = min(thick(g) for g in got)
    if thickness <= tol:
        return []
    w = wedge(max(got, key=back), thickness)
    if w is not None and w[3][1] > min(M.size[0], N.size[0]):
        w = None   # a wedge longer than either piece is no mitre: the turn is at a sliver of a piece
    out = [] if w is None else [w]
    solids: list[Solid] = list(held) + [(box(c, ex, ey, *size), True) for c, ex, ey, size in out]
    Mw, Nw = written if written is not None else (M, N)
    seen = [g for g in (corner(Mw, Nw, tol, section), corner(Nw, Mw, tol, section)) if g is not None]
    for g in seen:
        for point in (g.O, g.I):
            if g.gap(solids) <= tol:
                break
            if min(dist_to(Mw, point), dist_to(Nw, point)) <= tol or any(_fills(s, point, tol) for s in solids):
                continue
            near = min([Mw, Nw, *held], key=lambda b: dist_to(b, point))
            ways = [x for x in (pad(near, point, pad_size, tol, way) for way in range(PAD_WAYS)) if x is not None]
            fit = [x for x in ways if x[3][2] <= min(Mw.size[1:]) * pad_reach and (clear is None or clear(x, out))]
            got_pad = fit[0] if len(fit) > 0 else None
            if got_pad is not None:
                out.append(got_pad)
                c, ex, ey, size = got_pad
                solids.append((box(c, ex, ey, *size), True))
    return out

