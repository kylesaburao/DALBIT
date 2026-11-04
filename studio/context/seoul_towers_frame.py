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

Modules. This file is the facade and add()'s wiring; its parts are sibling modules, each name re-exported here
(FR.<name>): seoul_towers_frame_values (the names, sources and decisions), seoul_towers_frame_geom (plan geometry),
seoul_towers_frame_writer (Chunks, Frame), seoul_towers_frame_needle (NEEDLE's point and mast),
seoul_towers_frame_aperture (SKY GATE's aperture frame) and seoul_towers_frame_checks (checks).

The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402,F401  (re-exported: FR.SR)
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame_levels as FL  # noqa: E402,F401  (re-exported: FR.FL)
import seoul_towers_rows as TR  # noqa: E402
# re-exported for the towers' modules and tests (noqa F401: not all are used here)
from seoul_towers_frame_values import (  # noqa: E402,F401
    APERTURE_TOL, BRACE, BRACE_SECTIONS, C_APERTURE_DETAIL, C_CROWN, C_GIRDLE, C_LEG, C_MAST, C_MEMBER, C_NODE,
    C_POINT, C_RIDGE, C_SHOE, CHUNK_CAP, CHUNK_MARK, COLLAR_PROUD, COLLAR_SPAN, COLUMN, CROWN_AT, CROWN_LIP,
    DOMAIN_DIRECTION, DOMAIN_ORIGIN, DOMAIN_RADIUS, DOMAINS_KEY, EDGE, FACADE_OUT, FACE_OUT, FACE_SLOT, FALL,
    FOOT_CLEAR, FOOT_SPLAY, FRAME_CLEAR, FRAME_KEY, GIRDLE, GLASS, GUST, JOINT_FINISH, JOINT_H, JOINT_PROUD, LEVELS,
    LINES_KEY, LINTEL_BOTTOM, LINTEL_LABEL, LINTEL_TOP, LIT, LOBBY_OPENINGS_FN, LOBBY_STEM, MAST_D, MAST_PIECES,
    MAST_RING_H, MAST_RING_OUT, MAST_TAPER, MAX_SIZE, MEMBER_KINDS, MEMBER_SAMPLES, NEEDLE, NEEDLE_TOP, NODE_TOL,
    PLATE_DROP, PLATE_INSET, PLATE_T, POD_HALF, POD_MARGIN, POINT_GLASS_T, POINT_H, POST_LABEL, POST_PANELS, RIDGE,
    RISE, ROLE_PREFIX, ROUND, RUN_ID, RUN_LABEL, SET, SHOE_H, SHOE_SPAN, SIDE, SIZE_KEYS, SKY_GATE, SKY_STEM, SPEC,
    STEEL, STRIP, STRIP_NAME, STRUCT, TOP_TOL, TOPOLOGY_PATH, TOPOLOGY_RING, UP, VENUE_ID, VENUE_KEY, VERTICES, WHITE)
from seoul_towers_frame_geom import (  # noqa: E402,F401
    _ends, _facet_angle, _flat_unit, _inside, _offset, _outside_by, _radial, _seg_dist, _seg_poly_dist,
    _segments_cross, _toward)
from seoul_towers_frame_writer import (  # noqa: E402,F401
    Chunks, _foot_clear, Frame, _keep_off, _lobby_openings, _tower_ids)
from seoul_towers_frame_needle import (  # noqa: E402,F401
    mast, needle_top, point_heights)
from seoul_towers_frame_aperture import (  # noqa: E402,F401
    aperture, aperture_boxes, lintel_strips, _pod_clear_runs, pod_frame, post_detail, _run, sky_pod)
from seoul_towers_frame_checks import (  # noqa: E402,F401
    _check_aperture, _check_nodes, _check_show, checks, _clearance, _col, _frame_parts, _inner_points, _node_points,
    _on_crown, _pod_hits, _ridge_clearance, _tower_checks)

MODULE = Path(__file__).stem              # this module's stem, for seoul_towers.archive_towers' NOTE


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
