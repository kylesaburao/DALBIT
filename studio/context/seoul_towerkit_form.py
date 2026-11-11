#!/usr/bin/env python3
"""The shared tower kit's form (brief 60; docs/detail-notes/60-towers/kit.md "Pieces" 2): a tower as stacked plan
blocks, each a frustum between two outlines with the same vertex count. Pure Python 3, stdlib plus
seoul_towerkit_values (part limits). Every tower module builds its Form here, and every piece and the face query
read it, so no section reads a tower two ways.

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
    place(ctx, form, bearing_deg, meets) -> Point2: NOT IMPLEMENTED (raises). Its contract: the plan centre that puts
        the form against the stadium drum on its bearing from the drum's centre (replacing seoul_towers'
        design_centre for the three towers); `meets` names what meets the drum. Settled by the director: the collar
        meets the drum (its top is the drum's top, seoul_stadium_dims.DRUM_TOP via ctx.studs).

The suite: python3 studio/context/tests/seoul_towerkit_form_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_values as V  # noqa: E402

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


def place(ctx: Any, form: Form, bearing_deg: float, meets: str) -> Point2:
    """The plan centre putting `form` against the drum on bearing_deg (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_form.place: placement against the drum is not implemented yet")
