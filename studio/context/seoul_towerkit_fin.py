#!/usr/bin/env python3
"""The shared tower kit's buttress fin (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 12): a stone
buttress on a face's middle, tapering in projection (NEEDLE). Writes through a seoul_towerkit_sink.Sink (piece
PIECE_FIN), finish FIN on every face (it stands on its foot: no underside shows), structural. Pure Python 3, stdlib plus the kit modules.

Units: plan studs; z is above the street.

The fin's one source is its section at a height (`FinOut.footprint`): a plan rectangle `thick` wide, centred on the
face's line at that height and square to it, from the face's line out `proj` along the face's outward plan normal,
proj linear from proj0 at z0 to proj1 at z1. The parts are built from the same footprints, so the face query, the roof
stones' wraps and the build can't disagree. The face may lean (NEEDLE's shaft tapers): the face's line at z is its
bottom and top edges interpolated, so the fin's back lies on the face plane at every height.

Parts: the fin's section square to the face (its back line on the face plane, its outer line, horizontal ends) is a
trapezoid (a triangle when proj1 is 0), cut in the fewest equal stacked pieces that keep every part side within
MAX_SIZE; each piece is two triangles (seoul_towerkit_sink.triangle, two wedges each; one when its top is a point)
`thick` wide, centred on the face's middle.

API
    fin(sink, face, z0, z1, thick, proj0, proj1) -> FinOut. `face` is a seoul_towerkit_form.Face; face.z0 <= z0 < z1
        <= face.z1; MIN_SIZE <= thick <= MAX_SIZE; proj0, proj1 >= 0, not both under MIN_SIZE. ValueError otherwise.
    FinOut(parts, face, z0, z1, thick, proj0, proj1):
        parts: the Parts indices written;
        proj_at(z) -> float: the projection at z;
        footprint(z) -> Outline: the fin's plan rectangle at z, counter-clockwise: its two outer corners, then its two
            back corners on the face's line at z. ValueError outside z0..z1.
    face_line(face, z) -> (a, b): the face's plan edge at z.
    pilaster(sink, face, envelope, z0, z1) -> PilasterOut: a plumb stone pilaster (FIN, structural, piece PIECE_FIN)
        housing a column whose plan envelope is `envelope` (an Outline) in front of `face`, from z0 to z1, no taper.
        Its plan is the envelope's extent along and out of the face, PILASTER_COVER more on every side but the face
        side, run back to the face's line: at z0 or z1, whichever lies further in along the face's normal, so on a
        leaning face the pilaster's foot passes into the stone rather than standing off it. One box, capped by
        seoul_towerkit_cap.cap(outline, None, z1, finish FIN) (CAP_T on z1, piece PIECE_CAP). ValueError when z0..z1 isn't inside the face's heights, the envelope
        reaches behind the face, or PILASTER_COVER is under seoul_towers_values.SET (Kit.Detail.COPLANAR_SET).
    pilaster_plan(face, envelope, z0, z1) -> PilasterOut: the same pilaster's outline, top and cut, writing nothing
        (parts the empty tuple), for a tower's spec(); pilaster() builds from it, so the two can't differ.
    PilasterOut(outline, top, cut, parts): outline, the pilaster's plan (counter-clockwise: its two front corners,
        then its two back corners on the face's line); top, its cap's top (z1 + CAP_T); cut, the seoul_towerkit_spec.Cut on the face behind
        it (its back corners, z0, z1), for TowerSpec.cuts; parts, the Parts indices written.

The suite: python3 studio/context/tests/seoul_towerkit_fin_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_cap as CP  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

COMPONENT = "tower_fin"      # the fin's Meta component
COMPONENT_PILASTER = "tower_pilaster"   # the pilaster's
FLAGS = SR.FLAG_STRUCTURAL   # stone is structure, locked


def _lerp2(a: F.Point2, b: F.Point2, t: float) -> F.Point2:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def face_line(face: F.Face, z: float) -> tuple[F.Point2, F.Point2]:
    """The face's plan edge (a, b) at height z: its bottom and top edges interpolated."""
    t = (z - face.z0) / (face.z1 - face.z0)
    return _lerp2(face.a0, face.a1, t), _lerp2(face.b0, face.b1, t)


