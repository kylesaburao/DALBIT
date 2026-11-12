#!/usr/bin/env python3
"""The tower kit's show lines (studio/context/seoul_towerkit_show.py) on a real ShowRuns over a scratch RowWriter:
GUST's 560 x 430 foot outline chamfered 15% (brief 60 item 6), an eave ring round it at 680, and a made-up tower's
worth of rings and chamfer paths given out of order to show(). Each check names the failure it catches. The roles
aren't in seoul_show_runs.TOWER_RUNS yet (b2 adds them in the core switch), so ids are validated without `expected`.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_show_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Sequence

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_show_runs as SRUN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_lines as LN  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-6                    # studs: float agreement (the writer's rows, unrounded)
MEET_TOL = 0.01               # studs: two segments' back edges this close meet (the seoul_rows tables' places)
AREA_TOL = 1e-4               # square studs: two faces sharing less than this share no area
CENTRE = (100.0, 50.0)        # off the origin, so the order can't lean on it
TURN = 30.0                   # degrees: turned, so vertex 0 isn't on an axis
FOOT_WD = (560.0, 430.0)      # brief 60 item 6: GUST's block 1
CHAMFER = 0.15                # brief 60 item 6: chamfered 15%
EAVE_Z = 680.0                # brief 60 item 6: GUST's first band
RING_ZS = (1340.0, EAVE_Z, 2000.0)   # three eave rings, given out of order
LEG_Z = 2500.0                # two side-by-side rings at one height (SKY GATE's legs)
LEG_GAP = 200.0               # the legs' rings this far either side of the centre in plan
LEG_WD = (100.0, 80.0)
PATH_SPANS = ((0.0, 600.0), (700.0, 1300.0))   # each chamfer's two stacked paths (separate blocks), bottom first
PREFIX = "Show"
_P = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}


# ---------------------------------------------------------------------------------------------------- set-up
def outline(centre=CENTRE, wd=FOOT_WD, chamfer=CHAMFER) -> F.Outline:
    return F.chamfered(centre, wd[0], wd[1], chamfer, TURN).points


def vertex_normal(poly: F.Outline, k: int) -> F.Point3:
    a = F.edge_normal(poly[k - 1], poly[k])
    b = F.edge_normal(poly[k], poly[(k + 1) % len(poly)])
    n = math.hypot(a[0] + b[0], a[1] + b[1])
    return ((a[0] + b[0]) / n, (a[1] + b[1]) / n, 0.0)


def ring_line(poly: F.Outline, z: float) -> list[SH.Node]:
    nodes = [((p[0], p[1], z), vertex_normal(poly, k)) for k, p in enumerate(poly)]
    return nodes + [nodes[0]]


def chamfer_paths(poly: F.Outline, shape: F.Shape) -> list[list[SH.Node]]:
    out = []
    for k, kind in enumerate(shape.kinds):
        if kind != F.FACE_CHAMFER:
            continue
        a, b = poly[k], poly[(k + 1) % len(poly)]
        mid, n = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), F.edge_normal(a, b)
        for z0, z1 in PATH_SPANS:
            out.append([((mid[0], mid[1], z0), (n[0], n[1], 0.0)), ((mid[0], mid[1], z1), (n[0], n[1], 0.0))])
    return out


class Built:
    def __init__(self) -> None:
        self.rows = SR.RowWriter()
        self.sink = SK.Sink(self.rows, TR.HouseIds(), 0, PREFIX, SR.STREAM_ATOMIC)
        tower = dict(key=V.TOWER_GUST, model=self.rows.model(V.TOWER_GUST), sourceId=V.TOWER_GUST)
        self.runs = SH.ShowRuns(self.rows, TR.HouseIds(), tower)

    def model_of(self, rid: str) -> int:
        return next(r[LN.RUN_MODEL] for r in self.runs.show if r[LN.RUN_ID] == rid)

    def run_parts(self, rid: str) -> list[int]:
        """The run's parts in ShowSample order."""
        model = self.model_of(rid)
        dec = self.rows.decoded()
        samples = {p: v for p, name, v in dec[SR.KEY_PART_ATTRS] if name == SR.ATTR_SHOW_SAMPLE}
        mine = [i for i in range(1, self.rows.count() + 1) if self.rows.part(i)[_P["model"]] == model]
        return sorted(mine, key=lambda i: samples[i])


def eave_build() -> tuple[Built, str, F.Outline]:
    b, poly = Built(), outline()
    rid = SH.show_line(b.sink, b.runs, V.SHOW_EAVE, ring_line(poly, EAVE_Z))
    return b, rid, poly


