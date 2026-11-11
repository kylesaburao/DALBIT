#!/usr/bin/env python3
"""The shared tower kit's form (brief 60; docs/detail-notes/60-towers/kit.md "Pieces" 2): a tower as stacked plan
blocks, each a frustum between two outlines with the same vertex count. Pure Python 3, stdlib plus
seoul_towerkit_values (part limits, COLLAR_PROUD); the placement reads the drum and the pads through ctx alone, from
seoul_towers_drum_line (the drum's outer line, clearance, offset), seoul_towers_loft (the archive pads, PAD_SLIDE),
seoul_stadium_dims (the arrival axis), seoul_stadium_wall_dims (the joint line) and seoul_towers_values (SET). Every tower module builds its Form here, and
every piece and the face query read it, so no section reads a tower two ways.

Units: plan studs; z is above the street. Outlines are counter-clockwise seen from above (+z).

Types
    Point2 = tuple[float, float]; Point3 = tuple[float, float, float]; Outline = tuple[Point2, ...] (CCW, not
        repeating its first point); Segment2 = tuple[Point2, Point2]; Rect2 = (x0, y0, x1, y1) with x0 < x1, y0 < y1.
    Shape(points: Outline, kinds: tuple[str, ...]): an outline with each edge's kind; kinds[i] is the edge from
        points[i] to points[i + 1] (wrapping), FACE_MAIN or FACE_CHAMFER (a chamfer's cut edge).
    Block(bottom: Shape, top: Shape, z0, z1): a frustum (a prism when bottom == top), z0 < z1, the same vertex count
        and the same kinds top and bottom. outline_at(z) -> Outline and shape_at(z) -> Shape: each vertex linear in z
        between bottom and top (z clamped to the block).
    Face(index, a0, b0, a1, b1, z0, z1, normal, kind): one side of a block, edge `index`: a0 -> b0 its bottom edge,
        a1 -> b1 its top edge (CCW order, so the outside is on the right walking a -> b), normal the outward plan unit
        normal (the mean of the bottom and top edges' normals), kind the edge's.
    Form(blocks: tuple[Block, ...]): blocks may be stacked (GUST's turns), side by side (SKY GATE's legs) or leave a
        gap (GUST's junction, a piece of its own).
        outlines_at(z) -> list[Outline], shapes_at(z) -> list[Shape]: one per block covering z, in block order. A
            block covers z0 <= z < z1, and the form's top block(s) also cover z == top: at a shared height (680 on
            GUST) only the block above answers; in a gap the list is empty.
        faces(block_index) -> list[Face]: that block's sides, in edge order.
        top, bottom: the highest z1 and the lowest z0.

API
    chamfered(centre, w, d, chamfer, turn_deg) -> Shape: a w (local x) by d (local y) rectangle about centre with each
        corner cut by a leg of chamfer * min(w, d), 8 points (kinds main, chamfer alternating from the edge facing
        local -y), turned turn_deg counter-clockwise about centre. chamfer 0 gives the 4-point rectangle, all main.
        0 <= chamfer < 0.5 (ValueError otherwise). chamfer = 1 / (2 + sqrt(2)) (CHAMFER_OCTAGON) makes a square a
        regular octagon (NEEDLE's crown).
    shape(points, kinds=None) -> Shape: a plain outline as a Shape, every edge FACE_MAIN unless kinds are given.
    checks(form) -> list[(passed, message)]: per block: at least 3 points, counter-clockwise (positive area) top and
        bottom, z0 < z1, the same vertex count and kinds top and bottom, every plan edge between MIN_SIZE and MAX_SIZE
        (block heights aren't parts: NEEDLE's shaft is one block 3,000 tall). Blocks need not touch.
    face_span(face, a, b) -> (s0, s1): the plan points a and b projected onto the face's bottom edge (a0 -> b0),
        measured from a0 along it, s0 <= s1 (a face rectangle's run along the face; z is not an input).
    edge_span(ea, eb, a, b) -> (s0, s1): plan points a and b projected onto the edge ea -> eb, from ea: the one
        rule turning a world cut into a span along a face at a height (Face.edge_at(z) gives the edge).
    place(ctx, form, bearing_deg, meets) -> Point2: the plan centre that puts `form` (built about the origin, already
        turned: the tower module decides its faces' orientation, place only translates) against the stadium drum on
        bearing_deg (plan degrees about ctx.root): along the bearing outward, the least distance where every meeting
        outline clears meeting_line(ctx)'s line by its clearance (strictly outside it when that is 0), by bisection
        to PLACE_TOL, unrounded (rounding could take the clearance under it), with no cap at the pad's radius. The meeting
        outlines are the form's outlines at GRADE_Z (convex): MEETS_SHAFT those, MEETS_COLLAR each offset
        COLLAR_PROUD outward, mitred (the collar's outline). ValueError for another `meets` or a form with no
        outline at GRADE_Z. Replaces seoul_towers_loft.design_centre for the three towers. Settled by the director:
        the collar meets the drum on all three (its top is the drum's top, seoul_stadium_dims.DRUM_TOP via
        ctx.studs).
    meeting_outlines(form, meets) -> list[Outline]: place's meeting outlines, about the form's own origin.
    meeting_line(ctx) -> ([Point2], clearance): the line a meeting outline clears and by how much: the drum's joint
        line (seoul_stadium_wall_dims.joint_line, the 60-gon with a facet on each pier bearing that clears the piers'
        shoes, SET already in its apothem) by JOINT_LINE_CLEAR when that module has it, else the drum's outer line
        (seoul_towers_drum_line.outer_line) by SET, with one NOTE line (STUB: b3's joint_line isn't on this base
        yet).
    bearing(ctx, tower_key, radius) -> plan degrees: answer 112's slid pad bearing at radius, as
        seoul_towers_loft.pad_slide computes it: the bearing of seoul_towers_loft.archive_pad(tower_key) from
        ctx.root, turned PAD_SLIDE studs of arc on radius away from the arrival axis (dims.ARRIVAL through ctx.root);
        the archive bearing itself for a pad on the axis (NEEDLE), whatever the radius.
    place_on_pad(ctx, tower_key, build_form, meets) -> (centre, bearing_deg): the tower placed on its slid pad, the
        slide's arc measured on the placed radius: place on the unslid pad's bearing, then bearing at that radius and
        place again, until the radius moves PLACE_TOL or less (at most PLACE_ROUNDS rounds; ValueError when it
        hasn't settled). build_form(bearing_deg) -> Form: the tower's form about the origin turned for that bearing
        (the form turns with the pad, so it is rebuilt each round). Tower modules call this.

The suite: python3 studio/context/tests/seoul_towerkit_form_test.py
"""
from __future__ import annotations

