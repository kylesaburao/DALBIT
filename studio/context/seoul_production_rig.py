#!/usr/bin/env python3
"""The stadium's overhead rig structure as Seoul part rows (brief 42, answers 22 and 39; the contract
docs/detail-notes/seoul/production.md "Rig"): the steel the fixtures hang from. The fixtures and the PA modules are
seoul_production_fixtures' (implementer G's); this module builds only the frame. Pure Python 3, stdlib only.

API
    rows(rs, tables) -> report
        rs is a seoul_rows.RowWriter; tables the Production section's tables (reads "Rig" and "Finish"). Adds the model
        Frame (stream default, under the section's model) holding Atomic chunk models of at most CHUNK_MAX parts each,
        and every part of the rig's structure but the rings' underside lines (underside_rows). Returns a dict:
            members   archive id -> the Parts index of that member's own part (rings excluded)
            rings     ring id -> its band pieces' Parts indices, in order round the ring (Segments of them)
            pieces    ring id -> its band pieces' centre-line ends [(a, b)], a and b plan points (x, y, z)
            chunks    [(Models index, name, parts)] (underside_rows appends its own)
            writer    the chunk writer, for what seoul_production_rams adds to these chunks
            frame     the Frame model's Models index
            lowestChordZ, lowestChordUnder: the lowest truss chord's centre-line z and its underside z
    ring_pieces(ring) -> [(a, b)]: a ring's band pieces' centre-line ends, the shared corners of its polygon.
    underside_rows(rs, tables, report, clear) -> [Parts indices]
        The rings' Tower white underside lines (when the Finish table has the lit key; none otherwise), written after
        whatever hangs from the rings: each piece's line is broken round every part in clear (a list of part corner
        lists, seoul_rows.corners) that comes within LIT_CLEAR of it, leaving LIT_CLEAR each side, and a run shorter
        than LIT_MIN_RUN is left out. Its parts go in chunk CHUNK_RING_LINES under report's Frame, and report's chunks
        gain that chunk.
    underside_segments(ring, pieces, k, clear) -> (yaw, [(centre, length)]): piece k's underside line runs.
    post_rows(report, tables, posts) -> [Parts indices]
        The live laser sets' posts (seoul_production_laserrows.live's Posts: {Id, Position (the foot's x, y, z), Yaw,
        Top, Side}), each one box Side square turned Yaw, from its foot up to its Top, in the structural finish, Meta
        role LASER_POST (its Id's), in chunk CHUNK_LASER_POSTS under report's Frame, flagged as the steel; report's
        chunks gain that chunk. Written before the fixtures, so each post is the MOUNT_TOP its laser stands on.
    free_runs(start, end, cuts, min_run) -> [(lo, hi)]: the stretches of start..end left between the cuts [(lo, hi)],
        each at least min_run long, in order.
    carrier_corners(row) -> a PA carrier row's (Rig.Pa[n].Carrier) part's corners, as rows() writes it.
    column_top(box, beams) -> a column's built top: its shaft's, or the top flange's top of a beam whose end stands on
        it (seoul_production's adapter writes it as each Columns row's Top).
    collar_reach(ring) -> how far a ring's joint collar reaches along a band piece from the piece's corner (the part a
        strip on the band's face stops short of).
    truss_envelope(n, truss) -> the envelope of a truss row, numbered n (envelopes' radial_truss box).
    beam_envelope(row) -> the envelope of a collecting beam row (envelopes' collecting_beam box).
    envelopes(rig) -> [{Id, Role, C, S, Yaw}]: the clearance boxes round the footings, columns, column feet,
        collecting beams and radial trusses (the towers keep out of them; seoul_production.rig_envelopes), each
        enclosing every part rows() writes for its member.
    envelope_contains(envelope, point, tol=0.0) -> whether a plan point lies inside an envelope (or within tol).
    member_envelopes(rig, boxes) -> {member id: [its envelopes]}: the boxes of envelopes(rig) that hold each member's
        parts.

What it builds (house detail per answer 22; every size is a named constant below, in studs)
- Footings: the archive box, plain concrete, below the street.
- Columns: the archive box (a 3.2 m square megacolumn), with a base plate at the street (the column is founded at
  grade; its archive foot runs on down into the footing), anchor bolts with nuts round it, two wedge stiffeners on each
  face, bolted splice bands up the shaft, a cap plate on its built top when the row's Cap holds (the row's Top,
  column_top: where a collecting
  beam's end stands on it, a head block in the column's own section carries the shaft up to the beam's top flange, so
  the beam frames into its faces), and Tower white strips on its four corners up to that top, when the Finish table
  has the lit key.
- Collecting beams: the archive member with top and bottom flange plates and paired web stiffeners.
- Radial trusses: every chord, vertical and diagonal as its own part, with a pair of gusset plates where each vertical
  meets a chord.
- Ring hangers (Rig.Hangers: the archive's primary hangers and the house's, seoul_production_spines.ring_hangers):
  one part each, in the structural finish (answer 139: bronze hangers), with its Saddle wedge when it has one (a sloped
  soffit's bearing, seoul_production_spines). Cross members, PA carriers and PA hangers: the
  archive members. Each carrier's ram goes in the same chunk (seoul_production_rams, called after rows()).
- Rings: in the ring's own archive material, Segments straight box pieces whose centre-line ends are the shared
  corners of a regular polygon on the ring's mid radius, each band stopping short of the corners so neighbours' inner
  edges meet there without overlapping; a collar sleeve at every corner that encloses the joint; for a section at
  least RING_CHORD_MIN_DEPTH deep, round chords along the lower inner and outer edges, running between the inner and
  outer polygons' shared corners; and (underside_rows) a Tower white line along each piece's underside, broken round
  the mounts hung there, when the Finish table has the lit key.
Every part carries its member's Meta (archive id, group, role, placement Frame). Steel and concrete are flagged "s";
the Tower white strips (architecture, always lit by their Neon finish) "d" and "n"; nothing else. The section's
seoul_production_rows.build then locks every part under Frame, the strips with them, once the last of them is written.

The tables it reads (the contract's shapes, plan studs; one adapter, below):
    Rig = { Footings, Columns (boxes), Beams, Hangers, CrossMembers (beams), Trusses ({ Azimuth, Chords, Verticals,
            Diagonals }), Rings ({ Id, Role, Material, Centre, InnerR, OuterR, ZMin, ZMax, Segments }), Pa ({ Carrier,
            Hanger,
            Modules }) }
    beam {Id, A, B, W, H}; box {Id, C, S, Yaw}; a column a box with its built top Top (column_top) and Cap (whether
    its cap plate stands on that top); a ring's Centre
    {x, y} (a z, if present, unused); Finish: archive material -> a finish key, with the optional house key FINISH_LIT
    (the Tower white strips' finish).

The suite: python3 studio/context/tests/seoul_production_rig_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402

# ---------------------------------------------------------------------------------------------------- the adapter
# Everything that reads the Production tables' shapes is here: the rest of the module works on plain tuples.
RIG = "Rig"
FINISH = "Finish"
RIG_FOOTINGS = "Footings"
RIG_COLUMNS = "Columns"
RIG_BEAMS = "Beams"
RIG_TRUSSES = "Trusses"
RIG_HANGERS = "Hangers"
RIG_RINGS = "Rings"
RIG_CROSS = "CrossMembers"
RIG_PA = "Pa"
TRUSS_CHORDS = "Chords"
TRUSS_VERTICALS = "Verticals"
TRUSS_DIAGONALS = "Diagonals"
COLUMN_TOP = "Top"   # a column row's built top: its shaft's, or its head block's when it carries a collecting beam
COLUMN_CAP = "Cap"   # a column row's cap plate on its built top (False: none, the top a roof's member seats against)
PA_CARRIER = "Carrier"
PA_HANGER = "Hanger"

# The archive materials of the rig's roles (rigging.ndjson: one material per role) and the house's keys, each a key of
# the Finish table.
MATERIAL_CONCRETE = "concrete"
MATERIAL_STEEL_LIGHT = "steel_light"
MATERIAL_STRUCTURAL = "structural"
RING_MATERIAL = "Material"  # a ring row's archive material, a key of the Finish table
FINISH_LIT = "tower_white"  # the Tower white strips (answer 63); optional: without it the frame has no strips

ID_SEP = "."          # an id is "<group>.<role>.<nnn>", or a house id "house.<group>.<role>.<nnn>"
HOUSE = "house"       # a house id's prefix
PLACEMENT = "Frame"   # every part's PlacementGroup, the frame's model name


def _beam(row):
    """A beam row -> (id, a, b, w, h): a and b plan points (x, y, z)."""
    return row["Id"], tuple(row["A"]), tuple(row["B"]), row["W"], row["H"]


def _box(row):
    """A box row -> (id, centre, size, yaw)."""
    return row["Id"], tuple(row["C"]), tuple(row["S"]), row["Yaw"]


def _column(row):
    """A column row -> ((id, centre, size, yaw), its built top, whether its cap plate stands on that top)."""
    return _box(row), row[COLUMN_TOP], row[COLUMN_CAP]


def _ring(row):
    """A ring row -> (id, (cx, cy), inner r, outer r, z min, z max, segments)."""
    c = row["Centre"]
    return row["Id"], (c[0], c[1]), row["InnerR"], row["OuterR"], row["ZMin"], row["ZMax"], row["Segments"]


def _truss(row):
    return [_beam(r) for r in row[TRUSS_CHORDS]], [_beam(r) for r in row[TRUSS_VERTICALS]], \
        [_beam(r) for r in row[TRUSS_DIAGONALS]]


def _pa(row):
    return _beam(row[PA_CARRIER]), _beam(row[PA_HANGER])


def _finishes(tables):
    """(material -> finish key, lit key or None) from the Finish table; a missing material key raises."""
    table = tables[FINISH]
    need = (MATERIAL_CONCRETE, MATERIAL_STEEL_LIGHT, MATERIAL_STRUCTURAL)
    missing = [k for k in need if k not in table]
    if len(missing) > 0:
        raise ValueError("seoul_production_rig: the Finish table has no %s" % ", ".join(missing))
    return dict(table), table.get(FINISH_LIT)


# ---------------------------------------------------------------------------------------------------- the detail
# Studs throughout. The archive gives every member; these are the house's detail on them.
CHUNK_MAX = 1000             # parts per Atomic chunk, at most (the brief's "about 1,000")
STREET_Z = 0.0               # plan z is measured from the street (rows.md), so the street is 0: the columns' grade

BASE_PLATE_MARGIN = 2.4      # the column base plate's reach past each column face
BASE_PLATE_T = 0.6
ANCHOR_D = 0.5               # anchor bolts: diameter, height above the base plate
ANCHOR_PROUD = 1.0
ANCHOR_NUT_D = 0.9
ANCHOR_NUT_H = 0.4
STIFF_T = 0.4                # base stiffeners (wedges): thickness, reach out from the face, height
STIFF_OUT = 2.0
STIFF_H = 4.5
STIFF_SPREAD = 0.5           # the pair's offset from the face's middle, as a fraction of the face's half width
SPLICE_PITCH = 30.0          # splice bands up the column shaft, from the base plate
SPLICE_H = 3.0
SPLICE_T = 0.4               # proud of the face
SPLICE_TOP_CLEAR = 12.0      # no band within this of the column's built top (a collecting beam may frame in there)
SPLICE_BOLT_D = 0.35
SPLICE_BOLT_L = 0.3
SPLICE_BOLT_ALONG = 0.5      # bolt offset along the face, a fraction of the face's half width
SPLICE_BOLT_UP = 0.25        # bolt offset up and down, a fraction of the band's height
CAP_OVERHANG = 0.6
CAP_T = 0.8
HEAD_TOL = 1e-3              # a beam end this near a column's centre in plan stands on it; a head this short is none
LIT_W = 0.3                  # the Tower white column corner strips' square section
RING_LINE_W = 3 * LIT_W      # the rings' Tower white underside lines' square section
LIT_CLEAR = 0.2              # the clear gap each side between a ring's underside line and a mount hung across it
LIT_MIN_RUN = 0.6            # an underside line run shorter than this between two mounts is left out

FLANGE_OUT = 0.6             # collecting beams: flange plates' reach past each side face, and thickness
FLANGE_T = 0.5
WEB_STIFF_PITCH = 12.0       # web stiffener pairs, about this far apart, in an even count (none at the beam's middle,
WEB_STIFF_T = 0.4            #   where the radial truss lands)
WEB_STIFF_END_CLEAR = 8.0    # none within this of a beam end (inside the column)

GUSSET_L = 2.4               # truss gusset plates: along the chord, thickness, reach past the chord toward the other
GUSSET_T = 0.2
GUSSET_REACH = 1.6

RING_PHASE = 0.0             # the first polygon corner's plan angle about the ring's centre, degrees
RING_COLLAR_L = 1.2          # the joint collar: length at least, and its wall proud of the band
RING_COLLAR_T = 0.4
RING_COLLAR_COVER = 0.2      # the collar's reach past the band's mitre gap at the joint
RING_CHORD_MIN_DEPTH = 3.0   # rings at least this deep carry round chords on their lower edges
RING_CHORD_D = 0.6
RING_JOIN_TOL = 1e-6         # piece ends meet: each piece's end is the next one's start within this

FULL_TURN = 360.0
QUARTER_TURN = 90.0

# Chunk names under Frame (a full one goes on as <name>_2, _3, ...).
CHUNK_FOOTINGS = "Footings"
CHUNK_COLUMNS = "Columns"
CHUNK_BEAMS = "Beams"
CHUNK_TRUSSES = "Trusses"
CHUNK_HANGERS = "Hangers"
HANGER_SADDLE, SADDLE_ID, SADDLE_C, SADDLE_SIZE, SADDLE_ANGLES = "Saddle", "Id", "C", "Size", "Angles"   # a Hangers
                                                                  # row's Saddle (seoul_production_spines' names)
CHUNK_RINGS = "Rings"
CHUNK_CROSS = "CrossMembers"
CHUNK_PA = "PaSteel"
CHUNK_RING_LINES = "RingLines"
CHUNK_LASER_POSTS = "LaserPosts"
LASER_POST = "laser_post"  # a laser post's Meta role: seoul_production_laserrows' POST_ID, seoul_production_rows' tops
CHUNK_SEP = "_"

# The PA carriers' rams (seoul_production_rams writes them into CHUNK_PA): each part's Meta component, and the attributes
# the client reads (StadiumRigNames.Component and .PartAttr mirror these).
RAM_FIXED_BRACKET = "pa_ram_fixed_bracket"
RAM_SLEEVE = "pa_ram_sleeve"
RAM_ROD = "pa_ram_rod"
RAM_RING_BRACKET = "pa_ram_ring_bracket"
RAM_COMPONENTS = (RAM_FIXED_BRACKET, RAM_SLEEVE, RAM_ROD, RAM_RING_BRACKET)
RAM_ATTR_SPAN = "PaRamSpan"
RAM_ATTR_RING = "PaRamRing"

FLAGS_STEEL = sr.FLAG_STRUCTURAL
FLAGS_LIT = sr.FLAG_DECOR + sr.FLAG_NO_SHADOW + sr.FLAG_STRUCTURAL   # the Tower white lines, locked


# ---------------------------------------------------------------------------------------------------- geometry
def _add(p, q, k=1.0):
    return (p[0] + k * q[0], p[1] + k * q[1], p[2] + k * q[2])


def _axes(a, b):
    """A member from a to b with a plan run (detail goes only on those): (yaw, pitch, length, along, across, up), the
    unit vectors of its local x (a to b), plan local y and local up, by rows.md's composition as Rows.member turns it
    (yaw, then pitch lifting the +x end)."""
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    run = math.hypot(dx, dy)
    if run <= 0:
        raise ValueError("seoul_production_rig: no detail on a plumb member at %r" % (a,))
    yaw = math.degrees(math.atan2(dy, dx))
    pitch = math.degrees(math.atan2(dz, run))
    y, p = math.radians(yaw), math.radians(pitch)
    along = (math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p))
    across = (-math.sin(y), math.cos(y), 0.0)
    up = (-math.sin(p) * math.cos(y), -math.sin(p) * math.sin(y), math.cos(p))
    return yaw, pitch, math.sqrt(run * run + dz * dz), along, across, up


SPEC_PART = "part"
SPEC_MEMBER = "member"
SPEC_TURNED = "turned"    # a wedge at (yaw, pitch, roll): (SPEC_TURNED, shape, centre, size, angles, finish, flags)


def _spec(shape, c, s, yaw=0.0, pitch=0.0, *, finish, flags):
    """One part to write: (SPEC_PART, shape, centre, size, yaw, pitch, finish, flags)."""
    return (SPEC_PART, shape, c, s, yaw, pitch, finish, flags)


def _member_spec(a, b, w, h, *, finish, flags=FLAGS_STEEL, shape=sr.SHAPE_BOX):
    """A member from a to b, w across and h up: (SPEC_MEMBER, shape, a, b, w, h, finish, flags)."""
    return (SPEC_MEMBER, shape, a, b, w, h, finish, flags)


def _vertical_cyl(c, length, d, finish):
    """A round part standing upright, centred at c."""
    return _spec(sr.SHAPE_CYL, c, (length, d, d), 0.0, QUARTER_TURN, finish=finish, flags=FLAGS_STEEL)


def ring_pieces(ring):
    """A ring's band pieces: [(a, b)] centre-line ends, the corners of a regular Segments-gon on its mid radius at the
    band's mid height, each piece's b the next one's a (the same point)."""
    _, centre, ri, ro, z0, z1, n = _ring(ring)
    corners = _polygon(centre, (ri + ro) / 2, (z0 + z1) / 2, n)
    return [(corners[k], corners[(k + 1) % n]) for k in range(n)]


