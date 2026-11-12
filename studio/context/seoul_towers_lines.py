#!/usr/bin/env python3
"""The design towers' lit lines (brief 42, s4; answers 63, 74, 82, 85, 86, 95, 101 and 102): a module of
seoul_towers.py's section (MODULES), which loads it with runpy and calls `add(ctx, rows, towers)` then
`checks(ctx, tables)`. It builds only for towers whose record source is seoul_towers_loft.DESIGN and that are off the
kit (seoul_towers.design_towers: a kit tower's show lines are its module's); the archive towers keep
seoul_towers_frame's megaframe. Answer 85: no unlit member stands; every part here is a lit line.

Each lit line is one run (the contract agreed with s3, as the rig's LED strips):
- its own Model (Persistent, under its tower's model, named by the run id), listed in the section's Show.Runs as
  {Model = <Models index>, Run = <run id>} (Show = {Venue, Runs}, SeoulTowers.luau marks each run model through
  SeoulShow's modelRun);
- one ArchDomains row {id = the run id, group = the tower key, topology "path" | "ring", sampleCount, origin 0,
  direction 1, radius 1};
- every part carries PartAttrs ShowDomain (the run id) and ShowSample (1-based: a path's from its first node, which
  callers put at the bottom; a ring's counter-clockwise from its first node, which callers put nearest vertex 0).
Run id: house.<TowerKey>.<role>.NNN, NNN from 001 per role per tower in the order the caller opens its runs (by
geometric order: counter-clockwise from the tower's vertex 0, then bottom up). Meta's sourceId is a separate
seoul_towers_rows.HouseIds id (house.skyscrapers.lines_<role>.<nnn>), one per run.

Every part is a flat Tower white band (K:SeoulTowers.TowerWhite, decor, no shadow): BAND_D deep, its width across the
loft's surface, its depth along the surface normal. The bands are the lit line itself rather than a steel member with
two edge strips (answer 74: the two strips on every member go; a flat band lit over its whole face reads as one bold
line from the plaza, where a dark carrier would read as a shadow beside it, and it is one part a segment).

What it builds now:
- NEEDLE (answers 82, 95, 102): house.Needle.ribbon.001-004, two bands of RIBBON_W winding each way from the foot
  (LOBBY_TOP) to the 800 m sky deck (deck_z: the finished floor of the crown's room, seoul_towers_crown.needle_room;
  the loft ends at its slab's underside and the room's walls stand straight up from its top ring, with_room).
  Rising counter-clockwise (hand R) and clockwise (hand L), each hand two bands half a turn apart, each band one
  full turn, all four starting from the loft's parameter point t0 facing ctx.root (the stadium and the boulevard
  beyond) and its opposite. So the hands meet at the foot
  (a Λ), cross at a quarter, a half and three quarters of the turn, and meet again at the deck in a V, on the root
  side and the far side. The levels divide each quarter evenly into sections no taller than the loft's mean ring
  step, so every meeting is a shared node. Where two bands meet, one node plate (crossing()) stands PLATE_PROUD past
  them, and both bands' segments stop under it at the plate's trim, so no two bands ever overlap (answer 102). Each
  plate is sampled on its rising-counter-clockwise (R) band's run, in that run's bottom-up order (a plate at a node
  comes after the segment below it and before the one above); the L band's run has no plate samples.
- GUST (answers 70, 73, 86, 101): house.Gust.corner_line.001-004 on the four chamfers (each chamfer's mid line, the
  same loft parameter on every ring, so it follows the twist), and house.Gust.diagonal_line.001-004, one per broad
  face, from the face's left end at the foot to its right end at the loft's top as seen from outside (with the
  twist: every GUST line spirals the same way and no two cross), DIAG_INSET along the face short of its corners. Their
  levels are the loft's rings above LOBBY_TOP, so each segment lies on the loft's own section.
- SKY GATE's lines (answers 103 and 110: the frame's outline round each mouth, the long curved leg, the far edge down
  the sail) and GUST's top outline are the crown step's (seoul_towers_crown), through the Runs API below: the section
  (seoul_towers.merge_module) puts every run of both modules in one ArchDomains list and one Show.Runs list, and
  EXPECTED lists them all.

API (for this module and the crown steps)
    add(ctx, rows, towers) -> {} when no tower is DESIGN; else {Lines, ArchDomains, Show}:
        Lines: [per design tower {key, source, offsets [{role, studs}] (one record per role, in the order built: one
            shape for every tower, so the exported table type-checks), runs, parts}]
        ArchDomains: the runs' domains (above); Show: {Venue: seoul_rows.VENUE_ID, Runs: [{Model, Run}]}
    checks(ctx, tables) -> [(passed, message)]: per Lines entry (its records rebuilt from its source) the section's runs
        by role (EXPECTED: this module's and the crown step's), this module's count against the entry's, each run's
        model, domain and Show.Runs row one for one, every part of it Tower white and carrying
        its run's ShowDomain with samples 1..sampleCount, ids unique and in the house form, every part within MAX_SIZE
        and clear of the facade's outer line by LINE_CLEAR (sampled on the envelope), the venue; then parts per tower,
        and every run's parts clear of the tower's roof keep-outs (roof_hits)
    roof_keepouts(ctx, key, roof=None) -> [corners]: the solids a lit line on the tower keeps ROOF_GAP clear of
        (answer 127): each roof envelope (seoul_roof, read lazily through seoul_towers_roof_seat.load_roof) grown by
        ROOF_GAP, and along the tower's roof edge the slot's lit band out past the edge by ROOF_GAP; [] without a roof
    roof_hits(tables, key, keepouts) -> {run id: parts}: the tower's runs whose parts meet a keep-out
    Runs(rows, ids, tower, keepouts=()): a tower's runs. Its tables go into add's output by the caller (domains, show).
        A part (segment or plate) meeting one of keepouts isn't built: the run breaks there and its ShowSample order
        stays gapless 1..sampleCount (one NOTE line per run that breaks; .dropped {run id: parts left out}).
        path(role, nodes, width, trims=None, plates=None, gaps=None) -> run id: one band segment between each pair
            of consecutive nodes [(point, normal)] (plan studs, normal a unit vector out of the surface; the segment
            stands along the mean of its two nodes' normals); trims {node index: studs} shortens the segments meeting
            that node (crossing()'s trim); plates {node index: plate} writes that plate (crossing()'s) in sample order
            at that node; gaps {node index} builds no segment from that node to the next (a run of separate strips,
            as GUST's outline round its step). Consecutive nodes must be apart: a segment shorter than its trims
            raises
        ring(role, nodes, width, gaps=None) -> run id: as path, closed (the last node back to the first)
        .domains, .show (Show.Runs rows), .parts
    offset(entry, role) -> studs: a Lines entry's offset for role
    surface(record, z, t) -> ((x, y, z), normal): the loft's point at height z and parameter t (a fractional vertex
        index: vertex floor(t) towards the next by t - floor(t)), and its outward plan normal: the facet's own at its
        middle, turning linearly to the vertex normal (the mean of its two facets') at each end, so it is continuous
        round the loft and a facet's mid line stands straight out of its facet
    arc_t(poly, k0, k1, dist) -> t: the parameter dist studs along the polygon from vertex k0 towards k1 (CCW)
    lift(nodes, off) -> nodes: each point pushed off studs along its normal
    clear_offset(record, paths, width) -> studs: the least offset at which bands of width on every path of surface
        nodes stand LINE_CLEAR past the facade's outer line (from FACADE_OUT + LINE_CLEAR + BAND_D / 2, raised by the
        sampled shortfall until clear)
    crossing(node, bands, width) -> (trim, plate): the node plate where bands of width meet at node, bands each
        meeting band's directions away from the node (unit, one per side it leaves on); trim is how far each band
        stops short of the node so no two overlap, and the plate covers every band end and the gap between them
    band_points(a, b, up, width) -> sample points on a band's inner face (both long edges and its centre line)
A crown's line hands path() its own nodes (a point above the loft with its outward normal is fine); surface() and
lift() put nodes on the loft. The suite: python3 studio/context/tests/seoul_towers_lines_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame as FR  # noqa: E402
import seoul_towers_frame_levels as FL  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_fill as RFL  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_roof_seat_checks as RSC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
LINES_KEY = "Lines"                       # the per-tower summary table add() returns
OFFSET_ROLE, OFFSET_STUDS = "role", "studs"   # a Lines entry's offsets record
DOMAINS_KEY = ST.ARCH_DOMAINS             # the section's ArchDomains (seoul_towers merges every module's rows)
SHOW_KEY, SHOW_VENUE, SHOW_RUNS = ST.SHOW, ST.SHOW_VENUE, ST.SHOW_RUNS   # SeoulPlan.Towers.Show = {Venue, Runs}
RUN_MODEL, RUN_ID = "Model", "Run"        # a Show.Runs row's fields (as SeoulNames.Production.Show's)
RUN_FORM = "%s.%s.%s.%0*d"                # house.<TowerKey>.<role>.NNN
ROLE_PREFIX = "lines_"                    # Meta's house role: keeps this module's ids apart from the others'
RIBBON, CORNER, DIAGONAL = "ribbon", "corner_line", "diagonal_line"
OUTLINE, FRAME_EDGE, CURVE_LINE = "outline", "frame_edge", "curve_line"   # the crown step's roles (seoul_towers_crown)
CROWN_ROLES = (OUTLINE, FRAME_EDGE, CURVE_LINE)
PLATE = "node_plate"                      # a crossing's plate: its Meta component (its run's role is the model's)
NEEDLE, GUST, SKY_GATE = FR.NEEDLE, FR.GUST, FR.SKY_GATE
WHITE, LIT = FR.WHITE, FR.LIT             # answer 54's Tower white; decor, no shadow, locked
TOPOLOGY_PATH, TOPOLOGY_RING = FR.TOPOLOGY_PATH, FR.TOPOLOGY_RING
# every run of the Towers section per tower, by role (this module's and the crown step's, CROWN_ROLES): answer 82's
# two bands each way; answer 86's four corners and one diagonal per broad face; answer 81's outline round GUST's
# stepped top; answers 103 and 110's frame outline round each of SKY GATE's mouths and its two curved lines
EXPECTED = {NEEDLE: {RIBBON: 4}, GUST: {CORNER: 4, DIAGONAL: 4, OUTLINE: 1},
            SKY_GATE: {FRAME_EDGE: 2, CURVE_LINE: 2}}
HAND_R, HAND_L = 1, -1                    # rising counter-clockwise, rising clockwise
PROBE_MODEL = "Probe"                     # Runs' scratch writer's model (a part is tried there against the keep-outs)

# ---------------------------------------------------------------------------------------------------- decisions
FACADE_OUT = FR.FACADE_OUT                # the facade's outer line past the outline
LINE_CLEAR = FR.FRAME_CLEAR               # a band's inner face stands this far past it, as the frame's members do
BAND_D = FR.STRIP                         # a band's depth: the frame's strip section, slim off the glass
RIBBON_W = 10.0                           # answer 82: NEEDLE's broad bands, about 10 studs wide
LINE_W = 6.0                              # GUST's lines: a bold line from the plaza, still inside the chamfer at
                                          # the top, where it is narrowest (the test checks it)
DIAG_INSET = LINE_W                       # a diagonal ends a band width along its face short of the corner, so
                                          # its edge stays LINE_GAP clear of the corner line's
LINE_GAP = 4.0                            # GUST: the least dark gap between two of its lines' edges, so each reads
                                          # as its own line from the plaza (the test checks it)
PLATE_PROUD = BAND_D / 2                  # a node plate stands half a band deeper than the bands: it reads raised
                                          # and none of its faces lies on a band's
PLATE_LIP = BAND_D                        # the plate reaches this far past the band ends it covers
TRIM_GAP = BAND_D                         # under a plate the bands' ends stop this far short of touching
CLEAR_SLACK = 0.01                        # clear_offset aims this far past LINE_CLEAR: the tables keep 3 places
OFFSET_PASSES = 8                         # clear_offset's raises before it gives up (each closes nearly all)
ALONG, ACROSS = 9, 3                      # band_points: samples along each line, lines across the width
QUARTERS = 4                              # NEEDLE: the hands meet every quarter turn
HALF = 0.5                                # a facet's middle, as a fraction along it
MEET_TOL = 1e-6                           # two bands' nodes this close are one meeting (they are computed alike)
DIGITS = FR.ROUND                         # places in the Lines table
ROOF_GAP = 2.0                            # answer 127: a lit line breaks this far clear of the roof's members (its
                                          # envelopes) and of the slot's lit band, so it never runs under the roof
                                          # or across the slot (s4's)
BREAK_TOL = CLEAR_SLACK                   # studs: a segment cut back at a keep-out ends within this of where it
                                          # would first meet it (Runs' bisection)


# ---------------------------------------------------------------------------------------------------- geometry
def _unit(v):
    return TR.unit(v, "seoul_towers_lines")


def _flat_normal(a, b):
    """The outward plan normal of a CCW outline's edge a -> b."""
    return _unit((b[1] - a[1], -(b[0] - a[0]), 0.0))


