#!/usr/bin/env python3
"""The shared tower kit's face query (brief 60; docs/detail-notes/60-towers/kit.md "Pieces" 10): the one way other
sections (the roof's seats and tower edges, the forks' and tie's shoes, the collars' meeting with the drum) read a
tower's face. The skin places its piers through slots_at, so the query and the build can't disagree. Pure Python 3,
stdlib plus the kit's own modules; face_at and solid_distance load a tower module (TOWER_MODULES) by runpy.

Units: plan studs; z is above the street. Outlines are counter-clockwise; holes, if a union makes one, clockwise.

The section at z is the outermost built stone: the union of the form's outlines at z (seoul_towerkit_form.Form), of
each band's eave at z, of every spec.proud solid holding z (collar, fins) and of each collar's eave at z, as plan
polygons, not necessarily convex (SKY GATE's legs give two).

The eaves (one law, seoul_towerkit_eave.eave_ring, with the band's preset: BAND_H tall, BAND_PROUD out, BAND_LIFT
over BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS):
- a band (spec.bands) is a ring round the Shape at its top of each block covering its bottom (top - BAND_H), as
  seoul_towerkit_band.band builds it (a chamfer face is a corner); a collar (a spec.proud solid of kind EDGE_COLLAR)
  has a ring round its plain outer outline (the union of its outlines at max(z0, z1 - BAND_H)) from z1 - BAND_H, as
  seoul_towerkit_collar.collar builds it (each convex vertex a corner);
- each segment holds z from its bottom up to its top line (the level top plus the lift there), its outer point at z
  on its outer face (BAND_PROUD out on a level run, up to BAND_PROUD + BAND_TIP at a corner);
- where every segment holds z (below the level top) the eave is the closed ring of its outer points; above it, each
  run of held segments is a polygon from its outer points back along its inner (wall) points, a segment the top line
  crosses cut there (seoul_towerkit_eave.split): only the lifted corners show, up to BAND_LIFT above the level top.
  A collar's eave is read whole: the breaks its openings make (seoul_towerkit_collar) aren't in the spec.

Its edges:
- on a form's main face, split by the rhythm (slots_at): pier stretches EDGE_STONE depth 0, slot stretches
  EDGE_RECESS depth GLASS_SET (the glass that far behind the pier plane);
- on a chamfer face: EDGE_STONE depth 0;
- on a band's eave: EDGE_BAND; on a proud solid or a collar's eave: its kind (EDGE_BAND, EDGE_FIN, EDGE_COLLAR);
  depth 0.
Stone hidden inside another solid is not in the section (the collar hides the shaft's piers below its top).

The frustum rule (slots_at): a block's faces are split into spans at its z0, its z1 and every band's bottom and top
strictly between, so the skin between two bands is one span and the face a band hides is a span of its own; a span's
slot count comes from the face's length at the span's narrower end (seoul_towerkit_rhythm.slots), the slots keep
SLOT_W and their pitch, and the run stays centred on the face at every z, so the end piers take the taper.

Zones (spec.zones): in a zone holding z the run keeps the piers seoul_towerkit_rhythm.kept_piers names for its
keep_every (the skin's rule) and drops the piers between, so each opening spans its slots and the dropped piers
between them. Pier i stands between slot i - 1 and slot i, counted from the face's first point (the end piers 0 and
the slot count, beside the corners or chamfers, always kept); the run is symmetric on the face, so with keep_every 2
an odd slot count gives a middle opening of three slots or one (2, 3, 2 on 7; 2, 1, 2 on 5). slots_at returns the
openings.

Cuts: spec.cuts holding z, each on the main face (of a block covering z) nearest its midpoint, projected onto that
face's edge at z; with cuts=True every slot (in a zone, every opening) a CUT_STONE cut overlaps reads as stone (the
skin snaps a cut to whole piers the same way), and a CUT_OPEN cut's stretch, snapped outward to whole slots (in a
zone, openings) and piers (open_span, the skin's rule), reads EDGE_RECESS depth SLOT_RECESS (the skin's pocket depth:
the opening's stone reveals); with cuts=False the cuts are ignored (the designed piers and slots: what shoe placement
reads, so a placement
never depends on the cuts it produces).

API
    face_section(spec, z, *, cuts=True) -> FaceSection: pure, from a seoul_towerkit_spec.TowerSpec. Valid for
        0 <= z <= spec.form.top (ValueError otherwise). A form has no gaps (GUST's junction storey is a block of its
        own), so a z no block covers raises ValueError too.
    cuts_on(spec, block_index, face_index, z0, z1) -> tuple[Cut]: the spec's cuts overlapping z0..z1 that the
        nearest-face rule (at each cut's overlap middle) gives that main face: what a tower passes to skin() for a span.
    slots_at(spec, block_index, face_index, z, *, cuts=True) -> list[(s0, s1)]: the slot spans (in a zone, the
        openings) along that main face's edge at z, measured from its first (CCW) point; [] on a chamfer face.
        ValueError when the block doesn't hold z.
    span_at(spec, block_index, z) -> (lo, hi): the span of the block holding z (the frustum rule).
    open_span(lo, hi, edges) -> (lo, hi): an open cut's stretch lo..hi along a face snapped outward to the
        stretches between consecutive edges (the face's ends and its slots' edges, ascending) it overlaps by more than
        EPS; ValueError when it overlaps none.
    section_distance(section, p) -> float: the signed plan distance from p (x, y) to the section's stone, negative
        inside; a recess edge counts as its recessed line, its depth behind, closed by its jambs (a point in a slot's
        pocket is outside).
    load_spec(ctx, path, *, cuts=True) -> TowerSpec: runs the tower module at path and calls its spec(ctx) (SPEC_FN),
        or with cuts False its base_spec(ctx) (BASE_SPEC_FN) when it has one, so a placement never runs the cut
        exporters; a missing file raises FileNotFoundError naming it.
    tower_spec(ctx, tower_key, *, cuts=True) -> TowerSpec: load_spec of TOWER_MODULES[tower_key] beside this file.
    face_at(ctx, tower_key, z, *, cuts=True) -> FaceSection: face_section(tower_spec(ctx, tower_key, cuts=cuts), z,
        cuts=cuts).
    solid_distance(ctx, tower_key, p, *, cuts=True) -> float: section_distance of face_at at p's z (p = (x, y, z)).
    FaceEdge(a, b, normal, kind, depth): an edge a -> b of the section, its outward unit normal, its kind
        (EDGE_KINDS) and depth (GLASS_SET for a slot's recess, SLOT_RECESS for an open cut's, 0 for every other
        kind).
    FaceSection(outlines, edges): the section's closed outlines (vertices only where the line turns; a slot reads
        through its edges' depth, not as a notch) and their edges, loop by loop.
    TOWER_MODULES: {tower key: the tower module's file name}.

The suite: python3 studio/context/tests/seoul_towerkit_face_test.py
"""
from __future__ import annotations