def _polygon(centre, r, z, n):
    out = []
    for k in range(n):
        t = math.radians(RING_PHASE + k * FULL_TURN / n)
        out.append((centre[0] + r * math.cos(t), centre[1] + r * math.sin(t), z))
    return out


# ---------------------------------------------------------------------------------------------------- columns
def _column_faces(c, s, yaw):
    """The four faces of a column box: (outward unit normal, its plan yaw, the face's half width, the column's half
    depth to that face)."""
    out = []
    for k in range(4):
        t = math.radians(yaw + k * QUARTER_TURN)
        n = (math.cos(t), math.sin(t), 0.0)
        half_depth, half_width = (s[0] / 2, s[1] / 2) if k % 2 == 0 else (s[1] / 2, s[0] / 2)
        out.append((n, yaw + k * QUARTER_TURN, half_width, half_depth))
    return out


def _column_base(c, s, yaw, fin):
    """The base plate at the street, its anchor bolts and nuts, and the wedge stiffeners."""
    out = []
    plate_top = STREET_Z + BASE_PLATE_T
    out.append(_spec(sr.SHAPE_BOX, (c[0], c[1], STREET_Z + BASE_PLATE_T / 2),
                     (s[0] + 2 * BASE_PLATE_MARGIN, s[1] + 2 * BASE_PLATE_MARGIN, BASE_PLATE_T), yaw,
                     finish=fin, flags=FLAGS_STEEL))
    t = math.radians(yaw)
    u, v = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
    ou, ov = s[0] / 2 + BASE_PLATE_MARGIN / 2, s[1] / 2 + BASE_PLATE_MARGIN / 2
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            if i == 0 and j == 0:
                continue
            x, y = c[0] + i * ou * u[0] + j * ov * v[0], c[1] + i * ou * u[1] + j * ov * v[1]
            out.append(_vertical_cyl((x, y, plate_top + ANCHOR_PROUD / 2), ANCHOR_PROUD, ANCHOR_D, fin))
            out.append(_vertical_cyl((x, y, plate_top + ANCHOR_NUT_H / 2), ANCHOR_NUT_H, ANCHOR_NUT_D, fin))
    for n, face_yaw, half_w, half_d in _column_faces(c, s, yaw):
        side = (-n[1], n[0], 0.0)
        for sgn in (-1, 1):
            p = _add((c[0], c[1], plate_top + STIFF_H / 2), n, half_d + STIFF_OUT / 2)
            p = _add(p, side, sgn * STIFF_SPREAD * half_w)
            # a wedge's full-height face is at local +Z, plan direction yaw - 90: turned to face the column
            out.append(_spec(sr.SHAPE_WEDGE, p, (STIFF_T, STIFF_OUT, STIFF_H), face_yaw + 3 * QUARTER_TURN,
                             finish=fin, flags=FLAGS_STEEL))
    return out


