#!/usr/bin/env python3
"""The towers' megaframes (brief 42, s4; answers 16, 22, 51, 53 and 54): a module of seoul_towers.py's section, which
loads it with runpy and calls `add(ctx, rows, towers)` then `checks(ctx, tables)`.

What it builds, all in each tower's Frame chunk models (<Key>_Frame_<n>, Persistent, under the tower's model):
- The megaframe of each tower (answer 16): expressed P:Stainless members standing proud of the glass, each lit along
  its two outer edges by a slim Tower white strip (K:SeoulTowers.TowerWhite, decor, no shadow, always on). Members
  run between nodes: the frame's vertices on its levels (seoul_towers_frame_levels: each tower's SPEC levels and
  vertices, apart from the loft's rings), each a vertex of the loft's polygon at its level's z pushed straight out
  from the tower's axis by the tower's offset (clear of the facade's outer line, the slab edges at TIER slab_out past
  the outline, by FRAME_CLEAR), so every member meeting at a node shares that point exactly. Each node carries a
  P:Stainless collar (a short cylinder on the node's outward normal) and every member ends flush on its node's
  centre. Vertex k and level i below are the frame's (k round its vertices, i up its levels); with SPEC's levels
  RINGS and every vertex they are the loft's rings and vertices.
  - NEEDLE (16 sides): a diamond diagrid. For each pair of facets (k even) and every two level sections, the crossing
    diagonals vertex k level 2j to vertex k + 2 level 2j + 2 and back, each in two members meeting at the shared
    crossing node, vertex k + 1 of level 2j + 1.
  - GUST (32 sides, the vertex phase turning 110 degrees): 8 helical megacolumns on every 4th vertex line, one member
    per level section (on the rings, the archive's stitched edges), and between neighbouring columns a counter-helix
    brace every two sections, column k + 4 level 2j through vertex k + 2 level 2j + 1 to column k level 2j + 2.
  - SKY GATE (8 sides): a megacolumn on each vertex line and an X-brace across each face every two sections, its two
    diagonals meeting at the face's crossing node (the mean of its four corner nodes), to the shaft's top.
  - At the foot level and the top level a girdle of members round the tower. The foot level is the first level at a
    multiple of BRACE_SECTIONS above the lobby (seoul_towers LOBBY_TOP) and the gallery's roof, so the diagrid's
    diamonds and the braces start whole (on the rings, ring 2). Below it (the lobby's band) the
    frame lands on the foundation by inclined legs (the board's panel 10), from each foot node down and out to a
    P:Stainless shoe on the street over the tower's raft; a leg whose footprint, widened by FOOT_CLEAR, meets the
    podium gallery's archive box or a lobby opening is left out (the girdle carries its node) and counted.
- NEEDLE's point and mast (answer 51): the loft's flat top closes in a short faceted point, its apex POINT_H over
  the loft: 16 F:TowerGlass facets (two triangles each, seoul_towers_rows.triangle) from the top ring to the crown's
  foot, CROWN_AT of the way up; P:Stainless ridge members on the diagrid's 8 rising lines (k even), with Tower white
  strips, from the top level's nodes to that foot, clear of the glass and of each other; the crown, a P:Stainless cap
  from its foot to the apex that the ridges end on; and a slim mast in diminishing sections to NEEDLE_TOP.
- SKY GATE's aperture frame (answer 53): the archive's aperture_post.001/.002 and aperture_lintel.001 at their
  archive size and place (SourceObjectId on each; the posts' faces across plan x set COPLANAR_SET inside the
  lintel's), P:Stainless, Tower white strips on the frame's outer edges, P:Grate panel joints round the posts and
  P:Stainless node plates at the post heads and feet. Nothing stands in the slot between the posts round the sky
  pod: the sky module's pod_box (seoul_towers_sky), read at its floor's level.

The show's lit lines (answer 63): each continuous Tower white line is a run, one ArchDomain (RoomTypes.ArchDomain):
NEEDLE's 16 diagrid helices (R rising CCW, L rising CW, each from its leg up to the point's ridge), GUST's 8 columns
and 8 counter-helix braces, SKY GATE's 8 columns and 16 X-brace helices, each tower's two girdles (rings), and each
edge run of the aperture frame. A run's id is <Key>.Line.<label> from the line's structure (R03, C05, G02, Post1OutL1,
LintelTopR), stable across regenerations. Its samples are its members from the bottom up (a girdle's CCW from vertex
0); a member's two edge strips share its sample. Each strip part is named <run>_<sample>_<edge> (edge L or R).

API
    add(ctx, rows, towers, specs=SPEC) -> {Frame, ArchDomains, ShowLines, ShowVenue} (rows: the section's
        seoul_rows.RowWriter; towers: seoul_towers.tower_records(ctx, rows), of which it builds the archive towers'
        frames (seoul_towers.archive_towers: a design tower is iteration 2's, a NOTE names it, and its lines are
        seoul_towers_lines'); specs: the per-tower spec by letter, SPEC's shape); no archive tower: {Frame: []}:
        Frame: [per tower {key, offset, members, nodes, legs, legsLeft, parts, chunks, top}]
        ArchDomains: [{id, group (the tower key), topology "path" | "ring", sampleCount, origin 0, direction 1,
            radius 1}]
        ShowLines: [{part (Parts index), run (its domain id), sample (1-based)}], one per strip part
        ShowVenue: the stadium's Kit.ShowVenues id, "hanmadang"
    checks(ctx, tables) -> [(passed, message)]: per archive tower (a design tower is skipped): members, every part
        within MAX_SIZE, every member's ends on a node within NODE_TOL and every collar shared, no member or collar
        inside the facade's outer line (its least clearance), NEEDLE's top and its ridges clear of the glass and each
        other, the aperture frame against the archive within APERTURE_TOL, the sky pod's slot clear, the chunks within
        the cap; when a frame is built, its show lines (one ShowLines row and one unique name per frame strip, every
        frame domain's samples 1..sampleCount, ids unique, some domains); then the part counts per tower.
    Frame(ctx, rows, ids, tower, spec): one tower's frame; .levels (the levels' z), .polys (the loft's polygon at
        each), .verts (the frame's loft vertex indices), .foot (the foot level), .off (the offset), .nodes
        ({key: (point, outward normal)}, a vertex node's key (level, frame vertex)); build(keep_off) plans and
        writes it.
Lobby openings: seoul_towers_lobby's `openings(ctx, record)` (plan polygons [(x, y), ...]: the street entrance with
its canopy, the gallery junction); the legs keep FOOT_CLEAR off them. Without that module a NOTE line says the legs
clear the galleries only.

The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame_levels as FL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
FRAME_KEY = "Frame"                       # the table add() returns (SeoulPlan.Towers.Frame)
CHUNK_MARK = "_Frame_"                   # a tower's frame chunk model: <Key>_Frame_<n>, n from 1
STEEL = SR.FINISH_PALETTE + "Stainless"   # the megaframe (s4's settled finishes: the board's titanium)
JOINT_FINISH = SR.FINISH_PALETTE + "Grate"  # the aperture posts' panel joints: dark metal seams
GLASS = ST.FIN_GLASS                      # the needle's point: the towers' F:TowerGlass
WHITE = SR.FINISH_KIT + "SeoulTowers" + SR.FINISH_KIT_SEP + "TowerWhite"   # answer 54's lit edges
STRUCT = SR.FLAG_STRUCTURAL
LIT = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW   # the strips: decor, no shadow
NEEDLE, GUST, SKY_GATE = "A", "B", "C"    # the archive's tower letters (seoul_towers.TOWERS)
MODULE = Path(__file__).stem              # this module's stem, for seoul_towers.archive_towers' NOTE
LOBBY_STEM = "seoul_towers_lobby"         # the lobby module, read for its openings
LOBBY_OPENINGS_FN = "openings"            # its openings(ctx, record) -> [[(x, y), ...], ...]

# The show's lit lines (answer 63; agreed by s4 with s3, the rig's shape): each continuous Tower white line is one
# ArchDomain (RoomTypes.ArchDomain); ShowLines gives each strip part its run and sample, and SeoulTowers.luau tags
# them (the fixture tag and the run, venue, domain and sample attributes are the Luau side's names).
VENUE_ID = SR.VENUE_ID                    # the stadium's Kit.ShowVenues id
VENUE_KEY = "ShowVenue"                   # the section's venue id for its lit lines
DOMAINS_KEY = "ArchDomains"               # the section table of domains
LINES_KEY = "ShowLines"                   # the section table of {part, run, sample}, one row per strip part
TOPOLOGY_PATH, TOPOLOGY_RING = "path", "ring"   # RoomTypes.DomainTopology
DOMAIN_ORIGIN, DOMAIN_DIRECTION, DOMAIN_RADIUS = 0, 1, 1   # u from 0 at sample 1, running bottom to top (or CCW)
RUN_ID = "%s.Line.%s"                     # a run's id: <tower key>.Line.<label>, the label from the line's structure
RUN_LABEL = "%s%02d"                      # a pattern line's label: its family letter and index
RISE, FALL, COLUMN, BRACE, GIRDLE = "R", "L", "C", "B", "G"   # diagonals rising CCW / CW, columns, braces, girdles
POST_LABEL = "Post%d%s%s%d"               # an aperture post's edge run: post (1, 2), face, edge, run up the post
LINTEL_LABEL = "Lintel%s%s"               # a lintel edge: Top or Bottom, edge
FACE_OUT, FACE_SLOT, LINTEL_TOP, LINTEL_BOTTOM = "Out", "Slot", "Top", "Bottom"
EDGE = {-1: "L", 1: "R"}                  # a member's two edges across its width
STRIP_NAME = "%s_%d_%s"                   # a strip part's name: run id, sample, edge (unique in the section)

# Components (Meta.component); a house object's role (house.skyscrapers.<role>.<nnn>) is ROLE_PREFIX + its component
ROLE_PREFIX = "frame_"                    # keeps this module's house ids apart from the other towers modules'
C_MEMBER, C_GIRDLE, C_LEG, C_RIDGE = "megaframe_member", "megaframe_girdle", "megaframe_leg", "needle_ridge"
C_NODE, C_SHOE = "megaframe_node", "megaframe_shoe"
C_POINT, C_CROWN, C_MAST = "needle_point", "needle_crown", "needle_mast"
C_APERTURE_DETAIL = "aperture_detail"     # strips, joints and plates of the aperture frame (the parent's id)
MEMBER_KINDS = (C_MEMBER, C_GIRDLE, C_LEG, C_RIDGE)

# ---------------------------------------------------------------------------------------------------- sources
SET = ST.SET                              # Kit.Detail.COPLANAR_SET (seoul_towers reads it from Kit)
FACADE_OUT = ST.TIER["slab_out"]          # the facade's outermost line: slab edges this far past the outline
CHUNK_CAP = ST.CHUNK_CAP                  # seoul_plan.CHUNK: parts a chunk model holds at most
MAX_SIZE = ST.MAX_SIZE                    # Roblox's largest part size on any axis
POINT_GLASS_T = ST.KIT_GLASS_T            # the point's glass: the house glass thickness (Kit.Detail.GLASS_T)

# ---------------------------------------------------------------------------------------------------- decisions
# The frame (studs). w across the face, d deep off it.
FRAME_CLEAR = 2.0        # every member's and collar's inner face stands this far past the facade's outer line
STRIP = 1.0              # a Tower white strip's square section, centred on a member's outer edge: slim beside the
                         # members yet a lit line from Moonlight's plaza
COLLAR_SPAN = 1.5        # a node collar's diameter, in the widest member meeting there: past every end's corners
COLLAR_PROUD = STRIP     # a collar's faces stand this far past the deepest member's: the strips end against it
BRACE_SECTIONS = 2       # GUST's braces and SKY GATE's X-braces, and NEEDLE's diamonds, span two level sections;
                         # the foot level is the first multiple of it above the lobby and the gallery's roof
FOOT_SPLAY = 16.0        # a leg's foot stands this much further out than its node (the board's leaning rakers),
                         # less where the raft's edge comes first
SHOE_SPAN = 2.0          # a leg's shoe, square, in leg widths
SHOE_H = 3.0             # the shoe's height above the street; it sinks SET into the plaza
FOOT_CLEAR = 6.0         # a leg and its shoe keep an aisle (README section 4: aisles at least 6) off the gallery
                         # and the lobby's openings
# Per tower (letter): the frame's levels and vertices (seoul_towers_frame_levels: LEVELS RINGS or a step in studs;
# VERTICES a stride or a tuple of loft vertex indices), the pattern's member sizes (SIZE_KEYS, (w, d)), and in the
# frame's vertices the girdle's step, the columns' step and which vertices carry legs. Every tower keeps the
# archive's lofts' frame: a level on every ring and a line on every vertex.
LEVELS, VERTICES = FL.LEVELS, FL.VERTICES
SIZE_KEYS = ("diag", "column", "brace", "girdle")   # a spec's member sizes; the offset clears the largest
SPEC = {
    NEEDLE: {LEVELS: FL.RINGS, VERTICES: FL.EVERY_VERTEX, "diag": (5.0, 4.0), "girdle": (4.0, 4.0), "girdle_step": 1,
             "leg_step": 2},
    GUST: {LEVELS: FL.RINGS, VERTICES: FL.EVERY_VERTEX, "column": (8.0, 5.0), "brace": (5.0, 4.0),
           "girdle": (4.0, 4.0), "girdle_step": 2, "leg_step": 4, "column_step": 4},
    SKY_GATE: {LEVELS: FL.RINGS, VERTICES: FL.EVERY_VERTEX, "column": (9.0, 6.0), "brace": (5.0, 4.0),
               "girdle": (4.0, 4.0), "girdle_step": 1, "leg_step": 1, "column_step": 1},
}

# NEEDLE's top (answer 51, d2's reading: "a short faceted point and a slim mast; the tower ends a little over
# 1,000 m").
NEEDLE_TOP = 3500.0      # the mast's top above the street (1,050 m): the tower's height overall
POINT_H = 100.0          # the faceted point's apex above the loft's top: short beside the loft's 119-stud sections
RIDGE = (3.0, 3.0)       # the point's ridge members (w, d): slimmer than the diagrid's, on its rising lines
CROWN_AT = 0.6           # the share of the point's height where the glass and the ridges end on the crown: below it
                         # every ridge clears the glass and its neighbours (checked), above it they would crowd
CROWN_LIP = 1.0          # the crown stands this far past the ridges' outer corners and strips where they end on it
MAST_PIECES = 4          # the mast's sections, each slimmer than the one below
MAST_D = 6.0             # the lowest section's diameter
MAST_TAPER = 0.75        # each section's diameter over the one below's
MAST_RING_H = 1.5        # the collar where two sections meet: its height
MAST_RING_OUT = 0.75     # and how far it stands past the lower section

# SKY GATE's aperture frame detail (answer 22's house detail).
POST_PANELS = 8          # the posts' panels between the shaft's top and the lintel: joints between them
JOINT_H = 1.0            # a panel joint's height
JOINT_PROUD = 0.2        # and how far it stands off the post's faces
PLATE_T = 0.6            # a node plate's thickness, on the lintel's face plane
PLATE_DROP = 24.0        # a head plate reaches this far below the lintel; a foot plate this far up the post
PLATE_INSET = 1.0        # plates stop this far inside the post's edges and the lintel's top (clear of the strips)
# The sky pod (answer 53: about 96 long across the slot, past the posts both ways): the slot's reach either way of
# the lintel's centre along its cross axis, which seoul_towers_sky.pod_box takes for the pod's ends (less a coplanar
# set). The pod's box itself is the sky module's pod_box at its level.
POD_HALF = 48.0
POD_MARGIN = 2.0         # aperture detail keeps this far above and below the pod
SKY_STEM = "seoul_towers_sky"             # the sky module: level(ctx, key) and pod_box(ctx, z)

# Checks
NODE_TOL = 0.05          # a member's end within this of its node's centre (the tables keep 3 places)
APERTURE_TOL = 0.1       # the aperture frame against the archive
TOP_TOL = 0.01           # the mast's top against POINT and MAST sections
MEMBER_SAMPLES = 9       # points along each inner long edge in the clearance check
ROUND = 3                # places in the Frame table's numbers (seoul_plan.DIGITS)
UP = TR.UP
SIDE = (-1, 1)


# ---------------------------------------------------------------------------------------------------- geometry
def _flat_unit(v):
    return TR.unit((v[0], v[1], 0.0), "frame radial")


def _radial(centre, p):
    return _flat_unit((p[0] - centre[0], p[1] - centre[1]))


def _facet_angle(centre, polys, verts):
    """The largest angle between a frame vertex's radial and either loft facet beside it, over every level's
    polygon (radians)."""
    worst, c = 0.0, centre
    for pts in polys:
        n = len(pts)
        for k in verts:
            r = _radial(c, pts[k])
            for a, b in ((pts[k - 1], pts[k]), (pts[k], pts[(k + 1) % n])):
                e = _flat_unit((b[0] - a[0], b[1] - a[1]))
                normal = (e[1], -e[0], 0.0)
                if TR.dot(normal, r) < 0:
                    normal = TR.scale(normal, -1)
                worst = max(worst, math.acos(max(-1.0, min(1.0, TR.dot(normal, r)))))
    return worst


def _offset(tower, spec, polys, verts, span):
    """The tower's node offset from the loft: the deepest collar and widest member clear the facade's outer line by
    FRAME_CLEAR at the steepest facet of the levels' polygons, plus the sag of a straight member over `span` loft
    facets (round the first level's widest radius)."""
    sizes = [spec[k] for k in SIZE_KEYS if k in spec]
    w = COLLAR_SPAN * max(s[0] for s in sizes)
    half_d = max(s[1] for s in sizes) / 2 + COLLAR_PROUD
    theta = _facet_angle(tower["centre"], polys, verts)
    r = max(math.hypot(p[0] - tower["centre"][0], p[1] - tower["centre"][1]) for p in polys[0])
    sag = r * (1 - math.cos(math.pi * span / tower["sides"])) if span > 1 else 0.0
    return (FACADE_OUT + FRAME_CLEAR + half_d) / math.cos(theta) + w / 2 * math.tan(theta) + sag


def _seg_dist(p, a, b):
    ab = (b[0] - a[0], b[1] - a[1])
    L2 = ab[0] * ab[0] + ab[1] * ab[1]
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / L2))
    return math.hypot(p[0] - a[0] - ab[0] * t, p[1] - a[1] - ab[1] * t)