import functools
import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
from seoul_towers_values import SET  # noqa: E402

Point2 = Tuple[float, float]
Point3 = Tuple[float, float, float]
Outline = Tuple[Point2, ...]
Segment2 = Tuple[Point2, Point2]
Rect2 = Tuple[float, float, float, float]

FACE_MAIN = "main"
FACE_CHAMFER = "chamfer"
FACE_KINDS = (FACE_MAIN, FACE_CHAMFER)
CHAMFER_MAX = 0.5                          # a cut leg of half the shorter side leaves that side no main edge
CHAMFER_OCTAGON = 1 / (2 + math.sqrt(2))   # the leg share that makes a square a regular octagon
MIN_POINTS = 3
MEETS_COLLAR = "collar"                    # place: the collar's outline meets the drum
MEETS_SHAFT = "shaft"                      # place: the form's own outline meets the drum
MEETS = (MEETS_COLLAR, MEETS_SHAFT)
GRADE_Z = 0.0                              # the street: the height whose outlines meet the drum
PLACE_TOL = 1e-4                           # studs: the bisection and the pad's fixed point stop this close
PLACE_ROUNDS = 5                           # place_on_pad's most bearing rounds (it settles in two)
JOINT_LINE = "joint_line"                  # seoul_stadium_wall_dims' joint line function (b3's)
JOINT_LINE_CLEAR = 0.0                     # studs: a collar may touch the joint line, never cross it (SET is in it)
NO_JOINT_LINE = ("NOTE seoul_towerkit_form: seoul_stadium_wall_dims has no joint_line yet; placing against the drum's "
                 "outer line (STUB until b3's export lands)")