def column_top(box, beams):
    """A column's built top: its shaft's top, or, where a collecting beam's end stands on it (an end's plan point at the
    column's centre within HEAD_TOL), that beam's top flange's top, so the column's head block takes the beam's end
    and the beam frames into the column's faces. beams are beam tuples (id, a, b, w, h)."""
    _, c, s, _ = box
    top = c[2] + s[2] / 2
    for _, a, b, _, h in beams:
        for end in (a, b):
            if math.hypot(end[0] - c[0], end[1] - c[1]) <= HEAD_TOL:
                top = max(top, end[2] + h / 2 + FLANGE_T / 2)
    return top


def _built_top(c, s, top):
    """The top a column is built to: the row's Top, or its shaft's top when Top is within HEAD_TOL of it (the row's
    value is rounded)."""
    shaft_top = c[2] + s[2] / 2
    return top if top - shaft_top > HEAD_TOL else shaft_top


def _column_head(c, s, yaw, top, fin):
    """The head block: the shaft continued in its own section from its top to the built top (none when they meet)."""
    shaft_top = c[2] + s[2] / 2
    if top <= shaft_top:
        return []
    return [_spec(sr.SHAPE_BOX, (c[0], c[1], (shaft_top + top) / 2), (s[0], s[1], top - shaft_top), yaw,
                  finish=fin, flags=FLAGS_STEEL)]


