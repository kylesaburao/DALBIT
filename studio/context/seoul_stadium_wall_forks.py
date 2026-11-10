"""The stadium wall's forks (brief 56 items 3, 10, 14, 17, 19, 21, 40 to 42, 44, 45 and 68; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): a Stadium section module (seoul_stadium's module contract) that
writes the oak branches from the ring beam to the roof's mouth edge beams, their bronze nodes, knuckle shoes, sockets
and top shoes, the forks' uplights and the white show strips. The layout is seoul_stadium_wall_forks_geom's,
seoul_stadium_wall_forks_knuckle's and seoul_stadium_wall_forks_ends'; this module reads the plan core's ctx, the
roof's shell and edge plan (seoul_roof.shell, seoul_roof_edges.plan) and the wall's values (seoul_stadium_wall_dims),
and writes the rows.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_test.py

What it builds (plan studs, z above the street), per mouth edge beam (RoofMouth<A><B>):
- Models WallForks<A><B>NN (FAMILY.STRUCTURE, Atomic, at most seoul_plan.CHUNK parts each): per fork (a pier bearing
  under the beam) its knuckle shoe (item 68, seoul_stadium_wall_forks_knuckle): a bronze bearing plate on the ring
  beam's top inside it and the pier's width (plate_of), four brass bolt caps square to it, the bronze knuckle the
  branches spring from, a bronze socket on each branch's axis that its end seats into (a base and four cheeks), and
  the uplight's bronze housing (seoul_roof_edges' size) on the knuckle carrying a Kit.Light.GardenUplight facing up
  the fork, which seoul_rows' builder tags for the sky's DayNight (Kit.Atmosphere.DayNight.kinds), so it lights from
  dusk as the roof's own uplights do. The branches' axes meet on the ring beam's top at the pier's bearing. Per branch
  its oak pieces (a through branch whole, a stopped branch in two with its two oak fills); per crossing its two
  bronze node plates, any packed plates, eight brass bolt caps and four oak tenon ends; per landing the bronze top
  shoe's pieces, wholly inside the edge beam's underside (each two cheeks either side of the slot the beam's light
  line runs on through, a piece with no line over it whole; seoul_stadium_wall_forks_ends' slot, round the roof
  edges' own line rows), four brass bolt caps at its ends, and the bronze knuckle hung from the cheek on the
  branches' side down to a socket on each arriving branch's axis (seoul_stadium_wall_forks_knuckle.top), kept
  BEAM_KEEP off the edge beam and LINE_REVEAL off its line, fills, housings and the space under each lit strip.
- Models WallForkLine<A><B><Family> (FAMILY.LINE, Persistent), one per future show run: a flat Tower white strip
  (seoul_towers_frame_values.WHITE, decor, no shadow) STRIP_W wide and STRIP_T proud along the middle of each branch
  piece's outer and inner faces, END_CLEAR from a branch's foot and top (past its sockets), STRIP_END short of its
  other piece ends and STRIP_CLEAR clear of its crossing's centre.
  Family FAMILY.CCW holds the through branches (rising toward the larger bearing), FAMILY.CW the stopped ones; each
  model's strips in bearing order from the beam's first end face, each branch foot to top, outer face first. The
  runs' ids, domains and ShowFixture marks are not here (brief items 17 and 31, I-F's).
Meta: FORK_ID per fork (its pier's number in seoul_stadium_wall_dims.pier_bearings, from 001), NODE_ID per crossing
and SHOE_ID per landing, numbered in build order; group GROUP, the components C_*, placement the model's name.

API
    FAMILY: the fork family's names (model prefixes and components), the roof clearance exception's (item 21).
    structure_model(key, n) and line_model(key, family): the models' names.
    build(ctx, w, openings) -> {}: the rows above through w.
    checks(ctx, tables) -> [(passed, message)]: on the built Stadium rows (FAMILY's models): the counts by component
        and the layout's (forks, branches, crossings, shoes, the branches not built and why); every model at most
        seoul_plan.CHUNK parts; every foot socket on its branch's axis, every bearing plate inside the ring beam's top
        and the pier's width, every plate cap square to its plate (item 68); every top socket on its branch's axis,
        every top knuckle hanging from its shoe, every top shoe row inside its edge beam's underside, every shoe's four
        caps square to its bottom, on it and inside a cheek; every shoe within SHOE_REACH of its landing along the
        beam, the first and last on a beam within SHOE_END_REACH (the roof slides its uplight housings clear by
        these); once the Roof section has run, each shoe touching its mouth's edge beam rows and reaching into them at
        most JOINT_TOL, every other top row (caps, knuckle, sockets) more than JOINT_TOL off them, and every top row at
        least LINE_REVEAL (less FIT_TOL) off the beam's light line, its fills, the uplight housings and the space
        under each Soffit-lit strip's lit face (the face swept FRONT_DEPTH straight down: nothing of a top stands in
        front of a line light; the other fork rows there counted, INFO); the part count against the brief's figure
        (item 18, INFO).
    fork_clearances(ctx) -> {RIB_CLEAR: studs, TOWER_EDGE_CLEAR: studs}: measured on the built Stadium and Roof rows
        (ctx.tables, after the Roof section): the least exact distance from any fork-family row to any Roof row outside
        the mouth edge beams' models (RoofMouth*) and the roof's tower edges (RoofTowerEdge*), and to the tower edges;
        REACH each without both sections' rows (nothing measured: the roof's checks run alone).
    layout(ctx) -> Layout: the pure layout the build writes (memoised on the roof's shell); fork_bearings(ctx): the pier
        bearings a fork stands on (the ring beam's cap stops round their bases). plate_of(ctx, foot_r) and
        ground_of(ctx, foot_r): a fork's plate bounds and what stands round it, from its junction.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional

import seoul_memo
import seoul_roof as roof
import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks_ends as ends
import seoul_stadium_wall_forks_geom as geom
import seoul_stadium_wall_forks_knuckle as knuckle
import seoul_towers_frame_values as frame_values
import seoul_towers_rows as tr

Check = tuple[bool, str]
Vec = geom.Vec
Spec = object


# --- names ------------------------------------------------------------------------------------------------------------
class Family(NamedTuple):
    """The fork family's names: every row sits in a model whose name starts with MODEL_PREFIX."""
    MODEL_PREFIX: str
    STRUCTURE: str        # % (mouth key, chunk number)
    LINE: str             # % (mouth key, family)
    CCW: str              # the through branches' run family
    CW: str               # the stopped branches'
    BRANCH: str
    FILL: str
    NODE_PLATE: str
    PACKED_PLATE: str
    BOLT: str
    TENON: str
    SOCKET: str           # a socket's base (on its branch's axis)
    SOCKET_CHEEK: str     # a socket's four cheeks round the branch's end
    KNUCKLE: str          # the knuckle a fork's branches spring from, and the one under each top shoe
    BASE: str
    UPLIGHT: str
    TOP_SHOE: str         # the only component that may touch the mouth edge beam's rows (item 21)
    LINE_STRIP: str


