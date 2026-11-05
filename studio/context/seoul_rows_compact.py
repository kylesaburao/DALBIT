#!/usr/bin/env python3
"""The Seoul part rows' compaction (brief 43 items 1 and 2): one section's encoded tables in, the same tables out with
fewer Parts rows and no visible change. Pure Python 3, stdlib plus seoul_rows; no ctx. The plan core runs it once per
section, after every check and client, on the tables it writes (seoul_plan_compact.py builds each section's Spec).

What it does, in order, every comparison on the values as written (Spec.normalise, the writer's rounding):
1. Protect. A protected row is never removed, never joined and never a container: a row another key points at
   (PART_REFS, plus Spec.extra_refs), a Seat (FLAG_SEAT), every row in, or under, a Spec.moving model or a Gates model
   (they move at runtime), and a row with a size that isn't positive (passed through as it is). A row whose Meta
   component is in Spec.keep_components is never removed or joined, but may still be a container.
2. Duplicates. Rows with the same shape, centre, size, angles, finish (tone included), flags and chunk model: the
   first is kept (the first protected one where any is), the others go. Pairs equal but for their flags or model are
   left and counted (near_duplicates).
3. Hidden. A row whose corners (a wedge's 6, a cyl's or ball's bounding box's 8) all lie within HIDDEN_TOL of one
   container: an unprotected box row of the section with an opaque finish (Spec.opaque), the larger of the two (by
   volume, then the earlier row). A row with a size within HIDDEN_TOL (a mitre's filler wedge) is never hidden: its
   whole thickness lies within the tolerance, so it may be filling a crack at the container's face. A row stays when
   a face of it lies on the container's surface and its finish differs (a flush brass line, a drain slot), when it
   collides and the container is decor (FLAG_DECOR), or when the two are equal but for their flags or model.
   Containment is measured on the set before anything is removed.
4. Join. Two surviving box rows with the same finish, flags, chunk model, yaw, pitch and roll, inside the same
   Spec.ranges entry (or both outside every one), that meet face to face along one of their own axes (gap and overlap
   at most JOIN_GAP) with the same size and the same position, within the rounding quantum, on the other two: one
   row spanning both, at the earlier row's position with its Meta. Repeated until nothing joins.
5. Remap. Every Parts index in PART_REFS keys is rewritten; new_index gives every old index's new one (0 for a row
   that is gone) and ranges each Spec.ranges entry's rows after.
The invariants it raises ValueError on: a joined row's box is its pieces' union and its volume their sum (within the
gaps); every removed row lies inside a surviving container or equals a surviving duplicate, through any chain; every
remapped reference names a row equal to the row it named before.

API
    Spec(normalise, digits, opaque, keep_components=frozenset(), ranges=(), extra_refs=(), moving=())
    compact(tables, spec) -> Result(tables, new_index, ranges, stats)
        tables: a new dict (the input is never changed): Parts and the PART_REFS keys rewritten, every other key the
        input's own object. new_index: a list, new_index[old] (1-based; index 0 unused). ranges: [(first, last)] per
        Spec.ranges entry (an empty range keeps last = first - 1).
    Stats(before, after, joined, hidden, duplicates, near_duplicates, protected, components, models)
        protected: {reason: rows} (PROTECT_*); components: {component: [joined, hidden, duplicates]};
        models: {Models index: [before, after]}
    reference_rows(tables, spec) -> {Parts index}: the rows PART_REFS and extra_refs point at

The suite: python3 studio/context/tests/seoul_rows_compact_test.py
"""
from __future__ import annotations

import collections
import math
import os
import sys
from typing import Any, Callable, NamedTuple, Optional

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as SR  # noqa: E402

JOIN_GAP = 0.01      # studs: the most two joined pieces' faces stand apart, or overlap (brief 43 item 1)
HIDDEN_TOL = 0.01    # studs: how far a hidden row's corner may stand past its container's face, and how near a face
                     # counts as on the container's surface