def _column_shaft(c, s, yaw, top, fin, lit, cap):
    """The splice bands with their bolts, the cap plate on the built top (when cap) and the Tower white corner strips
    up to it."""
    out = []
    plate_top = STREET_Z + BASE_PLATE_T
    z = plate_top + SPLICE_PITCH
    while z + SPLICE_H / 2 <= top - SPLICE_TOP_CLEAR:
        for k, (n, face_yaw, half_w, half_d) in enumerate(_column_faces(c, s, yaw)):
            # the bands on faces 0 and 2 run past the corners to close over the other two's ends
            run = 2 * half_w + (2 * SPLICE_T if k % 2 == 0 else 0)
            p = _add((c[0], c[1], z), n, half_d + SPLICE_T / 2)
            out.append(_spec(sr.SHAPE_BOX, p, (SPLICE_T, run, SPLICE_H), face_yaw, finish=fin, flags=FLAGS_STEEL))
            side = (-n[1], n[0], 0.0)
            for i in (-1, 1):
                for j in (-1, 1):
                    q = _add((c[0], c[1], z + j * SPLICE_BOLT_UP * SPLICE_H), n, half_d + SPLICE_T + SPLICE_BOLT_L / 2)
                    q = _add(q, side, i * SPLICE_BOLT_ALONG * half_w)
                    out.append(_spec(sr.SHAPE_CYL, q, (SPLICE_BOLT_L, SPLICE_BOLT_D, SPLICE_BOLT_D), face_yaw,
                                     finish=fin, flags=FLAGS_STEEL))
        z += SPLICE_PITCH
    if cap:
        out.append(_spec(sr.SHAPE_BOX, (c[0], c[1], top + CAP_T / 2),
                         (s[0] + 2 * CAP_OVERHANG, s[1] + 2 * CAP_OVERHANG, CAP_T), yaw, finish=fin, flags=FLAGS_STEEL))
    if lit is not None:
        t = math.radians(yaw)
        u, v = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
        for i in (-1, 1):
            for j in (-1, 1):
                x = c[0] + i * s[0] / 2 * u[0] + j * s[1] / 2 * v[0]
                y = c[1] + i * s[0] / 2 * u[1] + j * s[1] / 2 * v[1]
                out.append(_spec(sr.SHAPE_BOX, (x, y, (plate_top + top) / 2), (LIT_W, LIT_W, top - plate_top), yaw,
                                 finish=lit, flags=FLAGS_LIT))
    return out


def column_parts(box, top, fin, lit, cap):
    """A megacolumn built to top (column_top): its own part first, then its head block (when top is above its shaft),
    its base and its shaft's detail, its cap plate when cap."""
    _, c, s, yaw = box
    top = _built_top(c, s, top)
    return [_spec(sr.SHAPE_BOX, c, s, yaw, finish=fin, flags=FLAGS_STEEL)] + _column_head(c, s, yaw, top, fin) + \
        _column_base(c, s, yaw, fin) + _column_shaft(c, s, yaw, top, fin, lit, cap)


