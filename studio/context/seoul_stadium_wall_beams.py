"""The outer wall's beams (brief 56 items 6, 9, 16, 34, 43 and 44): the ring beam, the joint beams and the arch beam,
built by seoul_stadium_wall.emit into its Record (its docstring says what each is).

Jointing (item 44, as the roof's edge beams, seoul_roof_edges): every beam is oak lengths, one per facet of the
drum's dims.RING_FACETS-gon; each length stops half a seoul_roof_edges.JOINT_REVEAL short of each bay line it meets
another length on (on a line parallel to the bay line's ray for the level beams, so the reveal keeps its width through
the beam; square to the facet's plane for the arch), and a bronze core block stands in the reveal,
seoul_roof_edges.CORE_INSET inside the beam's faces.

The ring beam's cap: seoul_stadium_wall.SHINGLE_COURSES Stainless courses across its top, in shingles at most
SHINGLE_MAX long, a raised tile on one in seoul_roof_dims.TILE_MOD (the roof's scatter), stopping round each fork's
bronze bearing plate (on a line parallel to the fork's pier bearing, seoul_stadium_wall_dims.BASE_HALF_ALONG either
side of it, the plate's own ends; seoul_stadium_wall_forks.fork_bearings) and mitred on the other bay lines.
The cap round tower stone (brief 60): it never runs into a tower. Each course reads every tower's stone through the face
seam (seoul_stadium_wall_forks_faces.towers' outlines_at) at its shingle's mid-height and top and its raised tile's top;
a shingle whose band would come nearer than seoul_roof_edges.COPLANAR_SET to that stone is left out, and the shingle at
each side of the cut stops square to its chord COPLANAR_SET off the stone (cut_spans, kept), its tile riding on its
longest kept part. The tile scatter counts every shingle, cut or not, so the rest of the ring keeps its tiles.

The show lines (seoul_stadium_wall_strips, Tower white, one strip a sample):
- RING_LINE (item 55): under the ring beam's centre, seoul_stadium_wall_lines.LINE_W across and LINE_T deep, one strip
  per facet piece, from pier face to pier face (a fork saddle's faces too; inside the bay lines' rays elsewhere) and
  stopping wherever the arch beam comes within the line's depth of the ring beam's underside. A warm Kit.Light.Soffit
  on the ring beam's oak, facing down, every light_every facets, keeps the warm wash on the oak below (item 60).
- ARCH_LINE (item 56): under the arch beam's underside, seoul_stadium_wall_lines.BAND_H across centred in its depth and
  LINE_T deep, one strip per facet, inside the springs' rays.

API
- build(ctx, rec, plan, stones=None): every beam's rows; stones the towers' outlines_at (plan z -> plan polygons) the
  cap stops round, tower_stones(ctx) when None.
- tower_stones(ctx) -> [outlines_at]: each tower face's (seoul_stadium_wall_forks_faces.towers, loaded where read).
- cut_spans(k, band, polys, set_off) -> [(s0, s1)]: where along facet k (along()) a square cut across the band of
  apothems would come nearer than set_off to any of the polygons (archive metres), merged and sorted.
- kept(k, band, ends, spans) -> [Ends]: a cap piece's parts clear of those spans.
- light_every(plan) -> int: a Kit.Light.Soffit on the ring beam's oak every this many facets.
- is_pier_line(deg) -> bool: deg is one of seoul_stadium_wall_dims.pier_bearings().
- fork_bearings(ctx) -> the bearings a fork stands on (seoul_stadium_wall_forks', loaded where it is read).
- fork_saddles(ctx, plan) -> the fork bearings a fork saddle carries (seoul_stadium_wall_piers builds it).
- arch_beam_span(plan, fr, k) -> (s0, s1) or None: the arch beam's stretch on facet k (Frame(k, R_IN) places).

Units: archive metres and degrees (seoul_stadium_wall.Plan).
"""
from __future__ import annotations

import math
from typing import Any, Callable, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_roof_skin as rskin
import seoul_rows as rows
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_geom as geom
import seoul_stadium_wall as wall
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_grid as grid
import seoul_stadium_wall_lines as lines