EPS = 1e-9           # float slack on every comparison against a tolerance
FACE_CORNERS = 3     # a row's corners on one container face that put a face of the row on it
GRID_CELLS = 27      # the most grid cells a container's box may cover at the level it is filed under
GRID_BASE = 4.0      # studs: the finest grid level's cell; each level after is GRID_STEP times coarser
GRID_STEP = 8.0
GRID_LEVELS = 6

PROTECT_SIZE = "size"            # a size that isn't positive
PROTECT_REFERENCED = "referenced"
PROTECT_SEAT = "seat"
PROTECT_MOVING = "moving"        # in or under a moving model (Spec.moving, a Gates model)
PROTECT_KEPT = "kept"            # its component is in Spec.keep_components (may still be a container)
PROTECT_REASONS = (PROTECT_SIZE, PROTECT_REFERENCED, PROTECT_SEAT, PROTECT_MOVING, PROTECT_KEPT)

_COLUMNS = SR.COLUMNS[SR.KEY_PARTS]
_P = {c: i for i, c in enumerate(_COLUMNS)}
SHAPE, CX, CY, CZ = _P["shape"], _P["cx"], _P["cy"], _P["cz"]
SX, SY, SZ = _P["sx"], _P["sy"], _P["sz"]
YAW, PITCH, ROLL = _P["yaw"], _P["pitch"], _P["roll"]
FINISH, META, FLAGS, MODEL = _P["finish"], _P["meta"], _P["flags"], _P["model"]
CENTRE = (CX, CY, CZ)
ANGLES = (YAW, PITCH, ROLL)
# The size column along each local axis of seoul_rows.corners: local X is sx, local Y (vertical) sz, local Z sy.
AXIS_SIZE = (SX, SZ, SY)
# A box's corners() order: index 4 * ix + 2 * iy + iz, so corner 0 to corner AXIS_CORNER[a] runs along local axis a.
AXIS_CORNER = (4, 2, 1)
GEOMETRY = (SHAPE, CX, CY, CZ, SX, SY, SZ, YAW, PITCH, ROLL, FINISH)
COMPONENT = SR.FIELDS[SR.KEY_META].index("component")
MODEL_PARENT = SR.COLUMNS[SR.KEY_MODELS].index("parent")
GATE_MODEL = SR.COLUMNS[SR.KEY_GATES].index("model")

# The keys whose rows hold Parts indices, and the columns that do (seoul_rows.COLUMNS' names).
_PART_REF_FIELDS = {
    SR.KEY_PART_NAMES: ("part",), SR.KEY_PART_TAGS: ("part",), SR.KEY_PART_ATTRS: ("part",),
    SR.KEY_LIGHTS: ("part",), SR.KEY_ATTACHMENTS: ("part",), SR.KEY_BEAMS: ("part0", "part1"),
    SR.KEY_GATES: ("carrier",), SR.KEY_EMITTERS: ("part",), SR.KEY_SIGNS: ("part",), SR.KEY_INTERIORS: ("part",),
    SR.KEY_TABLET_PLACES: ("part",), SR.KEY_TABLET_SEATS: ("seat",),
}
PART_REFS = {k: tuple(SR.COLUMNS[k].index(f) for f in fields) for k, fields in _PART_REF_FIELDS.items()}

Vec = tuple  # (x, y, z) in plan studs


class Spec(NamedTuple):
    normalise: Callable[[Any], Any]          # the writer's rounding of a value as written
    digits: int                              # its decimal places: the rounding quantum is 10 ** -digits
    opaque: Callable[[str], bool]            # a finish key -> whether a row of it can hide another
    keep_components: frozenset = frozenset()
    ranges: tuple = ()                       # (first, last) Parts row ranges no join crosses
    extra_refs: tuple = ()                   # Parts indices other keys of the section hold
    moving: tuple = ()                       # Models indices whose rows move at runtime (with their sub-models)


class Stats(NamedTuple):
    before: int
    after: int
    joined: int
    hidden: int
    duplicates: int
    near_duplicates: int
    protected: dict
    components: dict
    models: dict


class Result(NamedTuple):
    tables: dict
    new_index: list
    ranges: list
    stats: Stats