def _vertex_normal(poly, k):
    n = len(poly)
    return _unit(TR.add(_flat_normal(poly[k - 1], poly[k]), _flat_normal(poly[k], poly[(k + 1) % n])))


def surface(record, z, t):
    poly = FL.level_polygon(record, z)
    n = len(poly)
    k = math.floor(t)
    f = t - k
    k %= n
    a, b = poly[k], poly[(k + 1) % n]
    point = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, z)
    mid = _flat_normal(a, b)
    if f <= HALF:      # the facet's own normal at its middle, turning to the vertex normal at each end
        ends, w = _vertex_normal(poly, k), f / HALF
    else:
        ends, w = _vertex_normal(poly, (k + 1) % n), (1 - f) / HALF
    return point, _unit(TR.add(TR.scale(ends, 1 - w), TR.scale(mid, w)))


def arc_t(poly, k0, k1, dist):
    n = len(poly)
    left = dist
    for k in range(k0, k1):
        a, b = poly[k % n], poly[(k + 1) % n]
        edge = math.hypot(b[0] - a[0], b[1] - a[1])
        if left <= edge or k == k1 - 1:
            return k + min(1.0, max(0.0, left / edge))
        left -= edge
    return float(k0)


def lift(nodes, off):
    return [(TR.add(p, TR.scale(nrm, off)), nrm) for p, nrm in nodes]


