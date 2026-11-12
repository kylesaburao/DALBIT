#!/usr/bin/env python3
"""The shared tower kit's band (brief 60 items 9 and 14; docs/detail-notes/60-towers/kit.md "Pieces" 5): the stone
fascia with curved eave corners round a block at a band height. Pure Python 3, stdlib plus the kit modules; writes
through a seoul_towerkit_sink.Sink (piece PIECE_BAND).

Units: plan studs; z is above the street. The outline is counter-clockwise and convex, its corners square or
wider (SKY GATE's legs are plain rectangles; the lines' bends are convex corners).

What it builds, round band_eave(shape, z) (the band preset: its back face on the outline, its top z on the level runs
and z + BAND_LIFT at each corner, where the whole slab lifts: the face BAND_H tall from z - BAND_H + BAND_LIFT, its
soffit rising from the wall line at z - BAND_H):
- the fascia, finish BAND, its underside SOFFIT: each segment through seoul_towerkit_eave.stone, a skin SKIN
  (BAND_LINE_SET) thick (so the brass line's groove walls are the skin's edges), solid on the level runs;
- the recessed brass line (BAND_LINE): a groove BAND_LINE_H tall at the outer face's mid-height (it rises with the
  face through the lifted corners), its brass face BAND_LINE_SET behind the face, the brass BAND_LINE_SET deep and
  lapping BAND_LINE_SET behind the courses above and below (BRASS_ACROSS across);
- the edge in the tower's accent metal (`accent`, seoul_towerkit_values.accent_metal): EDGE_BRONZE_H tall and
  EDGE_BRONZE_D deep on the lifted top's outer edge, its outer face in the fascia's face plane above the eave line and
  its bottom on the face's top arris;
- the warm line (GLOW, GLOW_LINE_W across by GLOW_LINE_T, steady, GLOW_FLAGS) hanging under the soffit's outer edge,
  following its slope: its centre GLOW_LINE_W / 2 in along each station line on the soffit and GLOW_LINE_T / 2 under
  it, its section square to the soffit's outer triangle (seoul_towerkit_eave.soffit); every other member is
  COPLANAR_SET (seoul_towers_values.SET) shallower top and bottom, so its laps at the joints never share a face plane
  with its neighbours';
- not the cool show line: it is returned as eave_line for seoul_towerkit_show.
The fascia, the brass line and the edge are structure, locked (FLAGS: seoul_rows.FLAG_STRUCTURAL); the warm line
(GLOW_FLAGS: no collision, no shadow) locks too, as all of DalbitSeoul does.
The lines run one member per segment, meeting the next on the joint (shared mitre points where the line keeps its
offset from the face; the bronze sits square on each segment's arris), each end lengthened by its section's reach
across the bend times tan(half the bend) so the outside of the bend closes.

API
    band_eave(shape, z) -> list[seoul_towerkit_eave.EaveSegment]: the band's eave ring round a Shape or a plain
        Outline with its level top at z: eave_ring(shape, z - BAND_H, BAND_H, BAND_PROUD, BAND_LIFT, BAND_LIFT_RUN,
        BAND_TIP, EAVE_SEGS), the one place the band's preset is read (the band, the collar's lip, the face query).
    band(sink, shape, z, *, accent) -> BandOut: round a seoul_towerkit_form.Shape (a chamfer face is a corner) or a
        plain Outline (each vertex a corner), seoul_towerkit_eave's law; z is the band's top on its level runs, and the
        band runs from z - BAND_H.
    edge(sink, piece, segs, *, finish, meta, closed=True) -> list[int]: the edge above along eave segments (the band's,
        the collar's), FLAGS: a ring round a closed ring, or with closed False a path along an open run of
        consecutive segments (a broken ring), each free end drawn back so the edge's back stops on the end's station
        line.
    chain(sink, piece, runs, w, d, finish, meta, flags="", *, alternate=False, closed=True, free=(0, 0)) -> list[int]:
        line members along runs ((p0, p1, up): its end points and depth direction, seoul_towers_rows.member's `up`),
        w across and d deep, meeting at the joints as above; a path's two free ends lengthened by `free`.
    SKIN: the fascia's skin. FLAGS: the locked parts' flags. GLOW_FLAGS: the warm line's.
    BandOut(corners, eave_line): corners, the lifted top-outer point (the eave tip) at each outline vertex in outline
        order; eave_line, the closed ring of seoul_towerkit_show Nodes (point, outward plan normal) along the fascia's
        top-outer edge, counter-clockwise from vertex 0, its first node repeated last: one node per segment end, the
        side's normal along a side and the corner's bisector at a vertex.

The suite: python3 studio/context/tests/seoul_towerkit_band_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Sequence, Tuple, Union

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

COMPONENT_FASCIA = "band_fascia"
COMPONENT_LINE = "band_line"
COMPONENT_EDGE = "band_edge"
COMPONENT_GLOW = "band_glow"
FLAGS = SR.FLAG_STRUCTURAL                           # stone, brass and the bronze edge are structure, locked
GLOW_FLAGS = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + FLAGS   # a light line: no collision, no shadow, locked
BRASS_ACROSS = V.BAND_LINE_H + 2 * V.BAND_LINE_SET   # the groove plus a lap behind each course
SKIN = V.BAND_LINE_SET                               # the fascia's skin: the groove's depth, so its walls are the skin
HALF = 0.5

# A line member: its two end points and its depth direction (seoul_towers_rows.member's `up`).
Run = Tuple[F.Point3, F.Point3, F.Point3]


@dataclass(frozen=True)
class BandOut:
    corners: list[F.Point3]
    eave_line: list[SH.Node]


def _flat(n: F.Point2) -> F.Point3:
    return (n[0], n[1], 0.0)


def _off(p: F.Point3, n: F.Point2, k: float) -> F.Point3:
    return (p[0] + n[0] * k, p[1] + n[1] * k, p[2])


def _reach(direction: F.Point3, toward: F.Point3, depth: F.Point3, w: float, d: float) -> float:
    """How far a member's section reaches along `toward` (a unit vector square to the member)."""
    across = TR.unit(TR.cross(direction, depth), "band")
    return w * HALF * abs(TR.dot(across, toward)) + d * HALF * abs(TR.dot(depth, toward))