@dataclass(frozen=True)
class Shape:
    points: Outline
    kinds: Tuple[str, ...]

    def __post_init__(self) -> None:
        if len(self.points) != len(self.kinds):
            raise ValueError("seoul_towerkit_form.Shape: %d points but %d kinds" % (len(self.points), len(self.kinds)))
        for k in self.kinds:
            if k not in FACE_KINDS:
                raise ValueError("seoul_towerkit_form.Shape: unknown edge kind %r" % (k,))


@dataclass(frozen=True)
class Block:
    bottom: Shape
    top: Shape
    z0: float
    z1: float

    def outline_at(self, z: float) -> Outline:
        return self.shape_at(z).points

    def shape_at(self, z: float) -> Shape:
        t = 0.0 if self.z1 <= self.z0 else min(1.0, max(0.0, (z - self.z0) / (self.z1 - self.z0)))
        pts = tuple((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                    for a, b in zip(self.bottom.points, self.top.points))
        return Shape(pts, self.bottom.kinds)


@dataclass(frozen=True)
class Face:
    index: int
    a0: Point2
    b0: Point2
    a1: Point2
    b1: Point2
    z0: float
    z1: float
    normal: Point2
    kind: str

    def edge_at(self, z: float) -> Tuple[Point2, Point2]:
        """The face's plan edge (a, b) at height z, linear between its bottom (z0) and top (z1) edges."""
        t = (z - self.z0) / (self.z1 - self.z0)
        return ((self.a0[0] + (self.a1[0] - self.a0[0]) * t, self.a0[1] + (self.a1[1] - self.a0[1]) * t),
                (self.b0[0] + (self.b1[0] - self.b0[0]) * t, self.b0[1] + (self.b1[1] - self.b0[1]) * t))


@dataclass(frozen=True)
class Form:
    blocks: Tuple[Block, ...]

    @property
    def top(self) -> float:
        return max(b.z1 for b in self.blocks)

    @property
    def bottom(self) -> float:
        return min(b.z0 for b in self.blocks)

    def _covers(self, b: Block, z: float) -> bool:
        return b.z0 <= z < b.z1 or (z == b.z1 and b.z1 == self.top)

    def blocks_at(self, z: float) -> list[int]:
        """The indices of the blocks covering z (z0 <= z < z1; the form's top belongs to the blocks ending there)."""
        return [i for i, b in enumerate(self.blocks) if self._covers(b, z)]

    def shapes_at(self, z: float) -> list[Shape]:
        return [self.blocks[i].shape_at(z) for i in self.blocks_at(z)]

    def outlines_at(self, z: float) -> list[Outline]:
        return [s.points for s in self.shapes_at(z)]

    def faces(self, block_index: int) -> list[Face]:
        b = self.blocks[block_index]
        n = len(b.bottom.points)
        out = []
        for i in range(n):
            a0, b0 = b.bottom.points[i], b.bottom.points[(i + 1) % n]
            a1, b1 = b.top.points[i], b.top.points[(i + 1) % n]
            n0, n1 = edge_normal(a0, b0), edge_normal(a1, b1)
            normal = _unit((n0[0] + n1[0], n0[1] + n1[1]))
            out.append(Face(i, a0, b0, a1, b1, b.z0, b.z1, normal, b.bottom.kinds[i]))
        return out


# ---------------------------------------------------------------------------------------------------- geometry
def _unit(v: Point2) -> Point2:
    n = math.hypot(v[0], v[1])
    if n == 0:
        raise ValueError("seoul_towerkit_form: a zero-length direction")
    return (v[0] / n, v[1] / n)


def edge_normal(a: Point2, b: Point2) -> Point2:
    """The outward unit normal of a CCW outline's edge a -> b (its right side)."""
    return _unit((b[1] - a[1], a[0] - b[0]))


def signed_area(points: Outline) -> float:
    """Positive for a counter-clockwise outline."""
    n = len(points)
    return sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n)) / 2


def shape(points: Outline, kinds: Optional[Tuple[str, ...]] = None) -> Shape:
    pts = tuple((float(p[0]), float(p[1])) for p in points)
    return Shape(pts, tuple(kinds) if kinds is not None else tuple(FACE_MAIN for _ in pts))