Line = wall.Line
Point = wall.Point
Ends = tuple[Line, Line]
Span = tuple[float, float]
Polygon = Sequence[Point]
Stone = Callable[[float], Sequence[Polygon]]   # a tower face's outlines_at: plan z -> its stone's plan polygons
COS_H = math.cos(drum.HALF_FACET)
SHAPE = rows.FIELDS[rows.KEY_PARTS].index("shape")


def light_every(plan: wall.Plan) -> int:
    """Facets between the ring beam's warm lights: about seoul_roof_edges.LIGHT_PITCH apart."""
    chord = 2 * plan.ring_a[1] * math.tan(drum.HALF_FACET)
    return max(1, round(plan.m(redges.LIGHT_PITCH) / chord))


def fork_bearings(ctx: Any) -> tuple[float, ...]:
    import seoul_stadium_wall_forks as forks  # loaded here: the forks read the roof, which this module need not

    return forks.fork_bearings(ctx)


def fork_saddles(ctx: Any, plan: wall.Plan) -> tuple[float, ...]:
    """The fork bearings a bronze fork saddle carries (seoul_stadium_wall_piers): a fork's whose pier row is
    KIND_NONE while the arch beam's top at the bearing (the row's foot, the merge rule's own measure) stays more than
    seoul_stadium_drum.MIN_PIECE under the ring beam's underside, so neither a pier head nor the arch beam is under
    its plate."""
    forks = fork_bearings(ctx)
    return tuple(p.bearing for p in plan.table if p.kind == grid.KIND_NONE
                 and any(abs(wall.stadium.wrap(p.bearing - f)) < grid.ANGLE_EPS for f in forks)
                 and plan.ring_z[0] - plan.m(p.foot) > drum.MIN_PIECE)


def saddle_corners(plan: wall.Plan, deg: float, half: float) -> list[tuple[int, list[Point]]]:
    """A saddle's corners on each facet beside bearing deg (k, archive points): its side `half` across the bearing at
    the ring beam's inner and outer faces. Square to each facet, a saddle reaches its farthest of them along it, so it
    covers its width over the beam's depth (seoul_stadium_wall_piers builds it; the ring line stops at that face)."""
    sin_h = math.sin(drum.HALF_FACET)
    reach = (plan.ring_a[0] / COS_H - half * sin_h, plan.ring_a[1] / COS_H + half * sin_h)
    j = round((deg - dims.RING_PHASE) / drum.FACET_DEG)
    return [(k, [wall.at(deg, t, r) for r in reach]) for k, t in ((j - 1, -half), (j, half))]


def is_pier_line(deg: float) -> bool:
    off = (deg - wdims.PIER_PHASE_DEG) % wdims.PIER_PITCH_DEG
    return min(off, wdims.PIER_PITCH_DEG - off) < grid.ANGLE_EPS


def _quad(k: int, a: tuple[float, float], ends: Ends) -> list[Point]:
    """Facet k's band between apothems a, from line ends[0] to line ends[1]."""
    lo, hi = wall.chord_line(k, a[0]), wall.chord_line(k, a[1])
    return [wall.meet(lo, ends[0]), wall.meet(lo, ends[1]), wall.meet(hi, ends[1]), wall.meet(hi, ends[0])]


def _s(k: int, apothem: float, line: Line) -> float:
    """Where a line crosses facet k's chord at this apothem, along it."""
    return wall.along(k, wall.meet(wall.chord_line(k, apothem), line))


def _reveal_ends(plan: wall.Plan, k: int) -> Ends:
    """Facet k's length's ends, half a reveal off each bay line, parallel to its ray."""
    return (wall.offset_line(drum.theta(k), plan.reveal / 2), wall.offset_line(drum.theta(k + 1), -plan.reveal / 2))