# ---------------------------------------------------------------------------------------------------- beams and trusses
def beam_parts(beam, fin):
    """A collecting beam: its own part, flange plates top and bottom, and web stiffener pairs."""
    _, a, b, w, h = beam
    yaw, pitch, length, along, across, up = _axes(a, b)
    mid = tuple((a[i] + b[i]) / 2 for i in range(3))
    out = [_member_spec(a, b, w, h, finish=fin)]
    for sgn in (-1, 1):
        out.append(_spec(sr.SHAPE_BOX, _add(mid, up, sgn * h / 2), (length, w + 2 * FLANGE_OUT, FLANGE_T), yaw, pitch,
                         finish=fin, flags=FLAGS_STEEL))
    span = length - 2 * WEB_STIFF_END_CLEAR
    count = 2 * max(1, round(span / (2 * WEB_STIFF_PITCH)))
    web_h = h - FLANGE_T
    for i in range(count if span > 0 else 0):
        p = _add(a, along, WEB_STIFF_END_CLEAR + (i + 0.5) * span / count)
        for sgn in (-1, 1):
            q = _add(p, across, sgn * (w / 2 + FLANGE_OUT / 2))
            out.append(_spec(sr.SHAPE_BOX, q, (WEB_STIFF_T, FLANGE_OUT, web_h), yaw, pitch, finish=fin,
                             flags=FLAGS_STEEL))
    return out


def _nearest_on(beam, p):
    """(distance, parameter along in studs) of point p from the beam's centre line."""
    _, a, b, _, _ = beam
    _, _, length, along, _, _ = _axes(a, b)
    t = sum((p[i] - a[i]) * along[i] for i in range(3))
    t = min(max(t, 0.0), length)
    q = _add(a, along, t)
    return math.dist(p, q), t


def gusset_parts(chords, verticals, fin):
    """{chord id: [parts]}: a pair of gusset plates on the chord's side faces where each vertical's end meets it,
    reaching toward the other chord."""
    out = {c[0]: [] for c in chords}
    for v in verticals:
        for end in (v[1], v[2]):
            chord = min(chords, key=lambda c: _nearest_on(c, end)[0])
            cid, a, b, w, h = chord
            yaw, pitch, length, along, across, up = _axes(a, b)
            t = min(max(_nearest_on(chord, end)[1], GUSSET_L / 2), length - GUSSET_L / 2)
            p = _add(a, along, t)
            toward = 1.0 if sum((v[1][i] + v[2][i] - 2 * p[i]) * up[i] for i in range(3)) >= 0 else -1.0
            p = _add(p, up, toward * GUSSET_REACH / 2)
            for sgn in (-1, 1):
                q = _add(p, across, sgn * (w / 2 + GUSSET_T / 2))
                out[cid].append(_spec(sr.SHAPE_BOX, q, (GUSSET_L, GUSSET_T, h + GUSSET_REACH), yaw, pitch,
                                      finish=fin, flags=FLAGS_STEEL))
    return out


# ---------------------------------------------------------------------------------------------------- rings
def _collar_length(w, n):
    """The joint collar's length: RING_COLLAR_L, or longer to enclose the mitre gap and overlap at the joint."""
    gap = w / 2 * math.tan(math.pi / n)
    return max(RING_COLLAR_L, 2 * (gap + RING_COLLAR_COVER))


def collar_reach(ring):
    """How far a ring's joint collar reaches along a band piece from the piece's corner: its half length and its outer
    wall's half width, turned by the half angle pi / Segments between the collar's axis and the piece."""
    _, _, ri, ro, _, _, n = _ring(ring)
    w = ro - ri
    half = math.pi / n
    return _collar_length(w, n) / 2 * math.cos(half) + (w / 2 + RING_COLLAR_T) * math.sin(half)


def ring_piece_parts(ring, pieces, k, fin):
    """Ring piece k: its band first, then its collar at its start corner and its edge chords."""
    rid, centre, ri, ro, z0, z1, n = _ring(ring)
    w, d = ro - ri, z1 - z0
    a, b = pieces[k]
    collar = _collar_length(w, n)
    # the band's side faces leave the collar's axis at pi / n: the collar's wall must still clear them at its ends
    if collar / 2 * math.sin(math.pi / n) >= RING_COLLAR_T:
        raise ValueError("seoul_production_rig: ring %s's %d pieces are too few for its collar" % (rid, n))
    # the band stops short of each corner so its inner edge meets the next band's there and the two never overlap in
    # one plane; the collar closes the gap on the outer edge
    _, _, _, along, _, _ = _axes(a, b)
    short = w / 2 * math.tan(math.pi / n)
    out = [_member_spec(_add(a, along, short), _add(b, along, -short), w, d, finish=fin)]
    t = RING_PHASE + k * FULL_TURN / n
    out.append(_spec(sr.SHAPE_BOX, a, (collar, w + 2 * RING_COLLAR_T, d + 2 * RING_COLLAR_T), t + QUARTER_TURN,
                     finish=fin, flags=FLAGS_STEEL))
    if d >= RING_CHORD_MIN_DEPTH:
        apothem = math.cos(math.pi / n)
        for r in ((ri + ro) / 2 - w / 2 / apothem, (ri + ro) / 2 + w / 2 / apothem):
            poly = _polygon(centre, r, z0, n)
            out.append(_member_spec(poly[k], poly[(k + 1) % n], RING_CHORD_D, RING_CHORD_D, finish=fin,
                                    shape=sr.SHAPE_CYL))
    return out


def _blocked(corners, mid, along, across, half):
    """The (lo, hi) stretch along a piece's underside line (from its mid) that a part with these corners keeps clear,
    LIT_CLEAR each side of its reach; None when the part stays LIT_CLEAR clear of the line's section or its length."""
    reach = RING_LINE_W / 2 + LIT_CLEAR
    rel = [(p[0] - mid[0], p[1] - mid[1], p[2] - mid[2]) for p in corners]
    cs = [q[0] * across[0] + q[1] * across[1] for q in rel]
    zs = [q[2] for q in rel]
    ts = [q[0] * along[0] + q[1] * along[1] for q in rel]
    if max(cs) <= -reach or min(cs) >= reach or max(zs) <= -reach or min(zs) >= reach:
        return None
    if max(ts) <= -half - LIT_CLEAR or min(ts) >= half + LIT_CLEAR:
        return None
    return min(ts) - LIT_CLEAR, max(ts) + LIT_CLEAR


