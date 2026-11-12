#!/usr/bin/env python3
"""The towers' megaframes' values (brief 42, s4): the names, sources and decisions of seoul_towers_frame.py (its
header says what they build); seoul_towers_frame re-exports every one, so FR.<NAME> reads them.
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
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
LIT = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + SR.FLAG_STRUCTURAL   # the strips: decor, no shadow, locked as all Seoul is
NEEDLE, GUST, SKY_GATE = "A", "B", "C"    # the archive's tower letters (seoul_towers.TOWERS)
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