FAMILY = Family("WallFork", "WallForks%s%02d", "WallForkLine%s%s", "Ccw", "Cw", "fork_branch", "fork_fill",
                "fork_node_plate", "fork_packed_plate", "fork_bolt", "fork_tenon", "fork_socket", "fork_socket_cheek",
                "fork_knuckle",
                "fork_base", "fork_uplight", "fork_top_shoe", "fork_line")
GROUP = "stadium"
FORK_ID = "house.stadium.fork.%03d"
NODE_ID = "house.stadium.fork_node.%03d"
SHOE_ID = "house.stadium.fork_shoe.%03d"
MOUTH_PREFIX = redges.MODEL_MOUTH.split("%")[0]          # RoofMouth
TOWER_EDGE_PREFIX = redges.MODEL_TOWER.split("%")[0]     # RoofTowerEdge
RIB_CLEAR, TOWER_EDGE_CLEAR = "rib_clear", "tower_edge_clear"   # fork_clearances' keys
ROOF, STADIUM = "Roof", "Stadium"                        # seoul_plan.SECTIONS' keys
PENDING = "PENDING"
LAYOUT_MEMO = "wall_forks_layout"                        # seoul_memo.on_object's name on the roof's shell

OAK = rows.FINISH_PALETTE + rdims.OAK
BRONZE = rows.FINISH_PALETTE + rdims.BRONZE
BRASS = rows.FINISH_PALETTE + rdims.BRASS
WHITE, LIT = frame_values.WHITE, frame_values.LIT        # the towers' show lines' Tower white, decor, no shadow
LOCKED, DECOR = rows.FLAG_STRUCTURAL, rows.FLAG_DECOR
UPLIGHT_KIND = rows.LIGHT_KIT + rdims.UPLIGHT_KIND       # the roof's uplights' kind (answer 126)