def _end_extension(this: F.Point3, other: F.Point3, depth: F.Point3, w: float, d: float) -> float:
    """The length a member along unit `this` needs past a joint with one along unit `other`."""
    bend = TR.sub(other, TR.scale(this, TR.dot(other, this)))
    if TR.length(bend) < TR.UNIT_EPS:
        return 0.0
    turn = math.acos(max(-1.0, min(1.0, TR.dot(this, other))))
    return _reach(this, TR.unit(bend, "band"), depth, w, d) * math.tan(turn * HALF)


def chain(sink: SK.Sink, piece: str, runs: Sequence[Run], w: float, d: float, finish: str, meta: int,
          flags: str = "", *, alternate: bool = False, closed: bool = True,
          free: Tuple[float, float] = (0.0, 0.0)) -> list[int]:
    """A ring (closed) or a path of line members (module docstring), run k meeting run k + 1. With alternate (a line
    whose neighbours lie in one plane, the level warm line), every other member's depth is COPLANAR_SET less on each
    side, so the laps at the joints never share a face plane (a third depth closes an odd ring). A path's free ends
    are lengthened by `free` (negative: shortened)."""
    n = len(runs)
    dirs = [TR.unit(TR.sub(b, a), "band") for a, b, _ in runs]
    out = []
    for k, (a, b, up) in enumerate(runs):
        depth = TR.unit(TR.sub(up, TR.scale(dirs[k], TR.dot(up, dirs[k]))), "band")
        e0 = free[0] if not closed and k == 0 else _end_extension(dirs[k], dirs[k - 1], depth, w, d)
        e1 = free[1] if not closed and k == n - 1 else _end_extension(dirs[k], dirs[(k + 1) % n], depth, w, d)
        p0, p1 = TR.add(a, TR.scale(dirs[k], -e0)), TR.add(b, TR.scale(dirs[k], e1))
        steps = (k % 2) + (1 if alternate and n % 2 == 1 and k == n - 1 else 0)
        depth_k = d - 2 * TV.SET * steps if alternate else d
        out.append(sink.member(piece, p0, p1, w, depth_k, finish=finish, meta=meta, flags=flags, up=up))
    return out


def _groove(seg: E.EaveSegment) -> E.Slice:
    """The brass line's groove: BAND_LINE_H tall about the face's mid-height at each end."""
    mid = [(seg.bottom[e][2] + seg.top[e][2]) * HALF for e in (0, 1)]
    return ((mid[0] - V.BAND_LINE_H * HALF, mid[1] - V.BAND_LINE_H * HALF),
            (mid[0] + V.BAND_LINE_H * HALF, mid[1] + V.BAND_LINE_H * HALF))


def _brass_runs(ring: Sequence[E.EaveSegment]) -> list[Run]:
    back = V.BAND_LINE_SET + V.BAND_LINE_SET * HALF       # the brass's centre: its face BAND_LINE_SET in
    runs = []
    for seg in ring:
        mid = [(seg.bottom[e][2] + seg.top[e][2]) * HALF for e in (0, 1)]
        ends = [(_off(seg.bottom[e], seg.mitre[e], -back))[:2] + (mid[e],) for e in (0, 1)]
        runs.append((ends[0], ends[1], _flat((-seg.normal[0], -seg.normal[1]))))
    return runs


def edge(sink: SK.Sink, piece: str, segs: Sequence[E.EaveSegment], *, finish: str, meta: int,
         closed: bool = True) -> list[int]:
    """The edge along an eave's lifted top outer edge (module docstring): a ring round a closed ring, or a path along
    an open run of segments (a broken ring), its free ends stopping where its back meets the end's station line."""
    free = (0.0, 0.0)
    if not closed:
        free = (min(0.0, V.EDGE_BRONZE_D * _station_beyond(segs[0], 0)),
                min(0.0, V.EDGE_BRONZE_D * _station_beyond(segs[-1], 1)))
    return chain(sink, piece, _bronze_runs(segs), V.EDGE_BRONZE_H, V.EDGE_BRONZE_D, finish, meta, FLAGS, closed=closed,
                 free=free)


