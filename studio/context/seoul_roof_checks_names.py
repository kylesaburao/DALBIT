"""The stadium roof's whole-section checks' shared names (brief 42; b1's section `Roof`): the types, tolerances, the
rows' field columns, the peer rows' classes and the clearance lines' labels that seoul_roof_checks and its parts read.
Values only, no rows and no ctx; seoul_roof_checks re-exports every name here. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    Check, Vec, Box3, Range: a check line, a point, a box and a z range; INFO, a line that only informs.
    ROOF, STADIUM, PRODUCTION, TOWERS: the rows' owners (seoul_plan.SECTIONS' keys, ROOF when the modules can't be
      told apart).
    JOINT_TOL, CELL, HEIGHT_PROBE, HEIGHT_TOL, PLUMB_NZ, ON_FACE, MEMBER_TOL, PROBE_SIZE, EPS, HOUSED_TOL, MAX_LISTED:
      the checks' tolerances and sizes.
    F_*, COL, META_COL, META_SOURCE, META_COMPONENT, MODEL_COL, MODEL_NAME, MODEL_PARENT: the Parts, Meta and Models
      rows' fields and their columns (seoul_rows.FIELDS).
    FIN_OWNERS, WALL_FORKS, MOUTH_BEAM, MOUTH_TRIM, ROOF_ROLES, ID, CENTRE, SIZE, YAW: the modules and roles the checks
      read.
    PEER_*, TOWER_TAGS, EXEMPT, EXEMPT_WHY: a peer row's classes (Solid.tag) and those left out.
    LBL_*, LABELS: the clearance lines' labels, in the order they print.
"""
from __future__ import annotations

import seoul_roof_edges as edges   # its house ids' roles: the mouth edge beams' and the tower edges' rows
import seoul_roof_fork_rules as fr
import seoul_roof_tower_rules as tr
import seoul_rows as sr
import seoul_stadium_checks as sc


Check = tuple[bool, str]
Vec = tuple[float, float, float]
Box3 = tuple[float, float, float, float, float, float]
Range = tuple[float, float]   # a z range, z0 to z1 (seoul_roof_fit.Range)
INFO = True


ROOF = "Roof"                       # a Roof row's owner when the modules can't be told apart
STADIUM, PRODUCTION, TOWERS = "Stadium", "Production", "Towers"   # seoul_plan.SECTIONS' keys
JOINT_TOL = sc.kit_detail("JOINT_TOL")   # Kit.Detail.JOINT_TOL: flush contact, the most two parts may overlap
CELL = 16.0               # studs: the 3-D hash's cell over the Roof rows (about two rib pitches)
HEIGHT_PROBE = 2.0        # studs: the Roof rows within this of a height probe's plan point give its built top
HEIGHT_TOL = 1.0          # studs: a built top's slack either way of its band (flat pieces on the curved shell)
PLUMB_NZ = 1e-6           # a face whose normal's z share is under this is plumb: it has no height over a plan point
ON_FACE = 1e-6            # studs: a plan point this close to a face's plan polygon lies on it
MEMBER_TOL = 0.5          # studs: a member's top-face centre this close to S lies on the deck line (a piece's sag)
PROBE_SIZE = 1e-6         # studs: a row's plan size shrunk to this leaves its top face's centre (top_centre)
EPS = 1e-12
HOUSED_TOL = 1e-6         # studs: a row's end this close to a housed range's end lies on it (the envelope's c +- s/2)
MAX_LISTED = 5

# the Parts rows' fields (seoul_rows.FIELDS["Parts"] names)
F_SHAPE, F_CX, F_CY, F_CZ, F_SX, F_SY, F_SZ = "shape", "cx", "cy", "cz", "sx", "sy", "sz"
F_FINISH, F_META, F_FLAGS = "finish", "meta", "flags"
COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_PARTS])}
F_SOURCE, F_COMPONENT = "sourceId", "component"   # the Meta rows' fields (seoul_rows.FIELDS["Meta"] names)
META_COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_META])}
META_SOURCE, META_COMPONENT = META_COL[F_SOURCE], META_COL[F_COMPONENT]
F_NAME, F_PARENT = "name", "parent"               # the Models rows' fields
MODEL_COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_MODELS])}
MODEL_NAME, MODEL_PARENT = MODEL_COL[F_NAME], MODEL_COL[F_PARENT]
F_MODEL = "model"         # a Parts row's model field
FIN_OWNERS = ("seoul_roof_ribs", "seoul_roof_deck", "seoul_roof_skin", "seoul_roof_curb",   # the modules a fin's
              "seoul_roof_edges")                                                         # hole keeps out
WALL_FORKS = "seoul_stadium_wall_forks"   # w1's fork family and its measured clearances (brief 56), read in the checks
MOUTH_BEAM = frozenset((edges.C_BEAM, edges.C_CORE, edges.C_END, edges.C_SPRINGER))   # a mouth's structural rows
MOUTH_TRIM = frozenset((edges.C_LINE, edges.C_LINE_FILL, edges.C_UPLIGHT))   # its light line, fills and housings
ROOF_ROLES = fr.RoofRoles(edges.H_MOUTH, edges.H_TOWER, MOUTH_BEAM, MOUTH_TRIM)
ID, CENTRE, SIZE, YAW = "Id", "C", "S", "Yaw"   # the rig tables' and b3's shoes' fields (rig_envelopes' shape)

# a peer row's class (Solid.tag)
PEER_DRUM = "drum"
TOWER_TAGS = (tr.PEER_TOWER, tr.PEER_SHOE, tr.PEER_BEARER, tr.PEER_STONE)   # a Towers row's classes (seoul_roof_tower_rules)
PEER_RIG, PEER_RING, PEER_HANGER, PEER_TRUSS, PEER_DROPPED, PEER_EXPOSED = (
    "rig", "ring", "hanger", "truss", "dropped", "exposed")
PEER_HOUSED = "housed"    # a housed column's row over its housed z range: left out of LBL_RIG only
EXEMPT = (PEER_TRUSS, PEER_DROPPED)
EXEMPT_WHY = {PEER_TRUSS: "the radial trusses' rows (the spines replace them; s3's)",
              PEER_DROPPED: "answer 137's dropped beams' rows (dims.DROPPED_RIG; s3's)"}

# the clearance lines' labels, in the order they print
LBL_DRUM = "the drum (Stadium rows)"
LBL_HANGER = "the primary hangers (touching allowed)"
LBL_SEATS = "the rig from the seats"
LBL_EXPOSED = "the exposed rig members (the seats' gap)"
LBL_RING = "the rings"
LBL_RIG = "the rig, fixtures, speakers and pylons"
LABELS = (LBL_DRUM,) + tr.LABELS + (LBL_HANGER, LBL_SEATS, LBL_EXPOSED, LBL_RING, LBL_RIG)