def _core(ctx: Any, rec: wall.Record, plan: wall.Plan, j: int, r: tuple[float, float], z: tuple[float, float],
          sid: str) -> None:
    """The bronze core in bay line j's reveal: the beam's faces r (radii on the ray) and z, less CORE_INSET."""
    deg = drum.theta(j)
    st = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_CORE, rec.model(deg))
    c = plan.inset
    wall.ray_box(ctx, rec, deg, (-plan.reveal / 2, plan.reveal / 2), (r[0] + c, r[1] - c), (z[0] + c, z[1] - c), st,
                 wall.C_CORE)


# --- the ring beam ---------------------------------------------------------------------------------------------------
def _cap_ends(plan: wall.Plan, k: int, forks: tuple[float, ...]) -> Ends:
    """Facet k's cap: stopping at a fork base's end (BASE_HALF_ALONG off the fork's pier bearing, parallel to it) where
    a fork stands on the bay line, mitred on the bay line's ray elsewhere."""
    half = plan.m(wdims.BASE_HALF_ALONG)
    out = []
    for j, sign in ((k, 1.0), (k + 1, -1.0)):
        deg = drum.theta(j)
        fork = any(abs(wall.stadium.wrap(deg - f)) < grid.ANGLE_EPS for f in forks)
        out.append(wall.offset_line(deg, sign * half if fork else 0.0))
    return out[0], out[1]


def _cap(ctx: Any, rec: wall.Record, plan: wall.Plan, k: int, counters: list[int], forks: tuple[float, ...],
         stone: Sequence[Sequence[Polygon]]) -> None:
    """Facet k's cap: its shingle courses in pieces at most SHINGLE_MAX long, each kept clear of course c's tower
    stone (stone[c], archive polygons), a raised tile on one in TILE_MOD."""
    a0, a1 = plan.ring_a
    centre = (a0 + a1) / 2
    ends = _cap_ends(plan, k, forks)
    s0, s1 = _s(k, centre, ends[0]), _s(k, centre, ends[1])
    n = max(1, math.ceil((s1 - s0) / plan.m(wall.SHINGLE_MAX) - wall.EPS))
    cuts = [ends[0]] + [wall.perp_line(k, s0 + (s1 - s0) * i / n) for i in range(1, n)] + [ends[1]]
    sid = wall.HOUSE_ID % (wall.H_RING, k + 1)
    model = rec.model(drum.theta(k) + drum.FACET_DEG / 2)
    width = (a1 - a0) / wall.SHINGLE_COURSES
    lip = plan.m(rskin.RAISED_LIP)
    for c in range(wall.SHINGLE_COURSES):
        band = (a1 - (c + 1) * width, a1 - c * width)
        z = _course_z(plan, c)
        st = rec.style(wall.SKIN, wall.LOCKED, sid, wall.C_SHINGLE, model)
        spans = cut_spans(k, band, stone[c], plan.m(redges.COPLANAR_SET))
        for i in range(n):
            pieces = kept(k, band, (cuts[i], cuts[i + 1]), spans)
            for piece in pieces:
                wall.facet_quad(ctx, rec, _quad(k, band, piece), z, st, wall.C_SHINGLE)
            if len(pieces) > 0 and (counters[c] * rdims.TILE_A + c * rdims.TILE_B) % rdims.TILE_MOD == 0:
                _raised(ctx, rec, k, band, _longest(k, band, pieces),
                        (z[1], z[1] + plan.m(rdims.RAISED_PROUD)), lip,
                        rec.style(wall.SKIN, wall.TRIM, sid, wall.C_RAISED, model))
            counters[c] += 1


def _course_z(plan: wall.Plan, c: int) -> tuple[float, float]:
    """Course c's shingles' underside (the ring beam's top) and top: each course a shingle thicker than the one outside
    it."""
    return plan.ring_z[1], plan.ring_z[1] + (c + 1) * plan.m(rdims.SHINGLE_T)


def _course_heights(plan: wall.Plan, c: int) -> tuple[float, float, float]:
    """The heights course c reads the towers' stone at: its shingle's mid-height and top and its raised tile's top."""
    z = _course_z(plan, c)
    return (z[0] + z[1]) / 2, z[1], z[1] + plan.m(rdims.RAISED_PROUD)