def free_runs(start, end, cuts, min_run):
    """The module docstring's free_runs."""
    runs, at = [], start
    for lo, hi in sorted(cuts) + [(end, end)]:
        if lo - at >= min_run:
            runs.append((at, min(lo, end)))
        at = max(at, hi)
    return [(lo, hi) for lo, hi in runs if hi - lo >= min_run]


def underside_segments(ring, pieces, k, clear):
    """Piece k's underside line: (its yaw, [(centre, length)] the runs left between the parts in clear)."""
    _, _, _, _, z0, _, n = _ring(ring)
    a, b = pieces[k]
    yaw, _, length, along, across, _ = _axes(a, b)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z0)
    half = (length - RING_LINE_W * math.tan(math.pi / n)) / 2
    cuts = [c for c in (_blocked(corners, mid, along, across, half) for corners in clear) if c is not None]
    return yaw, [(_add(mid, along, (lo + hi) / 2), hi - lo) for lo, hi in free_runs(-half, half, cuts, LIT_MIN_RUN)]


# ---------------------------------------------------------------------------------------------------- envelopes
# The clearance boxes round the rig's portal structure (brief 42 answer 90: the towers carry the rig, so s4 keeps its
# towers out of them): a box per footing, column, column foot, collecting beam and radial truss, each enclosing every
# part rows() writes for that member, every margin the detail's above.
ENVELOPE_FOOTING = "footing"
ENVELOPE_COLUMN = "column"
ENVELOPE_COLUMN_FOOT = "column_foot"
ENVELOPE_BEAM = "collecting_beam"
ENVELOPE_TRUSS = "radial_truss"
TRUSS_ENVELOPE_ID = "house.rigging.radial_truss.%03d"   # a truss is no archive object: its number in Rig.Trusses
# How far a column's shaft detail stands proud of its faces: the splice bands with their bolts, the Tower white corner
# strips (centred on the corners), the cap plate's overhang.
COLUMN_PROUD = max(SPLICE_T + SPLICE_BOLT_L, LIT_W / 2, CAP_OVERHANG)
# The column foot's reach past each face (the base plate, the stiffeners, the outer anchor nuts) and its height above
# the street (the plate and the tallest thing standing on it).
FOOT_REACH = max(BASE_PLATE_MARGIN, STIFF_OUT, BASE_PLATE_MARGIN / 2 + ANCHOR_NUT_D / 2)
FOOT_H = BASE_PLATE_T + max(STIFF_H, ANCHOR_PROUD, ANCHOR_NUT_H)


def _member_frame(a, b):
    """A member's (length, along, across, up) unit vectors as Rows.member turns it: yaw then pitch, a plumb member at
    yaw 0."""
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    run = math.hypot(dx, dy)
    y = math.atan2(dy, dx) if run > 0 else 0.0
    p = math.atan2(dz, run)
    along = (math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p))
    across = (-math.sin(y), math.cos(y), 0.0)
    up = (-math.sin(p) * math.cos(y), -math.sin(p) * math.sin(y), math.cos(p))
    return math.hypot(run, dz), along, across, up


def _member_corners(a, b, w, h, lift=0.0):
    """The 8 corners of a member box from a to b, w across and h up, its centre moved lift along its up."""
    length, along, across, up = _member_frame(a, b)
    mid = _add(tuple((a[i] + b[i]) / 2 for i in range(3)), up, lift)
    return [_add(_add(_add(mid, along, i * length / 2), across, j * w / 2), up, k * h / 2)
            for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]


def carrier_corners(row):
    """The module docstring's carrier_corners."""
    _, a, b, w, h = _beam(row)
    return _member_corners(a, b, w, h)


def _box_around(eid, role, points, yaw):
    """The envelope {Id, Role, C, S, Yaw} turned yaw (plan degrees) that just encloses points."""
    t = math.radians(yaw)
    ux, uy = math.cos(t), math.sin(t)
    us = [p[0] * ux + p[1] * uy for p in points]
    vs = [-p[0] * uy + p[1] * ux for p in points]
    zs = [p[2] for p in points]
    u, v = (min(us) + max(us)) / 2, (min(vs) + max(vs)) / 2
    return dict(Id=eid, Role=role, C=(u * ux - v * uy, u * uy + v * ux, (min(zs) + max(zs)) / 2),
                S=(max(us) - min(us), max(vs) - min(vs), max(zs) - min(zs)), Yaw=yaw)


def _column_envelopes(box, built_top, cap):
    """A column's shaft, grown by COLUMN_PROUD over its full height to its built top (its cap plate's top when cap),
    and its foot."""
    cid, c, s, yaw = box
    bottom, top = c[2] - s[2] / 2, _built_top(c, s, built_top) + (CAP_T if cap else 0.0)
    return [dict(Id=cid, Role=ENVELOPE_COLUMN, C=(c[0], c[1], (bottom + top) / 2),
                 S=(s[0] + 2 * COLUMN_PROUD, s[1] + 2 * COLUMN_PROUD, top - bottom), Yaw=yaw),
            dict(Id=cid, Role=ENVELOPE_COLUMN_FOOT, C=(c[0], c[1], STREET_Z + FOOT_H / 2),
                 S=(s[0] + 2 * FOOT_REACH, s[1] + 2 * FOOT_REACH, FOOT_H), Yaw=yaw)]


def truss_envelope(n, truss):
    """A radial truss as one box along its chords: every chord, vertical and diagonal, and each chord's gussets (its
    side faces grown by GUSSET_T, reaching GUSSET_REACH past it toward the other chord)."""
    chords, verticals, diagonals = _truss(truss)
    mids = [tuple((a[i] + b[i]) / 2 for i in range(3)) for _, a, b, _, _ in chords]
    centre = tuple(sum(m[i] for m in mids) / len(mids) for i in range(3))
    points = []
    for (_, a, b, w, h), mid in zip(chords, mids):
        _, _, _, up = _member_frame(a, b)
        toward = 1.0 if sum((centre[i] - mid[i]) * up[i] for i in range(3)) >= 0 else -1.0
        points += _member_corners(a, b, w + 2 * GUSSET_T, h + GUSSET_REACH, toward * GUSSET_REACH / 2)
    for _, a, b, w, h in verticals + diagonals:
        points += _member_corners(a, b, w, h)
    _, a, b, _, _ = chords[0]
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    return _box_around(TRUSS_ENVELOPE_ID % n, ENVELOPE_TRUSS, points, yaw)