def _frame_of(a, b, up):
    x = _unit(TR.sub(b, a))
    y = _unit(TR.sub(up, TR.scale(x, TR.dot(up, x))))
    return x, y, TR.cross(x, y)


def band_points(a, b, up, width, depth=BAND_D):
    x, y, z = _frame_of(a, b, up)
    span = TR.length(TR.sub(b, a))
    out = []
    for j in range(ACROSS):
        side = TR.add(TR.scale(y, -depth / 2), TR.scale(z, width * (j / (ACROSS - 1) - 0.5)))
        for i in range(ALONG):
            out.append(TR.add(TR.add(a, side), TR.scale(x, span * i / (ALONG - 1))))
    return out


def outside_by(p, poly):
    """Signed plan distance of p outside a polygon (negative inside)."""
    d = min(TLY.seg_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))
    return -d if TLY.inside(poly, p) else d


def clearance(record, points):
    """The least clearance of points past the facade's outer line, over those within the loft's height."""
    lo, hi = record["rings"][0][0], record["top"]
    found = [outside_by(q, ST.envelope(record, q[2])) - FACADE_OUT for q in points if lo <= q[2] <= hi]
    return min(found) if found else math.inf


def _mid_normal(na, nb):
    return _unit(TR.add(na, nb))


def clear_offset(record, paths, width):
    off = FACADE_OUT + LINE_CLEAR + BAND_D / 2
    for _ in range(OFFSET_PASSES):
        worst = math.inf
        for nodes in paths:
            up = lift(nodes, off)
            for (a, na), (b, nb) in zip(up, up[1:]):
                worst = min(worst, clearance(record, band_points(a, b, _mid_normal(na, nb), width)))
        if worst >= LINE_CLEAR + CLEAR_SLACK / 2:
            return off
        off += LINE_CLEAR + CLEAR_SLACK - worst
    raise ValueError("seoul_towers_lines: %s's lines don't clear the facade after %d passes" % (record["key"],
                                                                                              OFFSET_PASSES))