# --- this module's values (studs) -------------------------------------------------------------------------------------
STRIP_W = frame_values.STRIP                             # the towers' lit strip's width
STRIP_T = rdims.EDGE_LIGHT_T                             # proud of the branch face: the roof edge's light line's
STRIP_END = geom.W / 2                                   # short of a piece's ends
STRIP_CLEAR = geom.NODE_SIDE / math.sqrt(2) + STRIP_W    # clear of a crossing's centre: past the node plate's corner
BRIEF_PARTS = (10000, 14000)                             # item 18's figure for the whole wall (the survey: lower)
REACH = rdims.OPEN_BAND_MIN                              # fork_clearances looks this far; a clearance past it reads it
JOINT_TOL = sc.kit_detail("JOINT_TOL")
SHOE_REACH = wd.SHOE_REACH_ALONG                         # every shoe's reach along the beam each way (item 41)
SHOE_END_REACH = wd.SHOE_END_REACH_ALONG                 # the first and last shoe's on a beam
LINE_REVEAL = redges.LINE_REVEAL                         # a shoe row's least gap to the light line's rows
PLATE_SET = geom.COPLANAR_SET                            # the bearing plate stands this far in from its bounds' edges
END_CLEAR = knuckle.SOCKET_DEPTH + STRIP_END             # a strip stops this far from a branch's ends: past its sockets
KEEP_NEAR = ends.FIT_MAX + geom.H                        # a top knuckle looks at the roof's rows this near its landing
BEAM_KEEP = JOINT_TOL + redges.FIT_TOL                   # a top knuckle's or socket's least gap to the edge beam: the
                                                         # roof's no-touch (more than JOINT_TOL) past the rows' rounding
FRONT_DEPTH = REACH                                      # the space under a lit face is looked at this far down


# --- the layout -------------------------------------------------------------------------------------------------------
class Fork(NamedTuple):
    n: int                    # its pier's number (1-based, pier_bearings' order)
    key: str
    bearing: float
    branches: list[int]       # its branches' indices
    foot: knuckle.Foot


class Landed(NamedTuple):
    key: str
    bearing: float
    branches: list[int]
    shoe: ends.Shoe
    knuckle: knuckle.Knuckle      # hung from the shoe's bottom, a socket on each arriving branch (branches' order)


class Layout(NamedTuple):
    frame: geom.Frame
    beams: list[geom.Beam]
    branches: list[geom.Branch]
    skipped: list[geom.Skipped]
    pairs: list[geom.Pair]
    crossings: list[geom.Crossing]
    ups: list[Vec]
    forks: list[Fork]
    shoes: list[Landed]
    foot_end: list[Vec]       # each branch's end face at its foot
    top_end: list[Vec]        # and at its shoe


def fork_bearings(ctx: Any) -> tuple[float, ...]:
    """The pier bearings a fork stands on (archive degrees, pier_bearings' order): those under a mouth edge beam."""
    return tuple(f.bearing for f in layout(ctx).forks)


def structure_model(key: str, n: int) -> str:
    return FAMILY.STRUCTURE % (key, n)