def _raised(ctx: Any, rec: wall.Record, k: int, band: tuple[float, float], ends: Ends, z: tuple[float, float],
            lip: float, st: Any) -> None:
    """A raised tile on a shingle, inset `lip` from its edges, square to its chord."""
    lo = max(_s(k, band[0], ends[0]), _s(k, band[1], ends[0])) + lip
    hi = min(_s(k, band[0], ends[1]), _s(k, band[1], ends[1])) - lip
    if hi - lo < 2 * lip or band[1] - band[0] < 4 * lip:
        return
    inner = (band[0] + lip, band[1] - lip)
    wall.facet_quad(ctx, rec, _quad(k, inner, (wall.perp_line(k, lo), wall.perp_line(k, hi))), z, st, wall.C_RAISED)


def _arch_reach(plan: wall.Plan, k: int, floor: float) -> Optional[tuple[float, float]]:
    """The stretch of facet k (along()) where the arch beam's top passes `floor`, or None."""
    line = plan.arch.line(k)
    if line is None:
        return None
    sa, sb, za, zb = line
    fa, fb = za + plan.arch_h - floor, zb + plan.arch_h - floor
    if fa <= 0 and fb <= 0:
        return None
    fr = drum.Frame(k, drum.R_IN)
    lo, hi = sa, sb
    if fa <= 0:
        lo = sa + (sb - sa) * fa / (fa - fb)
    elif fb <= 0:
        hi = sa + (sb - sa) * fa / (fa - fb)
    return wall.along(k, fr.at(lo, 0.0)), wall.along(k, fr.at(hi, 0.0))


def _line_ends(plan: wall.Plan, k: int, saddles: tuple[float, ...]) -> Ends:
    """The ring beam's light line on facet k: from pier face to pier face, or a fork saddle's face, mitred on other
    bay lines."""
    out = []
    for j, sign in ((k, 1.0), (k + 1, -1.0)):
        deg = drum.theta(j)
        if any(abs(wall.stadium.wrap(deg - b)) < grid.ANGLE_EPS for b in saddles):
            corners = dict(saddle_corners(plan, deg, plan.m(wdims.BASE_HALF_ALONG)))
            places = [wall.along(k, p) for p in corners[j - 1 if sign < 0 else j]]
            out.append(wall.perp_line(k, max(places) if sign > 0 else min(places)))
            continue
        pier = plan.pier_at(deg)
        under = pier is not None and pier.kind != grid.KIND_ARRIVAL
        out.append(wall.offset_line(deg, sign * plan.w / 2 if under else 0.0))
    return out[0], out[1]


def _line_span(k: int, band: tuple[float, float], ends: Ends) -> tuple[float, float]:
    """A strip's places along facet k between two end lines, inside both over its band of apothems."""
    return max(_s(k, a, ends[0]) for a in band), min(_s(k, a, ends[1]) for a in band)


def _longest(k: int, band: Span, pieces: Sequence[Ends]) -> Ends:
    """The piece with the longest stretch across the whole band (the first of equals)."""
    spans = [_inner(k, band, e) for e in pieces]
    return pieces[max(range(len(pieces)), key=lambda i: spans[i][1] - spans[i][0])]


def _ring_line(ctx: Any, rec: wall.Record, plan: wall.Plan, k: int, saddles: tuple[float, ...]) -> None:
    a0, a1 = plan.ring_a
    centre = (a0 + a1) / 2
    band = (centre - plan.line_w / 2, centre + plan.line_w / 2)
    z = (plan.ring_z[0] - plan.line_t, plan.ring_z[0])
    s0, s1 = _line_span(k, band, _line_ends(plan, k, saddles))
    pieces = [(s0, s1)]
    gap = _arch_reach(plan, k, z[0])
    if gap is not None:
        pieces = [(s0, min(gap[0], s1)), (max(gap[1], s0), s1)]
    mid = drum.theta(k) + drum.FACET_DEG / 2
    for lo, hi in pieces:
        if hi - lo < drum.MIN_PIECE:
            continue
        x, y = wall.at(mid, (lo + hi) / 2, centre)
        rec.strips.add(lines.RING_LINE, math.degrees(math.atan2(y, x)) % wall.FULL_TURN, (z[0] + z[1]) / 2,
                       wall.ray_args(ctx, mid, (lo, hi), band, z))