def attr(b: Built, i: int, name: str) -> int:
    return next(v for p, n, v in b.rows.decoded()[SR.KEY_PART_ATTRS] if p == i and n == name)


def frame(b: Built, i: int):
    row = b.rows.part(i)
    x, y, z = TR.axes(row[_P["yaw"]], row[_P["pitch"]], row[_P["roll"]])
    c = (row[_P["cx"]], row[_P["cy"]], row[_P["cz"]])
    return c, (x, row[_P["sx"]]), (y, row[_P["sz"]]), (z, row[_P["sy"]])


def ends(b: Built, i: int) -> tuple[F.Point3, F.Point3]:
    c, (x, sx), _, _ = frame(b, i)
    return TR.sub(c, TR.scale(x, sx / 2)), TR.add(c, TR.scale(x, sx / 2))


# ---------------------------------------------------------------------------------------------------- the eave ring
def check_ids_and_domains() -> tuple[bool, str]:
    """Catches a run id outside house.<Tower>.<role>.NNN, a domain row out of contract, or runs and domains not one
    to one."""
    b, rid, _ = eave_build()
    want = SRUN.TOWER_RUN_ID % (V.TOWER_GUST, V.SHOW_EAVE, SRUN.NUMBER_MIN)
    if rid != want or SRUN.parse(rid) != (V.TOWER_GUST, V.SHOW_EAVE, SRUN.NUMBER_MIN):
        return False, "run id %r, want %r" % (rid, want)
    bad = [m for ok, m in SRUN.validate([r[LN.RUN_ID] for r in b.runs.show], b.runs.domains) if not ok]
    return (len(bad) == 0), (bad[0] if bad else rid)


def check_ring_topology() -> tuple[bool, str]:
    """Catches a closed polyline drawn as a path (an open strip with a doubled node) or a ring missing its closing
    segment."""
    b, rid, poly = eave_build()
    dom = b.runs.domains[0]
    if dom["topology"] != SRUN.TOPOLOGY_RING or dom["sampleCount"] != len(poly):
        return False, "domain %r for %d corners" % (dom, len(poly))
    return True, "a ring of %d segments" % dom["sampleCount"]


def check_open_ring() -> tuple[bool, str]:
    """Catches an open line of a ring role (the collar's eave broken over an opening) published as a path, or drawn
    with a strip across its gap: it is a ring whose closing span builds nothing, the same strips as the path."""
    poly = outline()
    line = ring_line(poly, EAVE_Z)[:-1]                  # open: every corner, no closing span
    ring, path = Built(), Built()
    SH.show(ring.sink, ring.runs, {V.SHOW_EAVE: [line]}, poly, {V.SHOW_EAVE: SRUN.TOPOLOGY_RING})
    SH.show_line(path.sink, path.runs, V.SHOW_EAVE, line)
    dom, want = ring.runs.domains[0], len(line) - 1
    if dom["topology"] != SRUN.TOPOLOGY_RING or dom["sampleCount"] != want:
        return False, "domain %r for an open line of %d spans" % (dom, want)
    if path.runs.domains[0]["topology"] != SRUN.TOPOLOGY_PATH:
        return False, "without a topology the open line is %r" % (path.runs.domains[0],)
    a = [ring.rows.part(i) for i in ring.run_parts(ring.runs.show[0][LN.RUN_ID])]
    b = [path.rows.part(i) for i in path.run_parts(path.runs.show[0][LN.RUN_ID])]
    if a != b or ring.sink.counts() != path.sink.counts():
        return False, "the gapped ring's %d parts differ from the path's %d" % (len(a), len(b))
    return True, "a ring of %d strips, its closing span the gap, the path's parts" % want


def back_ends(b: Built, i: int) -> tuple[F.Point3, F.Point3]:
    """The middles of the part's back face's two end edges (the edges on the surface, at its start and its end)."""
    c, (x, sx), (y, sy), _ = frame(b, i)
    back = TR.sub(c, TR.scale(y, sy / 2))
    return TR.sub(back, TR.scale(x, sx / 2)), TR.add(back, TR.scale(x, sx / 2))


def check_strip_meets() -> tuple[bool, str]:
    """Catches segments that don't meet round the ring (a gap or a step in the strip where each corner's segments
    should touch along their back edges), samples out of order along it, or a strip that doesn't close."""
    b, rid, _ = eave_build()
    parts = b.run_parts(rid)
    worst = 0.0
    for k, i in enumerate(parts):
        e = back_ends(b, i)[1]
        s = back_ends(b, parts[(k + 1) % len(parts)])[0]
        worst = max(worst, math.dist(e, s))
        if math.dist(e, s) > MEET_TOL:
            return False, "sample %d's back edge ends %.6f from sample %d's" % (k + 1, math.dist(e, s), k + 2)
    return True, "%d segments, each touching the next at the corner (worst %.4f), the last the first" \
        % (len(parts), worst)