@dataclass(frozen=True)
class FinOut:
    parts: tuple[int, ...]
    face: F.Face
    z0: float
    z1: float
    thick: float
    proj0: float
    proj1: float

    def proj_at(self, z: float) -> float:
        if not self.z0 <= z <= self.z1:
            raise ValueError("seoul_towerkit_fin: z %r outside the fin's %r..%r" % (z, self.z0, self.z1))
        return self.proj0 + (self.proj1 - self.proj0) * (z - self.z0) / (self.z1 - self.z0)

    def footprint(self, z: float) -> F.Outline:
        p = self.proj_at(z)
        a, b = face_line(self.face, z)
        length = math.dist(a, b)
        u = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
        n = F.edge_normal(a, b)
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        h = self.thick / 2
        back_l = (mid[0] - u[0] * h, mid[1] - u[1] * h)
        back_r = (mid[0] + u[0] * h, mid[1] + u[1] * h)
        out_l = (back_l[0] + n[0] * p, back_l[1] + n[1] * p)
        out_r = (back_r[0] + n[0] * p, back_r[1] + n[1] * p)
        return (out_l, out_r, back_r, back_l)


def _validate(face: F.Face, z0: float, z1: float, thick: float, proj0: float, proj1: float) -> None:
    if not face.z0 <= z0 < z1 <= face.z1:
        raise ValueError("seoul_towerkit_fin.fin: %r..%r isn't inside the face's %r..%r" % (z0, z1, face.z0, face.z1))
    if not V.MIN_SIZE <= thick <= V.MAX_SIZE:
        raise ValueError("seoul_towerkit_fin.fin: thick %r outside the part limits" % (thick,))
    if proj0 < 0 or proj1 < 0 or max(proj0, proj1) < V.MIN_SIZE:
        raise ValueError("seoul_towerkit_fin.fin: projections %r, %r (>= 0, not both 0)" % (proj0, proj1))


def _section(out: FinOut, z: float) -> tuple[F.Point3, F.Point3]:
    """The section's back and outer points at z, on the fin's middle plane (square to the face)."""
    o_l, o_r, b_r, b_l = out.footprint(z)
    back = ((b_l[0] + b_r[0]) / 2, (b_l[1] + b_r[1]) / 2, z)
    outer = ((o_l[0] + o_r[0]) / 2, (o_l[1] + o_r[1]) / 2, z)
    return back, outer


def _fits(out: FinOut, za: float, zb: float) -> bool:
    """Whether a piece from za to zb keeps its triangles' sides within MAX_SIZE (its diagonals are the longest)."""
    ba, oa = _section(out, za)
    bb, ob = _section(out, zb)
    return max(math.dist(ba, ob), math.dist(oa, bb), math.dist(ba, bb), math.dist(oa, ob)) <= V.MAX_SIZE


def _heights(out: FinOut) -> list[float]:
    """The pieces' heights, bottom up: the fewest equal pieces that fit the part limits."""
    n = 1
    while True:
        zs = [out.z0 + (out.z1 - out.z0) * k / n for k in range(n + 1)]
        if all(_fits(out, zs[k], zs[k + 1]) for k in range(n)):
            return zs
        n += 1