def _tangent(d, normal):
    return _unit(TR.sub(d, TR.scale(normal, TR.dot(d, normal))))


def crossing(node, bands, width):
    """The module docstring's crossing: bands holds each meeting band's directions away from the node (an interior
    crossing gives each band both ways; a V or a Λ one way each)."""
    p, out = node
    axes = [_unit(TR.sub(dirs[-1], dirs[0])) if len(dirs) > 1 else dirs[0] for dirs in bands]
    normal = _unit(TR.cross(axes[0], axes[1]))   # the plane of the meeting bands (the loft's taper included)
    normal = normal if TR.dot(normal, out) > 0 else TR.scale(normal, -1)
    ds = [[_tangent(d, normal) for d in dirs] for dirs in bands]
    cos_a = max(abs(TR.dot(a, b)) for i, one in enumerate(ds) for other in ds[i + 1:] for a in one for b in other)
    sin_a = math.sqrt(1 - cos_a * cos_a)
    trim = width * (1 + cos_a) / (2 * sin_a) + TRIM_GAP   # past the first term no band overlaps another
    first = TR.add(ds[0][0], ds[1][0])
    ds = [d for dirs in ds for d in dirs]
    e1 = _tangent(first, normal)
    e2 = TR.cross(normal, e1)
    pts = []
    for d in ds:
        across = TR.cross(normal, d)
        for t in (0.0, trim):
            for s in (-1, 1):
                pts.append(TR.add(TR.scale(d, t), TR.scale(across, s * width / 2)))
    u = [TR.dot(q, e1) for q in pts]
    v = [TR.dot(q, e2) for q in pts]
    lo_u, hi_u, lo_v, hi_v = min(u) - PLATE_LIP, max(u) + PLATE_LIP, min(v) - PLATE_LIP, max(v) + PLATE_LIP
    centre = TR.add(TR.add(p, TR.scale(normal, PLATE_PROUD)),
                    TR.add(TR.scale(e1, (lo_u + hi_u) / 2), TR.scale(e2, (lo_v + hi_v) / 2)))
    return trim, dict(centre=centre, x=e1, up=normal, size=(hi_u - lo_u, hi_v - lo_v))


# ---------------------------------------------------------------------------------------------------- the roof
def roof_keepouts(ctx, key, roof=None):
    """The solids (corners) a lit line on the tower keeps ROOF_GAP clear of: every roof envelope grown by ROOF_GAP
    all round, and along each run of the tower's roof edge the slot's band, an upright box from the outline out past
    the edge by ROOF_GAP, from the roof's tower edge member's underside (or the slot band's foot, whichever is lower) to
    the slot band's top and ROOF_GAP more each way; none without a roof."""
    roof = RS.load_roof() if roof is None else roof
    if roof is None:
        return []
    out = []
    for env in roof.roof_envelopes(ctx):
        (sa, sb, sc) = env[RS.ENV_S]
        out.append(RSC.corners_of(dict(env, **{RS.ENV_S: (sa + 2 * ROOF_GAP, sb + 2 * ROOF_GAP, sc + 2 * ROOF_GAP)})))
    edge = list(roof.roof_edge(ctx, key))
    drop = max(RFL.SLOT_H / 2, RS.oak_depth(roof))
    for a, b in zip(edge, edge[1:]):
        box = RS.slot_box(a, b)
        if box is None:
            continue
        z0, z1 = RS.box_z(box)
        z0, z1 = z0 - (drop - RFL.SLOT_H / 2) - ROOF_GAP, z1 + ROOF_GAP
        (cx, cy, _), (run, across, _) = box[RS.ENV_C], box[RS.ENV_S]
        out.append(RSC.corners_of({RS.ENV_C: (cx, cy, (z0 + z1) / 2), RS.ENV_YAW: box[RS.ENV_YAW],
                                   RS.ENV_S: (run + 2 * ROOF_GAP, across + 2 * ROOF_GAP, z1 - z0)}))
    return out


def roof_hits(tables, key, keepouts):
    """{run id: parts} of the tower's lit runs (house.<key>.*, this module's and the crown step's) whose parts meet a
    keep-out (roof_keepouts)."""
    dec = SR.reader(tables).decoded()
    parts, out = _parts_by_model(dec), {}
    solids = [(c, RSC.aabb(c)) for c in keepouts]
    head = "%s.%s." % (TR.HOUSE_PREFIX, key)
    for row in tables.get(SHOW_KEY, {}).get(SHOW_RUNS, []):
        if not row[RUN_ID].startswith(head):
            continue
        for p in parts.get(row[RUN_MODEL], []):
            c = SR.corners(dec[SR.KEY_PARTS][p["index"] - 1])
            box = RSC.aabb(c)
            if any(RSC.aabbs_meet(box, kb, RSC.TOUCH_TOL) and RSC.overlap(c, kc, RSC.TOUCH_TOL) for kc, kb in solids):
                out[row[RUN_ID]] = out.get(row[RUN_ID], 0) + 1
    return out