def check_section() -> tuple[bool, str]:
    """Catches a part not ACCENT or LIT, the wrong breadth or depth, its depth not along the surface normal, or a back
    face standing off the surface (floating) or deeper in than the line's own depth."""
    b, rid, poly = eave_build()
    for i in b.run_parts(rid):
        row = b.rows.part(i)
        c, _, (y, depth), (_, width) = frame(b, i)
        if row[_P["finish"]] != V.ACCENT or row[_P["flags"]] != LN.LIT:
            return False, "part %d finish %r flags %r" % (i, row[_P["finish"]], row[_P["flags"]])
        if abs(width - V.ACCENT_LINE_W) > TOL or abs(depth - V.ACCENT_LINE_T) > TOL or abs(y[2]) > TOL:
            return False, "part %d is %r wide, %r deep, depth axis %r" % (i, width, depth, y)
        back = TR.sub(c, TR.scale(y, depth / 2))
        side = attr(b, i, SR.ATTR_SHOW_SAMPLE) - 1      # sample k runs along side k - 1 (from vertex 0)
        out = F.edge_normal(poly[side], poly[(side + 1) % len(poly)])
        off = TR.dot(TR.sub(back, (*poly[side], EAVE_Z)), (*out, 0.0))
        if off > TOL or off < -V.ACCENT_LINE_T:
            return False, "part %d's back face %.6f off its side" % (i, off)
    return True, "%r across, %r deep, back on the surface" % (V.ACCENT_LINE_W, V.ACCENT_LINE_T)


def check_path_proud() -> tuple[bool, str]:
    """Catches a path's strip centred on the surface (half buried) instead of its back on it, front ACCENT_LINE_T
    proud."""
    b, poly = Built(), outline()
    line = chamfer_paths(poly, F.chamfered(CENTRE, FOOT_WD[0], FOOT_WD[1], CHAMFER, TURN))[0]
    rid = SH.show_line(b.sink, b.runs, V.SHOW_CHAMFER, line)
    p, n = line[0]
    for i in b.run_parts(rid):
        c, _, (y, depth), _ = frame(b, i)
        front, back = TR.dot(TR.sub(c, p), n) + depth / 2, TR.dot(TR.sub(c, p), n) - depth / 2
        if b.runs.domains[0]["topology"] != SRUN.TOPOLOGY_PATH or abs(back) > TOL or \
                abs(front - V.ACCENT_LINE_T) > TOL:
            return False, "path %r: back %.6f, front %.6f off the surface" % (b.runs.domains[0], back, front)
    return True, "a path, each strip's back on the face, front %r proud" % V.ACCENT_LINE_T


# ---------------------------------------------------------------------------------------------------- show's order
def tower_lines() -> tuple[dict[str, list[list[SH.Node]]], list[list[SH.Node]], list[list[SH.Node]]]:
    """A tower's lines, each role's given shuffled; and the rings and the paths in the order show() must draw."""
    poly = outline()
    shape = F.chamfered(CENTRE, FOOT_WD[0], FOOT_WD[1], CHAMFER, TURN)
    rings = [ring_line(poly, z) for z in RING_ZS]
    legs = [ring_line(outline((CENTRE[0] + s * LEG_GAP, CENTRE[1]), LEG_WD), LEG_Z) for s in (1, -1)]
    paths = chamfer_paths(poly, shape)
    start = math.degrees(math.atan2(poly[0][1] - CENTRE[1], poly[0][0] - CENTRE[0]))

    def bearing(p: Sequence[float]) -> float:
        return (math.degrees(math.atan2(p[1] - CENTRE[1], p[0] - CENTRE[0])) - start) % 360

    want_rings = sorted(rings, key=lambda r: r[0][0][2]) + sorted(legs, key=lambda r: bearing(
        (sum(p[0] for p, _ in r[:-1]) / (len(r) - 1), sum(p[1] for p, _ in r[:-1]) / (len(r) - 1))))
    want_paths = sorted(paths, key=lambda pl: (round(bearing(pl[0][0]), 3), pl[0][0][2]))
    given = {V.SHOW_CHAMFER: list(reversed(paths)), V.SHOW_EAVE: [legs[1], rings[0], legs[0], rings[2], rings[1]]}
    return given, want_rings, want_paths