def line_model(key: str, family: str) -> str:
    return FAMILY.LINE % (key, family)


def mouth_key(name: str) -> str:
    return name[len(MOUTH_PREFIX):]


def frame_of(ctx: Any) -> geom.Frame:
    root = (ctx.root.x, ctx.root.y)
    p = ctx.xy(1.0, 0.0)          # archive +x, one metre out: the plan direction of archive bearing 0
    return geom.Frame(root, math.atan2(p[1] - root[1], p[0] - root[0]))


def layout(ctx: Any) -> Layout:
    shell = roof.shell(ctx)
    foot_r = wd.ring_beam_centre_r(ctx) / math.cos(wd.HALF_FACET)   # the centre line at a pier's bearing (a vertex)
    foot_z = wd.ring_beam_z(ctx)[1]
    fr = frame_of(ctx)
    plate, ground = plate_of(ctx, foot_r), ground_of(ctx, foot_r)
    return seoul_memo.on_object(shell, LAYOUT_MEMO, lambda: _layout(shell, fr, foot_r, foot_z, plate, ground),
                                key=(foot_r, foot_z, fr, plate, ground))


def plate_of(ctx: Any, foot_r: float) -> knuckle.Plate:
    """The bearing plate's bounds from a fork's junction (item 68): inside the ring beam's top (its faces are facets
    meeting at the pier's bearing, so its outer face stands furthest in at the plate's ends) and the pier's width
    along it, PLATE_SET in from each."""
    a0, a1 = wd.ring_beam_r(ctx)
    half = wd.PIER_W / 2 - PLATE_SET
    cos_h, sin_h = math.cos(wd.HALF_FACET), math.sin(wd.HALF_FACET)
    return knuckle.Plate(a0 / cos_h - foot_r + PLATE_SET, (a1 - half * sin_h) / cos_h - foot_r - PLATE_SET, half)


def ground_of(ctx: Any, foot_r: float) -> knuckle.Ground:
    """What stands round each fork's plate, from its junction: the ring beam's faces as far as they reach within
    knuckle.KEEP_REACH along the ring (its facets bend in from the pier's bearing), and the pier's head."""
    a0, a1 = wd.ring_beam_r(ctx)
    cos_h, sin_h = math.cos(wd.HALF_FACET), math.sin(wd.HALF_FACET)
    p0, _ = wd.pier_r(ctx)
    return knuckle.Ground((a0 - knuckle.KEEP_REACH * sin_h) / cos_h - foot_r, a1 / cos_h - foot_r, p0 - foot_r,
                          wd.PIER_W / 2)


def line_rows(w: Any, rec: Any, name: str) -> list[list[Vec]]:
    """A mouth's light-line rows (its strips and corner fills) as corner lists, from the roof edges' emission."""
    return [w.corners(i) for comp in (redges.C_LINE, redges.C_LINE_FILL) for i in rec.parts[name].get(comp, [])]


def keep_of(w: Any, rec: Any, name: str) -> knuckle.Keep:
    """What a mouth's top knuckles and sockets keep their distance from (b2's rules, items 21 and 41): the edge beam's
    rows BEAM_KEEP (no touch), its light line, fills and uplight housings LINE_REVEAL, and the space FRONT_DEPTH under
    each Soffit-lit strip's lit face LINE_REVEAL (nothing stands in front of a line light)."""
    import seoul_roof_checks as rc  # loaded here: the roof's checks import this module's family names
    import seoul_stadium_wall_forks_checks as fork_checks

    parts = w.decoded()[rows.KEY_PARTS]
    mine = rec.parts[name]
    out: knuckle.Keep = []
    for comps, need in ((fork_checks.BEAM_COMPONENTS, BEAM_KEEP), (fork_checks.LINE_COMPONENTS, LINE_REVEAL)):
        out += [(rc.solid_of(parts[i - 1], ROOF, i), need) for c in comps for i in mine.get(c, [])]
    ids = {i for idx in mine.values() for i in idx}
    for row in w.decoded()[rows.KEY_LIGHTS]:
        i = row[fork_checks.L_PART]
        if i in ids and row[fork_checks.L_CLASS] == redges.LINE_LIGHT_KIND and \
                row[fork_checks.L_FACE] == redges.LINE_LIGHT_FACE:
            sweep = tuple(fork_checks.below(fork_checks.lowest_face(rows.corners(parts[i - 1])), FRONT_DEPTH))
            box = tuple(min(p[k] for p in sweep) for k in range(3)) + tuple(max(p[k] for p in sweep) for k in range(3))
            out.append((rc.Solid(rows.SHAPE_BOX, ROOF, i, sweep, box), LINE_REVEAL))
    return out


