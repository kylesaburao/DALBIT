"""The stadium roof's ribs module (brief 42 answers 121 and 130; b1's section `Roof`), run by seoul_roof.section in
seoul_roof.MODULES' order: the oak lattice under the shell's deck line S.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it builds (plan studs, z above the street; every size from seoul_roof_dims, Kit.Detail or named below)
- Ribs: both pencil families of each lobe (seoul_roof_lattice.ribs, mouths sampled dims.EDGE_SAMPLES), each rib a run of
  straight oak pieces dims.RIB_W across and dims.RIB_H deep whose top centre runs on S between stations: its ends,
  every crossing it runs through, more wherever a piece's chord would sag more than RIB_SAG_SHARE of dims.DECK_T under
  S, so the lattice reads curved, and one where a chord would stand more than RIB_RISE over S (over a hollow or a crease,
  seoul_roof_ribs_follow), so no top stands into the deck; a run whose end piece would run on past its end station,
  its top over S past RIB_RISE out to where it ends, ends at its stop (seoul_roof_ribs_stations.past_end). A piece's
  up is S's normal at its middle squared to its chord, so its top lies tangent to S. Where two pieces of one rib meet at a station their centre lines share the station's centre point:
  half the rib's depth under S's point there, along the mean of the two pieces' ups, so the centre lines meet whatever
  S's roll between them (seoul_roof_ribs_layout._centred); each piece runs between its two centre points keeping its
  own up. Where the rib turns, each end draws back until its end plane passes through the joints gate's inner corner
  (seoul_roof_ribs_corner.backs), so the two touch and nothing overlaps, and an oak wedge closes the outer corner
  between the two end planes, with small oak pads where the gate's corner points stand off a face
  (seoul_roof_ribs_wedge.mitre). An end whose reach across the turn is the larger, and so would poke past the other's
  outer face, draws back off it and an oak cap of its own section fills the length (seoul_roof_ribs_wedge.caps), the
  rib reading unchanged. Where the gate reads the turn as straight on both ends stand the mitre's mean back, end to
  end on one line, with no wedge. Where a turn is too slight for a short piece beside it, its sag and rise splits are
  merged or moved while the sag rule and RIB_RISE hold (seoul_roof_ribs_stations).
- Crossings: the lobe's first family (FIRST, fanning from the lobe's first tower) runs through; a second family rib
  stops wherever its section meets a first family rib's (at a crossing, or where the two only come close), on that
  rib's built pieces and fills: each piece ends where its first corner lands on one (on a piece's side, or its end in
  a station's reveal), or on any member its section meets first. An oak wedge fills the gap
  between a piece's square end and what it meets, at whatever angle: its leg across the end's lagging side (a rib met
  aslant in plan), or up its depth (a rib pitched against a plumb face). It turns tip down until its top stands at most
  RIB_RISE over S, the piece's end drawing back so their bottom edges stay met.
- Diamond-angle pieces (seoul_roof_ribs_cross, family CROSS): where the two families run nearly side by side and a rib
  runs far with no crossing, short cross pieces at a diamond's bearing every dims.RIB_PITCH, seated on the ribs they
  meet as a second family rib is, with no node plates.
- Nodes: under each crossing inside both ribs' runs a dark bronze steel plate (dims.NODE_W square, dims.NODE_T thick,
  square to S's normal there, along the first family's rib), its top COPLANAR_SET under the lowest rib underside over
  its corners, dims.NODE_BOLTS brass bolt caps on its underside at its corners (centres one cap's diameter in from its
  sides), and the two ribs' through-tenon ends (oak, NODE_TENON_SHARE of the rib's width square) standing
  dims.TENON_PROUD proud of its underside: the first family's NODE_TENON_AT of the plate's side back along its rib, the
  second's as far forward along its own.
- Boundary ends: a rib ends flush on the inner face of the member it meets (its first corner on the member's stand-in,
  the wedge filling to the face), never into it (the spines' and edges' rule, b1 2026-11-03: no part crosses into their oak), so the
  through-tenon ends show only at the nodes. A rib whose section reaches into a spine it runs beside ends at that
  spine's face; every end stays dims.HUB_CLEAR off the root (the plane square to the root's ray, tangent to it).
- Conflicts (the resolve pass, seoul_roof_ribs_resolve, over the parts' volumes and faces, the members' stand-ins
  included): a node whose plate would meet a member or another part is left out (its ribs still cut at the crossing);
  a fill that would meet another part or lie in one plane with one is shortened clear (its tip drawn back toward its
  rib's end), left out only when even COPLANAR_SET long it meets; failing those, the shorter of two meeting rib pieces
  is shortened from its end toward the other until that end lands on it (not at a station), else keeps what clears it
  from each end, else left out. Each is counted and printed (WARN).
- A rib whose whole line lies inside the member it meets (its faces past each other) is not built, counted (WARN).
The members' faces come from the shell and dims alone (members are plumb, as RowWriter.member builds them): a spine is
  its section's w wide about tower i's spine line (the ray at its spine angle from the root); a mouth's edge beam lies
  dims.EDGE_W inside its edge line (Shell.mouth at dims.EDGE_SAMPLES, chord by chord); a tower edge member
  dims.TOWER_EDGE_W inside the tower edge chain (Shell.tower_edge).

Models: LatticeNN (MODEL_LATTICE, Atomic, parent 0), filled in build order (lobe by lobe: the first family's ribs, the
second's, then the nodes) with at most seoul_plan.CHUNK parts each. Meta: source id RIB_ID (lobe, family, rib index)
for a rib's pieces and fills, NODE_ID (lobe, node number in crossings' order) for a node's parts; group GROUP,
components C_*, placement the model's name. Ribs, fills, caps and plates are structural (locked); bolt caps and tenon ends
are decor.

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes the lattice through w. curves: seoul_roof.spine_curves' records
        (each spine's section, in the shell's order). Without them nothing is written and a PENDING line is printed:
        the ribs' ends at the spines need each spine's width.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: on the lattice's built rows (the Roof tables' Parts in
        this module's seoul_roof.MODULE_ROWS range; never a rebuild), with the spine sections of
        seoul_roof.spine_curves_of(seoul_roof.inputs(ctx)) for the members' stand-ins: two pieces of one rib whose
        facing ends lie within STATION_REACH meet at a station (station_error: their centre lines through one centre
        point, half the rib's depth under S, within JOINT_TOL); every other piece end touches a member's stand-in or another lattice part (the exact
        distance from the end to it at most JOINT_TOL, but those at the crown hub's clearance, dims.HUB_CLEAR); every plate square to S's normal and at least RIB_H
        and COPLANAR_SET under S; no coplanar overlap and no interpenetration among the lattice's parts; no lattice
        part inside a member's volume; every model at most seoul_plan.CHUNK parts; the part count by kind (INFO). With
        no lattice rows in the tables, one INFO line says so.
    write(w, lat, chunk) -> (part indices, model indices); sections(curves) -> each spine's (w, h).
The pure layout (lattice, sizes, part_row, angles, Members and the names) is seoul_roof_ribs_layout's.
"""
from __future__ import annotations