def show_build() -> tuple[Built, list[str]]:
    b = Built()
    given, _, _ = tower_lines()
    return b, SH.show(b.sink, b.runs, given, outline())


def check_show_order() -> tuple[bool, str]:
    """Catches run numbers that follow the caller's list order instead of the geometry (rings bottom up, ties round
    from vertex 0; paths counter-clockwise from vertex 0, then bottom up), or roles out of SHOW_ROLES order."""
    b, ids = show_build()
    _, want_rings, want_paths = tower_lines()
    want = [(V.SHOW_EAVE, r) for r in want_rings] + [(V.SHOW_CHAMFER, p) for p in want_paths]
    numbers: dict[str, int] = {}
    for rid, (role, line) in zip(ids, want):
        numbers[role] = numbers.get(role, 0) + 1
        if rid != SRUN.TOWER_RUN_ID % (V.TOWER_GUST, role, numbers[role]):
            return False, "run %r where %s.%03d was due" % (rid, role, numbers[role])
        first = b.run_parts(rid)[0]
        a, z = ends(b, first)
        nodes = SH.chamfer_nodes(line) if role == V.SHOW_CHAMFER else line
        node_a, node_b = nodes[0][0], nodes[1][0]
        if max(math.dist(a, node_a), math.dist(z, node_b)) > V.ACCENT_LINE_T:
            return False, "%s's first segment %r..%r isn't its line's %r..%r" % (rid, a, z, node_a, node_b)
    return len(ids) == len(want), "%d runs in geometric order" % len(ids)


def check_chamfer_samples() -> tuple[bool, str]:
    """Catches a chamfer line drawn as one strip (one sample, dark through a gap mask) instead of the samples its
    length gives (ceil(length / CHAMFER_SAMPLE), equal strips, one sample each, one run a line), a strip off the line,
    or an eave ring's samples changed by it (one a corner span, as check_ring_topology)."""
    poly = outline()
    p, n = chamfer_paths(poly, F.chamfered(CENTRE, FOOT_WD[0], FOOT_WD[1], CHAMFER, TURN))[0][0]
    s = SH.CHAMFER_SAMPLE       # under one strip, exactly two, between two and three, and a block's chamfer
    for length in (s / 2, 2 * s, 2 * s + s / 2, PATH_SPANS[0][1] - PATH_SPANS[0][0]):
        b = Built()
        top = (p[0], p[1], p[2] + length)
        rid = SH.show_line(b.sink, b.runs, V.SHOW_CHAMFER, [(p, n), (top, n)])
        want = max(1, math.ceil(length / SH.CHAMFER_SAMPLE - TOL))
        dom, parts = b.runs.domains, b.run_parts(rid)
        if len(dom) != 1 or dom[0]["sampleCount"] != want or len(parts) != want or b.sink.counts() != {
                V.PIECE_SHOW: want}:
            return False, "a %r stud chamfer line: %r, %d parts, counts %r; want %d samples" % (
                length, dom, len(parts), b.sink.counts(), want)
        spans = [ends(b, i) for i in parts]
        if any(abs(math.dist(a, z) - length / want) > TOL or abs(a[2] - (p[2] + k * length / want)) > TOL
               for k, (a, z) in enumerate(spans)):
            return False, "a %r stud chamfer line's strips %r aren't %d equal spans up it" % (length, spans, want)
    b, rid, _ = eave_build()
    if b.runs.domains[0]["sampleCount"] != len(poly):
        return False, "the eave ring's samples %r, want one a span (%d)" % (b.runs.domains[0], len(poly))
    return True, "chamfer lines sampled by length (%r studs a strip), the eave ring a sample a span" \
        % SH.CHAMFER_SAMPLE