def _first_box(rec: wall.Record, parts: Sequence[int]) -> Optional[int]:
    """The first box among parts (a light's host: its Bottom face faces down)."""
    for i in parts:
        if rec.w.part(i)[SHAPE] == rows.SHAPE_BOX:
            return i
    return None


def _ring(ctx: Any, rec: wall.Record, plan: wall.Plan, stones: Sequence[Stone]) -> None:
    every = light_every(plan)
    counters = [0] * wall.SHINGLE_COURSES
    stone = [_course_stone(ctx, stones, _course_heights(plan, c)) for c in range(wall.SHINGLE_COURSES)]
    r = (plan.ring_a[0] / COS_H, plan.ring_a[1] / COS_H)
    forks = fork_bearings(ctx)
    saddles = fork_saddles(ctx, plan)
    for k in range(dims.RING_FACETS):
        sid = wall.HOUSE_ID % (wall.H_RING, k + 1)
        model = rec.model(drum.theta(k) + drum.FACET_DEG / 2)
        st = rec.style(wall.OAK, wall.LOCKED, sid, wall.C_BEAM, model)
        oak = wall.facet_quad(ctx, rec, _quad(k, plan.ring_a, _reveal_ends(plan, k)), plan.ring_z, st, wall.C_BEAM)
        host = _first_box(rec, oak)
        if k % every == 0 and host is not None:
            rec.w.light(host, wall.LINE_LIGHT, wall.LINE_FACE, 0, 0, 0, wall.NO_COLOUR)
            rec.lights += 1
        _core(ctx, rec, plan, k, r, plan.ring_z, sid)
        _cap(ctx, rec, plan, k, counters, forks, stone)
        _ring_line(ctx, rec, plan, k, saddles)


# --- the cap round tower stone ---------------------------------------------------------------------------------------
def tower_stones(ctx: Any) -> list[Stone]:
    import seoul_stadium_wall_forks_faces as faces  # loaded here: the faces read the roof, which this module need not

    return [f.outlines_at for f in faces.towers(ctx)]


def _course_stone(ctx: Any, stones: Sequence[Stone], heights: Sequence[float]) -> list[list[Point]]:
    """Every tower's stone at these heights (archive metres), as archive polygons."""
    return [[wall.stadium.to_archive(ctx, p) for p in poly] for z in heights for at in stones for poly in at(ctx.z(z))]


def _half_planes(cons: Sequence[tuple[float, float]]) -> Optional[Span]:
    """The s with alpha * s + beta >= 0 for every (alpha, beta), or None."""
    lo, hi = -math.inf, math.inf
    for alpha, beta in cons:
        if alpha == 0.0:
            if beta < 0:
                return None
        elif alpha > 0:
            lo = max(lo, -beta / alpha)
        else:
            hi = min(hi, -beta / alpha)
    return (lo, hi) if lo <= hi else None


def _capsule_cut(p: Point, q: Point, r: float, c: float) -> list[Span]:
    """Where the line a = c comes within r of segment pq (points as (s, a)): its end circles' and its body's spans."""
    out = []
    for e in (p, q):
        h = r * r - (c - e[1]) ** 2
        if h >= 0:
            out.append((e[0] - math.sqrt(h), e[0] + math.sqrt(h)))
    length = math.hypot(q[0] - p[0], q[1] - p[1])
    if length > 0:
        u = ((q[0] - p[0]) / length, (q[1] - p[1]) / length)
        along0 = (c - p[1]) * u[1] - p[0] * u[0]     # (X - p).u = u0 s + along0, X = (s, c)
        across0 = (c - p[1]) * u[0] + p[0] * u[1]    # (X - p).n = -u1 s + across0, n = (-u1, u0)
        body = _half_planes(((u[0], along0), (-u[0], length - along0), (-u[1], across0 + r), (u[1], r - across0)))
        if body is not None:
            out.append(body)
    return out