# ---------------------------------------------------------------------------------------------------- the writer
class Runs:
    """A tower's lit runs: each a model with its band parts, an ArchDomains row and a Show.Runs row; a segment meeting
    one of keepouts (roof_keepouts: solids' corners) is cut back to its clear ends (_clear_ends: each at least its
    band's width long, else left out), a plate meeting one isn't built, and its run's samples close up over the
    gap."""

    def __init__(self, rows, ids, tower, keepouts=()):
        self.rows, self.ids, self.tower = rows, ids, tower
        self.domains, self.show = [], []
        self.parts = 0
        self.dropped = {}     # {run id: parts left out at the keep-outs}
        self._count = {}
        self.keepouts = [(c, RSC.aabb(c)) for c in keepouts]
        self._probe = SR.RowWriter()
        self._probe_model = self._probe.model(PROBE_MODEL)

    def _clear(self, build):
        """Whether the part build(rows, model) makes stays clear of every keep-out (tried on a scratch writer)."""
        if not self.keepouts:
            return True
        c = self._probe.corners(build(self._probe, self._probe_model))
        box = RSC.aabb(c)
        return not any(RSC.aabbs_meet(box, kb, 0.0) and RSC.overlap(c, kc, 0.0) for kc, kb in self.keepouts)

    def _open(self, role):
        n = self._count.get(role, 0) + 1
        self._count[role] = n
        rid = RUN_FORM % (TR.HOUSE_PREFIX, self.tower["key"], role, TR.HOUSE_DIGITS, n)
        model = self.rows.model(rid, self.tower["model"], SR.STREAM_PERSISTENT, attrs={
            ST.ATTR_SOURCE: self.tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: role,
            ST.ATTR_PLACEMENT: self.tower["key"]})
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + role), ST.GROUP, role, self.tower["key"])
        return rid, model, meta

    def _mark(self, part, rid, sample):
        self.rows.attr(part, SR.ATTR_SHOW_DOMAIN, rid)
        self.rows.attr(part, SR.ATTR_SHOW_SAMPLE, sample)
        self.parts += 1

    def _ends(self, a, b, trims):
        """The segment's trimmed ends and its band's up (the nodes' mid normal)."""
        (pa, na), (pb, nb) = a, b
        x = _unit(TR.sub(pb, pa))
        pa, pb = TR.add(pa, TR.scale(x, trims[0])), TR.sub(pb, TR.scale(x, trims[1]))
        if TR.dot(TR.sub(pb, pa), x) <= 0:
            raise ValueError("seoul_towers_lines: %s's segment is shorter than its trims" % self.tower["key"])
        return pa, pb, _mid_normal(na, nb)

    @staticmethod
    def _span(pa, pb, width, up):
        """A band's builder (rows, model, meta) -> part from pa to pb."""
        return lambda rows, model, meta=0: TR.member(rows, pa, pb, width, BAND_D, finish=WHITE, meta=meta, flags=LIT,
                                                     model=model, up=up)

    def _segment(self, a, b, width, trims):
        """The segment's builder (rows, model, meta) -> part."""
        pa, pb, up = self._ends(a, b, trims)
        return self._span(pa, pb, width, up)

    def _reach(self, start, x, length, width, up):
        """How far from start along x a band stays clear of the keep-outs: the longest length (to within BREAK_TOL,
        by bisection) whose band is clear, or 0 when not even one band width is."""
        def clear(d):
            return self._clear(self._span(start, TR.add(start, TR.scale(x, d)), width, up))

        if not clear(width):
            return 0.0
        lo, hi = width, length
        while hi - lo > BREAK_TOL:
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if clear(mid) else (lo, mid)
        return lo

    def _clear_ends(self, a, b, width, trims):
        """A segment meeting a keep-out cut back to its clear ends: [builder] for the piece from each end that stays
        clear (_reach), each at least width long; [] when neither is."""
        pa, pb, up = self._ends(a, b, trims)
        length = TR.length(TR.sub(pb, pa))
        x = _unit(TR.sub(pb, pa))
        head = self._reach(pa, x, length, width, up)
        tail = self._reach(pb, TR.scale(x, -1.0), length - head, width, up)
        out = [self._span(pa, TR.add(pa, TR.scale(x, head)), width, up)] if head > 0 else []
        if tail > 0 and head + tail < length:
            out.append(self._span(TR.sub(pb, TR.scale(x, tail)), pb, width, up))
        return out

    def _plate(self, plate):
        """The plate's builder (rows, model, meta) -> part."""
        yaw, pitch, roll = TR.angles(plate["x"], plate["up"])
        c = plate["centre"]
        su, sv = plate["size"]
        return lambda rows, model, meta=0: rows.box(c[0], c[1], c[2], su, sv, BAND_D, yaw, pitch, roll, finish=WHITE,
                                                    meta=meta, flags=LIT, model=model)

    def _put(self, build, rid, sample, model, meta):
        """Builds the part and marks it the run's next sample, or leaves it out at a keep-out; the sample count."""
        if not self._clear(build):
            self.dropped[rid] = self.dropped.get(rid, 0) + 1
            return sample
        if meta is None:
            meta = self.rows.meta(self.ids.next(ROLE_PREFIX + PLATE), ST.GROUP, PLATE, self.tower["key"])
        self._mark(build(self.rows, model, meta), rid, sample + 1)
        return sample + 1

    def _write(self, role, nodes, width, topology, trims, plates, gaps):
        rid, model, meta = self._open(role)
        trims, plates, gaps = trims or {}, plates or {}, gaps or set()
        pairs = list(zip(range(len(nodes)), range(1, len(nodes))))
        if topology == TOPOLOGY_RING:
            pairs.append((len(nodes) - 1, 0))
        sample = 0
        for i, j in pairs:
            if i in gaps:
                continue
            if i in plates:
                sample = self._put(self._plate(plates[i]), rid, sample, model, None)
            ends = (trims.get(i, 0.0), trims.get(j, 0.0))
            build = self._segment(nodes[i], nodes[j], width, ends)
            if self._clear(build):
                sample = self._put(build, rid, sample, model, meta)
                continue
            self.dropped[rid] = self.dropped.get(rid, 0) + 1
            for piece in self._clear_ends(nodes[i], nodes[j], width, ends):
                sample = self._put(piece, rid, sample, model, meta)
        last = len(nodes) - 1
        if topology == TOPOLOGY_PATH and last in plates:
            sample = self._put(self._plate(plates[last]), rid, sample, model, None)
        if rid in self.dropped:
            print(f"NOTE seoul_towers_lines: {rid} breaks at the roof: {self.dropped[rid]} parts cut back or left "
                  f"out (ROOF_GAP {ROOF_GAP} clear of its members and slot band), its samples 1..{sample}")
        self.domains.append(dict(id=rid, group=self.tower["key"], topology=topology, sampleCount=sample,
                                 origin=FR.DOMAIN_ORIGIN, direction=FR.DOMAIN_DIRECTION, radius=FR.DOMAIN_RADIUS))
        self.show.append({RUN_MODEL: model, RUN_ID: rid})
        return rid

    def path(self, role, nodes, width, trims=None, plates=None, gaps=None):
        return self._write(role, nodes, width, TOPOLOGY_PATH, trims, plates, gaps)

    def ring(self, role, nodes, width, gaps=None):
        return self._write(role, nodes, width, TOPOLOGY_RING, None, None, gaps)