import math
import os
from typing import Any, Optional, Sequence

import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_ribs_layout import (
    C_PLATE, C_RIB, COPLANAR_SET, END_CORNERS, END_TOP, GROUP, INFO, JOINT_TOL, MODEL_LATTICE, N_CROSS_LEFT, N_NO_FILL,
    N_NO_NODE,
    N_NO_PIECE, N_NO_RUN, N_NO_STOP, N_OFF_SOLID, N_SHORT, N_UNRESOLVED, NORMAL_DOT, PEN_TOL, PENDING, STATION_REACH_SHARE, TOP_CORNERS, WARN, X_AXIS, Y_AXIS,
    Lattice, Members, Vec, angles, lattice, part_row, sizes)

Check = tuple[bool, str]
F_META, F_MODEL = "meta", "model"           # the Parts rows' fields (seoul_rows.FIELDS)
META_SOURCE, META_COMPONENT = 0, 2          # a decoded Meta row's sourceId and component columns
OWN_MODULE = os.path.splitext(os.path.basename(__file__))[0]   # this module's name in seoul_roof.MODULES
PROJECT_STEPS = 6           # fixed-point steps of a plate's up line onto S (each shrinks the miss by S's slope)
BOX_CORNERS = 8              # a box row's corners (a wedge has fewer)
CELL = 8.0                  # studs: the contact search's hash cell (over a piece's end and a node's reach)
PARALLEL_SIN = 1e-6         # a construction parameter: two pieces turning less than this (sine) meet on one line, no
                            # crossing to find (the crossing's solve divides by the turn's sine squared)