class _Row:
    """One Parts row as written: its decoded strings, its corners and its box frame."""

    __slots__ = ("index", "raw", "norm", "decoded", "shape", "finish", "flags", "model", "component", "dup_key",
                 "near_key", "corners", "volume", "lo", "hi")

    def __init__(self, index: int, raw: list, norm: list, strings: list, component: str):
        self.index = index
        self.raw = raw
        self.norm = norm
        self.shape = _string(strings, norm[SHAPE])
        self.finish = _string(strings, norm[FINISH])
        self.flags = _string(strings, norm[FLAGS])
        self.model = norm[MODEL]
        self.component = component
        self.near_key = tuple(norm[c] for c in GEOMETRY)
        self.dup_key = self.near_key + (norm[FLAGS], norm[MODEL])
        decoded = list(norm)
        decoded[SHAPE], decoded[FINISH], decoded[FLAGS] = self.shape, self.finish, self.flags
        self.decoded = decoded
        self.corners: list = []
        self.volume = norm[SX] * norm[SY] * norm[SZ]
        self.lo: Vec = ()
        self.hi: Vec = ()

    def degenerate(self) -> bool:
        return min(self.norm[SX], self.norm[SY], self.norm[SZ]) <= 0

    def thin(self) -> bool:
        """Whether a size lies within HIDDEN_TOL: containment can't tell such a row (a mitre's filler wedge) from
        one filling a crack at the container's face, so it is never hidden."""
        return min(self.norm[SX], self.norm[SY], self.norm[SZ]) <= HIDDEN_TOL + EPS

    def place(self) -> None:
        self.corners = SR.corners(self.decoded)
        self.lo = tuple(min(p[a] for p in self.corners) for a in range(3))
        self.hi = tuple(max(p[a] for p in self.corners) for a in range(3))


def _string(strings: list, i: int) -> str:
    return "" if i == SR.NO_STRING else strings[int(i) - 1]


def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _frame(row: _Row) -> tuple:
    """A box row's (centre, unit axes, half sizes) in plan space, from its own corners (seoul_rows' composition)."""
    c = row.corners
    centre = tuple(sum(p[a] for p in c) / len(c) for a in range(3))
    axes, halves = [], []
    for a in range(3):
        d = _sub(c[AXIS_CORNER[a]], c[0])
        size = row.norm[AXIS_SIZE[a]]
        axes.append((d[0] / size, d[1] / size, d[2] / size))
        halves.append(size / 2)
    return centre, tuple(axes), tuple(halves)


# ------------------------------------------------------------------------------------------------- protection
def reference_rows(tables: dict, spec: Spec) -> set:
    """The Parts indices PART_REFS keys and spec.extra_refs point at."""
    out = set(int(i) for i in spec.extra_refs)
    for key, cols in PART_REFS.items():
        for row in tables.get(key, []):
            out.update(int(row[c]) for c in cols)
    return out


def _moving_models(tables: dict, spec: Spec) -> set:
    """The Models indices that move at runtime: spec.moving and every Gates model, with their sub-models."""
    models = tables.get(SR.KEY_MODELS, [])
    roots = set(int(m) for m in spec.moving) | set(int(g[GATE_MODEL]) for g in tables.get(SR.KEY_GATES, []))
    out = set()
    for i in range(1, len(models) + 1):
        m, seen = i, set()
        while m != 0 and m not in seen:
            if m in roots:
                out.add(i)
                break
            seen.add(m)
            m = int(models[m - 1][MODEL_PARENT])
    return out


def _protect(rows: list, tables: dict, spec: Spec) -> dict:
    """{row index: its PROTECT_* reason}, the first reason that applies."""
    refs = reference_rows(tables, spec)
    moving = _moving_models(tables, spec)
    out = {}
    for r in rows:
        if r.degenerate():
            out[r.index] = PROTECT_SIZE
        elif r.index in refs:
            out[r.index] = PROTECT_REFERENCED
        elif SR.FLAG_SEAT in r.flags:
            out[r.index] = PROTECT_SEAT
        elif r.model in moving:
            out[r.index] = PROTECT_MOVING
        elif r.component in spec.keep_components:
            out[r.index] = PROTECT_KEPT
    return out