# ---------------------------------------------------------------------------------------------------- NEEDLE
def deck_z(ctx, record):
    """The sky deck's z: the finished floor of the crown's room (seoul_towers_crown.needle_room's level), above the
    loft's top by the floor slab and at most the room's height over it."""
    import seoul_towers_crown as CR   # lazily: the crown module imports this one at its top level
    room = CR.needle_room(ctx, record)
    z = room["level"]
    if not record["top"] <= z <= room["z1"]:
        raise ValueError("seoul_towers_lines: %s's sky deck at %s isn't in its crown's room (%s to %s)"
                         % (record["key"], z, record["top"], room["z1"]))
    return z


def with_room(record, z):
    """The record with its loft carried straight up to z (the crown's room walls stand on the loft's top ring)."""
    if z <= record["top"]:
        return record
    return dict(record, rings=record["rings"] + [(z, record["rings"][-1][1])], top=z)


def root_t(ctx, record, z):
    """The loft parameter at z where the ray from the tower's centre towards ctx.root meets the polygon."""
    poly = FL.level_polygon(record, z)
    c = record["centre"]
    d = _unit((ctx.root.x - c[0], ctx.root.y - c[1], 0.0))
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ea, eb = (a[0] - c[0], a[1] - c[1]), (b[0] - c[0], b[1] - c[1])
        ca, cb = d[0] * ea[1] - d[1] * ea[0], d[0] * eb[1] - d[1] * eb[0]   # a at or clockwise of the ray, b past it
        if ca <= 0 < cb:
            f = ca / (ca - cb)
            if (ea[0] + (eb[0] - ea[0]) * f) * d[0] + (ea[1] + (eb[1] - ea[1]) * f) * d[1] > 0:
                return k + f
    raise ValueError("seoul_towers_lines: no facet of %s faces the root" % record["key"])


def ribbon_levels(record, z0, z1):
    """Each quarter of z0..z1 in even sections no taller than the loft's mean ring step: the quarters are nodes."""
    rings = record["rings"]
    step = (rings[-1][0] - rings[0][0]) / (len(rings) - 1)
    quarter = FL.steps(0.0, (z1 - z0) / QUARTERS, step)
    per = len(quarter) - 1
    return [z0 + (z1 - z0) * i / (QUARTERS * per) for i in range(QUARTERS * per + 1)], per


def ribbon_bands(ctx, record):
    """([(foot t, hand, surface nodes)] in run order, levels a quarter, last node index): NEEDLE's four bands."""
    z0, z1 = ST.LOBBY_TOP, deck_z(ctx, record)
    zs, per = ribbon_levels(record, z0, z1)
    room = with_room(record, z1)
    sides = record["sides"]
    t0 = root_t(ctx, room, z1)
    last = len(zs) - 1
    bands = []
    for start in (t0, t0 + sides / 2):
        for hand in (HAND_R, HAND_L):
            bands.append((start % sides, hand, [surface(room, z, start + hand * sides * i / last)
                                                for i, z in enumerate(zs)]))
    bands.sort(key=lambda band: (band[0], -band[1]))
    return bands, per, last