def chamfered(centre: Point2, w: float, d: float, chamfer: float, turn_deg: float) -> Shape:
    if not (0 <= chamfer < CHAMFER_MAX):
        raise ValueError("seoul_towerkit_form.chamfered: chamfer %r outside 0..%r" % (chamfer, CHAMFER_MAX))
    if w <= 0 or d <= 0:
        raise ValueError("seoul_towerkit_form.chamfered: sizes must be positive, got %r x %r" % (w, d))
    a, b = w / 2, d / 2
    leg = chamfer * min(w, d)
    if leg == 0:
        local = [(-a, -b), (a, -b), (a, b), (-a, b)]
        kinds: Tuple[str, ...] = (FACE_MAIN,) * 4
    else:
        local = [(-a + leg, -b), (a - leg, -b), (a, -b + leg), (a, b - leg),
                 (a - leg, b), (-a + leg, b), (-a, b - leg), (-a, -b + leg)]
        kinds = (FACE_MAIN, FACE_CHAMFER) * 4
    c, s = math.cos(math.radians(turn_deg)), math.sin(math.radians(turn_deg))
    pts = tuple((centre[0] + x * c - y * s, centre[1] + x * s + y * c) for x, y in local)
    return Shape(pts, kinds)


# ---------------------------------------------------------------------------------------------------- checks
def _shape_checks(label: str, sh: Shape) -> list[tuple[bool, str]]:
    n = len(sh.points)
    out = [(n >= MIN_POINTS, "%s has %d points (at least %d)" % (label, n, MIN_POINTS))]
    if n < MIN_POINTS:
        return out
    out.append((signed_area(sh.points) > 0, "%s is counter-clockwise" % label))
    edges = [math.dist(sh.points[i], sh.points[(i + 1) % n]) for i in range(n)]
    out.append((all(V.MIN_SIZE <= e <= V.MAX_SIZE for e in edges),
                "%s's edges within %r..%r (%.3f..%.3f)" % (label, V.MIN_SIZE, V.MAX_SIZE, min(edges), max(edges))))
    return out


def checks(form: Form) -> list[tuple[bool, str]]:
    out: list[tuple[bool, str]] = [(len(form.blocks) > 0, "the form has blocks (%d)" % len(form.blocks))]
    for i, b in enumerate(form.blocks):
        label = "block %d" % i
        out.append((b.z0 < b.z1, "%s rises (%r < %r)" % (label, b.z0, b.z1)))
        out.append((len(b.bottom.points) == len(b.top.points) and b.bottom.kinds == b.top.kinds,
                    "%s has the same vertices and kinds top and bottom (%d, %d)"
                    % (label, len(b.bottom.points), len(b.top.points))))
        out += _shape_checks(label + " bottom", b.bottom)
        out += _shape_checks(label + " top", b.top)
    return out


def edge_span(ea: Point2, eb: Point2, a: Point2, b: Point2) -> Tuple[float, float]:
    """World points a and b projected onto the edge ea -> eb, measured from ea, as (lo, hi): the one rule by which a
    world cut becomes a span along a face (the skin and the face query both use it, at the height they work at)."""
    u = _unit((eb[0] - ea[0], eb[1] - ea[1]))
    sa = (a[0] - ea[0]) * u[0] + (a[1] - ea[1]) * u[1]
    sb = (b[0] - ea[0]) * u[0] + (b[1] - ea[1]) * u[1]
    return (min(sa, sb), max(sa, sb))


def face_span(face: Face, a: Point2, b: Point2) -> Tuple[float, float]:
    """a and b projected onto face's bottom edge, measured from a0 (module docstring)."""
    u = _unit((face.b0[0] - face.a0[0], face.b0[1] - face.a0[1]))
    sa = (a[0] - face.a0[0]) * u[0] + (a[1] - face.a0[1]) * u[1]
    sb = (b[0] - face.a0[0]) * u[0] + (b[1] - face.a0[1]) * u[1]
    return (min(sa, sb), max(sa, sb))