# ------------------------------------------------------------------------------------------------- duplicates
def _duplicates(rows: list, guard: dict, removed: dict) -> int:
    """Marks each duplicate as removed (DUPLICATE, its kept twin) and returns the pairs equal but for flags or model."""
    groups = collections.defaultdict(list)
    near = collections.defaultdict(collections.Counter)
    for r in rows:
        if guard.get(r.index) != PROTECT_SIZE:
            groups[r.dup_key].append(r)
            near[r.near_key][r.dup_key] += 1
    for members in groups.values():
        if len(members) < 2:
            continue
        keep = next((m for m in members if m.index in guard), members[0])
        for m in members:
            if m is not keep and m.index not in guard:
                removed[m.index] = (_DUPLICATE, keep.index)
    pairs = 0
    for counts in near.values():
        n = sum(counts.values())
        pairs += n * (n - 1) // 2 - sum(k * (k - 1) // 2 for k in counts.values())
    return pairs


_DUPLICATE = "duplicate"
_HIDDEN = "hidden"


# ------------------------------------------------------------------------------------------------- hidden
class _Grid:
    """Container boxes filed by plan cells, each at the finest level where it covers at most GRID_CELLS cells."""

    def __init__(self):
        self.cells = collections.defaultdict(list)
        self.sizes = [GRID_BASE * GRID_STEP ** k for k in range(GRID_LEVELS)]

    def add(self, row: _Row) -> None:
        for level, size in enumerate(self.sizes):
            lo = [math.floor(row.lo[a] / size) for a in range(3)]
            hi = [math.floor(row.hi[a] / size) for a in range(3)]
            count = (hi[0] - lo[0] + 1) * (hi[1] - lo[1] + 1) * (hi[2] - lo[2] + 1)
            if count <= GRID_CELLS or level == len(self.sizes) - 1:
                for x in range(lo[0], hi[0] + 1):
                    for y in range(lo[1], hi[1] + 1):
                        for z in range(lo[2], hi[2] + 1):
                            self.cells[(level, x, y, z)].append(row)
                return

    def near(self, point: Vec) -> list:
        out = []
        for level, size in enumerate(self.sizes):
            out += self.cells.get((level,) + tuple(math.floor(point[a] / size) for a in range(3)), [])
        return out


def _inside(row: _Row, frame: tuple) -> Optional[bool]:
    """None when a corner of row lies outside the frame's box (beyond HIDDEN_TOL); else whether a face of row lies
    on the box's surface (FACE_CORNERS corners on one of its faces)."""
    centre, axes, halves = frame
    on = collections.Counter()
    for p in row.corners:
        d = _sub(p, centre)
        for a in range(3):
            u = _dot(d, axes[a])
            if abs(u) > halves[a] + HIDDEN_TOL + EPS:
                return None
            if abs(u - halves[a]) <= HIDDEN_TOL + EPS:
                on[(a, 1)] += 1
            elif abs(u + halves[a]) <= HIDDEN_TOL + EPS:
                on[(a, -1)] += 1
    return any(n >= FACE_CORNERS for n in on.values())


def _hides(box: _Row, frame: tuple, row: _Row) -> bool:
    """Whether container box hides row (the module's step 3)."""
    if box is row or (box.volume, -box.index) <= (row.volume, -row.index):
        return False
    if box.near_key == row.near_key:
        return False
    if SR.FLAG_DECOR in box.flags and SR.FLAG_DECOR not in row.flags:
        return False
    if any(row.lo[a] < box.lo[a] - HIDDEN_TOL - EPS or row.hi[a] > box.hi[a] + HIDDEN_TOL + EPS for a in range(3)):
        return False
    flush = _inside(row, frame)
    if flush is None:
        return False
    return not (flush and row.finish != box.finish)


