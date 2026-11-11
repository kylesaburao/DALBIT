"""The stadium wall's forks, the tie's checks (brief 59 item 5): seoul_stadium_wall_forks.checks' lines on the bronze
tie through the crossings (seoul_stadium_wall_forks_tie), on the built rows (the Stadium section's tables and, once
they have run, the Roof's and the Towers' in ctx.tables), never a rebuild of the rows. Plan studs.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_test.py (with the forks module's)

API
    tie_lines(ctx, tables, lay) -> [(passed, message)]:
    - on its axis: every crossing's centre within FIT_TOL of the axis of each tie piece that ends at it (42 of 42);
    - the plates enclose it: every corner of a piece's end and wedges at a crossing inside both node plates' outline and
      between their inner faces (the largest reach past the outline; INFO the largest reach against the plates' half
      side, and the widest sliver left at an end's corners, seoul_stadium_wall_forks_tie.open_corner);
    - each end run's shoe on its tower's face (seoul_stadium_wall_forks_faces.towers): the plate's back (its corners,
      edges' middles and centre) on or outside the face's outline at each point's height and off its stone
      (TowerFace.distance), at least COPLANAR_SET off each less FIT_TOL (INFO the widest gap there, the facet's lean),
      its four caps square to it, seated on its front and inside it, and the run's end touching its seat;
    - the end runs apart: no two end runs' axes (each from its end crossing's centre to its square end on the seat)
      nearer each other than the tie's depth TIE_H (seoul_stadium_wall_forks_land.segment_gap);
    - no clash: no row of the tie, the node plates (with their tabs) or the packed plates (split round it)
      interpenetrates another row of the table (seoul_stadium_checks.solids at PENETRATION_TOL) or shares a face plane
      with one (coplanar);
    - clear of the lights: every tie row LINE_REVEAL off the forks' white strips and uplight housings;
    - once the Roof section has run: every tie row more than JOINT_TOL off every Roof row, and LINE_REVEAL (less the
      rows' rounding FIT_TOL) off the mouth edge beams' and the return's light lines, fills and housings and off the
      space FRONT_DEPTH under each of their Soffit-lit strips; PENDING before;
    - once the Towers section has run: every tie row more than JOINT_TOL off every Towers row; PENDING before.
"""
from __future__ import annotations

import collections
import math
from typing import Any, Sequence

import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_wall_forks as forks
import seoul_stadium_wall_forks_checks as fc
import seoul_stadium_wall_forks_faces as faces
import seoul_stadium_wall_forks_geom as geom
import seoul_stadium_wall_forks_land as landing
import seoul_stadium_wall_forks_tie as tie

Check = tuple[bool, str]
INFO = fc.INFO
PREFIX = fc.PREFIX + "tie: "
TIE_STEM = forks.TIE_ID.split("%")[0]
TIE_PARTS = (forks.FAMILY.TIE, forks.FAMILY.TIE_FILL, forks.FAMILY.TIE_SHOE, forks.FAMILY.TIE_SEAT)
TOWERS = "Towers"                                # seoul_plan.SECTIONS' key
RETURN_PREFIX = redges.MODEL_RETURN.split("%")[0]
SHOE_CAPS = len(tie.EDGE_SIGNS)
FIT_TOL = redges.FIT_TOL
MAX_LISTED = fc.MAX_LISTED


def tie_rows(dec: fc.Decoded, fam: dict[str, list[int]]) -> list[int]:
    """Every row of the tie: its pieces, wedges, shoes' plates and seats and their caps."""
    out = [i for c in TIE_PARTS for i in fam.get(c, [])]
    return sorted(out + [i for i in fam.get(forks.FAMILY.BOLT, []) if dec.meta(i)[fc.META_SOURCE].startswith(TIE_STEM)])


def piece_ids(lay: Any) -> list[tuple[str, Any, Any]]:
    """(source id, tie, piece) in the build's order (seoul_stadium_wall_forks.emit)."""
    out, n = [], 1
    for beam in lay.beams:
        for t in [t for t in lay.ties if t.key == beam.key]:
            out += [(forks.TIE_ID % (n + k), t, p) for k, p in enumerate(t.pieces)]
            n += len(t.pieces)
    return out