import math
import runpy
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Sequence, Tuple, Union

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

EDGE_STONE, EDGE_BAND, EDGE_FIN, EDGE_COLLAR, EDGE_RECESS = (
    V.EDGE_STONE, V.EDGE_BAND, V.EDGE_FIN, V.EDGE_COLLAR, V.EDGE_RECESS)
EDGE_KINDS = V.EDGE_KINDS
RECESS_DEPTH = V.GLASS_SET
TOWER_MODULES = {
    V.TOWER_NEEDLE: "seoul_tower_needle.py",
    V.TOWER_GUST: "seoul_tower_gust.py",
    V.TOWER_SKYGATE: "seoul_tower_skygate.py",
}
EPS = 1e-6   # studs: float noise in plan geometry, far below the smallest part side (V.MIN_SIZE)
MODULE_RUN_NAME = "seoul_towerkit_face_load"   # the run name a loaded tower module sees (not "__main__")

Span = Tuple[float, float]
_CutSpan = Tuple[float, float, str]   # a cut along a face's edge: (s0, s1, its kind)


@dataclass(frozen=True)
class FaceEdge:
    a: F.Point2
    b: F.Point2
    normal: F.Point2
    kind: str
    depth: float


@dataclass(frozen=True)
class FaceSection:
    outlines: Tuple[F.Outline, ...]
    edges: Tuple[FaceEdge, ...]