def _near(keep: knuckle.Keep, p: Vec, reach: float) -> knuckle.Keep:
    """The kept solids whose box comes within reach of p."""
    return [(s, need) for s, need in keep if all(s.box[k] - reach <= p[k] <= s.box[k + 3] + reach  # type: ignore
                                                 for k in range(3))]


def _layout(shell: Any, fr: geom.Frame, foot_r: float, foot_z: float, plate: knuckle.Plate,
            ground: knuckle.Ground) -> Layout:
    w = rows.RowWriter()
    rec, edge_plan = redges.emit(w, shell, rdims)   # the roof's own rows: the shoes slot round its light line
    beams = [geom.beam_of(m, mouth_key(m.name)) for m in edge_plan.mouths]
    line = {mouth_key(m.name): line_rows(w, rec, m.name) for m in edge_plan.mouths}
    keep = {mouth_key(m.name): keep_of(w, rec, m.name) for m in edge_plan.mouths}
    bs, skipped = geom.branches(fr, beams, wd.pier_bearings(), foot_r, foot_z, wd.PIER_PITCH_DEG)
    ps = geom.pairs(fr, bs)
    ups = geom.up_of(bs, ps)
    crossings = [geom.crossing(p, bs) for p in ps]
    dirs = [geom.direction(b) for b in bs]
    foot_end, top_end = [b.foot for b in bs], [b.land for b in bs]
    forks = []
    for n, deg in enumerate(wd.pier_bearings(), start=1):
        mine = [i for i, b in enumerate(bs) if b.pier == deg]
        if not mine:
            continue
        b0 = bs[mine[0]]
        f = knuckle.foot(b0.foot, geom.plan_dir(fr, deg), [dirs[i] for i in mine], [ups[i] for i in mine],
                         plate, ground)
        for i, e in zip(mine, f.ends):
            foot_end[i] = e
        forks.append(Fork(n, b0.key, deg, mine, f))
    shoes = []
    beam_of = {b.key: b for b in beams}
    for key, deg in sorted({(b.key, b.to) for b in bs}, key=lambda kd: _order(fr, beam_of[kd[0]], kd[1])):
        mine = [i for i, b in enumerate(bs) if b.key == key and b.to == deg]
        land = bs[mine[0]].land
        s = ends.shoe(beam_of[key], land, bs[mine[0]].on_axis, [dirs[i] for i in mine], line[key])
        fixed = [x for p in s.pieces for x in ends.piece_specs(p, s.bottom)] + [knuckle.boxed(c, s.run)
                                                                              for c in s.caps]
        k = knuckle.top(land, [dirs[i] for i in mine], [ups[i] for i in mine], s.anchor, s.run, fixed,
                        _near(keep[key], land, KEEP_NEAR), lambda pts, sh=s: ends.cheek_past(sh, pts))
        for i, e in zip(mine, k.ends):
            top_end[i] = e
        shoes.append(Landed(key, deg, mine, s, k))
    return Layout(fr, beams, bs, skipped, ps, crossings, ups, forks, shoes, foot_end, top_end)


def _order(fr: geom.Frame, beam: geom.Beam, deg: float) -> tuple[str, float]:
    """A bearing's place along its beam, from the first end face."""
    return beam.key, (deg - geom.end_bearings(fr, beam)[0]) % geom.FULL_TURN