def check_samples() -> tuple[bool, str]:
    """Catches ShowSample not 1..sampleCount per run, a part outside its run's domain, or a run's samples out of
    order along its line."""
    b, ids = show_build()
    dec = b.rows.decoded()
    attrs: dict[int, dict[str, object]] = {}
    for part, name, value in dec[SR.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    for dom in b.runs.domains:
        parts = b.run_parts(dom["id"])
        got = [attrs[i][SR.ATTR_SHOW_SAMPLE] for i in parts]
        if got != list(range(1, dom["sampleCount"] + 1)) or any(attrs[i][SR.ATTR_SHOW_DOMAIN] != dom["id"]
                                                                for i in parts):
            return False, "%s samples %r for sampleCount %d" % (dom["id"], got, dom["sampleCount"])
        for k in range(len(parts) - 1):
            if math.dist(back_ends(b, parts[k])[1], back_ends(b, parts[k + 1])[0]) > MEET_TOL:
                return False, "%s's sample %d doesn't lead to sample %d" % (dom["id"], k + 1, k + 2)
    return True, "%d runs, samples 1-based in line order" % len(b.runs.domains)


def _faces(b: Built, i: int):
    """The part's six faces: (outward normal, plane offset, centre, in-plane half axes)."""
    c, *axes = frame(b, i)
    out = []
    for k, (n, size) in enumerate(axes):
        others = [axes[j] for j in range(3) if j != k]
        for s in (1, -1):
            nn = TR.scale(n, s)
            fc = TR.add(c, TR.scale(nn, size / 2))
            out.append((nn, TR.dot(nn, fc), fc, [TR.scale(u, sz / 2) for u, sz in others]))
    return out


def _clip(poly: list[tuple[float, float]], a: tuple[float, float], b: tuple[float, float]):
    out = []
    def side(p: tuple[float, float]) -> float:
        return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])

    for k in range(len(poly)):
        p, q = poly[k], poly[(k + 1) % len(poly)]
        sp, sq = side(p), side(q)
        if sp >= 0:
            out.append(p)
        if (sp >= 0) != (sq >= 0):
            t = sp / (sp - sq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def _quad(face, e1, e2) -> list[tuple[float, float]]:
    _, _, fc, (u, v) = face
    pts = [TR.add(TR.add(fc, TR.scale(u, su)), TR.scale(v, sv)) for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    quad = [(TR.dot(p, e1), TR.dot(p, e2)) for p in pts]
    area = sum(quad[k][0] * quad[(k + 1) % 4][1] - quad[(k + 1) % 4][0] * quad[k][1] for k in range(4))
    return quad if area > 0 else list(reversed(quad))


def _shared_area(f, g) -> float:
    n = f[0]
    e1 = TR.unit(f[3][0])
    e2 = TR.cross(n, e1)
    poly, clip = _quad(f, e1, e2), _quad(g, e1, e2)
    for k in range(4):
        poly = _clip(poly, clip[k], clip[(k + 1) % 4])
        if len(poly) < 3:
            return 0.0
    return abs(sum(poly[k][0] * poly[(k + 1) % len(poly)][1] - poly[(k + 1) % len(poly)][0] * poly[k][1]
                   for k in range(len(poly)))) / 2


def check_no_coplanar() -> tuple[bool, str]:
    """Catches two show parts with faces in one plane, facing one way, over a shared area (they would z-fight)."""
    b, _ = show_build()
    faces = {i: _faces(b, i) for i in range(1, b.rows.count() + 1)}
    for i in faces:
        for j in range(i + 1, b.rows.count() + 1):
            for f in faces[i]:
                for g in faces[j]:
                    if TR.dot(f[0], g[0]) > 1 - TOL and abs(f[1] - g[1]) < TOL and _shared_area(f, g) > AREA_TOL:
                        return False, "parts %d and %d share a face plane" % (i, j)
    return True, "%d parts, no shared face plane" % len(faces)


def check_refusals() -> tuple[bool, str]:
    """Catches a plain Runs drawing Tower white show lines, a role outside SHOW_ROLES, or a one-node path."""
    b, poly = Built(), outline()
    plain = LN.Runs(b.rows, TR.HouseIds(), dict(key=V.TOWER_GUST, model=0, sourceId=V.TOWER_GUST))
    line = ring_line(poly, EAVE_Z)
    for call in (lambda: SH.show_line(b.sink, plain, V.SHOW_EAVE, line),
                 lambda: SH.show_line(b.sink, b.runs, LN.RIBBON, line),
                 lambda: SH.show_line(b.sink, b.runs, V.SHOW_CHAMFER, line[:1]),
                 lambda: SH.show(b.sink, b.runs, {LN.RIBBON: [line]}, poly)):
        try:
            call()
        except ValueError:
            continue
        return False, "a call that should raise built %d parts" % b.rows.count()
    return b.rows.count() == 0, "plain Runs, unknown roles and short lines refused"


CHECKS = (check_ids_and_domains, check_ring_topology, check_open_ring, check_strip_meets, check_section, check_path_proud,
          check_show_order, check_chamfer_samples, check_samples, check_no_coplanar, check_refusals)


def main() -> int:
    fails = 0
    for check in CHECKS:
        ok, msg = check()
        fails += 0 if ok else 1
        print("%s %s: %s" % ("PASS" if ok else "FAIL", check.__name__, msg))
    b, _, _ = eave_build()
    print("INFO the 560 x 430 eave ring at 680: %d parts" % b.rows.count())
    print("ALL PASS" if fails == 0 else "%d FAILED" % fails)
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