def _hidden(rows: list, guard: dict, removed: dict, opaque: Callable[[str], bool]) -> None:
    """Marks each hidden row as removed (HIDDEN, its container), every container read from the set before removal."""
    grid, frames = _Grid(), {}
    for r in rows:
        if r.index in removed or r.shape != SR.SHAPE_BOX or not opaque(r.finish):
            continue
        if guard.get(r.index, PROTECT_KEPT) != PROTECT_KEPT:
            continue
        frames[r.index] = _frame(r)
        grid.add(r)
    for r in rows:
        if r.index in removed or r.index in guard or r.thin():
            continue
        centre = tuple((r.lo[a] + r.hi[a]) / 2 for a in range(3))
        for box in sorted(grid.near(centre), key=lambda b: b.index):
            if _hides(box, frames[box.index], r):
                removed[r.index] = (_HIDDEN, box.index)
                break


# ------------------------------------------------------------------------------------------------- join
class _Piece:
    """A box being joined: the earliest row among its pieces (its Meta and position), its centre and its local sizes
    (AXIS_SIZE order), every original row it spans."""

    __slots__ = ("base", "centre", "size", "members")

    def __init__(self, row: _Row):
        self.base = row
        self.centre = [row.norm[c] for c in CENTRE]
        self.size = [row.norm[c] for c in AXIS_SIZE]
        self.members = [row.index]


class _Joiner:
    """One join group's pieces (same finish, flags, model, angles and range) and its shared frame."""

    def __init__(self, rows: list, spec: Spec):
        self.pieces = [_Piece(r) for r in rows]
        self.axes = _frame(rows[0])[1]
        self.q = 10.0 ** -spec.digits

    def u(self, piece: _Piece, a: int) -> float:
        return _dot(piece.centre, self.axes[a])

    def run(self) -> list:
        """Joins until nothing joins; returns the pieces."""
        changed = True
        while changed:
            changed = False
            for k in range(3):
                changed |= self._pass(k)
        return self.pieces

    def _pass(self, k: int) -> bool:
        j, l = [a for a in range(3) if a != k]
        by_size = collections.defaultdict(list)
        for p in self.pieces:
            by_size[(p.size[j], p.size[l])].append(p)
        gone = set()
        for same in by_size.values():
            for across in self._clusters(same, j):
                for line in self._clusters(across, l):
                    gone |= self._walk(line, k, j, l)
        if len(gone) > 0:
            self.pieces = [p for p in self.pieces if id(p) not in gone]
        return len(gone) > 0

    def _clusters(self, pieces: list, a: int) -> list:
        """The pieces split where their positions on axis a step by more than the quantum (single linkage)."""
        ordered = sorted(pieces, key=lambda p: (self.u(p, a), p.base.index))
        out, cur, last = [], [], None
        for p in ordered:
            v = self.u(p, a)
            if last is not None and v - last > self.q + EPS:
                out.append(cur)
                cur = []
            cur.append(p)
            last = v
        if len(cur) > 0:
            out.append(cur)
        return out

    def _walk(self, line: list, k: int, j: int, l: int) -> set:
        gone = set()
        if len(line) < 2:
            return gone
        line = sorted(line, key=lambda p: (self.u(p, k), p.base.index))
        cur = line[0]
        for nxt in line[1:]:
            if self._touch(cur, nxt, k, j, l):
                cur = self._merge(cur, nxt, k)
                gone.add(id(nxt))
            else:
                cur = nxt
        return gone

    def _touch(self, a: _Piece, b: _Piece, k: int, j: int, l: int) -> bool:
        gap = (self.u(b, k) - b.size[k] / 2) - (self.u(a, k) + a.size[k] / 2)
        if abs(gap) > JOIN_GAP + EPS:
            return False
        return all(abs(self.u(a, x) - self.u(b, x)) <= self.q + EPS for x in (j, l))

    def _merge(self, a: _Piece, b: _Piece, k: int) -> _Piece:
        """a and b as one piece, kept in a's slot: the earlier base's centre moved along axis k to the union's (a
        joined piece's values stay unrounded while it joins; _join rounds them once, as written)."""
        lo = min(self.u(a, k) - a.size[k] / 2, self.u(b, k) - b.size[k] / 2)
        hi = max(self.u(a, k) + a.size[k] / 2, self.u(b, k) + b.size[k] / 2)
        first = a if a.base.index < b.base.index else b
        shift = (lo + hi) / 2 - self.u(first, k)
        axis = self.axes[k]
        a.centre = [first.centre[c] + axis[c] * shift for c in range(3)]
        a.size[k] = hi - lo
        a.base = first.base
        a.members = sorted(a.members + b.members)
        return a