def beam_envelope(row):
    """A collecting beam row's envelope: the beam grown by its flanges (envelopes' collecting_beam box)."""
    bid, a, b, w, h = _beam(row)
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    return _box_around(bid, ENVELOPE_BEAM, _member_corners(a, b, w + 2 * FLANGE_OUT, h + FLANGE_T), yaw)


def envelopes(rig):
    """envelopes(rig) -> [{Id, Role, C, S, Yaw}]: the rig's clearance boxes from its Rig table (plan studs, z above the
    street, S in the box's own axes with x along Yaw): each footing as built (ENVELOPE_FOOTING); each column grown by
    COLUMN_PROUD from its foot to its cap plate's top (ENVELOPE_COLUMN) and its foot, FOOT_REACH past each face and
    FOOT_H above the street (ENVELOPE_COLUMN_FOOT, the column's Id); each collecting beam grown by its flanges
    (ENVELOPE_BEAM); each radial truss (ENVELOPE_TRUSS, Id TRUSS_ENVELOPE_ID by its place in Trusses) from its chords'
    outer ends to their inner ends, between the lower chord's underside and the upper chord's top. Every part rows()
    writes for those members lies inside one of its member's boxes."""
    out = []
    for row in rig[RIG_FOOTINGS]:
        fid, c, s, yaw = _box(row)
        out.append(dict(Id=fid, Role=ENVELOPE_FOOTING, C=c, S=s, Yaw=yaw))
    for row in rig[RIG_COLUMNS]:
        out += _column_envelopes(*_column(row))
    for row in rig[RIG_BEAMS]:
        out.append(beam_envelope(row))
    for n, truss in enumerate(rig[RIG_TRUSSES], 1):
        out.append(truss_envelope(n, truss))
    return out


def member_envelopes(rig, boxes):
    """{member id: [its envelopes]} for envelopes(rig)'s boxes: a footing's, column's (its shaft and foot) and
    collecting beam's by Id, and every chord, vertical and diagonal of a truss its truss's."""
    out = {}
    trusses = [e for e in boxes if e["Role"] == ENVELOPE_TRUSS]
    for e in boxes:
        if e["Role"] != ENVELOPE_TRUSS:
            out.setdefault(e["Id"], []).append(e)
    for truss, e in zip(rig[RIG_TRUSSES], trusses):
        for key in (TRUSS_CHORDS, TRUSS_VERTICALS, TRUSS_DIAGONALS):
            for row in truss[key]:
                out[row["Id"]] = [e]
    return out


def envelope_contains(envelope, point, tol=0.0):
    """Whether a plan point (x, y, z) lies inside an envelope, or within tol of it."""
    c, s = envelope["C"], envelope["S"]
    t = math.radians(envelope["Yaw"])
    dx, dy = point[0] - c[0], point[1] - c[1]
    u, v = dx * math.cos(t) + dy * math.sin(t), -dx * math.sin(t) + dy * math.cos(t)
    return abs(u) <= s[0] / 2 + tol and abs(v) <= s[1] / 2 + tol and abs(point[2] - c[2]) <= s[2] / 2 + tol


# ---------------------------------------------------------------------------------------------------- writing
def _meta(rs, source_id, component=None):
    """The Meta row of a member: its group and role from its id (after the house prefix on a house id), component in
    the role's place when given."""
    parts = source_id.split(ID_SEP)
    if len(parts) > 0 and parts[0] == HOUSE:
        parts = parts[1:]
    if len(parts) < 3:
        raise ValueError("seoul_production_rig: %r isn't a [house.]<group>.<role>.<nnn> id" % (source_id,))
    return rs.meta(source_id, parts[0], parts[1] if component is None else component, PLACEMENT)


class _Chunks:
    """Atomic chunk models under Frame, opened by name as they fill."""

    def __init__(self, rs, frame):
        self.rs, self.frame = rs, frame
        self.listed = []
        self.current = {}
        self.opened = {}

    def room(self, name, n):
        """A chunk named for `name` with room for n more parts."""
        if n > CHUNK_MAX:
            raise ValueError("seoul_production_rig: %d parts can't share one chunk of %d" % (n, CHUNK_MAX))
        model = self.current.get(name)
        if model is None or self.rs.parts_in(model) + n > CHUNK_MAX:
            count = self.opened.get(name, 0) + 1
            self.opened[name] = count
            label = name if count == 1 else "%s%s%d" % (name, CHUNK_SEP, count)
            model = self.rs.model(label, parent=self.frame, stream=sr.STREAM_ATOMIC)
            self.listed.append((model, label))
            self.current[name] = model
        return model

    def write(self, name, source_id, specs, component=None):
        """Writes one member's specs into one chunk, under component's Meta when given; returns their Parts indices in
        order."""
        model = self.room(name, len(specs))
        meta = _meta(self.rs, source_id, component)
        out = []
        for spec in specs:
            if spec[0] == SPEC_MEMBER:
                _, shape, a, b, w, h, finish, flags = spec
                out.append(self.rs.member(a[0], a[1], a[2], b[0], b[1], b[2], w, h, shape=shape, finish=finish,
                                          meta=meta, flags=flags, model=model))
            elif spec[0] == SPEC_TURNED:
                _, shape, c, s, turn, finish, flags = spec
                out.append(self.rs.wedge(c[0], c[1], c[2], s[0], s[1], s[2], turn[0], turn[1], turn[2], finish=finish,
                                         meta=meta, flags=flags, model=model))
            else:
                _, shape, c, s, yaw, pitch, finish, flags = spec
                write = {sr.SHAPE_BOX: self.rs.box, sr.SHAPE_WEDGE: self.rs.wedge, sr.SHAPE_CYL: self.rs.cyl}[shape]
                out.append(write(c[0], c[1], c[2], s[0], s[1], s[2], yaw, pitch, 0.0, finish=finish, meta=meta,
                                 flags=flags, model=model))
        return out


def _plain(chunks, name, beams, fin, members):
    """Members with no detail: one part each."""
    for beam in beams:
        members[beam[0]] = chunks.write(name, beam[0], [_member_spec(beam[1], beam[2], beam[3], beam[4],
                                                                     finish=fin)])[0]