def _inside(p, poly):
    hit = False
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]):
            x = a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
            if p[0] < x:
                hit = not hit
    return hit


def _outside_by(p, poly):
    """Signed plan distance of p outside a polygon (negative inside)."""
    d = min(_seg_dist(p, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly)))
    return -d if _inside(p, poly) else d


def _segments_cross(a, b, c, d):
    def orient(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return (orient(a, b, c) * orient(a, b, d) < 0) and (orient(c, d, a) * orient(c, d, b) < 0)


def _seg_poly_dist(a, b, poly):
    """Plan distance from segment ab to a polygon (0 when they meet)."""
    if _inside(a, poly) or _inside(b, poly):
        return 0.0
    n = len(poly)
    best = math.inf
    for i in range(n):
        c, d = poly[i], poly[(i + 1) % n]
        if _segments_cross(a, b, c, d):
            return 0.0
        best = min(best, _seg_dist(c, a, b), _seg_dist(d, a, b), _seg_dist(a, c, d), _seg_dist(b, c, d))
    return best


def _ends(row):
    """A member row's two end centres (along its local X)."""
    c = SR.COLUMNS[SR.KEY_PARTS]
    get = dict(zip(c, row))
    x, _, _ = TR.axes(get["yaw"], get["pitch"], get["roll"])
    mid = (get["cx"], get["cy"], get["cz"])
    return TR.add(mid, TR.scale(x, -get["sx"] / 2)), TR.add(mid, TR.scale(x, get["sx"] / 2))


# ---------------------------------------------------------------------------------------------------- the writer
class Chunks:
    """A tower's Frame chunk models: parts go in the current chunk while it has room for the whole group."""

    def __init__(self, rows, tower):
        self.rows, self.tower = rows, tower
        self.models, self.count = [], 0

    def take(self, n):
        if len(self.models) == 0 or self.count + n > CHUNK_CAP:
            name = "%s%s%d" % (self.tower["key"], CHUNK_MARK, len(self.models) + 1)
            self.models.append(self.rows.model(name, self.tower["model"], SR.STREAM_PERSISTENT, attrs={
                ST.ATTR_SOURCE: self.tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: FRAME_KEY,
                ST.ATTR_PLACEMENT: self.tower["key"]}))
            self.count = 0
        self.count += n
        return self.models[-1]


class Frame:
    """One tower's frame: nodes (key -> point, outward normal), members planned between node keys, then written."""

    def __init__(self, ctx, rows, ids, tower, spec=None):
        self.ctx, self.rows, self.ids, self.tower = ctx, rows, ids, tower
        self.spec = SPEC[tower["letter"]] if spec is None else spec
        self.centre = tower["centre"]
        self.levels = FL.levels(tower, self.spec)
        self.polys = FL.polygons(tower, self.levels)
        self.verts = FL.frame_vertices(tower, self.spec)
        self.n = len(self.verts)
        self.last = len(self.levels) - 1
        self.foot = FL.foot_level(self.levels, _foot_clear(ctx, tower), BRACE_SECTIONS)
        # GUST's brace halves run column_step / 2 frame facets (through the mid vertex); every other member one
        span = self.spec["column_step"] // 2 if tower["letter"] == GUST else 1
        base = _offset(tower, self.spec, self.polys, self.verts,
                       FL.loft_span(self.verts, tower["sides"], max(span, self.spec["girdle_step"])))
        # between levels off the rings, far enough out that each vertex line's chord clears the loft's rings
        self.off = FL.chord_offset(base, FL.chord_bulges(tower, self.levels, self.polys, self.verts))
        self.nodes = {}          # key -> (point, normal)
        self.plan = []           # (key0, key1, (w, d), component)
        self.chunks = Chunks(rows, tower)
        self.parts = 0
        self.legs, self.legs_left = 0, 0
        self.members = 0
        self.runs = {}           # run id -> [topology, samples]
        self.lines = []          # ShowLines rows

    # nodes
    def vertex(self, i, k):
        key = (i, k % self.n)
        if key not in self.nodes:
            z, pts = self.levels[i], self.polys[i]
            p = pts[self.verts[k % self.n]]
            r = _radial(self.centre, p)
            self.nodes[key] = ((p[0] + r[0] * self.off, p[1] + r[1] * self.off, z), r)
        return key

    def mean(self, key, keys):
        pts = [self.nodes[k][0] for k in keys]
        p = tuple(sum(q[j] for q in pts) / len(pts) for j in range(3))
        self.nodes[key] = (p, _radial(self.centre, p))
        return key

    def bar(self, a, b, size, run, comp=C_MEMBER):
        self.plan.append((a, b, size, comp, run))

    def run(self, family, index, topology=TOPOLOGY_PATH):
        """A pattern line's run id: a helix's or column's index wraps round the vertices; a girdle's is its level."""
        rid = RUN_ID % (self.tower["key"], RUN_LABEL % (family, index if family == GIRDLE else index % self.n))
        self.runs.setdefault(rid, [topology, 0])
        return rid

    # patterns
    def needle(self):
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(0, self.n, 2):
                mid = self.vertex(s + 1, k + 1)
                rise = self.run(RISE, (k - s) % self.n // 2)
                fall = self.run(FALL, (k + 2 + s) % self.n // 2)
                for a, b, run in ((k, k + 2, rise), (k + 2, k, fall)):
                    self.bar(self.vertex(s, a), mid, self.spec["diag"], run)
                    self.bar(mid, self.vertex(s + 2, b), self.spec["diag"], run)

    def columns(self):
        for i in range(self.foot, self.last):
            for k in range(0, self.n, self.spec["column_step"]):
                run = self.run(COLUMN, k // self.spec["column_step"])
                self.bar(self.vertex(i, k), self.vertex(i + 1, k), self.spec["column"], run)

    def gust_braces(self):
        step = self.spec["column_step"]
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(0, self.n, step):
                mid = self.vertex(s + 1, k + step // 2)
                run = self.run(BRACE, (k + step + step // 2 * s) % self.n // step)   # constant along the brace line
                self.bar(self.vertex(s, k + step), mid, self.spec["brace"], run)
                self.bar(mid, self.vertex(s + 2, k), self.spec["brace"], run)

    def x_braces(self):
        for s in range(self.foot, self.last - BRACE_SECTIONS + 1, BRACE_SECTIONS):
            for k in range(self.n):
                corners = [self.vertex(s, k), self.vertex(s, k + 1), self.vertex(s + 2, k), self.vertex(s + 2, k + 1)]
                x = self.mean(("x", s, k), corners)
                rise = self.run(RISE, k - s // 2)       # (s, k) up to (s + 2, k + 1)
                fall = self.run(FALL, k + 1 + s // 2)   # (s, k + 1) up to (s + 2, k)
                self.bar(corners[0], x, self.spec["brace"], rise)
                self.bar(x, corners[3], self.spec["brace"], rise)
                self.bar(corners[1], x, self.spec["brace"], fall)
                self.bar(x, corners[2], self.spec["brace"], fall)

    def girdle(self, i):
        step = self.spec["girdle_step"]
        run = self.run(GIRDLE, i, TOPOLOGY_RING)
        for k in range(0, self.n, step):
            self.bar(self.vertex(i, k), self.vertex(i, k + step), self.spec["girdle"], run, C_GIRDLE)

    # the foot
    def legs_down(self, keep_off):
        found = self.ctx.objects[_tower_ids(self.tower)[0]]
        (fx, fy, _), (fsx, fsy, _), fyaw = ST.box_parts(self.ctx, found)
        u = (math.cos(math.radians(fyaw)), math.sin(math.radians(fyaw)))
        v = (-u[1], u[0])
        size = self.spec.get("column", self.spec.get("diag"))
        shoe = SHOE_SPAN * size[0]
        reach = max(size[0] / 2, shoe / math.sqrt(2)) + FOOT_CLEAR
        base = self.polys[0]
        for k in range(0, self.n, self.spec["leg_step"]):
            top = self.vertex(self.foot, k)
            b = base[self.verts[k]]
            r = _radial(self.centre, b)
            t = self._foot_reach(b, r, (fx, fy), u, v, fsx / 2, fsy / 2)
            foot = (b[0] + r[0] * t, b[1] + r[1] * t, SHOE_H)
            if any(_seg_poly_dist(self.nodes[top][0], foot, poly) < reach for poly in keep_off):
                self.legs_left += 1
                continue
            self.nodes[("foot", k)] = (foot, r)
            self.bar(top, ("foot", k), size, self.foot_run(k), C_LEG)
            self.legs += 1

    def foot_run(self, k):
        """The line a leg at vertex k starts: NEEDLE's rising diagonal from its foot node, else the column."""
        if self.tower["letter"] == NEEDLE:
            return self.run(RISE, (k - self.foot) % self.n // 2)
        return self.run(COLUMN, k // self.spec["column_step"])

    def _foot_reach(self, p, r, c, u, v, hu, hv):
        """How far out along r from p a foot goes: FOOT_SPLAY past the offset, kept over the raft."""
        t = self.off + FOOT_SPLAY
        for axis, half in ((u, hu), (v, hv)):
            pu = (p[0] - c[0]) * axis[0] + (p[1] - c[1]) * axis[1]
            ru = r[0] * axis[0] + r[1] * axis[1]
            if abs(ru) > 1e-9:
                t = min(t, ((half if ru > 0 else -half) - pu) / ru)
        return t

    # writing
    def node_sizes(self):
        size = {}
        for a, b, (w, d), _, _ in self.plan:
            for k in (a, b):
                w0, d0 = size.get(k, (0.0, 0.0))
                size[k] = (max(w0, w), max(d0, d))
        return size

    def samples(self):
        """Each planned member's sample on its run: a path's from the bottom up (by its ends' mean height), a ring's
        in plan order (CCW round the tower)."""
        by_run = {}
        for i, (a, b, _, _, run) in enumerate(self.plan):
            by_run.setdefault(run, []).append(i)
        out = [0] * len(self.plan)
        for run, members in by_run.items():
            if self.runs[run][0] == TOPOLOGY_PATH:
                members.sort(key=lambda i: (self.nodes[self.plan[i][0]][0][2] + self.nodes[self.plan[i][1]][0][2], i))
            for n, i in enumerate(members, start=1):
                out[i] = n
            self.runs[run][1] = len(members)
        return out

    def write_members(self, sizes):
        for (a, b, (w, d), comp, run), sample in zip(self.plan, self.samples()):
            self.member(self.nodes[a][0], self.nodes[b][0], w, d, comp,
                        (COLLAR_SPAN * sizes[a][0] / 2, COLLAR_SPAN * sizes[b][0] / 2), (run, sample))

    def strip(self, a, b, up, model, meta, show, edge):
        """A Tower white strip a to b (depth along up), named for its run, sample and edge, in ShowLines."""
        part = TR.member(self.rows, a, b, STRIP, STRIP, finish=WHITE, meta=meta, flags=LIT, model=model, up=up)
        run, sample = show
        self.rows.name(part, STRIP_NAME % (run, sample, edge))
        self.lines.append(dict(part=part, run=run, sample=sample))
        self.parts += 1

    def member(self, p0, p1, w, d, comp, trims, show):
        """A P:Stainless member p0 to p1 (its depth radial off the tower's axis) and its two lit edges, trims[0] and
        trims[1] short of its ends; show the (run, sample) its strips light."""
        model = self.chunks.take(1 + len(SIDE))
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + comp), ST.GROUP, comp, self.tower["key"])
        part = TR.member(self.rows, p0, p1, w, d, finish=STEEL, meta=meta, flags=STRUCT, model=model,
                         centre=self.centre)
        row = self.rows.part(part)
        x, y, z = TR.axes(row[7], row[8], row[9])
        for side in SIDE:
            off = TR.add(TR.scale(y, d / 2), TR.scale(z, side * w / 2))
            a = TR.add(TR.add(p0, off), TR.scale(x, trims[0]))
            b = TR.add(TR.add(p1, off), TR.scale(x, -trims[1]))
            self.strip(a, b, y, model, meta, show, EDGE[side])
        self.parts += 1
        self.members += 1

    def write_nodes(self, sizes):
        for key, (w, d) in sizes.items():
            p, normal = self.nodes[key]
            if key[0] == "foot":
                self.shoe(p, normal, w)
                continue
            length = d + 2 * COLLAR_PROUD
            self.collar(p, normal, length, COLLAR_SPAN * w, C_NODE)

    def collar(self, p, normal, length, dia, comp):
        model = self.chunks.take(1)
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + comp), ST.GROUP, comp, self.tower["key"])
        hint = UP if abs(normal[2]) < 1 - 1e-9 else (1.0, 0.0, 0.0)
        yaw, pitch, roll = TR.angles(normal, hint)
        self.rows.cyl(p[0], p[1], p[2], length, dia, dia, yaw, pitch, roll, finish=STEEL, meta=meta, flags=STRUCT,
                      model=model)
        self.parts += 1

    def shoe(self, p, normal, w):
        model = self.chunks.take(1)
        meta = self.rows.meta(self.ids.next(ROLE_PREFIX + C_SHOE), ST.GROUP, C_SHOE, self.tower["key"])
        s = SHOE_SPAN * w
        h = SHOE_H + SET
        yaw = math.degrees(math.atan2(normal[1], normal[0]))
        self.rows.box(p[0], p[1], SHOE_H - h / 2, s, s, h, yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
        self.parts += 1

    def domains(self):
        return [dict(id=rid, group=self.tower["key"], topology=topo, sampleCount=n, origin=DOMAIN_ORIGIN,
                     direction=DOMAIN_DIRECTION, radius=DOMAIN_RADIUS) for rid, (topo, n) in sorted(self.runs.items())]

    def build(self, keep_off):
        letter = self.tower["letter"]
        if letter == NEEDLE:
            self.needle()
        else:
            self.columns()
            if letter == GUST:
                self.gust_braces()
            else:
                self.x_braces()
        self.girdle(self.foot)
        self.girdle(self.last)
        self.legs_down(keep_off)
        sizes = self.node_sizes()
        self.write_members(sizes)
        self.write_nodes(sizes)
        return sizes


def _tower_ids(tower):
    """(foundation id, gallery id) of a tower record (seoul_towers.TOWERS)."""
    for row in ST.TOWERS:
        if row[0] == tower["key"]:
            return row[5], row[6]
    raise ValueError("seoul_towers_frame: %s isn't one of seoul_towers.TOWERS" % tower["key"])


def _foot_clear(ctx, tower):
    """The height the foot level stands above: the lobby's top (seoul_towers LOBBY_TOP) or the podium gallery's roof
    (its archive box's top), the higher."""
    (_, _, gz), (_, _, gsz), _ = ST.box_parts(ctx, ctx.objects[_tower_ids(tower)[1]])
    return max(ST.LOBBY_TOP, gz + gsz / 2)


def _keep_off(ctx, tower, lobby):
    """Plan polygons the legs keep FOOT_CLEAR off: the tower's podium gallery and the lobby's openings."""
    polys = [ctx.outline(ctx.objects[_tower_ids(tower)[1]])]
    if lobby is not None:
        polys += [list(p) for p in lobby(ctx, tower)]
    return polys


def _lobby_openings():
    path = HERE / (LOBBY_STEM + ".py")
    if not path.exists():
        print("NOTE seoul_towers_frame: %s.py not yet written; the legs clear the galleries only" % LOBBY_STEM)
        return None
    fn = runpy.run_path(str(path), run_name="notmain").get(LOBBY_OPENINGS_FN)
    if fn is None:
        print("NOTE seoul_towers_frame: %s has no %s(ctx, record); the legs clear the galleries only"
              % (LOBBY_STEM, LOBBY_OPENINGS_FN))
    return fn


# ---------------------------------------------------------------------------------------------------- the needle
def point_heights(tower):
    """(apex z, crown z, mast top z): the point's apex POINT_H over the loft's top, the crown's foot CROWN_AT of
    the way up, and NEEDLE_TOP."""
    apex = tower["top"] + POINT_H
    return apex, tower["top"] + CROWN_AT * POINT_H, NEEDLE_TOP


def _toward(p, q, f):
    return tuple(a + (b - a) * f for a, b in zip(p, q))


def needle_top(frame, sizes):
    """The point: per facet a glass trapezoid from the top ring to the crown's foot (toward the apex), the ridges on
    the diagrid's rising lines ending on the crown, the crown (a cap from its foot to the apex) and the mast on it."""
    t, rows = frame.tower, frame.rows
    apex_z, crown_z, mast_top = point_heights(t)
    apex = (t["centre"][0], t["centre"][1], apex_z)
    z, pts = frame.levels[frame.last], frame.polys[frame.last]   # the loft's top ring
    sides = len(pts)
    meta = rows.meta(frame.ids.next(ROLE_PREFIX + C_POINT), ST.GROUP, C_POINT, t["key"])
    inside = (t["centre"][0], t["centre"][1], z)
    for k in range(sides):
        a, b = (*pts[k], z), (*pts[(k + 1) % sides], z)
        a1, b1 = _toward(a, apex, CROWN_AT), _toward(b, apex, CROWN_AT)
        for tri in ((a, b, b1), (a, b1, a1)):
            TR.triangle(rows, *tri, POINT_GLASS_T, finish=GLASS, meta=meta, flags=STRUCT, model=frame.chunks.take(2),
                        inside=inside)
            frame.parts += 2
    reach = 0.0
    for k in range(0, frame.n, 2):
        key = frame.vertex(frame.last, k)
        p0 = frame.nodes[key][0]
        end = _toward(p0, apex, (crown_z - p0[2]) / (apex_z - p0[2]))
        reach = max(reach, math.hypot(end[0] - apex[0], end[1] - apex[1]))
        run = frame.run(RISE, (k - frame.last) % frame.n // 2)   # the rising diagonal ending at this node goes on
        frame.runs[run][1] += 1
        frame.member(p0, end, RIDGE[0], RIDGE[1], C_RIDGE, (COLLAR_SPAN * sizes[key][0] / 2, 0.0),
                     (run, frame.runs[run][1]))
    radius = reach + math.hypot(RIDGE[0] / 2 + STRIP / 2, RIDGE[1] / 2 + STRIP / 2) + CROWN_LIP
    frame.collar((apex[0], apex[1], (crown_z + apex_z) / 2), UP, apex_z - crown_z, 2 * radius, C_CROWN)
    mast(frame, apex_z, mast_top)


def mast(frame, z0, z1):
    t, rows = frame.tower, frame.rows
    meta = rows.meta(frame.ids.next(ROLE_PREFIX + C_MAST), ST.GROUP, C_MAST, t["key"])
    piece = (z1 - z0) / MAST_PIECES
    yaw, pitch, roll = TR.angles(UP, (1.0, 0.0, 0.0))
    x, y = t["centre"]
    for i in range(MAST_PIECES):
        d = MAST_D * MAST_TAPER ** i
        model = frame.chunks.take(1 if i == 0 else 2)
        rows.cyl(x, y, z0 + piece * (i + 0.5), piece, d, d, yaw, pitch, roll, finish=STEEL, meta=meta, flags=STRUCT,
                 model=model)
        frame.parts += 1
        if i > 0:
            ring = d / MAST_TAPER + 2 * MAST_RING_OUT
            rows.cyl(x, y, z0 + piece * i, MAST_RING_H, ring, ring, yaw, pitch, roll, finish=STEEL, meta=meta,
                     flags=STRUCT, model=model)
            frame.parts += 1


# -------------------------------------------------------------------------------------------- SKY GATE's aperture
def aperture_boxes(ctx):
    """[(id, role, centre, size, yaw)] of the archive's aperture posts and lintel (seoul_towers.FRAME_IDS)."""
    out = []
    for oid in ST.FRAME_IDS:
        obj = ctx.objects[oid]
        c, s, yaw = ST.box_parts(ctx, obj)
        out.append((oid, obj["role"], c, s, yaw))
    return out


def pod_frame(ctx):
    """The lintel's frame and the slot: (centre, u along the lintel, v across it, (u0, u1) between the posts' inner
    faces)."""
    boxes = aperture_boxes(ctx)
    lintel = next(b for b in boxes if b[1] == ST.ROLE_LINTEL)
    u, _, v = TR.axes(lintel[4], 0, 0)   # local X along the lintel; local Z across it (local Y is up)
    c = lintel[2]
    faces = []
    for _, role, pc, ps, _ in boxes:
        if role == ST.ROLE_POST:
            pu = TR.dot(TR.sub(pc, c), u)
            faces.append(pu - ps[0] / 2 if pu > 0 else pu + ps[0] / 2)
    return c, u, v, (min(faces), max(faces))


def aperture(frame):
    ctx, rows, t = frame.ctx, frame.rows, frame.tower
    boxes = aperture_boxes(ctx)
    lintel = next(b for b in boxes if b[1] == ST.ROLE_LINTEL)
    lc, ls = lintel[2], lintel[3]
    l_bottom, l_top = lc[2] - ls[2] / 2, lc[2] + ls[2] / 2
    c, u, v, slot = pod_frame(ctx)
    pod = sky_pod(ctx, t["key"])
    if pod is None:
        print("NOTE seoul_towers_frame: %s.py not yet written; the aperture's slot detail runs through the pod's "
              "height" % SKY_STEM)
        band = None
    else:
        band = (pod["z0"], pod["z1"])
    posts = 0
    for oid, role, pc, ps, yaw in boxes:
        meta = rows.meta(oid, ST.GROUP, role, t["key"])
        detail = rows.meta(oid, ST.GROUP, C_APERTURE_DETAIL, t["key"])
        if role == ST.ROLE_LINTEL:
            model = frame.chunks.take(1)
            rows.box(*pc, *ps, yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
            frame.parts += 1
            lintel_strips(frame, pc, ps, u, v, slot, detail)
            continue
        model = frame.chunks.take(1)
        rows.box(*pc, ps[0], ps[1] - 2 * SET, ps[2], yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
        frame.parts += 1
        posts += 1
        post_detail(frame, (pc, ps, yaw, posts), u, v, (t["top"], l_bottom, l_top, band), lc, detail)


def _run(frame, a, b, up, detail, label):
    """A Tower white edge run a to b of the aperture frame (depth along up): a domain of one sample."""
    rid = RUN_ID % (frame.tower["key"], label)
    frame.runs[rid] = [TOPOLOGY_PATH, 1]
    frame.strip(a, b, up, frame.chunks.take(1), detail, (rid, 1), label)


def lintel_strips(frame, c, s, u, v, slot, detail):
    """Tower white along the lintel's top long edges and, across the slot only, its bottom ones."""
    for side in SIDE:
        e = TR.scale(v, side * s[1] / 2)
        top = TR.add(TR.add(c, e), (0.0, 0.0, s[2] / 2))
        _run(frame, TR.add(top, TR.scale(u, -s[0] / 2)), TR.add(top, TR.scale(u, s[0] / 2)), UP, detail,
             LINTEL_LABEL % (LINTEL_TOP, EDGE[side]))
        bottom = TR.add(TR.add(c, e), (0.0, 0.0, -s[2] / 2))
        _run(frame, TR.add(bottom, TR.scale(u, slot[0])), TR.add(bottom, TR.scale(u, slot[1])), UP, detail,
             LINTEL_LABEL % (LINTEL_BOTTOM, EDGE[side]))


def sky_pod(ctx, key):
    """The sky module's pod box at its floor's level ({x0, y0, x1, y1, z0, z1, slot}), or None without the module."""
    path = HERE / (SKY_STEM + ".py")
    if not path.exists():
        return None
    sky = runpy.run_path(str(path), run_name="notmain")
    return sky["pod_box"](ctx, sky["level"](ctx, key)[0])


def _pod_clear_runs(z0, z1, band):
    """The parts of z0..z1 clear of the pod's height band (z0, z1) by POD_MARGIN (all of it without a band)."""
    if band is None:
        return [(z0, z1)]
    lo, hi = band[0] - POD_MARGIN, band[1] + POD_MARGIN
    return [(a, b) for a, b in ((z0, min(z1, lo)), (max(z0, hi), z1)) if b > a]


def post_detail(frame, post, u, v, heights, lc, detail):
    """A post's lit edges, panel joints and node plates. post: (centre, size, yaw, its number from 1); heights:
    (shaft top, lintel bottom, lintel top, the pod's height band or None)."""
    rows = frame.rows
    pc, ps, yaw, number = post
    shaft, l_bottom, l_top, band = heights
    sy = ps[1] - 2 * SET
    inward = 1 if TR.dot(TR.sub(lc, pc), u) > 0 else -1
    for face, label, runs in ((-inward, FACE_OUT, [(shaft, l_bottom)]),
                              (inward, FACE_SLOT, _pod_clear_runs(shaft, l_bottom, band))):
        for side in SIDE:
            edge = TR.add(TR.add(pc, TR.scale(u, face * ps[0] / 2)), TR.scale(v, side * sy / 2))
            for n, (z0, z1) in enumerate(runs, start=1):
                _run(frame, (edge[0], edge[1], z0), (edge[0], edge[1], z1), TR.scale(u, face), detail,
                     POST_LABEL % (number, label, EDGE[side], n))
    step = (l_bottom - shaft) / POST_PANELS
    for i in range(1, POST_PANELS):
        z = shaft + i * step
        if _pod_clear_runs(z - JOINT_H / 2, z + JOINT_H / 2, band) != [(z - JOINT_H / 2, z + JOINT_H / 2)]:
            continue
        model = frame.chunks.take(1)
        rows.box(pc[0], pc[1], z, ps[0] + 2 * JOINT_PROUD, sy + 2 * JOINT_PROUD, JOINT_H, yaw, finish=JOINT_FINISH,
                 meta=detail, flags=STRUCT, model=model)
        frame.parts += 1
    l_half = ps[1] / 2
    for z0, z1 in ((l_bottom - PLATE_DROP, l_top - PLATE_INSET), (shaft, shaft + PLATE_DROP)):
        for side in SIDE:
            p = TR.add(pc, TR.scale(v, side * (l_half + PLATE_T / 2)))
            model = frame.chunks.take(1)
            rows.box(p[0], p[1], (z0 + z1) / 2, ps[0] - 2 * PLATE_INSET, PLATE_T, z1 - z0, yaw, finish=STEEL,
                     meta=detail, flags=STRUCT, model=model)
            frame.parts += 1


# ---------------------------------------------------------------------------------------------------- add
def add(ctx, rows, towers, specs=SPEC):
    ids = TR.HouseIds()
    lobby = _lobby_openings()
    out, domains, lines = [], [], []
    for tower in ST.archive_towers(towers, MODULE):
        frame = Frame(ctx, rows, ids, tower, specs[tower["letter"]])
        sizes = frame.build(_keep_off(ctx, tower, lobby))
        top = tower["top"]
        if tower["letter"] == NEEDLE:
            needle_top(frame, sizes)
            top = point_heights(tower)[2]
        elif tower["letter"] == SKY_GATE:
            aperture(frame)
        out.append(dict(key=tower["key"], offset=round(frame.off, ROUND), members=frame.members,
                        nodes=len(sizes), legs=frame.legs, legsLeft=frame.legs_left, parts=frame.parts,
                        chunks=len(frame.chunks.models), top=round(top, ROUND)))
        domains += frame.domains()
        lines += frame.lines
    return {FRAME_KEY: out, DOMAINS_KEY: domains, LINES_KEY: lines, VENUE_KEY: VENUE_ID} if out else {FRAME_KEY: out}


# ---------------------------------------------------------------------------------------------------- checks
def _col(name):
    return SR.COLUMNS[SR.KEY_PARTS].index(name)


def _frame_parts(dec, key):
    """(parts, model indices) of a tower's Frame chunks in a decoded table set (seoul_rows.reader(tables).decoded()),
    each part as {column: value} with its Meta's source id and component."""
    models = {i + 1 for i, m in enumerate(dec[SR.KEY_MODELS]) if m[0].startswith(key + CHUNK_MARK)}
    meta = dec[SR.KEY_META]
    cols = SR.COLUMNS[SR.KEY_PARTS]
    out = []
    for r in dec[SR.KEY_PARTS]:
        if r[_col("model")] in models:
            p = dict(zip(cols, r))
            m = meta[p["meta"] - 1] if p["meta"] > 0 else ("", "", "", "")
            p["source"], p["component"] = m[0], m[2]
            out.append(p)
    return out, models


def _node_points(parts):
    pts = []
    for p in parts:
        if p["shape"] == SR.SHAPE_CYL and p["component"] == C_NODE:
            pts.append(((p["cx"], p["cy"], p["cz"]), p["component"]))
        elif p["component"] == C_SHOE:
            pts.append(((p["cx"], p["cy"], p["cz"] + p["sz"] / 2), C_SHOE))
    return pts


def _on_crown(e, crowns):
    """Whether a point lies on a crown (a vertical cylinder): within its radius, from its foot to its top."""
    return any(math.hypot(e[0] - c["cx"], e[1] - c["cy"]) <= c["sy"] / 2
               and c["cz"] - c["sx"] / 2 - NODE_TOL <= e[2] <= c["cz"] + c["sx"] / 2 for c in crowns)


def _check_nodes(parts):
    """(ends off a node, collars shared by fewer than two members)."""
    nodes = _node_points(parts)
    grid = {}
    for i, (q, _) in enumerate(nodes):
        grid.setdefault(tuple(round(v) for v in q), []).append(i)
    crowns = [p for p in parts if p["component"] == C_CROWN]
    used = [0] * len(nodes)
    off = 0
    for p in parts:
        if p["finish"] != STEEL or p["component"] not in MEMBER_KINDS:
            continue
        for e in _ends([p[c] for c in SR.COLUMNS[SR.KEY_PARTS]]):
            cell = tuple(round(v) for v in e)
            near = [i for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)
                    for i in grid.get((cell[0] + dx, cell[1] + dy, cell[2] + dz), [])
                    if TR.length(TR.sub(nodes[i][0], e)) <= NODE_TOL]
            if near:
                used[near[0]] += 1
            elif not _on_crown(e, crowns):
                off += 1
    lonely = sum(1 for (q, kind), n in zip(nodes, used) if kind == C_NODE and n < 2)
    return off, lonely


def _inner_points(p):
    """Sample points on the inner side of a member (its two inner long edges) or a collar (its inner end's square)."""
    x, y, z = TR.axes(p["yaw"], p["pitch"], p["roll"])
    c = (p["cx"], p["cy"], p["cz"])
    if p["shape"] == SR.SHAPE_CYL:
        r = min(p["sy"], p["sz"]) / 2
        base = TR.add(c, TR.scale(x, -p["sx"] / 2))
        return [TR.add(base, TR.add(TR.scale(y, a * r), TR.scale(z, b * r))) for a in SIDE for b in SIDE]
    out = []
    for side in SIDE:
        edge = TR.add(c, TR.add(TR.scale(y, -p["sz"] / 2), TR.scale(z, side * p["sy"] / 2)))
        for i in range(MEMBER_SAMPLES):
            out.append(TR.add(edge, TR.scale(x, p["sx"] * (i / (MEMBER_SAMPLES - 1) - 0.5))))
    return out


def _clearance(record, parts):
    """The least clearance of the megaframe's members and collars past the facade's outer line, within the loft."""
    worst = math.inf
    for p in parts:
        if p["component"] not in (C_MEMBER, C_GIRDLE, C_LEG, C_NODE) or p["finish"] != STEEL:
            continue
        for q in _inner_points(p):
            if 0 <= q[2] <= record["top"]:
                worst = min(worst, _outside_by(q, ST.envelope(record, q[2])) - FACADE_OUT)
    return worst


def _check_aperture(ctx, parts):
    worst, found = 0.0, 0
    for oid, role, c, s, yaw in aperture_boxes(ctx):
        for p in parts:
            if p["source"] == oid and p["component"] == role:
                found += 1
                d = [p["cx"] - c[0], p["cy"] - c[1], p["cz"] - c[2], p["sx"] - s[0], p["sy"] - s[1], p["sz"] - s[2]]
                turn = (p["yaw"] - yaw + 90) % 180 - 90
                worst = max([worst, abs(turn)] + [abs(v) for v in d])
    return found, worst


def _pod_hits(pod, parts):
    """Frame parts whose plan bounding box overlaps the pod's box by more than NODE_TOL on every axis."""
    hits = 0
    for p in parts:
        pts = SR.corners([p[col] for col in SR.COLUMNS[SR.KEY_PARTS]])
        over = [min(max(q[i] for q in pts), pod[hi]) - max(min(q[i] for q in pts), pod[lo])
                for i, lo, hi in ((0, "x0", "x1"), (1, "y0", "y1"), (2, "z0", "z1"))]
        if all(o > NODE_TOL for o in over):
            hits += 1
    return hits


def checks(ctx, tables):
    out = []
    frames = {f["key"]: f for f in tables.get(FRAME_KEY, [])}
    dec, total = SR.reader(tables).decoded(), 0
    archive = ST.archive_towers(ST.tower_records(ctx))
    for record in archive:
        key, f = record["key"], frames.get(record["key"])
        if f is None:
            out.append((False, "%s frame: no %s entry" % (key, FRAME_KEY)))
            continue
        parts, models = _frame_parts(dec, key)
        total += len(parts)
        members = sum(1 for p in parts if p["finish"] == STEEL and p["component"] in MEMBER_KINDS)
        out.append((members == f["members"] > 0 and len(parts) == f["parts"],
                    "%s frame: %d members (table %d), %d parts (table %d)" % (key, members, f["members"], len(parts),
                                                                             f["parts"])))
        big = sum(1 for p in parts if max(p["sx"], p["sy"], p["sz"]) > MAX_SIZE)
        longest = max(p["sx"] for p in parts if p["component"] in MEMBER_KINDS)
        out.append((big == 0, "%s frame: every part within %d (longest member %.1f; %d over)"
                    % (key, MAX_SIZE, longest, big)))
        off, lonely = _check_nodes(parts)
        out.append((off == 0 and lonely == 0, "%s frame: every member end on a node within %s (%d off), every "
                    "collar shared (%d alone)" % (key, NODE_TOL, off, lonely)))
        clear = _clearance(record, parts)
        out.append((clear >= FRAME_CLEAR - NODE_TOL, "%s frame: least clearance past the facade's outer line %.2f "
                    "(at least %s; offset %.2f)" % (key, clear, FRAME_CLEAR, f["offset"])))
        per = {}
        for p in parts:
            per[p["model"]] = per.get(p["model"], 0) + 1
        out.append((max(per.values()) <= CHUNK_CAP and len(models) == f["chunks"],
                    "%s frame: %d chunks, the largest %d parts (cap %d)" % (key, len(models), max(per.values()),
                                                                          CHUNK_CAP)))
        out += _tower_checks(ctx, record, f, parts)
        out.append((True, "%s frame: %d parts, %d members, %d nodes, %d legs (%d left out for the gallery or an "
                    "opening)" % (key, len(parts), f["members"], f["nodes"], f["legs"], f["legsLeft"])))
    out += _check_show(dec, tables, [r["key"] for r in archive]) if archive else []
    out.append((True, "frames: %d parts over the %d archive towers" % (total, len(archive))))
    return out


def _check_show(dec, tables, keys):
    """Every frame strip of towers keys is named once and on one ShowLines row; every frame domain's samples run
    1..sampleCount; ids unique. dec: the decoded rows; tables: the section's (design runs: seoul_towers_lines')."""
    domains = [d for d in tables.get(DOMAINS_KEY, []) if d["id"].startswith(tuple(RUN_ID % (k, "") for k in keys))]
    lines = tables.get(LINES_KEY, [])
    ids, count = [d["id"] for d in domains], {d["id"]: d["sampleCount"] for d in domains}
    models, fin, mod = set().union(*(_frame_parts(dec, k)[1] for k in keys)), _col("finish"), _col("model")
    strips = {i + 1 for i, r in enumerate(dec[SR.KEY_PARTS]) if r[fin] == WHITE and r[mod] in models}
    names = {}
    for part, name in dec[SR.KEY_PART_NAMES]:
        if part in strips:
            names.setdefault(part, []).append(name)
    seen = {}
    for row in lines:
        seen.setdefault(row["run"], set()).add(row["sample"])
    on_lines = [row["part"] for row in lines]
    gaps = [rid for rid in ids if seen.get(rid, set()) != set(range(1, count[rid] + 1))]
    unknown = sorted(set(seen) - set(count))
    all_names = [n for v in names.values() for n in v]
    out = [(len(ids) == len(set(ids)) and len(ids) > 0, "show lines: %d domains, ids unique" % len(ids)),
           (sorted(on_lines) == sorted(strips), "show lines: %d ShowLines rows for %d Tower white strips, one each"
            % (len(on_lines), len(strips))),
           (len(gaps) == 0 and len(unknown) == 0, "show lines: every domain's samples 1..sampleCount present (%d "
            "with gaps %s, %d runs without a domain %s)" % (len(gaps), gaps[:3], len(unknown), unknown[:3])),
           (len(names) == len(strips) and all(len(v) == 1 for v in names.values())
            and len(all_names) == len(set(all_names)), "show lines: every strip has one name, %d names unique"
            % len(set(all_names))),
           (tables.get(VENUE_KEY) == VENUE_ID, "show lines: venue %s" % tables.get(VENUE_KEY))]
    return out


def _tower_checks(ctx, record, f, parts):
    out = []
    if record["letter"] == NEEDLE:
        want = point_heights(record)[2]
        high = max(q[2] for p in parts for q in SR.corners([p[c] for c in SR.COLUMNS[SR.KEY_PARTS]]))
        out.append((abs(high - want) <= TOP_TOL and abs(f["top"] - want) <= TOP_TOL,
                    "%s top %.2f (NEEDLE_TOP %s; the point's apex %s over the loft's %.2f)"
                    % (record["key"], high, NEEDLE_TOP, POINT_H, record["top"])))
        glass, gap = _ridge_clearance(record, parts)
        out.append((glass >= 0 and gap > 0, "%s point: the ridges clear the glass by at least %.2f and each other "
                    "by %.2f where they end on the crown" % (record["key"], glass, gap)))
    elif record["letter"] == SKY_GATE:
        found, worst = _check_aperture(ctx, parts)
        out.append((found == len(ST.FRAME_IDS) and worst <= APERTURE_TOL,
                    "%s aperture frame: %d of %d archive boxes, off by at most %.3f (within %s)"
                    % (record["key"], found, len(ST.FRAME_IDS), worst, APERTURE_TOL)))
        pod = sky_pod(ctx, record["key"])
        if pod is None:
            out.append((False, "%s aperture slot: no %s.py, so no pod box to check" % (record["key"], SKY_STEM)))
        else:
            hits = _pod_hits(pod, parts)
            out.append((hits == 0, "%s aperture slot: %d frame parts in the sky pod's box (x %.2f to %.2f, y %.2f "
                        "to %.2f, z %.2f to %.2f)" % (record["key"], hits, pod["x0"], pod["x1"], pod["y0"], pod["y1"],
                                                      pod["z0"], pod["z1"])))
    return out


def _ridge_clearance(record, parts):
    """(the ridges' least clearance outside the point's glass below the crown, the least gap between neighbouring
    ridges with their strips at the crown's foot)."""
    apex_z, crown_z, _ = point_heights(record)
    top = record["top"]
    ring = FL.level_polygon(record, top)
    c = record["centre"]
    ridges = [p for p in parts if p["component"] == C_RIDGE and p["finish"] == STEEL]
    glass = math.inf
    for p in ridges:
        for q in _inner_points(p):
            if top <= q[2] <= crown_z:
                f = (q[2] - top) / (apex_z - top)
                poly = [(c[0] + (v[0] - c[0]) * (1 - f), c[1] + (v[1] - c[1]) * (1 - f)) for v in ring]
                glass = min(glass, _outside_by(q, poly))
    ends = sorted((_ends([p[col] for col in SR.COLUMNS[SR.KEY_PARTS]])[1] for p in ridges),
                  key=lambda e: math.atan2(e[1] - c[1], e[0] - c[0]))
    half = math.hypot(RIDGE[0] / 2 + STRIP / 2, RIDGE[1] / 2 + STRIP / 2)
    gap = min(math.hypot(a[0] - b[0], a[1] - b[1]) - 2 * half for a, b in zip(ends, ends[1:] + ends[:1]))
    return glass, gap