@dataclass(frozen=True)
class _Piece:
    a: F.Point2
    b: F.Point2
    kind: str
    depth: float


# ---------------------------------------------------------------------------------------------------- plan geometry
def _sub(a: F.Point2, b: F.Point2) -> F.Point2:
    return (a[0] - b[0], a[1] - b[1])


def _dot(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _cross(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[1] - a[1] * b[0]


def _along(a: F.Point2, b: F.Point2, t: float) -> F.Point2:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def _unit(d: F.Point2) -> F.Point2:
    n = math.hypot(d[0], d[1])
    return (d[0] / n, d[1] / n)


def _seg_dist(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    d = _sub(b, a)
    n2 = _dot(d, d)
    t = 0.0 if n2 == 0 else min(1.0, max(0.0, _dot(_sub(p, a), d) / n2))
    return math.dist(p, _along(a, b, t))


def _edges(outline: F.Outline) -> list[Tuple[F.Point2, F.Point2]]:
    n = len(outline)
    return [(outline[i], outline[(i + 1) % n]) for i in range(n)]


def _winding(p: F.Point2, outline: F.Outline) -> int:
    w = 0
    for a, b in _edges(outline):
        side = _cross(_sub(b, a), _sub(p, a))
        if a[1] <= p[1] < b[1] and side > 0:
            w += 1
        elif b[1] <= p[1] < a[1] and side < 0:
            w -= 1
    return w


def _on_edge(p: F.Point2, outline: F.Outline) -> Optional[int]:
    """The index of outline's edge p lies on (within EPS), or None."""
    for k, (a, b) in enumerate(_edges(outline)):
        if _seg_dist(p, a, b) < EPS:
            return k
    return None


# ---------------------------------------------------------------------------------------------------- the rhythm
def _block_indices(form: F.Form, z: float) -> list[int]:
    """The blocks covering z, by the form's own covering rule (Form.shapes_at)."""
    return form.blocks_at(z)


def span_at(spec: SP.TowerSpec, block_index: int, z: float) -> Span:
    """The span (lo, hi) of block block_index holding z (module docstring, the frustum rule)."""
    block = spec.form.blocks[block_index]
    if not block.z0 <= z <= block.z1:
        raise ValueError("seoul_towerkit_face.span_at: block %d (%r..%r) doesn't hold z %r"
                         % (block_index, block.z0, block.z1, z))
    marks = [z for top in spec.bands for z in (top - V.BAND_H, top)]
    bounds = [block.z0] + sorted(z for z in marks if block.z0 < z < block.z1) + [block.z1]
    lo = max(b for b in bounds[:-1] if b <= z)
    return (lo, min(b for b in bounds if b > lo))


def _cut_faces(spec: SP.TowerSpec, z: float) -> list[Tuple[int, int, F.Point2, F.Point2, SP.Cut]]:
    """Each cut holding z with the main face (of a block covering z) nearest its midpoint: (block, face, edge a,
    edge b at z, cut). The one rule assigning a cut to a face (cuts_on, and the face query's own spans)."""
    edges = [(bi, fi, a, b) for bi in _block_indices(spec.form, z)
             for fi, ((a, b), kind) in enumerate(zip(_edges(spec.form.blocks[bi].outline_at(z)),
                                                    spec.form.blocks[bi].shape_at(z).kinds))
             if kind == F.FACE_MAIN]
    out = []
    for cut in spec.cuts:
        if not cut.holds(z) or not edges:
            continue
        mid = _along(cut.a, cut.b, 0.5)
        bi, fi, a, b = min(edges, key=lambda e: _seg_dist(mid, e[2], e[3]))
        out.append((bi, fi, a, b, cut))
    return out


def cuts_on(spec: SP.TowerSpec, block_index: int, face_index: int, z0: float, z1: float) -> Tuple[SP.Cut, ...]:
    """The spec's cuts overlapping the height range z0..z1 that belong to that main face, each judged by the
    nearest-face rule at the middle of its overlap with the range: what a tower module passes to skin() for the span
    z0..z1, so the skin and the face query cut the same slots (a cut shorter than the span is still found)."""
    out = []
    for cut in spec.cuts:
        lo, hi = max(cut.z0, z0), min(cut.z1, z1)
        if hi <= lo:
            continue
        zm = (lo + hi) / 2
        if any(c is cut and (bi, fi) == (block_index, face_index) for bi, fi, _a, _b, c in _cut_faces(spec, zm)):
            out.append(cut)
    return tuple(out)


def _cut_spans(spec: SP.TowerSpec, z: float) -> dict[Tuple[int, int], list[_CutSpan]]:
    """Each cut holding z, as a span along the edge at z of the main face nearest its midpoint with its kind, keyed
    (block, face)."""
    out: dict[Tuple[int, int], list[_CutSpan]] = {}
    for bi, fi, a, b, cut in _cut_faces(spec, z):
        lo, hi = F.edge_span(a, b, cut.a, cut.b)
        out.setdefault((bi, fi), []).append((lo, hi, cut.kind))
    return out


def open_span(lo: float, hi: float, edges: list[float]) -> Span:
    """lo..hi snapped outward to the whole stretches between consecutive edges it overlaps by more than EPS."""
    hit = [(e0, e1) for e0, e1 in zip(edges, edges[1:]) if e0 < hi - EPS and e1 > lo + EPS]
    if not hit:
        raise ValueError("seoul_towerkit_face.open_span: %r..%r overlaps no stretch of %r" % (lo, hi, edges))
    return (hit[0][0], hit[-1][1])


def _run(spec: SP.TowerSpec, block_index: int, face_index: int, z: float) -> Tuple[list[Span], float]:
    """A main face's designed slots at z (no cuts; in a zone, its openings) and its length at z."""
    block = spec.form.blocks[block_index]
    lo, hi = span_at(spec, block_index, z)

    def length(at: float) -> float:
        pts = block.outline_at(at)
        return math.dist(pts[face_index], pts[(face_index + 1) % len(pts)])

    narrow = min(length(lo), length(hi))
    shift = (length(z) - narrow) / 2
    run = [(s0 + shift, s1 + shift) for s0, s1 in R.slots(narrow)]
    return _screen(run, _keep_every(spec, z)), length(z)


def _slots(spec: SP.TowerSpec, block_index: int, face_index: int, z: float, cut: list[_CutSpan]) -> list[Span]:
    run, _length = _run(spec, block_index, face_index, z)
    return [s for s in run if not any(c0 < s[1] - EPS and c1 > s[0] + EPS for c0, c1, _kind in cut)]


def _keep_every(spec: SP.TowerSpec, z: float) -> int:
    """The keep_every of the zone holding z; 1 (every pier) outside the zones."""
    return next((zone.keep_every for zone in spec.zones if zone.holds(z)), 1)


def _screen(run: list[Span], keep_every: int) -> list[Span]:
    """The slot run with the piers rhythm.kept_piers doesn't keep dropped (module docstring "Zones"): each opening
    spans from its first slot's start to its last slot's end."""
    if not run:
        return []
    kept = R.kept_piers(len(run) + 1, keep_every)
    out = [run[0]]
    for i in range(1, len(run)):
        if kept[i]:
            out.append(run[i])
        else:
            out[-1] = (out[-1][0], run[i][1])
    return out


def slots_at(spec: SP.TowerSpec, block_index: int, face_index: int, z: float, *, cuts: bool = True) -> list[Span]:
    """The slot spans along a main face's edge at z (module docstring); [] on a chamfer face."""
    if spec.form.blocks[block_index].bottom.kinds[face_index] != F.FACE_MAIN:
        return []
    cut = _cut_spans(spec, z).get((block_index, face_index), []) if cuts else []
    return _slots(spec, block_index, face_index, z, cut)


def _recesses(spec: SP.TowerSpec, block_index: int, face_index: int, z: float,
              cut: list[_CutSpan]) -> list[Tuple[float, float, float]]:
    """A main face's recessed stretches at z, ascending: (s0, s1, depth), each slot RECESS_DEPTH and each open cut
    (snapped by open_span, overlapping ones joined) SLOT_RECESS."""
    run, length = _run(spec, block_index, face_index, z)
    edges = [0.0] + [e for s in run for e in s] + [length]
    opens: list[list[float]] = []
    for lo, hi in sorted(open_span(c0, c1, edges) for c0, c1, kind in cut if kind == V.CUT_OPEN):
        if len(opens) > 0 and lo <= opens[-1][1] + EPS:
            opens[-1][1] = max(opens[-1][1], hi)
        else:
            opens.append([lo, hi])
    out = [(s0, s1, RECESS_DEPTH) for s0, s1 in _slots(spec, block_index, face_index, z, cut)]
    return sorted(out + [(lo, hi, V.SLOT_RECESS) for lo, hi in opens])


def _block_pieces(spec: SP.TowerSpec, block_index: int, z: float,
                  cut_spans: dict[Tuple[int, int], list[_CutSpan]]) -> list[_Piece]:
    """A block's outline at z as pieces: main faces split into pier, slot and open stretches, chamfers whole."""
    shape = spec.form.blocks[block_index].shape_at(z)
    out: list[_Piece] = []
    for fi, ((a, b), kind) in enumerate(zip(_edges(shape.points), shape.kinds)):
        if kind != F.FACE_MAIN:
            out.append(_Piece(a, b, EDGE_STONE, 0.0))
            continue
        length = math.dist(a, b)
        at = 0.0
        for s0, s1, depth in _recesses(spec, block_index, fi, z, cut_spans.get((block_index, fi), [])):
            if s0 - at > EPS:
                out.append(_Piece(_along(a, b, at / length), _along(a, b, s0 / length), EDGE_STONE, 0.0))
            out.append(_Piece(_along(a, b, s0 / length), _along(a, b, s1 / length), EDGE_RECESS, depth))
            at = s1
        if length - at > EPS:
            out.append(_Piece(_along(a, b, at / length), b, EDGE_STONE, 0.0))
    return out


# ---------------------------------------------------------------------------------------------------- the union
def _crossings(p: _Piece, outline: F.Outline) -> list[float]:
    """The parameters along p where outline's boundary meets or touches it."""
    d = _sub(p.b, p.a)
    n2 = _dot(d, d)
    out: list[float] = []
    for c, e in _edges(outline):
        for q in (c, e):
            if _seg_dist(q, p.a, p.b) < EPS:
                out.append(_dot(_sub(q, p.a), d) / n2)
        f = _sub(e, c)
        den = _cross(d, f)
        if abs(den) > EPS * math.sqrt(n2 * _dot(f, f)):
            t, u = _cross(_sub(c, p.a), f) / den, _cross(_sub(c, p.a), d) / den
            if 0.0 <= u <= 1.0:
                out.append(t)
    return out


def _split(p: _Piece, others: list[F.Outline]) -> list[_Piece]:
    tol = EPS / math.dist(p.a, p.b)
    ts = sorted(t for o in others for t in _crossings(p, o) if tol < t < 1 - tol)
    cuts = [0.0]
    for t in ts:
        if t - cuts[-1] > tol:
            cuts.append(t)
    cuts.append(1.0)
    return [_Piece(_along(p.a, p.b, t0), _along(p.a, p.b, t1), p.kind, p.depth) for t0, t1 in zip(cuts, cuts[1:])]


def _keep(p: _Piece, owner: int, polys: list[F.Outline]) -> bool:
    """Whether piece p of polygon owner is on the union's boundary: outside every other polygon, and on a shared
    line only once (the lowest owner) and only where both solids lie on the same side."""
    mid = _along(p.a, p.b, 0.5)
    for qi, poly in enumerate(polys):
        if qi == owner:
            continue
        k = _on_edge(mid, poly)
        if k is not None:
            a, b = _edges(poly)[k]
            if _dot(_sub(p.b, p.a), _sub(b, a)) < 0 or qi < owner:
                return False
        elif _winding(mid, poly) != 0:
            return False
    return True


def _chain(pieces: list[_Piece]) -> list[list[_Piece]]:
    """The kept pieces joined end to start into closed loops (ValueError when one doesn't close)."""
    free = list(pieces)
    loops: list[list[_Piece]] = []
    while free:
        loop = [free.pop(0)]
        while math.dist(loop[-1].b, loop[0].a) >= EPS:
            nxt = min(range(len(free)), key=lambda j: math.dist(free[j].a, loop[-1].b), default=None)
            if nxt is None or math.dist(free[nxt].a, loop[-1].b) >= EPS:
                raise ValueError("seoul_towerkit_face: the section's boundary doesn't close at %r" % (loop[-1].b,))
            loop.append(free.pop(nxt))
        loops.append(loop)
    return loops


def _straight(d0: F.Point2, d1: F.Point2) -> bool:
    """Whether direction d1 continues d0 without a turn."""
    return _dot(d0, d1) > 0 and abs(_cross(_unit(d0), _unit(d1))) < EPS


def _merge(loop: list[_Piece]) -> list[_Piece]:
    """Consecutive straight pieces of one kind and depth joined."""
    def joins(p: _Piece, q: _Piece) -> bool:
        return p.kind == q.kind and p.depth == q.depth and _straight(_sub(p.b, p.a), _sub(q.b, q.a))

    start = next((i for i in range(len(loop)) if not joins(loop[i - 1], loop[i])), 0)
    out: list[_Piece] = []
    for p in loop[start:] + loop[:start]:
        if out and joins(out[-1], p):
            out[-1] = _Piece(out[-1].a, p.b, p.kind, p.depth)
        else:
            out.append(p)
    return out


def _corners(loop: list[_Piece]) -> F.Outline:
    """The loop's points where the line turns."""
    n = len(loop)
    return tuple(loop[i].a for i in range(n)
                 if not _straight(_sub(loop[i - 1].b, loop[i - 1].a), _sub(loop[i].b, loop[i].a)))


def _union(polys: list[F.Outline], owned: list[list[_Piece]]) -> list[list[_Piece]]:
    """The boundary of the union of polys (each owning its pieces), as closed loops of merged pieces."""
    kept: list[_Piece] = []
    for owner, pieces in enumerate(owned):
        others = [poly for qi, poly in enumerate(polys) if qi != owner]
        kept += [s for p in pieces for s in _split(p, others) if _keep(s, owner, polys)]
    return [_merge(loop) for loop in _chain(kept)]


# ---------------------------------------------------------------------------------------------------- the eaves
def _ring(shape: Union[F.Shape, F.Outline], top: float) -> list[E.EaveSegment]:
    """The eave round shape with its level top at top: the band's preset (seoul_towerkit_band.band, the collar's)."""
    return E.eave_ring(shape, top - V.BAND_H, V.BAND_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP,
                       V.EAVE_SEGS)


def _eave_holds(top: float, z: float) -> bool:
    """Whether an eave with its level top at top can hold z: from its bottom up to its highest lifted tip."""
    return top - V.BAND_H <= z < top + V.BAND_LIFT


def _held(seg: E.EaveSegment, z: float) -> Optional[Span]:
    """The share (t0, t1) of seg holding z (its top line above z), or None; a share under EPS long reads as none,
    a cut within EPS of an end as the whole segment."""
    h0, h1 = seg.top[0][2], seg.top[1][2]
    if z < seg.bottom[0][2] or (h0 <= z and h1 <= z):
        return None
    if h0 > z and h1 > z:
        return (0.0, 1.0)
    t = (z - h0) / (h1 - h0)
    tol = EPS / math.dist(seg.inner[0], seg.inner[1])
    held = (0.0, t) if h0 > z else (t, 1.0)
    if held[1] - held[0] < tol:
        return None
    if t <= tol or t >= 1 - tol:
        return (0.0, 1.0)
    return held


def _trim(seg: E.EaveSegment, held: Span) -> E.EaveSegment:
    """seg cut to its held share."""
    if held == (0.0, 1.0):
        return seg
    return E.split(seg, held[1])[0] if held[0] == 0.0 else E.split(seg, held[0])[1]


def _runs(ring: Sequence[E.EaveSegment], held: list[Optional[Span]]) -> list[list[E.EaveSegment]]:
    """The runs of held segments round a ring that isn't held whole, each trimmed to its held share."""
    n = len(ring)
    k0 = next(k for k, h in enumerate(held) if h is None or h[1] < 1.0)
    runs: list[list[E.EaveSegment]] = []
    joined = False
    for j in range(1, n + 1):
        k = (k0 + j) % n
        h = held[k]
        if h is None:
            joined = False
            continue
        piece = _trim(ring[k], h)
        if joined and h[0] == 0.0:
            runs[-1].append(piece)
        else:
            runs.append([piece])
        joined = h[1] == 1.0
    return runs


def _eave_at(ring: Sequence[E.EaveSegment], z: float) -> list[F.Outline]:
    """The eave's plan polygons at z, counter-clockwise (module docstring "The eaves")."""
    held = [_held(seg, z) for seg in ring]
    if all(h == (0.0, 1.0) for h in held):
        return [tuple(seg.bottom[0][:2] for seg in ring)]
    out = []
    for run in _runs(ring, held):
        outer = [s.bottom[0][:2] for s in run] + [run[-1].bottom[1][:2]]
        inner = [s.inner[0] for s in run] + [run[-1].inner[1]]
        out.append(tuple(outer + inner[::-1]))
    return out


def _band_eaves(spec: SP.TowerSpec, z: float) -> list[F.Outline]:
    """Each band's eave at z: a ring round the Shape at its top of each block covering its bottom."""
    out: list[F.Outline] = []
    for top in spec.bands:
        if _eave_holds(top, z):
            for bi in spec.form.blocks_at(top - V.BAND_H):
                out += _eave_at(_ring(spec.form.blocks[bi].shape_at(top), top), z)
    return out


def _collar_eave(solid: SP.Proud, z: float) -> list[F.Outline]:
    """A collar's eave at z: a ring round its outer outline (the union of its outlines) from its top."""
    if not _eave_holds(solid.z1, z):
        return []
    outlines = [tuple(o) for o in solid.outlines(max(solid.z0, solid.z1 - V.BAND_H))]
    if len(outlines) > 1:
        loops = _union(outlines, [[_Piece(a, b, solid.kind, 0.0) for a, b in _edges(o)] for o in outlines])
        outlines = [o for o in (_corners(loop) for loop in loops) if F.signed_area(o) > 0]
    return [p for o in outlines for p in _eave_at(_ring(o, solid.z1), z)]


# ---------------------------------------------------------------------------------------------------- the section
def _solids(spec: SP.TowerSpec, z: float, cuts: bool) -> Tuple[list[F.Outline], list[list[_Piece]]]:
    """Every solid at z: its polygon and its edges as pieces (the blocks, the bands' eaves, spec.proud, the
    collars' eaves)."""
    blocks = _block_indices(spec.form, z)
    if not blocks:
        raise ValueError("seoul_towerkit_face.face_section: no block of %s's form covers z %r" % (spec.key, z))
    cut_spans = _cut_spans(spec, z) if cuts else {}
    polys = [spec.form.blocks[bi].outline_at(z) for bi in blocks]
    owned = [_block_pieces(spec, bi, z, cut_spans) for bi in blocks]
    proud = [(EDGE_BAND, o) for o in _band_eaves(spec, z)]
    for solid in spec.proud:
        if solid.holds(z):
            proud += [(solid.kind, tuple(o)) for o in solid.outlines(z)]
        if solid.kind == EDGE_COLLAR:
            proud += [(solid.kind, o) for o in _collar_eave(solid, z)]
    for kind, outline in proud:
        if F.signed_area(outline) <= 0:
            raise ValueError("seoul_towerkit_face.face_section: a %s outline at z %r isn't counter-clockwise"
                             % (kind, z))
        polys.append(outline)
        owned.append([_Piece(a, b, kind, 0.0) for a, b in _edges(outline)])
    return polys, owned


def face_section(spec: SP.TowerSpec, z: float, *, cuts: bool = True) -> FaceSection:
    """The outermost built stone of spec's tower at z (module docstring)."""
    if not 0 <= z <= spec.form.top:
        raise ValueError("seoul_towerkit_face.face_section: z %r outside 0..%r (%s's form)"
                         % (z, spec.form.top, spec.key))
    loops = _union(*_solids(spec, z, cuts))
    return FaceSection(tuple(_corners(loop) for loop in loops),
                       tuple(FaceEdge(p.a, p.b, F.edge_normal(p.a, p.b), p.kind, p.depth)
                             for loop in loops for p in loop))


def section_distance(section: FaceSection, p: F.Point2) -> float:
    """The signed plan distance from p to section's stone, negative inside (module docstring)."""
    if not section.edges:
        raise ValueError("seoul_towerkit_face.section_distance: the section holds no stone")
    inside = sum(_winding(p, o) for o in section.outlines) != 0
    near = math.inf
    for e in section.edges:
        if e.kind != EDGE_RECESS or e.depth <= 0:
            near = min(near, _seg_dist(p, e.a, e.b))
            continue
        back = (-e.normal[0] * e.depth, -e.normal[1] * e.depth)
        a2, b2 = (e.a[0] + back[0], e.a[1] + back[1]), (e.b[0] + back[0], e.b[1] + back[1])
        near = min(near, _seg_dist(p, e.a, a2), _seg_dist(p, a2, b2), _seg_dist(p, b2, e.b))
        s, t = _dot(_sub(p, e.a), _sub(e.b, e.a)) / _dot(_sub(e.b, e.a), _sub(e.b, e.a)), -_dot(_sub(p, e.a), e.normal)
        if 0 < s < 1 and -EPS < t < e.depth:   # the mouth, on the pier plane, is open
            inside = False
    return -near if inside else near


# ---------------------------------------------------------------------------------------------------- the towers
def load_spec(ctx: Any, path: Path, *, cuts: bool = True) -> SP.TowerSpec:
    """The spec the tower module at path declares: its base_spec(ctx) when cuts is False and it has one, else its
    spec(ctx)."""
    if not path.is_file():
        raise FileNotFoundError("seoul_towerkit_face: the tower module %s doesn't exist" % path)
    names = runpy.run_path(str(path), run_name=MODULE_RUN_NAME)
    name = SP.SPEC_FN if cuts or names.get(SP.BASE_SPEC_FN) is None else SP.BASE_SPEC_FN
    fn = names.get(name)
    if fn is None:
        raise ValueError("seoul_towerkit_face: the tower module %s has no %s(ctx)" % (path, name))
    out = fn(ctx)
    if not isinstance(out, SP.TowerSpec):
        raise ValueError("seoul_towerkit_face: %s's %s(ctx) gave %r, not a TowerSpec" % (path, name, type(out)))
    return out


def tower_spec(ctx: Any, tower_key: str, *, cuts: bool = True) -> SP.TowerSpec:
    """The spec of tower tower_key, from its module (TOWER_MODULES; load_spec)."""
    if tower_key not in TOWER_MODULES:
        raise ValueError("seoul_towerkit_face: %r isn't one of %r" % (tower_key, tuple(TOWER_MODULES)))
    return load_spec(ctx, HERE / TOWER_MODULES[tower_key], cuts=cuts)


def face_at(ctx: Any, tower_key: str, z: float, *, cuts: bool = True) -> FaceSection:
    """The section of tower tower_key at z (module docstring)."""
    return face_section(tower_spec(ctx, tower_key, cuts=cuts), z, cuts=cuts)


def solid_distance(ctx: Any, tower_key: str, p: F.Point3, *, cuts: bool = True) -> float:
    """The signed distance from p (x, y, z) to the tower's built stone at p's z, negative inside."""
    return section_distance(face_at(ctx, tower_key, p[2], cuts=cuts), (p[0], p[1]))