def tie_lines(ctx: Any, tables: dict[str, Any], lay: Any) -> list[Check]:
    dec = fc.Decoded(tables)
    fam = fc.family_rows(dec)
    mine = tie_rows(dec, fam)
    if not mine:
        return [(False, PREFIX + "no tie row in a %s model" % forks.FAMILY.MODEL_PREFIX)]
    ids = piece_ids(lay)
    by_sid = fc._by_source(dec, mine)
    return (_axis_lines(dec, lay, ids, by_sid) + _enclose_lines(dec, fam, lay, ids, by_sid)
            + _flush_lines(lay) + _face_lines(ctx, dec, lay, ids, by_sid) + _apart_lines(lay)
            + _clash_lines(dec, mine + fam.get(forks.FAMILY.NODE_PLATE, []) + fam.get(forks.FAMILY.PACKED_PLATE, []))
            + _light_lines(dec, fam, mine) + _roof_lines(ctx, dec, mine) + _tower_lines(ctx, dec, mine))


def _component(dec: fc.Decoded, idx: Sequence[int], component: str) -> list[int]:
    return [i for i in idx if dec.meta(i)[fc.META_COMPONENT] == component]


def _long_axis(dec: fc.Decoded, i: int) -> tuple[fc.Pt, fc.Pt]:
    c, ax, size = fc._axes(dec, i)
    return c, ax[max(range(3), key=lambda k: size[k])]


def _axis_lines(dec: fc.Decoded, lay: Any, ids: list[tuple[str, Any, Any]], by_sid: dict[str, list[int]]
                ) -> list[Check]:
    """Each crossing's centre on the axis of every piece ending at it."""
    off: dict[int, float] = collections.defaultdict(float)
    seen: dict[int, int] = collections.Counter()
    for sid, _, piece in ids:
        bars = _component(dec, by_sid.get(sid, []), forks.FAMILY.TIE)
        for j in piece.nodes:
            if j == forks.NO_NODE:
                continue
            seen[j] += 1
            gap = math.inf if len(bars) != 1 else fc._off_line(lay.crossings[j].centre, *_long_axis(dec, bars[0]))
            off[j] = max(off[j], gap)
    want = sum(len(t.nodes) for t in lay.ties)
    on = [j for j in off if off[j] <= FIT_TOL and seen[j] == 2]
    worst = max(off.values(), default=math.inf)
    return [(len(on) == want == len(lay.crossings),
             PREFIX + "on its axis through every crossing's centre: %d of %d crossings (of %d) with both pieces' axes "
             "through it, the furthest off %.2e (at most FIT_TOL %g)" % (len(on), want, len(lay.crossings), worst,
                                                                       FIT_TOL))]


Frame = tuple[fc.Pt, list[fc.Pt], list[float], int]   # a plate row's centre, axes, sizes and its normal's axis


def _plate_sides(dec: fc.Decoded, fam: dict[str, list[int]], centre: Sequence[float], n: Sequence[float], sid: str
                 ) -> list[list[Frame]]:
    """A crossing's node plates (with their tabs) grouped by the lattice face they lie on: each row's axis most nearly
    along the pair's normal n is its thickness."""
    sides: dict[bool, list[Frame]] = collections.defaultdict(list)
    for i in fam.get(forks.FAMILY.NODE_PLATE, []):
        if dec.meta(i)[fc.META_SOURCE] != sid:
            continue
        c, ax, size = fc._axes(dec, i)
        k = max(range(3), key=lambda q: abs(fc._dot(ax[q], n)))
        sides[fc._dot([c[m] - centre[m] for m in range(3)], n) > 0].append((c, ax, size, k))
    return list(sides.values())


def _end_points(dec: fc.Decoded, idx: Sequence[int], centre: Sequence[float], piece_len: float) -> list[fc.Pt]:
    """A piece's rows' corners at the end next to centre: its bar's four end corners nearest it and every corner of
    the fills (half blocks and wedges) whose middle is nearer it than half the piece."""
    out: list[fc.Pt] = []
    for i in idx:
        pts = rows.corners(dec.parts[i - 1])
        comp = dec.meta(i)[fc.META_COMPONENT]
        if comp == forks.FAMILY.TIE:
            out += sorted(pts, key=lambda p: math.dist(p, centre))[:len(tie.EDGE_SIGNS)]
        elif comp == forks.FAMILY.TIE_FILL:
            mid = [sum(p[k] for p in pts) / len(pts) for k in range(3)]
            if math.dist(mid, centre) < piece_len / 2:
                out += pts
    return out


def _past(p: Sequence[float], plate: Frame) -> tuple[float, float]:
    """How far p stands past the plate's outline in its plane, and its farthest reach along the plate's sides from the
    plate's centre."""
    c, ax, size, k = plate
    q = [p[m] - c[m] for m in range(3)]
    side = [abs(fc._dot(q, ax[m])) for m in range(3) if m != k]
    half = [size[m] / 2 for m in range(3) if m != k]
    return max(s - h for s, h in zip(side, half)), max(side)