def meetings(bands, off, per, last):
    """(lifted nodes, trims, plates) per band at offset off: at every quarter (foot and deck included) each R band
    meeting an L band at a shared node gets the crossing's trim on both and its plate on the R band."""
    lifted = [lift(band[2], off) for band in bands]
    trims, plates = [{} for _ in bands], [{} for _ in bands]
    for i in range(0, last + 1, per):
        for a, b in ((a, b) for a in range(len(bands)) for b in range(len(bands))
                     if bands[a][1] == HAND_R and bands[b][1] == HAND_L):
            if TR.length(TR.sub(lifted[a][i][0], lifted[b][i][0])) > MEET_TOL:
                continue
            dirs = [[_unit(TR.sub(nodes[j][0], nodes[i][0])) for j in (i - 1, i + 1) if 0 <= j <= last]
                    for nodes in (lifted[a], lifted[b])]
            trim, plate = crossing(lifted[a][i], dirs, RIBBON_W)
            trims[a][i] = trims[b][i] = trim
            plates[a][i] = plate
    return lifted, trims, plates


def plate_points(plate):
    """band_points of a crossing's plate (its inner face)."""
    half = TR.scale(plate["x"], plate["size"][0] / 2)
    return band_points(TR.sub(plate["centre"], half), TR.add(plate["centre"], half), plate["up"], plate["size"][1])


def ribbons(ctx, runs, record):
    """NEEDLE's four bands (the module docstring), each a path with its node plates and trims, at the least offset
    that clears the bands and then the plates (a plate is flat across the curved loft)."""
    bands, per, last = ribbon_bands(ctx, record)
    off = clear_offset(record, [band[2] for band in bands], RIBBON_W)
    for _ in range(OFFSET_PASSES):
        lifted, trims, plates = meetings(bands, off, per, last)
        worst = min(clearance(record, plate_points(p)) for ps in plates for p in ps.values())
        if worst >= LINE_CLEAR + CLEAR_SLACK / 2:
            for nodes, t, p in zip(lifted, trims, plates):
                runs.path(RIBBON, nodes, RIBBON_W, trims=t, plates=p)
            return {RIBBON: off}
        off += LINE_CLEAR + CLEAR_SLACK - worst
    raise ValueError("seoul_towers_lines: %s's plates don't clear the facade after %d passes" % (record["key"],
                                                                                               OFFSET_PASSES))


# ---------------------------------------------------------------------------------------------------- GUST
def gust_layout(record):
    """(period, face edges, chamfer edges) of GUST's design spec: face s runs vertices s * period to s * period +
    face edges (its left end, from outside, first), its chamfer on to (s + 1) * period."""
    spec = TL.DESIGN_SPECS[record["key"]]
    period = spec["face_edges"] + spec["chamfer_edges"]
    return period, spec["face_edges"], spec["chamfer_edges"]


def gust_levels(record):
    return [ST.LOBBY_TOP] + [z for z, _ in record["rings"] if z > ST.LOBBY_TOP]


def gust_lines(runs, record):
    period, face, chamfer = gust_layout(record)
    faces = record["sides"] // period
    zs = gust_levels(record)
    last = len(zs) - 1
    corners = [[surface(record, z, s * period + face + chamfer / 2) for z in zs] for s in range(faces)]
    diagonals = []
    for s in range(faces):
        nodes = []
        for i, z in enumerate(zs):
            poly = FL.level_polygon(record, z)
            k0 = s * period
            length = sum(math.hypot(poly[(k + 1) % len(poly)][0] - poly[k % len(poly)][0],
                                    poly[(k + 1) % len(poly)][1] - poly[k % len(poly)][1])
                         for k in range(k0, k0 + face))
            dist = DIAG_INSET + (length - 2 * DIAG_INSET) * i / last
            nodes.append(surface(record, z, arc_t(poly, k0, k0 + face, dist)))
        diagonals.append(nodes)
    offsets = {CORNER: clear_offset(record, corners, LINE_W), DIAGONAL: clear_offset(record, diagonals, LINE_W)}
    for nodes in corners:
        runs.path(CORNER, lift(nodes, offsets[CORNER]), LINE_W)
    for nodes in diagonals:
        runs.path(DIAGONAL, lift(nodes, offsets[DIAGONAL]), LINE_W)
    return offsets


# ---------------------------------------------------------------------------------------------------- add
BUILDERS = {NEEDLE: lambda ctx, runs, record: ribbons(ctx, runs, record),
            GUST: lambda ctx, runs, record: gust_lines(runs, record),
            SKY_GATE: lambda ctx, runs, record: {}}


def add(ctx, rows, towers):
    design = ST.design_towers(towers, Path(__file__).stem)
    if not design:
        return {}
    ids = TR.HouseIds()
    summary, domains, show = [], [], []
    for tower in design:
        runs = Runs(rows, ids, tower, roof_keepouts(ctx, tower["key"]))
        offsets = BUILDERS[tower["letter"]](ctx, runs, tower)
        summary.append(dict(key=tower["key"], source=tower["source"], runs=len(runs.show), parts=runs.parts,
                            offsets=[{OFFSET_ROLE: k, OFFSET_STUDS: round(v, DIGITS)} for k, v in offsets.items()]))
        domains += runs.domains
        show += runs.show
    return {LINES_KEY: summary, DOMAINS_KEY: domains, SHOW_KEY: {SHOW_VENUE: SR.VENUE_ID, SHOW_RUNS: show}}


def offset(entry, role):
    """A Lines entry's offset for role (its offsets record's studs)."""
    return next(o[OFFSET_STUDS] for o in entry["offsets"] if o[OFFSET_ROLE] == role)