def _edge_span(p: Point, q: Point, band: Span, r: float) -> Optional[Span]:
    """Where along the chord a square cut across the band (apothems) comes within r of segment pq ((s, a) points): the
    reach of the segment's r-capsule inside the band, from its sides and its ends' own extremes."""
    xs = [x for c in band for sp in _capsule_cut(p, q, r, c) for x in sp]
    xs += [e[0] + side * r for e in (p, q) if band[0] <= e[1] <= band[1] for side in (-1.0, 1.0)]
    return (min(xs), max(xs)) if len(xs) > 0 else None


def _chords(pts: Sequence[Point], c: float) -> list[Span]:
    """Where the line a = c runs inside the polygon ((s, a) points)."""
    xs = sorted(p[0] + (c - p[1]) * (q[0] - p[0]) / (q[1] - p[1])
                for p, q in zip(list(pts[-1:]) + list(pts[:-1]), pts) if (p[1] > c) != (q[1] > c))
    return [(xs[i], xs[i + 1]) for i in range(0, len(xs) - 1, 2)]


def _merge(spans: Sequence[Span]) -> list[Span]:
    out: list[Span] = []
    for lo, hi in sorted(spans):
        if len(out) > 0 and lo <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], hi))
        else:
            out.append((lo, hi))
    return out


def cut_spans(k: int, band: Span, polys: Sequence[Polygon], set_off: float) -> list[Span]:
    """Where along facet k (along()) a cut square to its chord across the band of apothems comes nearer than set_off
    to any polygon (archive metres): inside one, or within set_off of its edges. Merged and sorted."""
    n = wall.unit(drum.theta(k) + drum.FACET_DEG / 2)
    spans: list[Span] = []
    for poly in polys:
        pts = [(wall.along(k, p), p[0] * n[0] + p[1] * n[1]) for p in poly]
        if min(a for _, a in pts) > band[1] + set_off or max(a for _, a in pts) < band[0] - set_off:
            continue
        spans += _chords(pts, band[0])
        for p, q in zip(pts[-1:] + pts[:-1], pts):
            sp = _edge_span(p, q, band, set_off)
            if sp is not None:
                spans.append(sp)
    return _merge(spans)


def _inner(k: int, band: Span, ends: Ends) -> Span:
    """A piece's stretch along facet k where it spans the whole band: inside both its end lines."""
    return max(_s(k, a, ends[0]) for a in band), min(_s(k, a, ends[1]) for a in band)


def _longest(k: int, band: Span, pieces: Sequence[Ends]) -> Ends:
    """The piece with the longest stretch across the whole band (the first of equals)."""
    spans = [_inner(k, band, e) for e in pieces]
    return pieces[max(range(len(pieces)), key=lambda i: spans[i][1] - spans[i][0])]


def kept(k: int, band: Span, ends: Ends, spans: Sequence[Span]) -> list[Ends]:
    """A cap piece between end lines `ends` on facet k, kept clear of the cut spans (cut_spans): the piece itself where
    no span reaches it; else each stretch between spans, from the piece's own end or square to the chord at a span's
    end, inside the piece's own ends over the band, any under seoul_stadium_drum.MIN_PIECE left out."""
    reach = (min(_s(k, a, ends[0]) for a in band), max(_s(k, a, ends[1]) for a in band))
    hits = [sp for sp in spans if sp[0] < reach[1] and sp[1] > reach[0]]
    if len(hits) == 0:
        return [ends]
    inner = _inner(k, band, ends)
    out: list[Ends] = []
    start, at = ends[0], inner[0]
    for lo, hi in hits:
        stop = min(lo, inner[1])
        if stop - at >= drum.MIN_PIECE:
            out.append((start, wall.perp_line(k, stop)))
        at = max(at, hi)
        start = wall.perp_line(k, at)
    if inner[1] - at >= drum.MIN_PIECE:
        out.append((start, ends[1]))
    return out