def fin(sink: SK.Sink, face: F.Face, z0: float, z1: float, thick: float, proj0: float, proj1: float) -> FinOut:
    """The fin (module docstring)."""
    _validate(face, z0, z1, thick, proj0, proj1)
    shape = FinOut((), face, z0, z1, thick, proj0, proj1)
    meta = sink.meta(V.PIECE_FIN, COMPONENT)
    parts: list[int] = []
    zs = _heights(shape)
    for za, zb in zip(zs, zs[1:]):
        ba, oa = _section(shape, za)
        bb, ob = _section(shape, zb)
        if math.dist(ba, oa) >= V.MIN_SIZE:
            parts += sink.triangle(V.PIECE_FIN, ba, oa, bb, thick, finish=V.FIN, meta=meta, flags=FLAGS)
        if math.dist(bb, ob) >= V.MIN_SIZE:
            parts += sink.triangle(V.PIECE_FIN, oa, ob, bb, thick, finish=V.FIN, meta=meta, flags=FLAGS)
    return FinOut(tuple(parts), face, z0, z1, thick, proj0, proj1)


# ---------------------------------------------------------------------------------------------------- pilaster
@dataclass(frozen=True)
class PilasterOut:
    outline: F.Outline
    top: float
    cut: SP.Cut
    parts: tuple[int, ...]


def _back_line(face: F.Face, z0: float, z1: float) -> tuple[F.Point2, F.Point2]:
    """The face's line at z0 or z1, whichever lies further in along its normal."""
    lines = [face_line(face, z) for z in (z0, z1)]
    return min(lines, key=lambda ab: ab[0][0] * face.normal[0] + ab[0][1] * face.normal[1])


def pilaster_plan(face: F.Face, envelope: F.Outline, z0: float, z1: float) -> PilasterOut:
    """The pilaster's plan, top and cut (module docstring), writing no parts (its parts an empty tuple)."""
    if not face.z0 <= z0 < z1 <= face.z1:
        raise ValueError("seoul_towerkit_fin.pilaster: %r..%r isn't inside the face's %r..%r" % (z0, z1, face.z0,
                                                                                                 face.z1))
    if V.PILASTER_COVER < TV.SET:
        raise ValueError("seoul_towerkit_fin.pilaster: PILASTER_COVER %r is under SET %r" % (V.PILASTER_COVER, TV.SET))
    a, b = _back_line(face, z0, z1)
    length = math.dist(a, b)
    u = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    n = F.edge_normal(a, b)
    along = [(p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1] for p in envelope]
    out = [(p[0] - a[0]) * n[0] + (p[1] - a[1]) * n[1] for p in envelope]
    if min(out) < 0:
        raise ValueError("seoul_towerkit_fin.pilaster: the envelope reaches %.3f behind the face" % -min(out))
    s0, s1, d = min(along) - V.PILASTER_COVER, max(along) + V.PILASTER_COVER, max(out) + V.PILASTER_COVER

    def at(s: float, t: float) -> F.Point2:
        return (a[0] + u[0] * s + n[0] * t, a[1] + u[1] * s + n[1] * t)

    outline = (at(s0, d), at(s1, d), at(s1, 0.0), at(s0, 0.0))
    return PilasterOut(outline, z1 + V.CAP_T, SP.Cut(outline[3], outline[2], z0, z1), ())


def pilaster(sink: SK.Sink, face: F.Face, envelope: F.Outline, z0: float, z1: float) -> PilasterOut:
    """The pilaster housing a column (module docstring): pilaster_plan's box and cap."""
    plan = pilaster_plan(face, envelope, z0, z1)
    front_l, front_r, back_r, back_l = plan.outline
    c = tuple((front_l[k] + back_r[k]) / 2 for k in (0, 1))
    yaw = math.degrees(math.atan2(back_r[1] - back_l[1], back_r[0] - back_l[0]))
    meta = sink.meta(V.PIECE_FIN, COMPONENT_PILASTER)
    part = sink.box(V.PIECE_FIN, c[0], c[1], (z0 + z1) / 2, math.dist(back_l, back_r), math.dist(back_r, front_r),
                    z1 - z0, yaw, finish=V.FIN, meta=meta, flags=FLAGS)
    top = CP.cap(sink, plan.outline, None, z1, finish=V.FIN)
    return replace(plan, parts=(part, *top))