def _sub(a: Sequence[float], b: Sequence[float]) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a: Sequence[float], k: float) -> Vec:
    return (a[0] * k, a[1] * k, a[2] * k)


def _dot(a: Sequence[float], b: Sequence[float]) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Sequence[float], b: Sequence[float]) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Sequence[float]) -> Vec:
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


def _at(o: Vec, *terms: tuple[Vec, float]) -> Vec:
    x, y, z = o
    for v, k in terms:
        x, y, z = x + v[0] * k, y + v[1] * k, z + v[2] * k
    return (x, y, z)


def _mid(a: Sequence[float], b: Sequence[float]) -> Vec:
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)


def _sum3(vs: Sequence[Vec]) -> Vec:
    return _at((0.0, 0.0, 0.0), *[(v, 1.0) for v in vs])


# --------------------------------------------------------------------------------------------- writing
WRITERS = {rows.SHAPE_BOX: "box", rows.SHAPE_WEDGE: "wedge", rows.SHAPE_CYL: "cyl"}   # RowWriter's method per shape


def write(w: Any, lat: Lattice, chunk: int) -> tuple[list[int], list[int]]:
    """Writes the lattice's parts through w in order, a new MODEL_LATTICE model every `chunk` parts: (the Parts
    indices, the Models indices)."""
    models: list[int] = []
    name = ""
    out = []
    for i, p in enumerate(lat.parts):
        if i % chunk == 0:
            name = MODEL_LATTICE % (len(models) + 1)
            models.append(w.model(name, stream=rows.STREAM_ATOMIC))
        yaw, pitch, roll = angles(p.ex, p.ey)
        meta = w.meta(p.sid, GROUP, p.component, name)
        out.append(getattr(w, WRITERS[p.shape])(p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll,
                                                finish=p.finish, meta=meta, flags=p.flags, model=models[-1]))
    return out, models


def _chunk() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (the drum does the same)
    return seoul_plan.CHUNK


def _counts_line(counts: dict[str, int]) -> str:
    return ", ".join("%s %d" % (k, v) for k, v in counts.items())


def _left_out(counts: dict[str, int]) -> int:
    return sum(counts[k] for k in (N_NO_NODE, N_NO_FILL, N_SHORT, N_UNRESOLVED, N_NO_STOP, N_NO_PIECE,
                                   N_OFF_SOLID, N_NO_RUN, N_CROSS_LEFT))


def sections(curves: Sequence[dict[str, Any]]) -> list[tuple[float, float]]:
    """Each spine's (w, h) from seoul_roof.spine_curves' records, in the shell's order."""
    import seoul_roof as roof  # the facade, loaded before its modules
    return [(float(c[roof.K_SECTION][0]), float(c[roof.K_SECTION][1])) for c in curves]