# --- the joint beams -------------------------------------------------------------------------------------------------
def _joint(ctx: Any, rec: wall.Record, plan: wall.Plan, j: wall.Joint) -> None:
    k0 = drum.facet_of(j.deg0)
    k1 = drum.facet_of(j.deg1 - grid.ANGLE_EPS)
    count = (k1 - k0) % dims.RING_FACETS + 1
    a = (plan.joint_r[0] * COS_H, plan.joint_r[1] * COS_H)
    z = (j.z0, j.z1)
    sid = wall.HOUSE_ID % (wall.H_JOINT, j.number)
    for n in range(count):
        k = (k0 + n) % dims.RING_FACETS
        model = rec.model(drum.theta(k) + drum.FACET_DEG / 2)
        rev = _reveal_ends(plan, k)
        ends = (j.end0 if n == 0 else rev[0], j.end1 if n == count - 1 else rev[1])
        wall.facet_quad(ctx, rec, _quad(k, a, ends), z, rec.style(wall.OAK, wall.LOCKED, sid, wall.C_BEAM, model),
                        wall.C_BEAM)
        if n > 0:
            _core(ctx, rec, plan, k, plan.joint_r, z, sid)


# --- the arch beam ---------------------------------------------------------------------------------------------------
def _z(line: tuple[float, float, float, float], s: float) -> float:
    sa, sb, za, zb = line
    return za + (zb - za) * (s - sa) / (sb - sa)


def _arch_rho(plan: wall.Plan, a: tuple[float, float]) -> tuple[float, float]:
    """Apothems a as offsets out from Frame(k, R_IN)'s chord."""
    base = drum.R_IN * COS_H
    return a[0] - base, a[1] - base


def _arch_piece(ctx: Any, rec: wall.Record, plan: wall.Plan, fr: drum.Frame, line: tuple[float, float, float, float],
                s: tuple[float, float], st: Any) -> None:
    """The oak length over s on facet fr: its underside on the line, its top ARCH_BEAM_H up or at the ring beam's
    underside, whichever is lower."""
    rho = _arch_rho(plan, plan.ring_a)
    ceiling = plan.ring_z[0]
    za, zb = _z(line, s[0]), _z(line, s[1])
    before = len(rec.parts)
    if max(za, zb) + plan.arch_h <= ceiling:
        drum.parallelogram(ctx, rec, fr, (s[0], s[1], za, zb), 0.0, plan.arch_h, rho, st)
        wall.note(rec, before, wall.C_BEAM)
        return
    poly = [(s[0], za), (s[1], zb)]
    tops = [(s[1], min(zb + plan.arch_h, ceiling))]
    fa, fb = za + plan.arch_h - ceiling, zb + plan.arch_h - ceiling
    if (fa < 0) != (fb < 0):
        tops.append((s[0] + (s[1] - s[0]) * fa / (fa - fb), ceiling))
    tops.append((s[0], min(za + plan.arch_h, ceiling)))
    poly += tops
    traps = geom.strip_fill(poly)
    drum.plane_pieces(ctx, rec, fr, [p for t in traps for p in geom.trapezoid_pieces(t)], rho[0], rho[1], st)
    wall.note(rec, before, wall.C_BEAM)


def _spring_cut(arch: drum.Arch, fr: drum.Frame, k: int, s: tuple[float, float],
                rho: tuple[float, float]) -> tuple[float, float]:
    """A spring facet's stretch kept inside the rays through the arch's springs over the member's depth rho, so its
    square end never reaches past them (into a tower's crescent, where a spring sits on a joint's edge)."""
    lo, hi = s
    if k == arch.k0:
        lo = max([lo] + [fr.ray_s(r, arch.spring_degs[0]) for r in rho])
    if k == arch.k1:
        hi = min([hi] + [fr.ray_s(r, arch.spring_degs[1]) for r in rho])
    return lo, hi