def meeting_outlines(form: Form, meets: str) -> list[Outline]:
    """The outlines that meet the drum (place): the form's at GRADE_Z, offset COLLAR_PROUD for MEETS_COLLAR."""
    if meets not in MEETS:
        raise ValueError("seoul_towerkit_form.place: meets %r is not one of %r" % (meets, MEETS))
    outlines = form.outlines_at(GRADE_Z)
    if not outlines:
        raise ValueError("seoul_towerkit_form.place: the form has no outline at %r to meet the drum" % (GRADE_Z,))
    if meets == MEETS_SHAFT:
        return [tuple(o) for o in outlines]
    return [tuple(DL.offset(o, V.COLLAR_PROUD)) for o in outlines]


def meeting_line(ctx: Any) -> tuple[list[Point2], float]:
    """The line a meeting outline clears and by how much (module docstring)."""
    if hasattr(WD, JOINT_LINE):
        return list(getattr(WD, JOINT_LINE)(ctx)), JOINT_LINE_CLEAR
    _note_no_joint_line()
    return list(DL.outer_line(ctx)), SET


def clears_line(poly: list[Point2], line: list[Point2], need: float) -> bool:
    """poly clears line by need; by need 0, strictly outside it (a touch is clear, a crossing isn't)."""
    if need > 0:
        return DL.clears(poly, line, need)
    return DL.clearance(poly, line) > 0


@functools.lru_cache(maxsize=1)
def _note_no_joint_line() -> None:
    """Prints NO_JOINT_LINE once a run (the cache is the once)."""
    print(NO_JOINT_LINE)


def place(ctx: Any, form: Form, bearing_deg: float, meets: str) -> Point2:
    """The plan centre putting `form` against the drum on bearing_deg (module docstring)."""
    outlines = meeting_outlines(form, meets)
    drum, need = meeting_line(ctx)
    root = (ctx.root.x, ctx.root.y)
    ex, ey = math.cos(math.radians(bearing_deg)), math.sin(math.radians(bearing_deg))

    def clear(s: float) -> bool:
        x, y = root[0] + s * ex, root[1] + s * ey
        return all(clears_line([(x + p[0], y + p[1]) for p in o], drum, need) for o in outlines)

    # far: past the line's reach plus the outlines' reach plus SET, so every outline clears there
    far = (max(math.dist(p, root) for p in drum) + max(math.hypot(p[0], p[1]) for o in outlines for p in o) + SET)
    near = 0.0
    while far - near > PLACE_TOL:
        mid = (near + far) / 2
        near, far = (near, mid) if clear(mid) else (mid, far)
    return (root[0] + far * ex, root[1] + far * ey)


def bearing(ctx: Any, tower_key: str, radius: float) -> float:
    """Answer 112's slid pad bearing at radius (module docstring)."""
    if radius <= 0:
        raise ValueError("seoul_towerkit_form.bearing: radius %r is not positive" % (radius,))
    pad = TL.archive_pad(ctx, tower_key)
    px, py = pad[0] - ctx.root.x, pad[1] - ctx.root.y
    own = DL.angle_of(ctx, pad)
    arrival = math.radians(DL.archive_dir(ctx, dims.ARRIVAL[1]))
    ax, ay = math.cos(arrival), math.sin(arrival)
    along = px * ax + py * ay
    ox, oy = px - along * ax, py - along * ay
    if math.hypot(ox, oy) <= TL.ON_AXIS:
        return own
    sign = 1.0 if -py * ox + px * oy > 0 else -1.0     # an anticlockwise turn's direction at the pad, (-py, px)
    return DL.wrap(own + sign * math.degrees(TL.PAD_SLIDE / radius))


def place_on_pad(ctx: Any, tower_key: str, build_form: Callable[[float], Form], meets: str) -> tuple[Point2, float]:
    """The tower placed on its slid pad, the slide measured on the placed radius (module docstring)."""
    root = (ctx.root.x, ctx.root.y)
    b = DL.angle_of(ctx, TL.archive_pad(ctx, tower_key))
    radius = math.dist(place(ctx, build_form(b), b, meets), root)
    for _ in range(PLACE_ROUNDS):
        b = bearing(ctx, tower_key, radius)
        centre = place(ctx, build_form(b), b, meets)
        moved, radius = abs(math.dist(centre, root) - radius), math.dist(centre, root)
        if moved <= PLACE_TOL:
            return centre, b
    raise ValueError("seoul_towerkit_form.place_on_pad: %s's radius still moved after %d rounds"
                     % (tower_key, PLACE_ROUNDS))