def _station_beyond(seg: E.EaveSegment, end: int) -> float:
    """Per unit depth, how far past the end its station line runs at that depth (negative: short of the end)."""
    o, i = seg.bottom[end][:2], seg.bottom_inner[end][:2]
    u = (i[0] - o[0], i[1] - o[1])
    depth = -(u[0] * seg.normal[0] + u[1] * seg.normal[1])
    along = TR.unit((seg.bottom[1][0] - seg.bottom[0][0], seg.bottom[1][1] - seg.bottom[0][1], 0.0), "band")
    beyond = (u[0] * along[0] + u[1] * along[1]) / depth
    return beyond if end == 1 else -beyond


def _bronze_runs(ring: Sequence[E.EaveSegment]) -> list[Run]:
    runs = []
    for seg in ring:
        along = TR.unit(TR.sub(seg.top[1], seg.top[0]), "band")
        rise = TR.unit(TR.cross(_flat(seg.normal), along), "band")
        if rise[2] < 0:
            rise = TR.scale(rise, -1.0)
        shift = TR.add(TR.scale(rise, V.EDGE_BRONZE_H * HALF), TR.scale(_flat(seg.normal), -V.EDGE_BRONZE_D * HALF))
        runs.append((TR.add(seg.top[0], shift), TR.add(seg.top[1], shift), _flat((-seg.normal[0], -seg.normal[1]))))
    return runs


def _glow_point(seg: E.EaveSegment, end: int) -> F.Point3:
    """The warm line's centre at a segment end: GLOW_LINE_W / 2 in along the station line on the soffit (square in
    from the outer face), GLOW_LINE_T / 2 under it; neighbours share it exactly."""
    o, i = seg.bottom[end], seg.bottom_inner[end]
    k = V.GLOW_LINE_W * HALF / seg.proj[end]
    return (o[0] + (i[0] - o[0]) * k, o[1] + (i[1] - o[1]) * k, o[2] + (i[2] - o[2]) * k - V.GLOW_LINE_T * HALF)


def _soffit_up(seg: E.EaveSegment) -> F.Point3:
    """The unit normal into the stone of the soffit's outer triangle (the warm line's depth direction)."""
    a, b, c = next(tri for tri in E.soffit(seg) if seg.bottom[0] in tri and seg.bottom[1] in tri)
    n = TR.unit(TR.cross(TR.sub(b, a), TR.sub(c, a)), "band")
    return n if n[2] > 0 else TR.scale(n, -1.0)


def _glow_runs(ring: Sequence[E.EaveSegment]) -> list[Run]:
    return [(_glow_point(seg, 0), _glow_point(seg, 1), _soffit_up(seg)) for seg in ring]


def _eave_line(outline: F.Outline, ring: Sequence[E.EaveSegment]) -> Tuple[list[F.Point3], list[SH.Node]]:
    n = len(outline)
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    corners, nodes = [], []
    for seg in ring:
        if seg.inner[0] == outline[seg.side]:
            prev = normals[seg.side - 1]
            normal = TR.unit(_flat((prev[0] + normals[seg.side][0], prev[1] + normals[seg.side][1])), "band")
            corners.append(seg.top[0])
        else:
            normal = _flat(normals[seg.side])
        nodes.append((seg.top[0], normal))
    return corners, nodes + [nodes[0]]


def band_eave(shape: Union[F.Shape, F.Outline], z: float) -> list[E.EaveSegment]:
    """The band's eave ring with its level top at z (module docstring)."""
    return E.eave_ring(shape, z - V.BAND_H, V.BAND_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP,
                       V.EAVE_SEGS)


def band(sink: SK.Sink, shape: Union[F.Shape, F.Outline], z: float, *, accent: str) -> BandOut:
    """The band round a Shape or a plain outline with its level top at z (module docstring)."""
    outline = shape.points if isinstance(shape, F.Shape) else tuple(shape)
    ring = band_eave(shape, z)
    fascia = sink.meta(V.PIECE_BAND, COMPONENT_FASCIA)
    for seg in ring:
        E.stone(sink, V.PIECE_BAND, seg, skin=SKIN, finish=V.BAND, underside=V.SOFFIT, meta=fascia,
                component=COMPONENT_FASCIA, gaps=(_groove(seg),), flags=FLAGS)
    chain(sink, V.PIECE_BAND, _brass_runs(ring), BRASS_ACROSS, V.BAND_LINE_SET, V.BAND_LINE,
          sink.meta(V.PIECE_BAND, COMPONENT_LINE), FLAGS)
    edge(sink, V.PIECE_BAND, ring, finish=accent, meta=sink.meta(V.PIECE_BAND, COMPONENT_EDGE))
    chain(sink, V.PIECE_BAND, _glow_runs(ring), V.GLOW_LINE_W, V.GLOW_LINE_T, V.GLOW,
          sink.meta(V.PIECE_BAND, COMPONENT_GLOW), GLOW_FLAGS, alternate=True)
    corners, nodes = _eave_line(outline, ring)
    return BandOut(corners, nodes)