def _enclose_lines(dec: fc.Decoded, fam: dict[str, list[int]], lay: Any, ids: list[tuple[str, Any, Any]],
                   by_sid: dict[str, list[int]]) -> list[Check]:
    """Each piece's end and fills at a crossing inside the node plates' outline on both faces and between them."""
    past, reach, outside, short = 0.0, 0.0, 0.0, []
    for sid, _, piece in ids:
        length = math.dist(piece.p0, piece.p1)
        for j in piece.nodes:
            if j == forks.NO_NODE:
                continue
            centre = lay.crossings[j].centre
            sides = _plate_sides(dec, fam, centre, lay.pairs[j].n, forks.NODE_ID % (j + 1))
            if len(sides) != 2:
                short.append(j)
                continue
            for p in _end_points(dec, by_sid.get(sid, []), centre, length):
                for plates in sides:
                    got = [_past(p, plate) for plate in plates]
                    past = max(past, min(g[0] for g in got))
                    c, ax, size, k = plates[0]
                    normal = ax[k] if fc._dot([c[m] - centre[m] for m in range(3)], ax[k]) > 0 else \
                        tuple(-x for x in ax[k])
                    inner = fc._dot([c[m] - centre[m] for m in range(3)], normal) - size[k] / 2
                    outside = max(outside, fc._dot([p[m] - centre[m] for m in range(3)], normal) - inner)
                reach = max(reach, max(_past(p, plates[0])[1] for plates in sides))
    return [(len(short) == 0 and past <= FIT_TOL and outside <= FIT_TOL,
             PREFIX + "the node plates enclose its section: every piece's end and fills at a crossing inside the "
             "node plates' outline on both faces (the largest reach past it %.4f) and between them (furthest past an "
             "inner face %.4f), at most FIT_TOL %g (%d crossings without plates on both faces: %s)" % (
                 past, outside, FIT_TOL, len(short), short[:MAX_LISTED])),
            (INFO, PREFIX + "the farthest an end reaches along a node plate's sides from its centre %.3f, against its "
             "half side %.3f: the plates grow tabs past it" % (reach, geom.NODE_SIDE / 2))]


def _flush_lines(lay: Any) -> list[Check]:
    """INFO: the widest sliver left at a piece's end corners against its node (the depth axis can't lie in both the
    branches' face planes)."""
    worst, where = 0.0, -1
    for t in lay.ties:
        for j in t.nodes:
            solids = forks.node_solids(lay, j)
            for piece in t.pieces:
                for k, end in zip(piece.nodes, piece.ends):
                    if k != j or end is None:
                        continue
                    gap = tie.open_corner(piece.lines[piece.nodes.index(k)], end, solids)
                    if gap > worst:
                        worst, where = gap, j
    return [(INFO, PREFIX + "the widest sliver left open at a piece's end corners against its node %.3f (crossing %d)"
             % (worst, where + 1))]