def _join_groups(rows: list, guard: dict, removed: dict, spec: Spec) -> dict:
    """{group key: [rows]} of the rows that may join (the module's step 4)."""
    starts = sorted((int(f), int(l), n) for n, (f, l) in enumerate(spec.ranges))
    groups = collections.defaultdict(list)
    for r in rows:
        if r.index in removed or r.index in guard or r.shape != SR.SHAPE_BOX:
            continue
        span = next((n for f, l, n in starts if f <= r.index <= l), -1)
        key = (r.norm[FINISH], r.norm[FLAGS], r.model) + tuple(r.norm[c] for c in ANGLES) + (span,)
        groups[key].append(r)
    return groups


def _join(rows: list, guard: dict, removed: dict, spec: Spec) -> tuple:
    """({base index: joined row}, {absorbed index: base index}), each joined row checked against its pieces."""
    joined, absorbed = {}, {}
    for members in _join_groups(rows, guard, removed, spec).values():
        if len(members) < 2:
            continue
        joiner = _Joiner(members, spec)
        for piece in joiner.run():
            if len(piece.members) < 2:
                continue
            piece.centre = [spec.normalise(v) for v in piece.centre]
            piece.size = [spec.normalise(v) for v in piece.size]
            _check_join(joiner, piece, rows)
            row = list(piece.base.raw)
            for c, v in zip(CENTRE, piece.centre):
                row[c] = v
            for c, v in zip(AXIS_SIZE, piece.size):
                row[c] = v
            joined[piece.base.index] = row
            for m in piece.members:
                if m != piece.base.index:
                    absorbed[m] = piece.base.index
    return joined, absorbed


def _check_join(joiner: _Joiner, piece: _Piece, rows: list) -> None:
    """Raises unless the joined box is its pieces' union and its volume their sum, within the gaps and rounding."""
    q = joiner.q
    tol = 3 * q
    for a in range(3):
        u = joiner.u(piece, a)
        lo = min(_dot([rows[m - 1].norm[c] for c in CENTRE], joiner.axes[a]) - rows[m - 1].norm[AXIS_SIZE[a]] / 2
                 for m in piece.members)
        hi = max(_dot([rows[m - 1].norm[c] for c in CENTRE], joiner.axes[a]) + rows[m - 1].norm[AXIS_SIZE[a]] / 2
                 for m in piece.members)
        if abs(u - piece.size[a] / 2 - lo) > tol or abs(u + piece.size[a] / 2 - hi) > tol:
            raise ValueError("seoul_rows_compact: joined row %d isn't its pieces' union on axis %d" %
                             (piece.base.index, a))
    s = piece.size
    volume = s[0] * s[1] * s[2]
    total = sum(rows[m - 1].volume for m in piece.members)
    slack = (JOIN_GAP * (len(piece.members) - 1) + tol) * (s[0] * s[1] + s[1] * s[2] + s[0] * s[2])
    if abs(volume - total) > slack:
        raise ValueError("seoul_rows_compact: joined row %d holds volume %.4f for its pieces' %.4f" %
                         (piece.base.index, volume, total))


# ------------------------------------------------------------------------------------------------- remap
def _check_removed(rows: list, removed: dict) -> None:
    """Raises unless every removed row equals or lies inside the row it names, down a chain that ends at a row kept."""
    for index in removed:
        at, steps = index, 0
        while at in removed:
            why, target = removed[at]
            row, other = rows[at - 1], rows[target - 1]
            if why == _DUPLICATE and row.dup_key != other.dup_key:
                raise ValueError("seoul_rows_compact: row %d isn't a duplicate of row %d" % (at, target))
            if why == _HIDDEN and _inside(row, _frame(other)) is None:
                raise ValueError("seoul_rows_compact: row %d isn't inside row %d" % (at, target))
            at, steps = target, steps + 1
            if steps > len(rows):
                raise ValueError("seoul_rows_compact: row %d's removal chain loops" % index)