# --- the pieces -------------------------------------------------------------------------------------------------------
def branch_pieces(lay: Layout, i: int) -> tuple[list[tuple[Vec, Vec]], list[geom.Tri], Optional[Vec]]:
    """A branch's oak pieces (end to end, foot first), its fills and its crossing's centre (None unpaired)."""
    for p, cr in zip(lay.pairs, lay.crossings):
        if p.through == i:
            return [(lay.foot_end[i], lay.top_end[i])], [], cr.centre
        if p.stopped == i:
            return [(lay.foot_end[i], cr.low.end), (cr.high.end, lay.top_end[i])], [cr.low.fill, cr.high.fill], \
                cr.centre
    return [(lay.foot_end[i], lay.top_end[i])], [], None


def strips(piece: tuple[Vec, Vec], up: Vec, centre: Optional[Vec], start: float = STRIP_END,
           end: float = STRIP_END) -> list[geom.Bar]:
    """The white strips along a piece's outer and inner faces, start from its first end and end short of its other
    (END_CLEAR at a branch's foot and top, past its sockets; STRIP_END at a crossing's cut) and clear of its
    crossing."""
    p0, p1 = piece
    d = tr.unit(tr.sub(p1, p0))
    length = tr.length(tr.sub(p1, p0))
    spans = [(start, length - end)]
    if centre is not None:
        tc = tr.dot(tr.sub(centre, p0), d)
        spans = [(a, min(b, tc - STRIP_CLEAR)) for a, b in spans] + [(max(a, tc + STRIP_CLEAR), b) for a, b in spans]
    out = []
    for a, b in spans:
        if b - a <= tr.MIN_LEG:
            continue
        for side in (1.0, -1.0):
            off = tr.scale(up, side * (geom.H / 2 + STRIP_T / 2))
            out.append(geom.Bar(tr.add(tr.add(p0, tr.scale(d, a)), off), tr.add(tr.add(p0, tr.scale(d, b)), off),
                                STRIP_W, STRIP_T, up))
    return out


# --- the rows ---------------------------------------------------------------------------------------------------------
class Out:
    """A mouth's structure rows, into a new WallForks model every CHUNK parts."""

    def __init__(self, w: Any, key: str, chunk: int):
        self.w, self.key, self.chunk = w, key, chunk
        self.n, self.model, self.count, self.name = 0, 0, chunk, ""

    def put(self, spec: Spec, finish: str, flags: str, sid: str, component: str) -> int:
        if self.count >= self.chunk:
            self.n += 1
            self.name = structure_model(self.key, self.n)
            self.model, self.count = self.w.model(self.name, stream=rows.STREAM_ATOMIC), 0
        self.count += 1
        meta = self.w.meta(sid, GROUP, component, self.name)
        return geom.write(self.w, spec, finish=finish, meta=meta, flags=flags, model=self.model)


def _chunk() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (as seoul_stadium_drum does)

    return int(seoul_plan.CHUNK)


def emit(lay: Layout, w: Any, chunk: int) -> None:
    for beam in lay.beams:
        out = Out(w, beam.key, chunk)
        for f in [f for f in lay.forks if f.key == beam.key]:
            _emit_fork(lay, out, f)
        for k, (p, cr) in enumerate(zip(lay.pairs, lay.crossings), start=1):
            if lay.branches[p.through].key == beam.key:
                _emit_node(out, cr, NODE_ID % k)
        for k, s in enumerate(lay.shoes, start=1):
            if s.key == beam.key:
                _emit_shoe(out, s, SHOE_ID % k)
        _emit_lines(lay, w, beam.key)