def _face_lines(ctx: Any, dec: fc.Decoded, lay: Any, ids: list[tuple[str, Any, Any]],
                by_sid: dict[str, list[int]]) -> list[Check]:
    """Each end run's shoe on its tower's face, its caps square and seated, the run's end on its seat."""
    face_of = {f.key: f for f in faces.towers(ctx)}
    shoes = [(sid, t, piece) for sid, t, piece in ids if forks.NO_NODE in piece.nodes]
    inside, touch, lean, tilt, cap_off, apart_, n_caps, n_plates = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0
    stone_in, stone_touch = 0.0, 0.0
    for sid, t, piece in shoes:
        k = 0 if piece.nodes[0] == forks.NO_NODE else 1
        key, shoe = t.shoes[k]
        idx = by_sid.get(sid, [])
        plates = _component(dec, idx, forks.FAMILY.TIE_SHOE)
        seats = _component(dec, idx, forks.FAMILY.TIE_SEAT)
        bars = _component(dec, idx, forks.FAMILY.TIE)
        caps = _component(dec, idx, forks.FAMILY.BOLT)
        n_plates += len(plates)
        for i in plates:
            c, ax, size = fc._axes(dec, i)
            m = min(range(3), key=lambda q: size[q])
            f = ax[m] if fc._dot(ax[m], shoe.face.out) > 0 else tuple(-x for x in ax[m])
            back = [c[q] - f[q] * size[m] / 2 for q in range(3)]
            spans = [(ax[q], size[q]) for q in range(3) if q != m]
            pts = [tuple(back[r] + i0 * spans[0][0][r] * spans[0][1] / 2 + j0 * spans[1][0][r] * spans[1][1] / 2
                         for r in range(3)) for i0 in (-1.0, 0.0, 1.0) for j0 in (-1.0, 0.0, 1.0)]
            gaps = [tie.outlines_distance(face_of[key].outlines_at(p[2]), (p[0], p[1])) for p in pts]
            stone = [face_of[key].distance(p) for p in pts]
            inside = max(inside, -min(gaps))
            touch = max(touch, tie.SET - min(gaps))
            lean = max(lean, max(gaps))
            stone_in = max(stone_in, -min(stone))
            stone_touch = max(stone_touch, tie.SET - min(stone))
            front = fc._dot(c, f) + size[m] / 2
            for j in caps:
                cc, cax, csize = fc._axes(dec, j)
                n_caps += 1
                tilt = max(tilt, 1.0 - abs(fc._dot(cax[0], f)))
                low = fc._dot(cc, f) - csize[0] / 2
                within = max(abs(fc._dot([cc[r] - c[r] for r in range(3)], a)) + csize[1] / 2 - s / 2 for a, s in spans)
                cap_off = max(cap_off, abs(low - front), within)
        if len(bars) == 1 and len(seats) == 1:
            run, seat = fc._solids(dec, bars, forks.STADIUM), fc._solids(dec, seats, forks.STADIUM)
            apart_ = max(apart_, fc.least_distance(run, seat, 1.0))
        else:
            apart_ = math.inf
    return [(n_plates == len(shoes) == 2 * len(lay.ties) and touch <= FIT_TOL,
             PREFIX + "every end run's shoe on its tower's face: %d plates of %d runs, none inside the outline "
             "(deepest inside %.4f), each at least COPLANAR_SET %g off it (nearer by at most %.4f, FIT_TOL %g; the "
             "facade trim it also keeps off is the Towers rows' check)" % (
                 n_plates, len(shoes), inside, tie.SET, touch, FIT_TOL)),
            (n_plates == len(shoes) and stone_touch <= FIT_TOL,
             PREFIX + "every end run's shoe plate off its tower's stone (TowerFace.distance at the plate's back, %d "
             "plates): none inside it (deepest inside %.4f), each at least COPLANAR_SET %g off it (nearer by at most "
             "%.4f, FIT_TOL %g)" % (n_plates, stone_in, tie.SET, stone_touch, FIT_TOL)),
            (INFO, PREFIX + "the widest gap behind a shoe's plate to its tower's face %.3f (the facet's lean over the "
             "plate)" % lean),
            (n_caps == SHOE_CAPS * n_plates and tilt <= FIT_TOL and cap_off <= FIT_TOL,
             PREFIX + "every shoe plate's %d bolt caps (%d) square to it (the most tilted %.2e), seated on its front "
             "and inside it (furthest off %.4f)" % (SHOE_CAPS, n_caps, tilt, cap_off)),
            (apart_ <= forks.JOINT_TOL, PREFIX + "every end run's square end on its seat's face (the widest gap %.4f, "
             "at most JOINT_TOL %g)" % (apart_, forks.JOINT_TOL))]


def end_axes(lay: Any) -> list[tuple[str, fc.Pt, fc.Pt]]:
    """Each end run's axis, (mouth and tower, its end crossing's centre, its square end on the seat)."""
    out = []
    for t in lay.ties:
        for j, (key, shoe) in zip((t.nodes[0], t.nodes[-1]), t.shoes):
            out.append(("%s at %s" % (t.key, key), lay.crossings[j].centre, shoe.end))
    return out


def _apart_lines(lay: Any) -> list[Check]:
    """No two end runs' axes nearer each other than the tie's depth."""
    axes = end_axes(lay)
    pairs = [(landing.segment_gap(a0, a1, b0, b1), na, nb) for i, (na, a0, a1) in enumerate(axes)
             for nb, b0, b1 in axes[i + 1:]]
    least, na, nb = min(pairs, default=(math.inf, "", ""))
    return [(least >= tie.TIE_H, PREFIX + "no two end runs' axes nearer each other than the tie's depth TIE_H %g "
             "(least %.3f, %s and %s, of %d runs)" % (tie.TIE_H, least, na, nb, len(axes)))]