# ---------------------------------------------------------------------------------------------------- checks
def _parts_by_model(dec):
    cols = SR.COLUMNS[SR.KEY_PARTS]
    out = {}
    for i, r in enumerate(dec[SR.KEY_PARTS], start=1):
        p = dict(zip(cols, r))
        p["index"] = i
        out.setdefault(p["model"], []).append(p)
    return out


def _attrs(dec):
    out = {}
    for part, name, value in dec[SR.KEY_PART_ATTRS]:
        out.setdefault(part, {})[name] = value
    return out


def run_form(rid, key, role):
    """Whether rid is house.<key>.<role>.NNN."""
    head = "%s.%s.%s." % (TR.HOUSE_PREFIX, key, role)
    tail = rid[len(head):]
    return rid.startswith(head) and len(tail) == TR.HOUSE_DIGITS and tail.isdigit()


def inner_points(p):
    """band_points of a decoded box part (its local X along, local Y its depth, local Z across)."""
    x, y, _ = TR.axes(p["yaw"], p["pitch"], p["roll"])
    c = (p["cx"], p["cy"], p["cz"])
    a, b = TR.sub(c, TR.scale(x, p["sx"] / 2)), TR.add(c, TR.scale(x, p["sx"] / 2))
    return band_points(a, b, y, p["sy"], p["sz"])


def _check_run(record, row, domain, parts, attrs, models):
    """(problems, least clearance, largest size) of one run."""
    rid, bad = row[RUN_ID], []
    if domain is None or domain["group"] != record["key"]:
        bad.append("no domain of its tower")
    if models[row[RUN_MODEL] - 1][0] != rid:
        bad.append("its model isn't named by its id")
    mine = parts.get(row[RUN_MODEL], [])
    samples = sorted(attrs.get(p["index"], {}).get(SR.ATTR_SHOW_SAMPLE, 0) for p in mine)
    want = list(range(1, (domain or {}).get("sampleCount", 0) + 1))
    if samples != want or any(attrs.get(p["index"], {}).get(SR.ATTR_SHOW_DOMAIN) != rid for p in mine):
        bad.append("samples or domains off")
    if any(p["finish"] != WHITE or p["flags"] != LIT for p in mine):
        bad.append("a part not Tower white")
    clear = min((clearance(record, inner_points(p)) for p in mine), default=math.inf)
    size = max((max(p["sx"], p["sy"], p["sz"]) for p in mine), default=0.0)
    return bad, clear, size


def checks(ctx, tables):
    lines = tables.get(LINES_KEY, [])
    if not lines:
        return [(True, "lines: no design tower, nothing built")]
    dec = SR.reader(tables).decoded()
    parts, attrs = _parts_by_model(dec), _attrs(dec)
    show = tables.get(SHOW_KEY, {})
    runs = show.get(SHOW_RUNS, [])
    domains = {d["id"]: d for d in tables.get(DOMAINS_KEY, [])}
    out = [(show.get(SHOW_VENUE) == SR.VENUE_ID, "lines: venue %s" % show.get(SHOW_VENUE))]
    ids = [r[RUN_ID] for r in runs]
    out.append((len(ids) == len(set(ids)), "lines: %d run ids, unique" % len(ids)))
    for entry in lines:
        key = entry["key"]
        record = next(r for r in ST.tower_records(ctx, sources={key: entry["source"]}) if r["key"] == key)
        want = EXPECTED[record["letter"]]
        mine = [r for r in runs if r[RUN_ID].startswith("%s.%s." % (TR.HOUSE_PREFIX, key))]
        roles = {role: sum(1 for r in mine if run_form(r[RUN_ID], key, role)) for role in want}
        here = sum(n for role, n in roles.items() if role not in CROWN_ROLES)
        out.append((roles == want and len(mine) == sum(want.values()) and here == entry["runs"],
                    "%s lines: the section's runs by role %s (expected %s), %d of them this module's (table %d)"
                    % (key, roles, want, here, entry["runs"])))
        problems, clear, size, count = [], math.inf, 0.0, 0
        for row in mine:
            bad, c, s = _check_run(record, row, domains.get(row[RUN_ID]), parts, attrs, dec[SR.KEY_MODELS])
            problems += ["%s: %s" % (row[RUN_ID], b) for b in bad]
            clear, size = min(clear, c), max(size, s)
            if not any(run_form(row[RUN_ID], key, role) for role in CROWN_ROLES):
                count += len(parts.get(row[RUN_MODEL], []))
        out.append((not problems, "%s lines: every run a named model with its domain, Tower white, samples "
                    "1..sampleCount (%d problems %s)" % (key, len(problems), problems[:3])))
        out.append((clear >= LINE_CLEAR - FR.NODE_TOL, "%s lines: least clearance past the facade's outer line %.2f "
                    "(at least %s)" % (key, clear, LINE_CLEAR)))
        out.append((size <= ST.MAX_SIZE and count == entry["parts"], "%s lines: %d parts here (table %d), the "
                    "largest %.1f (at most %s)" % (key, count, entry["parts"], size, ST.MAX_SIZE)))
        keep = roof_keepouts(ctx, key)
        hits = roof_hits(tables, key, keep) if keep else {}
        out.append((not hits, "%s lines: every run ROOF_GAP %s clear of the roof's members and slot band (%d "
                    "keep-outs): %d runs meet them %s" % (key, ROOF_GAP, len(keep), len(hits), hits)))
    return out