def _remap_refs(tables: dict, spec: Spec, new_rows: list, new_index: list) -> dict:
    """The PART_REFS keys with every Parts index rewritten, each checked to name the row it named before."""
    old = tables[SR.KEY_PARTS]

    def moved(i: int) -> int:
        n = new_index[int(i)]
        if n == 0 or new_rows[n - 1] != old[int(i) - 1]:
            raise ValueError("seoul_rows_compact: Parts row %d, which another key names, didn't survive as it was" % i)
        return n

    out = {}
    for key, cols in PART_REFS.items():
        if key in tables:
            rewritten = []
            for row in tables[key]:
                row = list(row)
                for c in cols:
                    row[c] = moved(row[c])
                rewritten.append(row)
            out[key] = rewritten
    for i in spec.extra_refs:
        moved(i)
    return out


def _ranges_after(spec: Spec, new_index: list) -> list:
    kept = [0] * len(new_index)
    for i in range(1, len(new_index)):
        kept[i] = kept[i - 1] + (1 if new_index[i] > 0 else 0)
    out = []
    for f, l in spec.ranges:
        f, l = int(f), int(l)
        out.append((kept[min(f - 1, len(kept) - 1)] + 1, kept[min(l, len(kept) - 1)]))
    return out


# ------------------------------------------------------------------------------------------------- the pass
def _rows(tables: dict, spec: Spec) -> list:
    strings = tables.get(SR.KEY_STRINGS, [])
    meta = tables.get(SR.KEY_META, [])
    rows = []
    for i, raw in enumerate(tables[SR.KEY_PARTS], 1):
        norm = spec.normalise(raw)
        m = int(norm[META])
        component = _string(strings, meta[m - 1][COMPONENT]) if m > 0 else ""
        rows.append(_Row(i, raw, norm, strings, component))
    return rows


def _stats(rows: list, guard: dict, removed: dict, absorbed: dict, near: int, new_rows: list) -> Stats:
    components = collections.defaultdict(lambda: [0, 0, 0])
    for i in absorbed:
        components[rows[i - 1].component][0] += 1
    for i, (why, _) in removed.items():
        components[rows[i - 1].component][1 if why == _HIDDEN else 2] += 1
    models = collections.defaultdict(lambda: [0, 0])
    for r in rows:
        models[r.model][0] += 1
    for row in new_rows:
        models[row[MODEL]][1] += 1
    hidden = sum(1 for why, _ in removed.values() if why == _HIDDEN)
    return Stats(len(rows), len(new_rows), len(absorbed), hidden, len(removed) - hidden, near,
                 dict(collections.Counter(guard.values())), dict(components), dict(models))


def compact(tables: dict, spec: Spec) -> Result:
    """One section's tables compacted (the module's docstring)."""
    rows = _rows(tables, spec)
    guard = _protect(rows, tables, spec)
    for r in rows:
        if guard.get(r.index) != PROTECT_SIZE:
            r.place()
    removed: dict = {}
    near = _duplicates(rows, guard, removed)
    _hidden(rows, guard, removed, spec.opaque)
    joined, absorbed = _join(rows, guard, removed, spec)
    _check_removed(rows, removed)
    new_rows, new_index = [], [0] * (len(rows) + 1)
    for r in rows:
        if r.index in removed or r.index in absorbed:
            continue
        new_rows.append(joined.get(r.index, r.raw))
        new_index[r.index] = len(new_rows)
    out = dict(tables)
    out[SR.KEY_PARTS] = new_rows
    out.update(_remap_refs(tables, spec, new_rows, new_index))
    stats = _stats(rows, guard, removed, absorbed, near, new_rows)
    return Result(out, new_index, _ranges_after(spec, new_index), stats)