def _saddles(chunks, hangers, fin, members):
    """Each hanger's Saddle wedge, one part (seoul_production_spines.ring_hangers)."""
    for row in hangers:
        saddle = row.get(HANGER_SADDLE)
        if saddle is not None:
            members[saddle[SADDLE_ID]] = chunks.write(CHUNK_HANGERS, saddle[SADDLE_ID], [
                (SPEC_TURNED, sr.SHAPE_WEDGE, saddle[SADDLE_C], saddle[SADDLE_SIZE], saddle[SADDLE_ANGLES], fin,
                 FLAGS_STEEL)])[0]


def _trusses(chunks, trusses, fin, members):
    """Every truss member, the chords with their gussets. Returns the lowest chord's (centre z, underside z)."""
    low = None
    for truss in trusses:
        chords, verticals, diagonals = _truss(truss)
        gussets = gusset_parts(chords, verticals, fin)
        for cid, a, b, w, h in chords:
            members[cid] = chunks.write(CHUNK_TRUSSES, cid, [_member_spec(a, b, w, h, finish=fin)] + gussets[cid])[0]
            z = min(a[2], b[2])
            _, pitch, _, _, _, _ = _axes(a, b)
            under = z - h / 2 * math.cos(math.radians(pitch))
            if low is None or z < low[0]:
                low = (z, under)
        _plain(chunks, CHUNK_TRUSSES, verticals + diagonals, fin, members)
    return low


def _rings(chunks, rings, finish, report):
    """Every ring in its own archive material's finish."""
    for ring in rings:
        rid = _ring(ring)[0]
        material = ring[RING_MATERIAL]
        if material not in finish:
            raise ValueError("seoul_production_rig: ring %s's material %s has no finish" % (rid, material))
        pieces = ring_pieces(ring)
        report["pieces"][rid] = pieces
        fin = finish[material]
        report["rings"][rid] = [chunks.write(CHUNK_RINGS, rid, ring_piece_parts(ring, pieces, k, fin))[0]
                                for k in range(len(pieces))]


def rows(rs, tables):
    """Writes the rig's structure into rs (module docstring) and returns the report."""
    rig = tables[RIG]
    finish, lit = _finishes(tables)
    concrete, light, structural = finish[MATERIAL_CONCRETE], finish[MATERIAL_STEEL_LIGHT], finish[MATERIAL_STRUCTURAL]
    frame = rs.model(PLACEMENT, stream=sr.STREAM_DEFAULT)
    chunks = _Chunks(rs, frame)
    members = {}
    report = {"members": members, "rings": {}, "pieces": {}}
    for row in rig[RIG_FOOTINGS]:
        fid, c, s, yaw = _box(row)
        members[fid] = chunks.write(CHUNK_FOOTINGS, fid, [_spec(sr.SHAPE_BOX, c, s, yaw, finish=concrete,
                                                                flags=FLAGS_STEEL)])[0]
    for row in rig[RIG_COLUMNS]:
        box, top, cap = _column(row)
        members[box[0]] = chunks.write(CHUNK_COLUMNS, box[0], column_parts(box, top, light, lit, cap))[0]
    for row in rig[RIG_BEAMS]:
        beam = _beam(row)
        members[beam[0]] = chunks.write(CHUNK_BEAMS, beam[0], beam_parts(beam, structural))[0]
    low = _trusses(chunks, rig[RIG_TRUSSES], structural, members)
    _plain(chunks, CHUNK_HANGERS, [_beam(r) for r in rig[RIG_HANGERS]], structural, members)
    _saddles(chunks, rig[RIG_HANGERS], structural, members)
    _rings(chunks, rig[RIG_RINGS], finish, report)
    _plain(chunks, CHUNK_CROSS, [_beam(r) for r in rig[RIG_CROSS]], structural, members)
    hangs = [_pa(r) for r in rig[RIG_PA]]
    _plain(chunks, CHUNK_PA, [carrier for carrier, _ in hangs], structural, members)
    _plain(chunks, CHUNK_PA, [hanger for _, hanger in hangs], light, members)
    report["chunks"] = [(m, name, rs.parts_in(m)) for m, name in chunks.listed]
    report["writer"] = chunks
    report["frame"] = frame
    report["lowestChordZ"], report["lowestChordUnder"] = (None, None) if low is None else low
    return report


def post_rows(report, tables, posts):
    """The module docstring's post_rows."""
    fin = _finishes(tables)[0][MATERIAL_STRUCTURAL]
    chunks, out = report["writer"], []
    for post in posts:
        x, y, foot = post["Position"]
        top, side = post["Top"], post["Side"]
        if top <= foot:
            raise ValueError("seoul_production_rig: post %s's top %r isn't over its foot %r" % (post["Id"], top, foot))
        spec = _spec(sr.SHAPE_BOX, (x, y, (foot + top) / 2), (side, side, top - foot), post["Yaw"], finish=fin,
                     flags=FLAGS_STEEL)
        out += chunks.write(CHUNK_LASER_POSTS, post["Id"], [spec])
    report["chunks"] = [(m, name, chunks.rs.parts_in(m)) for m, name in chunks.listed]
    return out


def _near_underside(ring, corners):
    """Whether a part reaches the band of heights round a ring's underside where it could meet the line."""
    z0 = _ring(ring)[4]
    reach = RING_LINE_W / 2 + LIT_CLEAR
    return min(p[2] for p in corners) < z0 + reach and max(p[2] for p in corners) > z0 - reach


def underside_rows(rs, tables, report, clear):
    """Writes the rings' underside lines into rs (module docstring) and returns their Parts indices."""
    _, lit = _finishes(tables)
    if lit is None:
        return []
    chunks = _Chunks(rs, report["frame"])
    out = []
    for ring in tables[RIG][RIG_RINGS]:
        rid = _ring(ring)[0]
        near = [c for c in clear if _near_underside(ring, c)]
        pieces = ring_pieces(ring)
        for k in range(len(pieces)):
            yaw, runs = underside_segments(ring, pieces, k, near)
            specs = [_spec(sr.SHAPE_BOX, c, (length, RING_LINE_W, RING_LINE_W), yaw, finish=lit, flags=FLAGS_LIT)
                     for c, length in runs]
            if len(specs) > 0:
                out += chunks.write(CHUNK_RING_LINES, rid, specs)
    report["chunks"] += [(m, name, rs.parts_in(m)) for m, name in chunks.listed]
    return out