def _emit_fork(lay: Layout, out: Out, f: Fork) -> None:
    sid = FORK_ID % f.n
    out.put(f.foot.base, BRONZE, LOCKED, sid, FAMILY.BASE)
    for cap in f.foot.caps:
        out.put(cap, BRASS, DECOR, sid, FAMILY.BOLT)
    i = out.put(f.foot.housing, BRONZE, DECOR, sid, FAMILY.UPLIGHT)
    out.w.light(i, UPLIGHT_KIND, redges.UPLIGHT_FACE, 0, 0, 0, redges.NO_COLOUR)
    _emit_knuckle(out, f.foot.knuckle, f.foot.sockets, sid)
    for b in f.branches:
        pieces, fills, _ = branch_pieces(lay, b)
        for p0, p1 in pieces:
            out.put(geom.Bar(p0, p1, geom.W, geom.H, lay.ups[b]), OAK, LOCKED, sid, FAMILY.BRANCH)
        for tri in fills:
            out.put(tri, OAK, LOCKED, sid, FAMILY.FILL)


def _emit_knuckle(out: Out, parts: list[Spec], sockets: list[list[Spec]], sid: str) -> None:
    for spec in parts:
        out.put(spec, BRONZE, LOCKED, sid, FAMILY.KNUCKLE)
    for sock in sockets:
        out.put(sock[0], BRONZE, LOCKED, sid, FAMILY.SOCKET)
        for spec in sock[1:]:
            out.put(spec, BRONZE, LOCKED, sid, FAMILY.SOCKET_CHEEK)


def _emit_node(out: Out, cr: geom.Crossing, sid: str) -> None:
    for plate in cr.plates:
        out.put(plate, BRONZE, LOCKED, sid, FAMILY.NODE_PLATE)
    for pack in cr.packs:
        out.put(pack, BRONZE, LOCKED, sid, FAMILY.PACKED_PLATE)
    for cap in cr.caps:
        out.put(cap, BRASS, DECOR, sid, FAMILY.BOLT)
    for tenon in cr.tenons:
        out.put(tenon, OAK, DECOR, sid, FAMILY.TENON)


def _emit_shoe(out: Out, s: Landed, sid: str) -> None:
    for p in s.shoe.pieces:
        for spec in ends.piece_specs(p, s.shoe.bottom):
            out.put(spec, BRONZE, LOCKED, sid, FAMILY.TOP_SHOE)
    for cap in s.shoe.caps:
        out.put(cap, BRASS, DECOR, sid, FAMILY.BOLT)
    _emit_knuckle(out, s.knuckle.knuckle, s.knuckle.sockets, sid)


def _emit_lines(lay: Layout, w: Any, key: str) -> None:
    by_fork = {i: f.n for f in lay.forks for i in f.branches}
    beam = next(b for b in lay.beams if b.key == key)
    mine = sorted((i for i, b in enumerate(lay.branches) if b.key == key),
                  key=lambda i: _order(lay.frame, beam, lay.branches[i].pier))
    for family, through in ((FAMILY.CCW, True), (FAMILY.CW, False)):
        name = line_model(key, family)
        model = w.model(name, stream=rows.STREAM_PERSISTENT)
        for i in [i for i in mine if geom.rises_ccw(lay.branches[i]) == through]:
            meta = w.meta(FORK_ID % by_fork[i], GROUP, FAMILY.LINE_STRIP, name)
            pieces, _, centre = branch_pieces(lay, i)
            for k, piece in enumerate(pieces):
                first, last = k == 0, k == len(pieces) - 1
                for bar in strips(piece, lay.ups[i], centre, END_CLEAR if first else STRIP_END,
                                  END_CLEAR if last else STRIP_END):
                    geom.write(w, bar, finish=WHITE, meta=meta, flags=LIT, model=model)


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    lay = layout(ctx)
    for s in lay.skipped:
        print("NOTE wall forks: %s's branch from %.0f to %.0f is not built: %s" % (s.key, s.pier, s.to, s.reason))
    emit(lay, w, _chunk())
    return {}


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    import seoul_stadium_wall_forks_checks as fork_checks  # loaded here: it imports this module

    return fork_checks.checks(ctx, tables, layout(ctx))


def fork_clearances(ctx: Any) -> dict[str, float]:
    import seoul_stadium_wall_forks_checks as fork_checks

    return fork_checks.fork_clearances(ctx)