def arch_beam_span(plan: wall.Plan, fr: drum.Frame, k: int) -> Optional[tuple[float, float]]:
    """The arch beam's stretch on facet k (Frame(k, R_IN) places, inside the springs' rays over its depth), or None
    off the arch."""
    line = plan.arch.line(k)
    if line is None:
        return None
    return _spring_cut(plan.arch, fr, k, (line[0], line[1]), _arch_rho(plan, plan.ring_a))


def _arch_line(ctx: Any, rec: wall.Record, plan: wall.Plan, fr: drum.Frame, k: int,
               line: tuple[float, float, float, float], rho: tuple[float, float]) -> None:
    """Facet k's ARCH_LINE strip: under the underside, inside the springs' rays, its corners inside the facet's piece
    of the line."""
    sa, sb = _spring_cut(plan.arch, fr, k, (line[0], line[1]), rho)
    za, zb = _z(line, sa), _z(line, sb)
    alpha = math.atan2(zb - za, sb - sa)
    lt = plan.line_t
    length = (sb - sa - 2 * lt * abs(math.sin(alpha))) / math.cos(alpha)
    if length < drum.MIN_PIECE:
        return
    u = (math.cos(alpha), math.sin(alpha))
    c = ((sa + sb) / 2 + lt / 2 * u[1], (za + zb) / 2 - lt / 2 * u[0])
    x, y = fr.at(c[0], (rho[0] + rho[1]) / 2)
    rec.strips.add_arch(math.degrees(math.atan2(y, x)) % wall.FULL_TURN, plan.arch.spring_degs[1],
                        drum.plane_box(ctx, fr, c, u, length, lt, rho[0], rho[1]))


def _arch(ctx: Any, rec: wall.Record, plan: wall.Plan) -> None:
    arch = plan.arch
    g = plan.reveal
    centre = (plan.ring_a[0] + plan.ring_a[1]) / 2
    bh = plan.m(lines.BAND_H)
    light_rho = _arch_rho(plan, (centre - bh / 2, centre + bh / 2))
    for k in range(arch.k0, arch.k1 + 1):
        line = arch.line(k)
        if line is None:
            continue
        fr = drum.Frame(k % dims.RING_FACETS, drum.R_IN)
        sid = wall.HOUSE_ID % (wall.H_ARCH, k + 1)
        model = rec.model(drum.theta(k) + drum.FACET_DEG / 2)
        beam = _spring_cut(arch, fr, k, (line[0] + (g / 2 if k > arch.k0 else 0.0),
                                         line[1] - (g / 2 if k < arch.k1 else 0.0)), _arch_rho(plan, plan.ring_a))
        _arch_piece(ctx, rec, plan, fr, line, beam, rec.style(wall.OAK, wall.LOCKED, sid, wall.C_BEAM, model))
        _arch_line(ctx, rec, plan, fr, k, line, light_rho)
        if k > arch.k0:
            _arch_core(ctx, rec, plan, k, sid)


def _arch_core(ctx: Any, rec: wall.Record, plan: wall.Plan, j: int, sid: str) -> None:
    """The core in bay line j's reveal between the arch's lengths on facets j - 1 and j."""
    arch, g = plan.arch, plan.reveal
    left, right = arch.line(j - 1), arch.line(j)
    if left is None or right is None:
        return
    bottoms = (_z(left, left[1] - g / 2), _z(right, right[0] + g / 2))
    ceiling = plan.ring_z[0]
    tops = (min(bottoms[0] + plan.arch_h, ceiling), min(bottoms[1] + plan.arch_h, ceiling))
    r = (plan.ring_a[0] / COS_H, plan.ring_a[1] / COS_H)
    _core(ctx, rec, plan, j, r, (max(bottoms), min(tops)), sid)


def build(ctx: Any, rec: wall.Record, plan: wall.Plan, stones: Optional[Sequence[Stone]] = None) -> None:
    _ring(ctx, rec, plan, tower_stones(ctx) if stones is None else stones)
    for j in plan.joints:
        _joint(ctx, rec, plan, j)
    _arch(ctx, rec, plan)