def _clash_lines(dec: fc.Decoded, mine: Sequence[int]) -> list[Check]:
    """No row of mine (the tie's, and the node plates and packs it grows and splits) interpenetrating or sharing a face
    plane with any row of the table."""
    ours = set(mine)
    deep = [o for o in sc.solids(dec.parts, rows.corners)["offenders"] if o[0] in ours or o[1] in ours]
    flat = [o for o in sc.coplanar(dec.parts, rows.corners)["offenders"] if o[0] in ours or o[1] in ours]

    def named(found: Sequence[tuple[int, int, float]]) -> list[str]:
        return ["%s/%s %.4f" % (dec.meta(i)[fc.META_COMPONENT], dec.meta(j)[fc.META_COMPONENT], v)
                for i, j, v in found[:MAX_LISTED]]

    return [(len(deep) == 0, PREFIX + "no row of the tie, the node plates or the packs reaches into another row past "
             "PENETRATION_TOL %g (%d: %s)" % (sc.PENETRATION_TOL, len(deep), named(deep))),
            (len(flat) == 0, PREFIX + "no row of the tie, the node plates or the packs shares a face plane with "
             "another (%d: %s)" % (len(flat), named(flat)))]


def _light_lines(dec: fc.Decoded, fam: dict[str, list[int]], mine: Sequence[int]) -> list[Check]:
    """Every tie row LINE_REVEAL off the white strips and the forks' uplight housings."""
    ours = fc._solids(dec, mine, forks.STADIUM)
    out = []
    for comp, what in ((forks.FAMILY.LINE_STRIP, "white strips"), (forks.FAMILY.UPLIGHT, "uplight housings")):
        lit = fc._solids(dec, fam.get(comp, []), forks.STADIUM)
        d = fc.least_distance(ours, lit, forks.REACH)
        out.append((d >= forks.LINE_REVEAL, PREFIX + "clear of the forks' %s by LINE_REVEAL %g (least %.4f over %d)"
                    % (what, forks.LINE_REVEAL, d, len(lit))))
    return out


def _roof_lines(ctx: Any, dec: fc.Decoded, mine: Sequence[int]) -> list[Check]:
    roof_tables = getattr(ctx, "tables", {}).get(forks.ROOF, {})
    if not roof_tables:
        return [(True, PREFIX + "%s the tie against the roof: the Roof section hasn't run" % forks.PENDING)]
    rf = fc.Decoded(roof_tables)
    edges = set(rf.select(forks.MOUTH_PREFIX)) | set(rf.select(RETURN_PREFIX))
    ours = fc._solids(dec, mine, forks.STADIUM)
    every = fc._solids(rf, range(1, len(rf.parts) + 1), forks.ROOF)
    line = fc._solids(rf, [i for i in edges if rf.meta(i)[fc.META_COMPONENT] in fc.LINE_COMPONENTS], forks.ROOF)
    lit = fc._fronts(rf, edges)
    off_all = fc.least_distance(ours, every, forks.REACH)
    off_line = fc.least_distance(ours, line, forks.REACH)
    off_front = fc.least_distance(ours, lit, forks.REACH)
    need = forks.LINE_REVEAL - FIT_TOL
    return [(off_all > forks.JOINT_TOL, PREFIX + "more than JOINT_TOL %g off every Roof row (least %.4f over %d)" % (
                forks.JOINT_TOL, off_all, len(every))),
            (off_line >= need and off_front >= need,
             PREFIX + "LINE_REVEAL %g, less the rows' rounding %g, off the mouths' and the return's light lines, fills "
             "and housings (least %.4f over %d) and off the space %g under each Soffit-lit strip (least %.4f over %d)"
             % (forks.LINE_REVEAL, FIT_TOL, off_line, len(line), forks.FRONT_DEPTH, off_front, len(lit)))]


def _tower_lines(ctx: Any, dec: fc.Decoded, mine: Sequence[int]) -> list[Check]:
    tw_tables = getattr(ctx, "tables", {}).get(TOWERS, {})
    if not tw_tables:
        return [(True, PREFIX + "%s the tie against the towers' rows: the Towers section hasn't run (its shoes are "
                 "checked on the towers' outlines above)" % forks.PENDING)]
    tw = fc.Decoded(tw_tables)
    towers = fc._solids(tw, range(1, len(tw.parts) + 1), TOWERS)
    off = fc.least_distance(fc._solids(dec, mine, forks.STADIUM), towers, forks.REACH)
    return [(off > forks.JOINT_TOL, PREFIX + "against the towers' rows: every tie row more than JOINT_TOL %g off "
             "them (least %.4f)" % (forks.JOINT_TOL, off))]