def build(w: Any, shell: geom.Shell, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s seoul_roof_ribs: build(w, shell, dims) carries no spine curves (the ribs' ends at the spines need "
              "each spine's width); the lattice is not written" % PENDING)
        return None
    lat = lattice(shell, dims, sections(curves))
    write(w, lat, _chunk())
    if _left_out(lat.counts) > 0:
        print("%s seoul_roof_ribs: %s" % (WARN, _counts_line(lat.counts)))
    return None


# --------------------------------------------------------------------------------------------- checks
def _col(name: str) -> int:
    return rows.FIELDS[rows.KEY_PARTS].index(name)


class Built:
    """The lattice's built rows read back from the Roof tables: each row, its corners, its Meta source id and
    component, and its model."""

    def __init__(self, tables: dict[str, Any], first: int, last: int):
        dec = rows.reader(tables).decoded()
        meta = dec[rows.KEY_META]
        self.rows = dec[rows.KEY_PARTS][first - 1:last]
        self.corners = [rows.corners(r) for r in self.rows]
        m = [meta[r[_col(F_META)] - 1] if r[_col(F_META)] != 0 else None for r in self.rows]
        self.source = ["" if x is None else x[META_SOURCE] for x in m]
        self.component = ["" if x is None else x[META_COMPONENT] for x in m]
        self.model = [r[_col(F_MODEL)] for r in self.rows]


def _span(tables: dict[str, Any], name: str) -> Optional[tuple[int, int]]:
    import seoul_roof as roof
    r = tables.get(roof.MODULE_ROWS, {}).get(name)
    if r is None or r[1] < r[0]:
        return None
    return r[0], r[1]


def _top_end(c: Sequence[Vec], high: bool) -> Vec:
    return _mid(c[END_TOP[high][0]], c[END_TOP[high][1]])


def _axis(c: Sequence[Vec]) -> Vec:
    return _unit(_sub(c[X_AXIS[1]], c[X_AXIS[0]]))


def _end_centre(c: Sequence[Vec], high: bool) -> Vec:
    return _mul(_sum3([c[x] for x in END_CORNERS[high]]), 1 / len(END_CORNERS[high]))


def _up(c: Sequence[Vec]) -> Vec:
    return _unit(_sub(c[Y_AXIS[1]], c[Y_AXIS[0]]))


def station_error(shell: geom.Shell, ci: Sequence[Vec], cj: Sequence[Vec]) -> float:
    """How far piece i's high end and piece j's low end miss a shared station: both centre lines through one centre
    point (the miss of the two lines from each other: each end drawn back from it alike along its own piece, or by its
    own draw-back where the turn's reaches differ, seoul_roof_ribs_corner.backs), and the point half the rib's depth
    under S along the pieces' mean up (its miss of S)."""
    ti, tj = _axis(ci), _axis(cj)
    ei, ej = _end_centre(ci, True), _end_centre(cj, False)
    up = _unit(_at(_up(ci), (_up(cj), 1.0)))
    depth = math.dist(ci[Y_AXIS[0]], ci[Y_AXIS[1]]) / 2

    def err(miss: float, point: Vec) -> float:
        top = _at(point, (up, depth))
        return max(miss, abs(top[2] - shell.height(top[0], top[1])))

    s = _at(ti, (tj, 1.0))
    d = _sub(ej, ei)
    back = _dot(d, s) / _dot(s, s)
    alike = err(math.dist(d, _mul(s, back)), _at(ei, (ti, back)))
    c = _dot(ti, tj)
    if 1.0 - c * c <= PARALLEL_SIN * PARALLEL_SIN:
        return alike
    a = (_dot(d, ti) - c * _dot(d, tj)) / (1.0 - c * c)
    b = (c * _dot(d, ti) - _dot(d, tj)) / (1.0 - c * c)
    pi, pj = _at(ei, (ti, a)), _at(ej, (tj, b))
    return min(alike, err(math.dist(pi, pj), _mul(_at(pi, (pj, 1.0)), 0.5)))


def _stations(b: Built, shell: geom.Shell, reach: float) -> tuple[list[Check], list[tuple[int, bool]]]:
    """The station joints (two pieces of one rib meeting) and the other piece ends (index, high)."""
    pieces: dict[str, list[int]] = {}
    for i, comp in enumerate(b.component):
        if comp == C_RIB:
            pieces.setdefault(b.source[i], []).append(i)
    worst, n, bad, ends = 0.0, 0, [], []
    for idx in pieces.values():
        met = set()
        for i, j in zip(idx, idx[1:]):
            ci, cj = b.corners[i], b.corners[j]
            if math.dist(_top_end(ci, True), _top_end(cj, False)) > reach:
                continue
            err = station_error(shell, ci, cj)
            n, worst = n + 1, max(worst, err)
            if err > JOINT_TOL:
                bad.append(i + 1)
            met |= {(i, True), (j, False)}
        ends += [(i, high) for i in idx for high in (False, True) if (i, high) not in met]
    return [(len(bad) == 0, "every two rib pieces meeting at a station pass their centre lines through its centre point "
             "(half the depth under S) within JOINT_TOL (%d stations, worst %.4f; %d over: %s)"
             % (n, worst, len(bad), bad[:8]))], ends


def _planes(points: Sequence[Vec]) -> list[tuple[Vec, Vec]]:
    """A convex solid's face planes (a point on each, its outward unit normal)."""
    out = []
    centre = _mul(_sum3(points), 1 / len(points))
    for idx in sc.faces(points):
        p = [points[i] for i in idx]
        nrm = _unit(_cross(_sub(p[1], p[0]), _sub(p[2], p[0])))
        out.append((p[0], nrm if _dot(_sub(centre, p[0]), nrm) < 0 else _mul(nrm, -1.0)))
    return out


def _cells(lo: Sequence[float], hi: Sequence[float]) -> list[tuple[int, int, int]]:
    a = [math.floor(v / CELL) for v in lo]
    z = [math.floor(v / CELL) for v in hi]
    return [(x, y, k) for x in range(a[0], z[0] + 1) for y in range(a[1], z[1] + 1) for k in range(a[2], z[2] + 1)]


def _box_of(points: Sequence[Vec]) -> tuple[list[float], list[float]]:
    return [min(p[k] for p in points) for k in range(3)], [max(p[k] for p in points) for k in range(3)]


def _end_touches(corners: Sequence[Vec], high: bool, other: Sequence[Vec]) -> bool:
    """Whether a piece's end lies within JOINT_TOL of a solid by the exact distance (edge to edge, or a solid's corner
    on the end's face): the end as a slice of the piece JOINT_TOL thick."""
    import seoul_roof_checks as whole   # its exact distance; it reads the facade, loaded by then
    length = math.dist(corners[X_AXIS[0]], corners[X_AXIS[1]])
    share = min(1.0, JOINT_TOL / length)
    pts = list(corners)
    for end, back in zip(END_CORNERS[high], END_CORNERS[not high]):
        pts[back] = _at3(corners[end], _sub(corners[back], corners[end]), share)
    return whole.convex_distance(_slice_solid(whole, pts), _slice_solid(whole, other)) <= JOINT_TOL


def _at3(a: Sequence[float], d: Sequence[float], k: float) -> Vec:
    return (a[0] + d[0] * k, a[1] + d[1] * k, a[2] + d[2] * k)


def _slice_solid(whole: Any, points: Sequence[Vec]) -> Any:
    pts = tuple(tuple(p) for p in points)
    return whole.Solid(rows.SHAPE_BOX if len(pts) == BOX_CORNERS else rows.SHAPE_WEDGE, "", 0, pts, whole._box3(pts))


def loose_ends(b: Any, ends: list[tuple[int, bool]], solids: list[Sequence[Vec]], shell: geom.Shell,
               hub: float, cut: Sequence[fin_holes.Dropped] = ()) -> tuple[list[tuple[int, bool]], int, int]:
    """The piece ends touching no other solid (a member's stand-in or a lattice part: the exact distance from the end
    to the solid at most JOINT_TOL, an end corner within JOINT_TOL of a solid's every face plane settling most at once),
    how many lie at the crown hub's clearance and aren't asked to, and how many at a kit tower's fin's hole (an end
    corner within JOINT_TOL of a part the hole left out, cut: the lattice's fin_cut). solids: the stand-ins, then b's
    parts."""
    grid: dict[tuple[int, int, int], list[int]] = {}
    for k, pts in enumerate(solids):
        lo, hi = _box_of(pts)
        for cell in _cells(lo, hi):
            grid.setdefault(cell, []).append(k)
    planes: dict[int, list[tuple[Vec, Vec]]] = {}
    loose, at_hub, at_fin = [], 0, 0
    for i, high in ends:
        corners = [b.corners[i][x] for x in END_CORNERS[high]]
        if min(math.dist(c[:2], shell.root) for c in corners) <= hub:
            at_hub += 1
            continue
        if any(fin_holes.left_open(cut, (c[0], c[1]), JOINT_TOL) for c in corners):
            at_fin += 1
            continue
        lo, hi = _box_of(corners)
        cells = _cells([v - JOINT_TOL for v in lo], [v + JOINT_TOL for v in hi])
        near = {k for cell in cells for k in grid.get(cell, ())}
        own = len(solids) - len(b.rows) + i
        touch = False
        for k in near - {own}:
            if k not in planes:
                planes[k] = _planes(solids[k])
            if any(max(_dot(_sub(c, q), m) for q, m in planes[k]) <= JOINT_TOL for c in corners):
                touch = True
                break
        if not touch and not any(_end_touches(b.corners[i], high, solids[k]) for k in near - {own}):
            loose.append((i, high))
    return loose, at_hub, at_fin


def _ends(b: Built, ends: list[tuple[int, bool]], solids: list[Sequence[Vec]], shell: geom.Shell,
          hub: float, cut: Sequence[fin_holes.Dropped]) -> list[Check]:
    """Every piece end that is not a station touches another solid (loose_ends)."""
    found, at_hub, at_fin = loose_ends(b, ends, solids, shell, hub, cut)
    loose = [i + 1 for i, _ in found]
    return [(len(loose) == 0, "every rib piece end off a station touches a member or another lattice part within "
             "JOINT_TOL (%d ends, %d at the crown hub's clearance, %d at a kit tower's fin's hole; %d loose: %s)"
             % (len(ends), at_hub, at_fin, len(loose), loose[:8]))]


def _on_s_along(shell: geom.Shell, top: Vec, up: Vec) -> tuple[Vec, float]:
    """Where the line from a plate's top centre along its up meets S, and how far along it that is."""
    t = shell.height(top[0], top[1]) - top[2]
    for _ in range(PROJECT_STEPS):
        q = _at(top, (up, t))
        t += (shell.height(q[0], q[1]) - q[2]) * up[2]
    return _at(top, (up, t)), t


def _check_nodes(b: Built, shell: geom.Shell, depth: float) -> list[Check]:
    """Every plate square to S's normal where its up line meets S (its crossing), its top at least depth under it."""
    bad, n, sink = [], 0, 0.0
    for i, comp in enumerate(b.component):
        if comp != C_PLATE:
            continue
        c = b.corners[i]
        top = _mul(_sum3([c[x] for x in TOP_CORNERS]), 1 / len(TOP_CORNERS))
        up = _unit(_sub(c[Y_AXIS[1]], c[Y_AXIS[0]]))
        q, d = _on_s_along(shell, top, up)
        n += 1
        if _dot(up, shell.normal(q[0], q[1])) < NORMAL_DOT or d < depth - JOINT_TOL:
            bad.append(i + 1)
        sink = max(sink, d - depth)
    return [(len(bad) == 0, "every node plate square to S's normal at its crossing, at least RIB_H and COPLANAR_SET "
             "under S (%d plates, at most %.3f lower; off: %s)" % (n, sink, bad[:8]))]


def _check_volumes(b: Built, members: list[list[Any]]) -> list[Check]:
    flat = sc.coplanar(b.rows, rows.corners)
    solid = sc.solids(b.rows, rows.corners)
    first = len(members)
    both = sc.solids(members + list(b.rows), rows.corners)
    inside = [(j - first, i, d) for i, j, d in both["offenders"] if i <= first < j]
    return [(len(flat["offenders"]) == 0, "no coplanar overlap among the lattice's %d parts (%s)"
             % (flat["checked"], flat["offenders"][:6])),
            (len(solid["offenders"]) == 0, "no interpenetration among the lattice's %d parts beyond %.3f (%s)"
             % (solid["checked"], PEN_TOL, solid["offenders"][:6])),
            (len(inside) == 0, "no lattice part inside a spine's, edge beam's or tower edge's volume (%d inside: %s)"
             % (len(inside), inside[:6]))]


def checks(ctx: Any, tables: Any, shell: geom.Shell, dims: Any) -> list[Check]:
    import seoul_roof as roof
    span = _span(tables, OWN_MODULE)
    if span is None:
        return [(INFO, "roof lattice: no lattice rows in the Roof tables (%s holds no %s range), nothing to check"
                 % (roof.MODULE_ROWS, OWN_MODULE))]
    b = Built(tables, span[0], span[1])
    sz = sizes(dims)
    spines = sections(roof.spine_curves_of(roof.inputs(ctx)))
    members = [part_row(m) for m in Members(shell, dims, spines).boxes()]
    solids = [rows.corners(r) for r in members] + b.corners
    lines, ends = _stations(b, shell, sz.w * STATION_REACH_SHARE)
    cut = lattice(shell, dims, spines).fin_cut   # the fins' holes (seoul_roof_fin_holes), memoized on the shell
    lines += _ends(b, ends, solids, shell, dims.HUB_CLEAR + sz.w / 2 + sz.h + JOINT_TOL, cut)
    lines += _check_nodes(b, shell, sz.h + COPLANAR_SET) + _check_volumes(b, members)
    chunk = _chunk()
    per_model: dict[int, int] = {}
    by_kind: dict[str, int] = {}
    for i, m in enumerate(b.model):
        per_model[m] = per_model.get(m, 0) + 1
        by_kind[b.component[i]] = by_kind.get(b.component[i], 0) + 1
    return lines + [(max(per_model.values()) <= chunk, "every Lattice model at most %d parts (%d models)"
                     % (chunk, len(per_model))),
                    (INFO, "roof lattice: %d parts (%s)" % (len(b.rows), _counts_line(by_kind)))]
