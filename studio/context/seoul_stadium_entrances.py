"""The Seoul 2100 stadium's entrances (brief 42, s2): every opening in the drum's glazing line and the concourse's inner
glazed wall, as part rows, and the entrance records s3 reads.

What it owns (models at the section's top, parent 0):
- GalleryA, GalleryB, GalleryC: the three joints where the towers stand against the drum (answers 88 to 91; the
  keys stay the galleries' for s3): the archive's portal jambs stadium.portal_jamb.001 to .006 (bronze, brass lines),
  free-standing in the shared lobby, and in the glazing line one opening from the exit before the bearing to the exit
  after it (seoul_stadium_joints): at each end a post where that exit's outer frame stood (square to its axis), a head
  bar under dims.JOINT_HEAD between the posts and a brass threshold on the seam. No doors and no glazing. s4's lobby
  runs on from the glazing's outer face.
- Arrival: the fourth grand entrance on archive 270 degrees (answer 14, dims.ARRIVAL): its own jambs (the archive
  jambs' section and offsets), the same opening with its doors at the house door head and glazing above to
  dims.ARRIVAL_HEAD, a flat canopy outside between the jambs (Stainless, a Fin fascia carrying the one-row name sign
  "한마당 CONVERGENCE" facing the boulevard, a Glow underside) at dims.ARRIVAL_CANOPY_UNDER and ARRIVAL_CANOPY_TOP, and
  the lit lobby inside: a ceiling panel hung off the concourse soffit (the drum's) with a LobbyCeiling light, and two
  wayfinding totems (dark stone, brass cap, one-row sign) outside the arrival stair's two walking lanes.
- Exit01 to Exit12 (dims.EXITS, attribute RouteId the archive's exit_route id): a dims.EXIT_CLEAR opening, its
  frame, threshold and two sliding pairs parked open, the door head at dims.EXIT_HEAD with transom glazing above,
  and a dark sign panel in the transom over the door carrying the one-row "출구 EXIT n" on both faces, out and in.
  The two exits inside each joint (answer 91) keep only their sign panel, hung under the joint's head bar on their
  axis, signed both faces.
- InnerWall01 to InnerWall06 (answer 56): the concourse's inner glazed wall just outside dims.INNER_FASCIA_R, slab to
  soffit, on the 3-degree bay grid (120-gon chords): a mullion on each vertex, a dark kick, a brass sill line and
  glass per bay; cut on each entrance's radial path and wherever a stair well crosses the wall line, each cut framed
  by posts (its jambs, END_POST_W, Fin, slab to the concourse's clear height) that stop outside it. A well's head is
  the well grown by the floor's head_reach (its nosing and guard) plus WELL_HEAD_GAP. The arrival's path is widened
  to its well's head plus a ROUTE_MIN_STUDS lane each side; at each concourse well (answer 80) the wall opens over the
  head's arc plus a ROUTE_MIN_STUDS lane at each end, from the head to the wall's band, between two radial lines (an
  end its post would bring onto a bay vertex moves on past that vertex). The wells and their heads stay across the
  wall's line, the audience floor open on one side and the concourse on the other. Six sectors of 60 degrees from
  archive 30 degrees, CCW (the ring sectors' edges).

The glazing line inside each opening's span (seoul_stadium_drum.opening_spans: `half` either side of the axis, square to
it) is this module's from the slab to the span's top: every member there is laid per facet of the drum's
dims.RING_FACETS-gon between its glazing faces (seoul_stadium_parts.prism), ends on the span's edge lines and meets its
neighbour on each bay line, so nothing reaches the fins, plinth or glazing beyond. The parked stacks and their head
tracks stand inside the glazing's inner polygon: each straight stack's outer corners lie on the circle inscribed in it,
less LEAF_STANDOFF.

API:
- build(ctx, w, openings) -> {"entrances": records}: writes the rows through the section's writer w and returns the
  16 records {key, sourceId, kind ("joint", "grand" or "exit"), x, y (the threshold on the glazing line, plan studs),
  inX, inY (plan unit vector into the stadium), yaw (plan degrees, facing in), width (clear, studs)}, the joints
  (GalleryA to GalleryC), the arrival ("grand"), then the exits (those inside a joint too). `openings` maps "wells"
  and "arrival" to lists of convex plan-stud polygons (the stair wells).
- checks(ctx, tables, openings=None) -> list[(bool, str)]: rebuilds into a fresh writer (build is pure) and checks it:
  each portal_jamb and exit_threshold id once, the 16 records and that `tables` carries them, each door's clear width
  (a joint's and its exits' in the glazing line), each path walkable from the glazing line through the inner wall below
  the door head (only thresholds there; a joint's head is under its exits' signs), the inner wall cut on all 16 paths
  and clear of every well, the arrival stair's lanes, the inner wall opened round each concourse well (no part of it
  nearer the head than ROUTE_MIN_STUDS), parts per model, no coplanar overlap or interpenetration, no middle dot.
  Without `openings` it reads the facade's peer_openings (the same the
  facade builds with).
- wall_radius() -> metres: the inner wall's vertex radius (its centre line); WALL_D its depth (the floor reads both).
- well_heads(ctx, openings) -> list of plan polygons: every well grown by the floor's head reach and WELL_HEAD_GAP.
- well_cuts(ctx, openings) -> list of plan polygons: the inner wall's opening at each concourse well (convex quads).
- grow(poly, d) -> plan polygon: a convex polygon grown by d (studs) on every side.
- ATTR_ROUTE_ID, the exit models' attribute name (for SeoulNames.Stadium); R_* the records' field names.

Units: archive metres and degrees in the constants (dims for shared values); plan studs only through ctx.xy, ctx.z,
ctx.studs and ctx.yaw. A point "at (t, r) on axis theta" is r metres out along archive angle theta and t metres
across it (CCW positive).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as drum  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_joints as joints  # noqa: E402
import seoul_stadium_parts as parts  # noqa: E402

Point = geom.Point
Polygon = list[Point]
Line = tuple[float, float, float]   # (nx, ny, d): the archive points p with n . p = d
PIECE_KIND, PIECE_POINTS = "kind", "points"   # a seoul_stadium_geom piece's fields (its docstring)
Check = tuple[bool, str]

# --- names --------------------------------------------------------------------------------------------------------
ENTRANCES_KEY = "entrances"
OPEN_WELLS, OPEN_ARRIVAL = "wells", "arrival"            # seoul_stadium.peer_openings' keys
KIND_GRAND, KIND_EXIT, KIND_JOINT = "grand", "exit", "joint"
ATTR_ROUTE_ID = "RouteId"                                 # an exit model's archive exit_route id
JAMB_ROLE = "portal_jamb"
EXIT_ROLE, ROUTE_ROLE = "exit_threshold", "exit_route"
HOUSE = "house"                                           # house ids: house.<group>.<role>.<nnn>
ARRIVAL_JAMB_ID = "house.stadium.portal_jamb.%03d"
JOINT_PORTAL_ID = "house.stadium.joint_portal.%03d"   # a joint's posts, head and threshold (the route ids are
# operations', not s2's; the records keep dims.GALLERIES' ids)
ARRIVAL_CANOPY_ID = "house.stadium.arrival_canopy.001"
LOBBY_PANEL_ID = "house.stadium.lobby_ceiling.001"
TOTEM_ID = "house.stadium.wayfinding_totem.%03d"
INNER_WALL_ID = "house.stadium.inner_glazing.%03d"
MODEL_INNER_WALL = "InnerWall%02d"
LABEL_FONT = "LabelFont"
LOBBY_LIGHT = rows.LIGHT_KIT + "LobbyCeiling"             # Kit.Light.LobbyCeiling: a lit lobby ceiling
# the archive objects' fields (docs/detail-notes/seoul/archive)
A_ID, A_GEOMETRY, A_CENTER, A_SIZE, A_ROTATION, A_POSITION = (
    "id", "geometry", "center", "size", "rotation_z_deg", "position_m")
# an entrance record's fields (docs/builders/s2.md, the interface with s3)
R_KEY, R_SOURCE, R_KIND, R_X, R_Y, R_IN_X, R_IN_Y, R_YAW, R_WIDTH = (
    "key", "sourceId", "kind", "x", "y", "inX", "inY", "yaw", "width")
FACE_RIGHT, FACE_BACK, FACE_LEFT, FACE_FRONT, FACE_BOTTOM = "Right", "Back", "Left", "Front", "Bottom"
P = rows.FINISH_PALETTE
FIN, BRASS, GLASS, STAINLESS, GLOW = P + "Fin", P + "Brass", P + "Glass", P + "Stainless", P + "Glow"
DARK_STONE, PLATE = P + "BlackStone", P + "Hood"          # the kick and totems; the signs' small dark plates
SOLID = rows.FLAG_STRUCTURAL
GLAZED = rows.FLAG_STRUCTURAL + rows.FLAG_NO_SHADOW       # glass casts no shadow (README section 7)
DECOR = rows.FLAG_DECOR + rows.FLAG_NO_SHADOW             # out-of-reach trim, signs and lit faces

# --- sign texts (one row each; answer 21 and d2's exit settlement) ---------------------------------------------------
NAME_SIGN = "한마당 CONVERGENCE"
EXIT_SIGN = "출구 EXIT %d"
TOTEM_SIGNS = ("무대 STAGE", "출구 EXITS")                 # CCW side (toward the arrival stair's left lane), then CW

# --- angles -------------------------------------------------------------------------------------------------------
QUARTER_TURN, HALF_TURN, FULL_TURN = 90.0, 180.0, 360.0
FACE_TURNS = ((FACE_RIGHT, 0.0), (FACE_BACK, -QUARTER_TURN), (FACE_LEFT, HALF_TURN), (FACE_FRONT, QUARTER_TURN))
# A yawed box's side faces and their plan direction less its yaw (seoul_rows: local +X along the yaw, local +Z a
# quarter turn clockwise of it); a sign goes on the one nearest the way it reads.
ANGLE_TOL = 1e-3          # degrees: an archive object on an axis

# --- the openings' frames and doors (archive metres) -----------------------------------------------------------------
TRANSOM_H = 0.15          # the transom bar at the door head
MULLION_W = 0.08          # a slim mullion's face (transom glazing and the inner wall)
PANE_T = 0.03             # glass, 0.1 stud
LEAF_T = 0.08             # a sliding leaf's frame depth
LEAF_STILE = 0.08         # its stiles' width
LEAF_RAIL = 0.12          # its top and bottom rails' height
LEAF_LAP = 0.05           # each leaf overlaps its neighbour by this when the pairs close
LEAVES_PER_SIDE = 2       # a pair of leaves each side, stacked on two tracks when parked (d2: "sliding pairs")
LEAF_STANDOFF = 0.02      # the outer track off the frame's inner face
LEAF_GAP = 0.02           # between the two tracks
LEAF_SWEEP = 0.01         # the leaves clear the floor
TRACK_H = 0.12            # the head track the leaves hang from
THRESHOLD_PROUD = 0.01    # the brass threshold's top over the slab: flush to walk on, its own plane to draw
DOOR_HEAD_HOUSE = dims.EXIT_HEAD  # the arrival's doors stand at the exits' head, under a transom (answer 14)

# --- the drum's glazing line (its faces, as seoul_stadium_drum lays them) ------------------------------------------
HALF_FACET = math.radians(dims.BAY_DEG / 2)
R_IN = dims.GLAZING_R - dims.GLAZING_T / 2      # the glazing's inner face (vertex radius)
R_OUT = dims.GLAZING_R + dims.GLAZING_T / 2     # its outer face, dims.FIN_R0
INNER_APOTHEM = R_IN * math.cos(HALF_FACET)     # the inner face mid-facet: the circle the stacks stay inside
MULLION_INSET = MULLION_W / 2 * math.tan(HALF_FACET)  # a bay-line mullion stops this short of the outer chords

# --- signs ----------------------------------------------------------------------------------------------------------
SIGN_W, SIGN_H, SIGN_T = 1.6, 0.35, 0.04   # a small dark plate: one row of about 12 letters
SIGN_STANDOFF = 0.03      # off the face it hangs on
ARCH_CLEAR = 0.01         # the frame's top stops this far under the drum's arch band where the band crosses a span
SIGN_FIT = 0.005          # an exit's sign panel stops this short of the outer chords beside its bay line

# --- jambs, canopy, lobby -------------------------------------------------------------------------------------------
ARCHIVE_JAMB = "stadium.portal_jamb.001"   # the arrival jambs copy its section and its offsets from its axis
BRASS_LINE_H = 0.06       # a brass line round a jamb
BRASS_PROUD = 0.015       # brass lines and caps stand this proud of the stone or bronze
CANOPY_UNDER = dims.ARRIVAL_CANOPY_UNDER
CANOPY_TOP = dims.ARRIVAL_CANOPY_TOP  # under the fins' start (dims.ARRIVAL_HEAD)
CANOPY_SLAB_T = 0.25      # the Stainless slab; the fascia hangs to the underside
CANOPY_FASCIA_D = 0.2     # the Fin fascia's depth at the street edge
CANOPY_OVERHANG = 0.9     # the canopy runs past the jambs' outer faces by this
KIT_STANDOFF = "COPLANAR_SET"   # Kit.Detail's stand-off: the canopy's back stands this far off the outer facets
CANOPY_RIM = 0.3          # the Glow underside stops this short of each edge
GLOW_T = 0.05             # a Glow diffuser's thickness
PANEL_DROP = 0.3          # the lobby panel hangs this far under the soffit
PANEL_T = 0.1             # its Fin tray
PANEL_MARGIN = 0.8        # clear of the inner wall and the parked leaves
PANEL_RIM = 0.2           # the diffuser and the hangers inset from the tray's edge
HANGER_W = 0.05           # a hanger rod's section
TOTEM_W, TOTEM_D, TOTEM_H = 1.2, 0.4, 2.4  # a wayfinding totem: 4 by 1.3 by 8 studs
TOTEM_LANE_GAP = 0.3      # a totem stands this far outside the lane it lines
TOTEM_SIGN_MARGIN = 0.1   # the sign plate inset from the totem's sides and top
ROUTE_MIN_STUDS = 12.0    # docs/ops/rules.md: primary routes at least 12 studs (the arrival stair's lanes)
WELL_HEAD_GAP = 0.05      # the inner wall and the arrival's lanes start this far outside a well's head
CUT_HALVINGS = 40         # halvings finding a concourse well's opening end: far finer than a part's precision

# --- the inner wall ---------------------------------------------------------------------------------------------------
WALL_SETBACK = 0.05       # the wall's inner face this far outside the roof's inner fascia face
WALL_D = 0.12             # mullions, posts and kick
KICK_H = 0.3              # the dark kick (also the jambs' lower brass line)
SILL_H = 0.05             # the brass sill line on the kick
SILL_PROUD = 0.02         # the sill stands proud of the kick each side
END_POST_W = 0.12         # a cut's framing post
JOINT_GAP = 0.005         # bay infill stops short of a vertex mullion turned half a bay off its chord
CUT_REACH = 1.0           # a path's cut polygon reaches this far either side of the wall line
INNER_WALL_SECTORS = 6
SECTOR_START = 30.0       # sector edges on d2's ring sectors (the truss lines 90, 210, 330 and their mid-lines)

LENGTH_EPS = 1e-6
CHECK_EPS = 1e-6          # studs: a walk or lane check's tolerance
MAX_PARTS = 1000          # the brief's cap per model
MAX_LISTED = 5


class Spec(NamedTuple):
    """One opening: archive axis, clear width, door head, and its radial path across (t_lo, t_hi), metres."""
    key: str
    theta: float
    source_id: str
    kind: str
    clear: float
    door_head: float
    t_lo: float
    t_hi: float
    half: float      # the drum's span either side of the axis (clear / 2 + dims.OPENING_FRAME; a joint's: on the
    #                  glazing line)
    top: float       # the glazing line's top in the span: the concourse's clear height, or under the arch band
    host: str = ""   # an exit inside a joint: that joint's key


class Note(NamedTuple):
    """A part this module wrote: row index, model key, source id, plan footprint (studs), z range (studs)."""
    index: int
    model: str
    source: str
    foot: Polygon
    z0: float
    z1: float


class Out:
    """The section writer plus this build's own ledger: the current model and meta, every part and sign written."""

    def __init__(self, ctx: Any, w: Any) -> None:
        self.ctx, self.w = ctx, w
        self.models: dict[str, int] = {}
        self.notes: list[Note] = []
        self.signs: list[tuple[int, str, str]] = []   # (part, face, text)
        self.model_key, self.source, self.meta = "", "", 0

    def use(self, key: str, source_id: str, attrs: Optional[dict[str, Any]] = None) -> None:
        if key not in self.models:
            self.models[key] = self.w.model(key, attrs=attrs)
        self.model_key, self.source = key, source_id
        self.meta = self.w.meta(source_id, *_group_role(source_id), key)

    def box(self, theta: float, t0: float, t1: float, r0: float, r1: float, z0: float, z1: float, finish: str,
            flags: str) -> int:
        """A box t0..t1 across and r0..r1 out on axis theta, z0..z1 up (metres), its local x across the axis."""
        ctx = self.ctx
        tm, rm = (t0 + t1) / 2, (r0 + r1) / 2
        cx, cy = ctx.xy(*_archive(theta, tm, rm))
        sx, sy, yaw = ctx.studs(t1 - t0), ctx.studs(r1 - r0), ctx.yaw(theta + QUARTER_TURN)
        i = self.w.box(cx, cy, ctx.z((z0 + z1) / 2), sx, sy, ctx.studs(z1 - z0), yaw, finish=finish, meta=self.meta,
                       flags=flags, model=self.models[self.model_key])
        self.notes.append(Note(i, self.model_key, self.source, geom.rect(cx, cy, sx, sy, yaw), ctx.z(z0),
                               ctx.z(z1)))
        return i

    def prism(self, quad: Sequence[Point], z0: float, z1: float, finish: str, flags: str) -> None:
        """A convex archive-metre quad with a parallel pair, z0..z1, as box and wedge rows."""
        ctx = self.ctx
        plan = [ctx.xy(*p) for p in quad]
        for i in parts.prism(self.w, plan, ctx.z(z0), ctx.z(z1), finish=finish, meta=self.meta, flags=flags,
                             model=self.models[self.model_key]):
            self.notes.append(Note(i, self.model_key, self.source, plan, ctx.z(z0), ctx.z(z1)))

    def triangle(self, corner: Point, a_end: Point, b_end: Point, z0: float, z1: float, finish: str,
                 flags: str) -> None:
        """A right-angled archive-metre triangle (right angle at corner), z0..z1, as one wedge row."""
        ctx = self.ctx
        plan = [ctx.xy(*p) for p in (corner, a_end, b_end)]
        piece = {PIECE_KIND: geom.KIND_TRI, PIECE_POINTS: tuple(plan)}
        for i in parts.slab(self.w, [piece], ctx.z(z0), ctx.z(z1), finish=finish, meta=self.meta, flags=flags,
                            model=self.models[self.model_key]):
            self.notes.append(Note(i, self.model_key, self.source, plan, ctx.z(z0), ctx.z(z1)))

    def sign(self, part: int, theta: float, outward: bool, text: str) -> None:
        want = self.ctx.yaw(theta if outward else theta + HALF_TURN)
        face = face_toward(self.ctx.yaw(theta + QUARTER_TURN), want)
        self.w.sign(part, face, text, LABEL_FONT, BRASS)
        self.signs.append((part, face, text))


# --- small geometry --------------------------------------------------------------------------------------------------
def _archive(theta: float, t: float, r: float) -> tuple[float, float]:
    a = math.radians(theta)
    return (r * math.cos(a) - t * math.sin(a), r * math.sin(a) + t * math.cos(a))


def _group_role(source_id: str) -> tuple[str, str]:
    parts = source_id.split(".")
    return (parts[1], parts[2]) if parts[0] == HOUSE else (parts[0], parts[1])


def face_toward(yaw: float, want: float) -> str:
    """The side face of a box at plan yaw `yaw` whose outward normal is nearest plan direction `want`."""
    return max(FACE_TURNS, key=lambda f: math.cos(math.radians(yaw + f[1] - want)))[0]


def _frame_poly(ctx: Any, theta: float, t0: float, t1: float, r0: float, r1: float) -> Polygon:
    return [ctx.xy(*_archive(theta, t, r)) for t, r in ((t0, r0), (t1, r0), (t1, r1), (t0, r1))]


def local(ctx: Any, theta: float, p: Point) -> tuple[float, float]:
    """A plan point's (t, r) on axis theta, in studs."""
    o = ctx.xy(0.0, 0.0)
    u = [c - oc for c, oc in zip(ctx.xy(*_archive(theta, 0.0, 1.0)), o)]
    v = [c - oc for c, oc in zip(ctx.xy(*_archive(theta, 1.0, 0.0)), o)]
    k = ctx.studs(1.0)
    d = (p[0] - o[0], p[1] - o[1])
    return ((d[0] * v[0] + d[1] * v[1]) / k, (d[0] * u[0] + d[1] * u[1]) / k)


def _extent(ctx: Any, theta: float, poly: Sequence[Point]) -> tuple[float, float, float, float]:
    """(t0, t1, r0, r1) of a plan polygon on axis theta, studs."""
    pts = [local(ctx, theta, p) for p in poly]
    return (min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts))


# --- the openings ----------------------------------------------------------------------------------------------------
def specs(ctx: Any, openings: dict[str, list[Polygon]]) -> list[Spec]:
    """The 16 openings: the joints, the arrival (its path widened for the stair's lanes), then the exits, each with the
    drum's span and the glazing line's top there; an exit inside a joint takes the joint's top and clear head."""
    spans = {sp[drum.SPAN_KEY]: sp for sp in drum.opening_spans(ctx)}
    arch = drum.arch(ctx)

    def spec(key: str, deg: float, sid: str, kind: str, clear: float, head: float, lo: float, hi: float) -> Spec:
        sp = spans[key]
        edge = math.degrees(math.asin(sp[drum.SPAN_HALF] / R_IN))   # the span's edge on the inner face, its lowest
        under = [arch.underside(deg + side * edge) for side in (-1.0, 1.0)]
        top = min([dims.CONCOURSE_CLEAR] + [z - ARCH_CLEAR for z in under if z is not None])
        return Spec(key, deg, sid, kind, clear, head, lo, hi, sp[drum.SPAN_HALF], top)

    path = dims.ENTRY_PATH_W / 2
    out = [_joint_spec(spans[k], sid, -path, path) for k, _, sid in dims.GALLERIES]
    key, deg, sid = dims.ARRIVAL
    lo, hi = arrival_path(ctx, openings)
    out.append(spec(key, deg, sid, KIND_GRAND, dims.GRAND_CLEAR, DOOR_HEAD_HOUSE, lo, hi))
    hosts = {s.key: s for s in out[:len(dims.GALLERIES)]}
    half = dims.EXIT_CLEAR / 2
    for k, deg, sid in dims.EXITS:
        holder = joints.host(deg)
        if holder is None:
            out.append(spec(k, deg, sid, KIND_EXIT, dims.EXIT_CLEAR, dims.EXIT_HEAD, -half, half))
        else:
            j = hosts[holder]
            out.append(Spec(k, deg, sid, KIND_EXIT, dims.EXIT_CLEAR, j.door_head, -half, half,
                            half + dims.OPENING_FRAME, j.top, holder))
    return out


def _joint_spec(sp: dict[str, Any], sid: str, lo: float, hi: float) -> Spec:
    """A joint: open from the slab to dims.JOINT_HEAD between its end posts (its clear the narrowest between their
    inner faces), its clear head under the exits' signs in its head bar. The arch springs clear of it."""
    top = dims.JOINT_HEAD
    head = top - dims.OPENING_FRAME - SIGN_H
    deg = sp[drum.SPAN_DEG]
    return Spec(sp[drum.SPAN_KEY], deg, sid, KIND_JOINT, 2 * _joint_clear(deg), head, lo, hi, sp[drum.SPAN_HALF], top)


def _joint_ends(theta: float) -> tuple[Line, Line]:
    """The lines a joint's head and threshold run between: its end posts' inner faces (its exits' clear edges)."""
    off, h = dims.JOINT_EXIT_OFFSET, dims.EXIT_CLEAR / 2
    return _across(theta - off, -h), _across(theta + off, h)


def _joint_clear(theta: float) -> float:
    """Half the joint's clear across its axis: where an end post's inner face meets the glazing's inner face."""
    off, h = dims.JOINT_EXIT_OFFSET, dims.EXIT_CLEAR / 2
    p = _meet(_joint_ends(theta)[1], _chord(_facet(theta + off, h), INNER_APOTHEM))
    a = math.radians(theta)
    return -p[0] * math.sin(a) + p[1] * math.cos(a)


def arrival_path(ctx: Any, openings: dict[str, list[Polygon]]) -> tuple[float, float]:
    """The arrival's path across its axis (metres): the entry path, widened to the arrival well's head plus a lane of
    ROUTE_MIN_STUDS each side."""
    lane = ROUTE_MIN_STUDS / ctx.studs(1.0)
    lo, hi = -dims.ENTRY_PATH_W / 2, dims.ENTRY_PATH_W / 2
    for poly in _grown(ctx, openings[OPEN_ARRIVAL]):
        t0, t1, _, _ = _extent(ctx, dims.ARRIVAL[1], poly)
        lo, hi = min(lo, t0 / ctx.studs(1.0) - lane), max(hi, t1 / ctx.studs(1.0) + lane)
    return lo, hi


def _signed_area(poly: Sequence[Point]) -> float:
    return sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(poly, list(poly[1:]) + [poly[0]])) / 2


def grow(poly: Sequence[Point], d: float) -> Polygon:
    """A convex polygon with every edge moved d outward (mitred corners)."""
    pts = list(poly) if _signed_area(poly) > 0 else list(poly)[::-1]
    lines: list[Line] = []
    for p, q in zip(pts, pts[1:] + pts[:1]):
        length = math.dist(p, q)
        n = ((q[1] - p[1]) / length, (p[0] - q[0]) / length)
        lines.append((n[0], n[1], n[0] * p[0] + n[1] * p[1] + d))
    return [_meet(lines[i - 1], lines[i]) for i in range(len(lines))]


def _grown(ctx: Any, polys: Sequence[Sequence[Point]]) -> list[Polygon]:
    import seoul_stadium_floor as floor  # its head reach; loaded here, as the floor imports this module

    reach = floor.head_reach(ctx) + ctx.studs(WELL_HEAD_GAP)
    return [grow(p, reach) for p in polys]


def well_heads(ctx: Any, openings: dict[str, list[Polygon]]) -> list[Polygon]:
    return _grown(ctx, [p for key in (OPEN_WELLS, OPEN_ARRIVAL) for p in openings[key]])


def _band_clear(ctx: Any, head: Polygon, deg: float) -> float:
    """Studs from the inner wall's band (its sill's depth either side of the chords) on the radial line at archive
    angle deg to a well's head."""
    d, apothem = WALL_D / 2 + SILL_PROUD, wall_radius() * math.cos(HALF_FACET)
    return sc.polygon_distance([ctx.xy(*_archive(deg, 0.0, r)) for r in (apothem - d, apothem + d)], head)


def _cut_end(ctx: Any, head: Polygon, extreme: float, side: float) -> float:
    """The archive angle past the head's extreme angle (side +1 counter-clockwise, -1 clockwise) where the inner
    wall's band stands ROUTE_MIN_STUDS clear of the head: found by halving from the angle where the band's inner
    edge alone stands that far off the head's angular sweep."""
    lane = ROUTE_MIN_STUDS / ctx.studs(1.0)
    inner = wall_radius() * math.cos(HALF_FACET) - WALL_D / 2 - SILL_PROUD
    lo, hi = 0.0, math.degrees(math.asin(lane / inner))
    for _ in range(CUT_HALVINGS):
        mid = (lo + hi) / 2
        if _band_clear(ctx, head, extreme + side * mid) >= ROUTE_MIN_STUDS:
            hi = mid
        else:
            lo = mid
    return extreme + side * hi


def _off_vertex(end: float, side: float) -> float:
    """A cut end moved out past the bay vertex its framing post (or the post's joint) would reach: the cut then runs
    through that vertex and stops a joint's width onto the next chord, so the post never meets a neighbour's infill
    across a vertex without its mullion."""
    zone = math.degrees((MULLION_W / 2 + JOINT_GAP) / wall_radius())
    post = math.degrees(END_POST_W / wall_radius())
    k = (end - dims.RING_PHASE) / dims.BAY_DEG
    vertex = dims.RING_PHASE + dims.BAY_DEG * (math.floor(k) + 1 if side > 0 else math.ceil(k) - 1)
    return vertex + side * zone if (vertex - end) * side <= post + zone else end


def _sector(ctx: Any, a0: float, a1: float) -> Polygon:
    """The convex plan quad between the radial lines at archive angles a0 and a1 (a0 < a1) holding the inner wall's
    band: its inner corners CUT_REACH inside the wall's line, its outer chord CUT_REACH outside it."""
    r_in = wall_radius() - CUT_REACH
    r_out = (wall_radius() + CUT_REACH) / math.cos(math.radians((a1 - a0) / 2))
    return [ctx.xy(*_archive(a, 0.0, r)) for a, r in ((a0, r_in), (a0, r_out), (a1, r_out), (a1, r_in))]


def well_cuts(ctx: Any, openings: dict[str, list[Polygon]]) -> list[Polygon]:
    """The inner wall's opening at each concourse well (answer 80): over the arc of the well's head (the well grown
    by the floor's head reach and WELL_HEAD_GAP) plus a lane of ROUTE_MIN_STUDS at each end, from the head to the
    wall's band, as a quad between two radial lines."""
    out = []
    for head in _grown(ctx, openings[OPEN_WELLS]):
        t, r = local(ctx, 0.0, (sum(p[0] for p in head) / len(head), sum(p[1] for p in head) / len(head)))
        centre = math.degrees(math.atan2(t, r))
        rel = [(math.degrees(math.atan2(*local(ctx, 0.0, p))) - centre + HALF_TURN) % FULL_TURN - HALF_TURN
               for p in head]
        out.append(_sector(ctx, _off_vertex(_cut_end(ctx, head, centre + min(rel), -1.0), -1.0),
                           _off_vertex(_cut_end(ctx, head, centre + max(rel), 1.0), 1.0)))
    return out


class Stack(NamedTuple):
    """One side's parked stack, straight, inside the glazing's inner polygon: its axis (archive degrees), its length,
    and its outer face's distance from the centre along that axis (metres)."""
    theta: float
    length: float
    outer: float


STACK_D = LEAVES_PER_SIDE * LEAF_T + (LEAVES_PER_SIDE - 1) * LEAF_GAP   # a stack's depth, outer face to inner


def stacks(s: Spec) -> list[Stack]:
    """The two parked stacks. Their outer faces' corners lie on the circle inscribed in the glazing's inner polygon
    (less LEAF_STANDOFF), so the straight stacks stay inside it; each starts far enough out that its inner near
    corner stays outside the clear width."""
    rc = INNER_APOTHEM - LEAF_STANDOFF
    h, lw = s.clear / 2, _leaf_width(s)
    t_near = h + STACK_D * (h + lw + STACK_D) / rc
    a_near, a_far = math.asin(t_near / rc), math.asin((t_near + lw) / rc)
    mid, half = math.degrees((a_near + a_far) / 2), (a_far - a_near) / 2
    return [Stack(s.theta + side * mid, 2 * rc * math.sin(half), rc * math.cos(half)) for side in (-1.0, 1.0)]


def door_band(s: Spec) -> tuple[float, float]:
    """The door assembly's reach along the axis (metres): the stacks' innermost point to the frame's outer face."""
    st = stacks(s)[0]
    off = math.radians(st.theta - s.theta)
    return (st.outer - STACK_D) * math.cos(off) - st.length / 2 * abs(math.sin(off)), R_OUT


def _leaf_width(s: Spec) -> float:
    return s.clear / (2 * LEAVES_PER_SIDE) + LEAF_LAP


def _across(theta: float, c: float) -> Line:
    """The line c metres across axis theta, parallel to it."""
    a = math.radians(theta)
    return (-math.sin(a), math.cos(a), c)


def _chord(k: int, apothem: float) -> Line:
    """Facet k's chord line at this apothem."""
    mu = math.radians(dims.RING_PHASE + (k + 0.5) * dims.BAY_DEG)
    return (math.cos(mu), math.sin(mu), apothem)


def _meet(p: Line, q: Line) -> Point:
    det = p[0] * q[1] - p[1] * q[0]
    return ((p[2] * q[1] - p[1] * q[2]) / det, (p[0] * q[2] - p[2] * q[0]) / det)


class Cut(NamedTuple):
    """A run's end or a bay line inside it: where it crosses the glazing line (metres across the axis), the line a
    piece after it starts on, the line a piece before it ends on, and the bay line's angle (None for an end)."""
    t: float
    start: Line
    end: Line
    deg: Optional[float]


def _cuts(theta: float, a: float, b: float, gap: float, ends: Optional[tuple[Line, Line]] = None) -> list[Cut]:
    """The run a..b across axis theta (on its vertex) cut at every bay line inside it; pieces stop gap short of each.
    Its ends are the lines across the axis at a and b, or `ends` (lines that cross the glazing line there)."""
    reach = math.ceil(math.degrees(math.asin(min(1.0, max(abs(a), abs(b)) / dims.GLAZING_R))) / dims.BAY_DEG)
    first, last = (_across(theta, a), _across(theta, b)) if ends is None else ends
    out = [Cut(a, first, first, None)]
    for j in range(-reach, reach + 1):
        t = dims.GLAZING_R * math.sin(math.radians(j * dims.BAY_DEG))
        if a + LENGTH_EPS < t < b - LENGTH_EPS:
            deg = theta + j * dims.BAY_DEG
            out.append(Cut(t, _across(deg, gap), _across(deg, -gap), deg))
    return out + [Cut(b, last, last, None)]


def _facet(theta: float, t: float) -> int:
    return math.floor((theta + math.degrees(math.asin(t / dims.GLAZING_R)) - dims.RING_PHASE) / dims.BAY_DEG)


def _run(o: Out, theta: float, a: float, b: float, depth: tuple[float, float], z0: float, z1: float, finish: str,
         flags: str, mullions: bool = False, ends: Optional[tuple[Line, Line]] = None) -> None:
    """A member a..b across the axis in the glazing line, depth (inner, outer) as vertex radii, per facet; with
    mullions, glass stops short of each bay line inside the run and a mullion stands on it."""
    cuts = _cuts(theta, a, b, MULLION_W / 2 if mullions else 0.0, ends)
    cos_h = math.cos(HALF_FACET)
    for c0, c1 in zip(cuts, cuts[1:]):
        k = _facet(theta, (c0.t + c1.t) / 2)
        lo, hi = _chord(k, depth[0] * cos_h), _chord(k, depth[1] * cos_h)
        o.prism([_meet(lo, c0.start), _meet(hi, c0.start), _meet(hi, c1.end), _meet(lo, c1.end)], z0, z1, finish,
                flags)
    for c in cuts:
        if mullions and c.deg is not None:
            o.box(c.deg, -MULLION_W / 2, MULLION_W / 2, R_IN, R_OUT - MULLION_INSET, z0, z1, FIN, SOLID)


FULL = (R_IN, R_OUT)
PANE = (dims.GLAZING_R - PANE_T / 2, dims.GLAZING_R + PANE_T / 2)


def _frame(o: Out, s: Spec) -> None:
    """In the glazing line: posts at the span's edges, the transom bar at the door head, the exits' sign panel, the
    transom glazing with a mullion on each bay line, and the head bar, all per facet up to the span's top."""
    h, f = s.clear / 2, dims.OPENING_FRAME
    for a, b in ((-s.half, -h), (h, s.half)):
        _run(o, s.theta, a, b, FULL, dims.SLAB_TOP, s.top, FIN, SOLID)
    _run(o, s.theta, -h, h, FULL, s.door_head, s.door_head + TRANSOM_H, FIN, SOLID)
    z0 = s.door_head + TRANSOM_H
    if s.kind == KIND_EXIT:
        z0 = _exit_panel(o, s, z0)
    _run(o, s.theta, -h, h, PANE, z0, s.top - f, GLASS, GLAZED, mullions=True)
    _run(o, s.theta, -h, h, FULL, s.top - f, s.top, FIN, SOLID)


def _leaf(o: Out, theta: float, t0: float, t1: float, r: float, z0: float, z1: float) -> None:
    """One glazed sliding leaf: two stiles, two rails and the glass between."""
    r0, r1 = r - LEAF_T / 2, r + LEAF_T / 2
    o.box(theta, t0, t0 + LEAF_STILE, r0, r1, z0, z1, FIN, SOLID)
    o.box(theta, t1 - LEAF_STILE, t1, r0, r1, z0, z1, FIN, SOLID)
    a, b = t0 + LEAF_STILE, t1 - LEAF_STILE
    o.box(theta, a, b, r0, r1, z0, z0 + LEAF_RAIL, FIN, SOLID)
    o.box(theta, a, b, r0, r1, z1 - LEAF_RAIL, z1, FIN, SOLID)
    o.box(theta, a, b, r - PANE_T / 2, r + PANE_T / 2, z0 + LEAF_RAIL, z1 - LEAF_RAIL, GLASS, GLAZED)


def _doors(o: Out, s: Spec) -> None:
    """The two sliding pairs parked open in their stacks either side, each stack's head track, and the threshold."""
    z0 = dims.SLAB_TOP + LEAF_SWEEP
    for st in stacks(s):
        half = st.length / 2
        for n in range(LEAVES_PER_SIDE):
            r1 = st.outer - n * (LEAF_T + LEAF_GAP)
            _leaf(o, st.theta, -half, half, r1 - LEAF_T / 2, z0, s.door_head)
        o.box(st.theta, -half, half, st.outer - STACK_D, st.outer, s.door_head, s.door_head + TRACK_H, FIN, SOLID)
    _run(o, s.theta, -s.clear / 2, s.clear / 2, FULL, dims.SLAB_TOP, dims.SLAB_TOP + THRESHOLD_PROUD, BRASS, SOLID)


def _plate(o: Out, theta: float, t: float, r_face: float, outward: bool, z0: float, z1: float, w: float,
           text: str) -> None:
    """A small dark sign plate stood off a face at radius r_face, reading outward or inward."""
    d = SIGN_STANDOFF if outward else -SIGN_STANDOFF - SIGN_T
    part = o.box(theta, t - w / 2, t + w / 2, r_face + d, r_face + d + SIGN_T, z0, z1, PLATE, DECOR)
    o.sign(part, theta, outward, text)


def _sign_panel(o: Out, s: Spec, z0: float) -> float:
    """The exit's sign panel: a dark plate straddling the axis's bay line inside the glazing's faces from z0, "출구
    EXIT n" on both faces. Returns its top."""
    half = SIGN_W / 2
    z1 = z0 + SIGN_H
    outer = R_OUT - half * math.tan(HALF_FACET) - SIGN_FIT
    panel = o.box(s.theta, -half, half, R_IN, outer, z0, z1, PLATE, SOLID)
    text = EXIT_SIGN % ([e[0] for e in dims.EXITS].index(s.key) + 1)
    o.sign(panel, s.theta, True, text)
    o.sign(panel, s.theta, False, text)
    return z1


def _exit_panel(o: Out, s: Spec, z0: float) -> float:
    """The exit's sign panel in the transom over the door, glass beside it. Returns its top."""
    h, half = s.clear / 2, SIGN_W / 2
    z1 = _sign_panel(o, s, z0)
    for a, b in ((-h, -half), (half, h)):
        _run(o, s.theta, a, b, PANE, z0, z1, GLASS, GLAZED)
    return z1


def _joint_frame(o: Out, s: Spec) -> None:
    """A joint's glazing line: a post at each end where its outer exit's frame stood (square to that exit's axis), the
    head bar under s.top and the brass threshold between the posts' inner faces."""
    off, h, f = dims.JOINT_EXIT_OFFSET, dims.EXIT_CLEAR / 2, dims.OPENING_FRAME
    _run(o, s.theta - off, -h - f, -h, FULL, dims.SLAB_TOP, s.top, FIN, SOLID)
    _run(o, s.theta + off, h, h + f, FULL, dims.SLAB_TOP, s.top, FIN, SOLID)
    reach = dims.GLAZING_R * math.sin(math.radians(off) + math.asin(h / dims.GLAZING_R))
    ends = _joint_ends(s.theta)
    _run(o, s.theta, -reach, reach, FULL, s.top - f, s.top, FIN, SOLID, ends=ends)
    _run(o, s.theta, -reach, reach, FULL, dims.SLAB_TOP, dims.SLAB_TOP + THRESHOLD_PROUD, BRASS, SOLID, ends=ends)


def _joint_sign(o: Out, s: Spec) -> None:
    """An exit inside a joint: its sign panel hung under the joint's head bar on its axis."""
    _sign_panel(o, s, s.top - dims.OPENING_FRAME - SIGN_H)


def _opening(o: Out, s: Spec) -> None:
    _frame(o, s)
    _doors(o, s)


# --- jambs ------------------------------------------------------------------------------------------------------------
def _jamb(o: Out, cx_m: float, cy_m: float, size: Sequence[float], rot: float) -> None:
    """A bronze jamb on the archive point, its box `size` (x, y, z metres) turned rot (its own x along the axis rot),
    with two brass lines round it."""
    theta = rot
    a = math.radians(theta)
    r, t = cx_m * math.cos(a) + cy_m * math.sin(a), -cx_m * math.sin(a) + cy_m * math.cos(a)
    hx, hy = size[1] / 2, size[0] / 2   # across the axis: the box's own y; along it: its own x
    o.box(theta, t - hx, t + hx, r - hy, r + hy, dims.SLAB_TOP, size[2], FIN, SOLID)
    for z0 in (KICK_H, size[2] - KICK_H - BRASS_LINE_H):
        _brass_ring(o, theta, (t - hx, t + hx), (r - hy, r + hy), z0, z0 + BRASS_LINE_H)


def _brass_ring(o: Out, theta: float, ts: tuple[float, float], rs: tuple[float, float], z0: float, z1: float) -> None:
    """A brass line BRASS_PROUD proud round a box's four sides, four strips touching it and each other."""
    p = BRASS_PROUD
    o.box(theta, ts[0] - p, ts[1] + p, rs[1], rs[1] + p, z0, z1, BRASS, DECOR)
    o.box(theta, ts[0] - p, ts[1] + p, rs[0] - p, rs[0], z0, z1, BRASS, DECOR)
    o.box(theta, ts[1], ts[1] + p, rs[0], rs[1], z0, z1, BRASS, DECOR)
    o.box(theta, ts[0] - p, ts[0], rs[0], rs[1], z0, z1, BRASS, DECOR)


def _portal_jambs(o: Out, s: Spec) -> None:
    for obj in o.ctx.role(JAMB_ROLE):
        g = obj[A_GEOMETRY]
        rot = g.get(A_ROTATION, 0.0)
        if abs((rot - s.theta + HALF_TURN) % FULL_TURN - HALF_TURN) < ANGLE_TOL:
            o.use(s.key, obj[A_ID])
            _jamb(o, g[A_CENTER][0], g[A_CENTER][1], g[A_SIZE], rot)


def jamb_offsets(ctx: Any) -> tuple[float, float, Sequence[float]]:
    """The archive jamb's (across, out) offsets from its axis (metres) and its size."""
    g = ctx.objects[ARCHIVE_JAMB][A_GEOMETRY]
    a = math.radians(g[A_ROTATION])
    x, y = g[A_CENTER][0], g[A_CENTER][1]
    return abs(-x * math.sin(a) + y * math.cos(a)), x * math.cos(a) + y * math.sin(a), g[A_SIZE]


def _arrival_jambs(o: Out, s: Spec) -> None:
    across, out, size = jamb_offsets(o.ctx)
    for n, side in enumerate((-1.0, 1.0), start=1):
        o.use(s.key, ARRIVAL_JAMB_ID % n)
        _jamb(o, *_archive(s.theta, side * across, out), size, s.theta)


# --- the arrival's canopy and lobby ---------------------------------------------------------------------------------
def _canopy(o: Out, s: Spec) -> None:
    """The canopy between the jambs: a Stainless slab whose back follows the glazing's outer facets (a stand-off off
    them), the Fin fascia with the name sign, and the Glow underside."""
    _, out, size = jamb_offsets(o.ctx)
    h = s.clear / 2
    r0 = canopy_back(o.ctx)
    r2 = out + size[0] / 2 + CANOPY_OVERHANG
    r1 = r2 - CANOPY_FASCIA_D
    slab_under = CANOPY_TOP - CANOPY_SLAB_T
    o.use(s.key, ARRIVAL_CANOPY_ID)
    o.box(s.theta, -h, h, r0, r1, slab_under, CANOPY_TOP, STAINLESS, SOLID)
    _canopy_back(o, s, r0, slab_under)
    fascia = o.box(s.theta, -h, h, r1, r2, CANOPY_UNDER, CANOPY_TOP, FIN, SOLID)
    o.sign(fascia, s.theta, True, NAME_SIGN)
    o.box(s.theta, -h + CANOPY_RIM, h - CANOPY_RIM, r0 + CANOPY_RIM, r1 - CANOPY_RIM, slab_under - GLOW_T, slab_under,
          GLOW, DECOR)


def _standoff(ctx: Any) -> float:
    """Kit.Detail.COPLANAR_SET, the house's stand-off between faces, in metres."""
    return sc.kit_detail(KIT_STANDOFF) / ctx.studs(1.0)


def canopy_back(ctx: Any) -> float:
    """The canopy slab's straight back (metres out along the axis): where the glazing's outer facets, stood off by
    the house's stand-off, meet on the axis's bay line."""
    return R_OUT + _standoff(ctx) / math.cos(HALF_FACET)


def _canopy_back(o: Out, s: Spec, back: float, z0: float) -> None:
    """The slab between its straight back and the glazing's outer facets, a piece per facet, cut on the lines
    through the bay lines' outer corners (parallel to the axis), so the canopy meets the drum across its width."""
    h = s.clear / 2
    apothem = R_OUT * math.cos(HALF_FACET) + _standoff(o.ctx)
    reach = math.ceil(math.degrees(math.asin(h / R_OUT)) / dims.BAY_DEG)
    ts = [R_OUT * math.sin(math.radians(j * dims.BAY_DEG)) for j in range(-reach, reach + 1)]
    ts = [-h] + [t for t in ts if -h + LENGTH_EPS < t < h - LENGTH_EPS] + [h]
    a = math.radians(s.theta)
    line = (math.cos(a), math.sin(a), back)
    for t0, t1 in zip(ts, ts[1:]):
        chord = _chord(_facet(s.theta, (t0 + t1) / 2), apothem)
        quad = [_meet(chord, _across(s.theta, t0)), _meet(line, _across(s.theta, t0)),
                _meet(line, _across(s.theta, t1)), _meet(chord, _across(s.theta, t1))]
        if math.dist(quad[0], quad[1]) < LENGTH_EPS:      # meets the back on the axis's bay line: a triangle
            o.triangle(quad[2], quad[1], quad[3], z0, CANOPY_TOP, STAINLESS, SOLID)
        elif math.dist(quad[2], quad[3]) < LENGTH_EPS:
            o.triangle(quad[1], quad[2], quad[0], z0, CANOPY_TOP, STAINLESS, SOLID)
        else:
            o.prism(quad, z0, CANOPY_TOP, STAINLESS, SOLID)


def _lobby_panel(o: Out, s: Spec) -> None:
    h = s.clear / 2
    r0, r1 = dims.INNER_FASCIA_R + PANEL_MARGIN, door_band(s)[0] - PANEL_MARGIN
    top = dims.CONCOURSE_CLEAR - PANEL_DROP
    o.use(s.key, LOBBY_PANEL_ID)
    o.box(s.theta, -h, h, r0, r1, top - PANEL_T, top, FIN, DECOR)
    glow = o.box(s.theta, -h + PANEL_RIM, h - PANEL_RIM, r0 + PANEL_RIM, r1 - PANEL_RIM, top - PANEL_T - GLOW_T,
                 top - PANEL_T, GLOW, DECOR)
    o.w.light(glow, LOBBY_LIGHT, FACE_BOTTOM, 0, 0, 0, "")
    for t in (-h + PANEL_RIM, h - PANEL_RIM - HANGER_W):
        for r in (r0 + PANEL_RIM, r1 - PANEL_RIM - HANGER_W):
            o.box(s.theta, t, t + HANGER_W, r, r + HANGER_W, top, dims.CONCOURSE_CLEAR, FIN, DECOR)


def _totem(o: Out, theta: float, t: float, r: float, text: str) -> None:
    hw, hd = TOTEM_W / 2, TOTEM_D / 2
    o.box(theta, t - hw, t + hw, r - hd, r + hd, dims.SLAB_TOP, TOTEM_H, DARK_STONE, SOLID)
    o.box(theta, t - hw - BRASS_PROUD, t + hw + BRASS_PROUD, r - hd - BRASS_PROUD, r + hd + BRASS_PROUD, TOTEM_H,
          TOTEM_H + BRASS_LINE_H, BRASS, DECOR)
    z1 = TOTEM_H - TOTEM_SIGN_MARGIN
    _plate(o, theta, t, r + hd, True, z1 - SIGN_H, z1, TOTEM_W - 2 * TOTEM_SIGN_MARGIN, text)


def _totems(o: Out, s: Spec) -> None:
    """The two totems just outside the arrival path (the stair's lanes), midway across the lobby, facing the doors."""
    r = (dims.INNER_FASCIA_R + dims.GLAZING_R) / 2
    offset = TOTEM_LANE_GAP + TOTEM_W / 2
    for n, (t, text) in enumerate(((s.t_hi + offset, TOTEM_SIGNS[0]), (s.t_lo - offset, TOTEM_SIGNS[1])), start=1):
        o.use(s.key, TOTEM_ID % n)
        _totem(o, s.theta, t, r, text)


# --- the inner wall ---------------------------------------------------------------------------------------------------
def wall_radius() -> float:
    """The inner wall's vertex radius (metres): its centre line on the 120-gon's vertices."""
    return dims.INNER_FASCIA_R + WALL_SETBACK + WALL_D / 2


_wall_radius = wall_radius  # the floor's current name for it


def _cut_polys(ctx: Any, spec_list: list[Spec], openings: dict[str, list[Polygon]]) -> list[Polygon]:
    out = [_frame_poly(ctx, s.theta, s.t_lo, s.t_hi, wall_radius() - CUT_REACH, wall_radius() + CUT_REACH)
           for s in spec_list]
    return out + well_heads(ctx, openings) + well_cuts(ctx, openings)


def _chord_cuts(ctx: Any, mid: float, half: float, apothem: float, cuts: list[Polygon]) -> list[tuple[float, float]]:
    """The merged cut intervals (metres along the chord, -half..half) of the cut polygons over the chord's band."""
    d = WALL_D / 2 + SILL_PROUD
    band = _frame_poly(ctx, mid, -half, half, apothem - d, apothem + d)
    spans = []
    for poly in cuts:
        clip = geom.clip_convex(band, poly)
        if len(clip) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clip) > LENGTH_EPS:
            ts = [local(ctx, mid, p)[0] / ctx.studs(1.0) for p in clip]
            spans.append((max(-half, min(ts)), min(half, max(ts))))
    merged: list[tuple[float, float]] = []
    for a, b in sorted(spans):
        if len(merged) > 0 and a <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], b))
        else:
            merged.append((a, b))
    return merged


def _solid(half: float, cuts: list[tuple[float, float]], start_mullion: bool, end_mullion: bool
           ) -> tuple[list[tuple[float, float]], list[tuple[float, float]]]:
    """The chord's infill intervals and its cut posts' intervals."""
    posts = []
    for a, b in cuts:
        if a > -half + LENGTH_EPS:
            posts.append((max(-half, a - END_POST_W), a))
        if b < half - LENGTH_EPS:
            posts.append((b, min(half, b + END_POST_W)))
    lo = -half + (MULLION_W / 2 + JOINT_GAP if start_mullion else 0.0)
    hi = half - (MULLION_W / 2 + JOINT_GAP if end_mullion else 0.0)
    blocked = sorted(posts + cuts)
    infill, cursor = [], lo
    for a, b in blocked:
        if a - cursor > MULLION_W:
            infill.append((cursor, min(a, hi)))
        cursor = max(cursor, b)
    if hi - cursor > MULLION_W:
        infill.append((cursor, hi))
    return [(a, b) for a, b in infill if b - a > MULLION_W], posts


def _clear_of(cuts: list[tuple[float, float]], a: float, b: float) -> bool:
    return all(cb + END_POST_W <= a or ca - END_POST_W >= b for ca, cb in cuts)


def _use_sector(o: Out, angle: float) -> None:
    """The inner wall's sector model for a member at this archive angle: 1 from SECTOR_START, CCW."""
    k = int(((angle - SECTOR_START) % FULL_TURN) // (FULL_TURN / INNER_WALL_SECTORS)) + 1
    o.use(MODEL_INNER_WALL % k, INNER_WALL_ID % k)


def _bay(o: Out, mid: float, apothem: float, infill: list[tuple[float, float]],
         posts: list[tuple[float, float]]) -> None:
    r0, r1 = apothem - WALL_D / 2, apothem + WALL_D / 2
    sill0 = KICK_H + SILL_H
    for a, b in infill:
        o.box(mid, a, b, r0, r1, dims.SLAB_TOP, KICK_H, DARK_STONE, SOLID)
        o.box(mid, a, b, r0 - SILL_PROUD, r1 + SILL_PROUD, KICK_H, sill0, BRASS, SOLID)
        o.box(mid, a, b, apothem - PANE_T / 2, apothem + PANE_T / 2, sill0, dims.CONCOURSE_CLEAR, GLASS, GLAZED)
    for a, b in posts:
        o.box(mid, a, b, r0, r1, dims.SLAB_TOP, dims.CONCOURSE_CLEAR, FIN, SOLID)


def _inner_wall(o: Out, spec_list: list[Spec], openings: dict[str, list[Polygon]]) -> None:
    n, step, rw = dims.RING_FACETS, dims.BAY_DEG, wall_radius()
    half, apothem = rw * math.sin(math.radians(step / 2)), rw * math.cos(math.radians(step / 2))
    polys = _cut_polys(o.ctx, spec_list, openings)
    mids = [dims.RING_PHASE + (i + 0.5) * step for i in range(n)]
    cuts = [_chord_cuts(o.ctx, m, half, apothem, polys) for m in mids]
    zone = MULLION_W / 2 + JOINT_GAP
    mullion = [_clear_of(cuts[i - 1], half - zone, half) and _clear_of(cuts[i], -half, -half + zone)
               for i in range(n)]   # vertex i, between chord i - 1 and chord i
    for i, mid in enumerate(mids):
        _use_sector(o, mid)
        infill, posts = _solid(half, cuts[i], mullion[i], mullion[(i + 1) % n])
        _bay(o, mid, apothem, infill, posts)
    for i in range(n):
        if mullion[i]:
            angle = dims.RING_PHASE + i * step
            _use_sector(o, angle)
            o.box(angle, -MULLION_W / 2, MULLION_W / 2, rw - WALL_D / 2, rw + WALL_D / 2, dims.SLAB_TOP,
                  dims.CONCOURSE_CLEAR, FIN, SOLID)


# --- records and build -----------------------------------------------------------------------------------------------
def _record(ctx: Any, s: Spec) -> dict[str, Any]:
    x, y = ctx.xy(*_archive(s.theta, 0.0, dims.GLAZING_R))
    yaw = ctx.yaw(s.theta + HALF_TURN)
    return {R_KEY: s.key, R_SOURCE: s.source_id, R_KIND: s.kind, R_X: x, R_Y: y,
            R_IN_X: math.cos(math.radians(yaw)), R_IN_Y: math.sin(math.radians(yaw)), R_YAW: yaw,
            R_WIDTH: ctx.studs(s.clear)}


def _route_id(ctx: Any, threshold_id: str) -> str:
    route = threshold_id.replace("." + EXIT_ROLE + ".", "." + ROUTE_ROLE + ".")
    if route not in ctx.objects:
        raise ValueError("seoul_stadium_entrances: %s has no archive %s" % (threshold_id, route))
    return route


def _build(ctx: Any, w: Any, openings: dict[str, list[Polygon]]) -> tuple[Out, list[dict[str, Any]], list[Spec]]:
    o = Out(ctx, w)
    spec_list = specs(ctx, openings)
    joint_numbers = {g[0]: n for n, g in enumerate(dims.GALLERIES, start=1)}
    for s in spec_list:
        if s.kind == KIND_EXIT:
            o.use(s.key, s.source_id, {ATTR_ROUTE_ID: _route_id(ctx, s.source_id)})
            if s.host == "":
                _opening(o, s)
            else:
                _joint_sign(o, s)
        elif s.kind == KIND_JOINT:
            o.use(s.key, JOINT_PORTAL_ID % joint_numbers[s.key])
            _joint_frame(o, s)
            _portal_jambs(o, s)
        else:
            o.use(s.key, s.source_id)
            _opening(o, s)
            _arrival_jambs(o, s)
            _canopy(o, s)
            _lobby_panel(o, s)
            _totems(o, s)
    _inner_wall(o, spec_list, openings)
    return o, [_record(ctx, s) for s in spec_list], spec_list


def build(ctx: Any, w: Any, openings: dict[str, list[Polygon]]) -> dict[str, Any]:
    _, records, _ = _build(ctx, w, openings)
    return {ENTRANCES_KEY: records}


# --- checks -----------------------------------------------------------------------------------------------------------
def _aabb(ctx: Any, theta: float, n: Note) -> tuple[float, float, float, float, float, float]:
    t0, t1, r0, r1 = _extent(ctx, theta, n.foot)
    return t0, t1, r0, r1, n.z0, n.z1


def _overlaps(a0: float, a1: float, b0: float, b1: float) -> bool:
    return a0 < b1 - CHECK_EPS and b0 < a1 - CHECK_EPS


def _in_band(ctx: Any, theta: float, notes: list[Note], r0: float, r1: float, z0: float, z1: float,
             near: float) -> list[tuple[float, float]]:
    """The (t0, t1) of the parts within `near` studs of the axis that cross the band r0..r1, z0..z1 (studs)."""
    out = []
    for n in notes:
        t0, t1, a0, a1, b0, b1 = _aabb(ctx, theta, n)
        if t1 > -near and t0 < near and _overlaps(a0, a1, r0, r1) and _overlaps(b0, b1, z0, z1):
            out.append((t0, t1))
    return out


def _gap(spans: list[tuple[float, float]], lo: float, hi: float) -> float:
    """The clear width round t 0 between the spans (0 when one crosses it), within lo..hi."""
    left = max([b for a, b in spans if b <= CHECK_EPS] + [lo])
    right = min([a for a, b in spans if a >= -CHECK_EPS] + [hi])
    crossing = any(a < -CHECK_EPS and b > CHECK_EPS for a, b in spans)
    return 0.0 if crossing else right - left


def _check_ids(ctx: Any, o: Out) -> list[Check]:
    out = []
    for role in (JAMB_ROLE, EXIT_ROLE):
        ids = [obj[A_ID] for obj in ctx.role(role)]
        models = {i: {n.model for n in o.notes if n.source == i} for i in ids}
        bad = [i for i in ids if len(models[i]) != 1]
        out.append((len(bad) == 0, "every archive %s (%d) built in one model (%d not: %s)" % (
            role, len(ids), len(bad), bad[:MAX_LISTED])))
    off = [s for s in dims.EXITS if abs(_archive_angle(ctx, s[2]) - s[1]) > ANGLE_TOL]
    out.append((len(off) == 0, "the exits on their archive thresholds' angles (%d off)" % len(off)))
    return out


def _archive_angle(ctx: Any, obj_id: str) -> float:
    x, y = ctx.objects[obj_id][A_GEOMETRY][A_POSITION][:2]
    return math.degrees(math.atan2(y, x)) % FULL_TURN


def _check_records(records: list[dict[str, Any]], tables: dict[str, Any]) -> list[Check]:
    keys = [r[R_KEY] for r in records]
    want = [g[0] for g in dims.GALLERIES] + [dims.ARRIVAL[0]] + [e[0] for e in dims.EXITS]
    kinds = [r[R_KIND] for r in records]
    want_kinds = [KIND_JOINT] * len(dims.GALLERIES) + [KIND_GRAND] + [KIND_EXIT] * len(dims.EXITS)
    return [(keys == want, "16 entrance records, keys %s" % ", ".join(keys)),
            (kinds == want_kinds, "their kinds: %d joints, %d grand, %d exits" % (
                kinds.count(KIND_JOINT), kinds.count(KIND_GRAND), kinds.count(KIND_EXIT))),
            (tables.get(ENTRANCES_KEY) == records, "the section's entrances table is this module's records")]


def _check_paths(ctx: Any, o: Out, spec_list: list[Spec]) -> list[Check]:
    out = []
    top = ctx.z(dims.SLAB_TOP + THRESHOLD_PROUD)
    wall = [n for n in o.notes if n.model.startswith(MODEL_INNER_WALL[:-4])]
    for s in spec_list:
        head, wide = ctx.z(s.door_head), ctx.studs(s.clear) * 2
        band0, band1 = (ctx.studs(r) for r in _path_band(s))
        clear = _gap(_in_band(ctx, s.theta, o.notes, band0, band1, top, head, wide), -wide, wide)
        lo, hi = ctx.studs(s.t_lo), ctx.studs(s.t_hi)
        inside = [n.index for n in o.notes if _blocks(ctx, s, n, lo, hi, top, head)]
        reach = ctx.studs(CUT_REACH)
        rw = ctx.studs(wall_radius())
        cut = _gap(_in_band(ctx, s.theta, wall, rw - reach, rw + reach, top, head, wide), -wide, wide)
        out.append((clear >= ctx.studs(s.clear) - CHECK_EPS and len(inside) == 0 and cut >= hi - lo - CHECK_EPS,
                    "%s: door clear %.2f studs (at least %.2f), path walkable (%d parts in it: %s), inner wall cut "
                    "%.2f (at least %.2f)" % (s.key, clear, ctx.studs(s.clear), len(inside), inside[:MAX_LISTED],
                                               cut, hi - lo)))
    return out


def _path_band(s: Spec) -> tuple[float, float]:
    """Where a door's clear width is measured along its axis (metres): its door assembly; for an exit inside a joint
    (no doors) the glazing line; for a joint the glazing line out to its ends, a bay past them."""
    if s.kind == KIND_JOINT:
        return INNER_APOTHEM * math.cos(math.radians(dims.JOINT_HALF_DEG + dims.BAY_DEG)), R_OUT
    if s.host != "":
        return R_IN, R_OUT
    return door_band(s)


def _blocks(ctx: Any, s: Spec, n: Note, lo: float, hi: float, z0: float, z1: float) -> bool:
    """The part stands in the opening's path (lo..hi across, glazing line in through the inner wall) below the head."""
    t0, t1, r0, r1, b0, b1 = _aabb(ctx, s.theta, n)
    r_in = ctx.studs(wall_radius() - CUT_REACH)
    r_out = ctx.studs(dims.GLAZING_R + dims.GLAZING_T / 2)
    return _overlaps(t0, t1, lo, hi) and _overlaps(r0, r1, r_in, r_out) and _overlaps(b0, b1, z0, z1)


def _check_wells(ctx: Any, o: Out, openings: dict[str, list[Polygon]]) -> list[Check]:
    """The inner wall clear of every well's head (the well grown by the floor's head reach and WELL_HEAD_GAP), and no
    other part below the house door head over a well (the lobby's ceiling panel hangs above the arrival's)."""
    heads = well_heads(ctx, openings)
    wells = [p for key in (OPEN_WELLS, OPEN_ARRIVAL) for p in openings[key]]
    low = [n for n in o.notes if n.z0 < ctx.z(DOOR_HEAD_HOUSE)]
    hits = [n.index for n in low
            for p in (heads if n.model.startswith(MODEL_INNER_WALL[:-4]) else wells)
            if len(c := geom.clip_convex(n.foot, p)) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(c) > CHECK_EPS]
    return [(len(hits) == 0, "the inner wall clear of the %d well heads, nothing else below the door head over a well "
             "(%d parts in one: %s)" % (len(heads), len(hits), hits[:MAX_LISTED]))]


def _check_lanes(ctx: Any, o: Out, s: Spec, openings: dict[str, list[Polygon]]) -> list[Check]:
    out = []
    top, head = ctx.z(dims.SLAB_TOP + THRESHOLD_PROUD), ctx.z(s.door_head)
    lobby0, lobby1 = ctx.studs(wall_radius() - CUT_REACH), ctx.studs(R_OUT)
    for poly in _grown(ctx, openings[OPEN_ARRIVAL]):
        w0, w1, r0, r1 = _extent(ctx, s.theta, poly)
        spans = [(t0, t1) for t0, t1, a0, a1, b0, b1 in (_aabb(ctx, s.theta, n) for n in o.notes)
                 if _overlaps(a0, a1, max(r0, lobby0), min(r1, lobby1)) and _overlaps(b0, b1, top, head)]
        left = w0 - max([t1 for t0, t1 in spans if t1 <= w0 + CHECK_EPS] + [-math.inf])
        right = min([t0 for t0, t1 in spans if t0 >= w1 - CHECK_EPS] + [math.inf]) - w1
        inside = [sp for sp in spans if _overlaps(sp[0], sp[1], w0, w1)]
        out.append((min(left, right) >= ROUTE_MIN_STUDS - CHECK_EPS and len(inside) == 0,
                    "the arrival stair's lanes from its head %.2f and %.2f studs (at least %g), nothing over it "
                    "(%d)" % (right, left, ROUTE_MIN_STUDS, len(inside))))
    return out


def _check_well_lanes(ctx: Any, o: Out, openings: dict[str, list[Polygon]]) -> list[Check]:
    """The inner wall opened round each concourse well: none of its parts below the house door head nearer the well's
    head (the well grown by the floor's head reach) than ROUTE_MIN_STUDS."""
    import seoul_stadium_floor as floor  # its head reach; loaded here, as the floor imports this module

    wall = [n for n in o.notes if n.model.startswith(MODEL_INNER_WALL[:-4]) and n.z0 < ctx.z(DOOR_HEAD_HOUSE)]
    out = []
    for poly in openings[OPEN_WELLS]:
        head = grow(poly, floor.head_reach(ctx))
        near = min(sc.polygon_distance(n.foot, head) for n in wall)
        out.append((near >= ROUTE_MIN_STUDS - CHECK_EPS, "the inner wall opened round the concourse well's head: "
                    "its nearest part %.2f studs off (at least %g)" % (near, ROUTE_MIN_STUDS)))
    return out


def _check_counts(ctx: Any, o: Out) -> list[Check]:
    counts: dict[str, int] = {}
    for n in o.notes:
        counts[n.model] = counts.get(n.model, 0) + 1
    big = [(k, c) for k, c in counts.items() if c >= MAX_PARTS]
    out: list[Check] = [(len(big) == 0, "every entrances model under %d parts (%d models, %d parts; over: %s)" % (
        MAX_PARTS, len(counts), len(o.notes), big))]
    mine = [o.w.part(n.index) for n in o.notes]
    corners = getattr(ctx, "corners", rows.corners)
    for label, fn in (("coplanar overlap", sc.coplanar), ("interpenetration", sc.solids)):
        found = fn(mine, corners)
        out.append((len(found["offenders"]) == 0, "no %s among the entrances' %d parts (%d pairs: %s)" % (
            label, found["checked"], len(found["offenders"]), found["offenders"][:MAX_LISTED])))
    dotted = [t for _, _, t in o.signs if rows.MIDDLE_DOT in t]
    out.append((len(dotted) == 0, "%d signs, no middle dot (%d with one)" % (len(o.signs), len(dotted))))
    return out


def part_counts(o: Out) -> dict[str, int]:
    counts = {k: 0 for k in o.models}
    for n in o.notes:
        counts[n.model] += 1
    return counts


def checks(ctx: Any, tables: dict[str, Any], openings: Optional[dict[str, list[Polygon]]] = None) -> list[Check]:
    if openings is None:
        import seoul_stadium  # the facade's openings, the ones it built with; loaded here to keep imports one-way

        openings = seoul_stadium.peer_openings(ctx, log=lambda _line: None)
    o, records, spec_list = _build(ctx, ctx.rows(), openings)
    arrival = [s for s in spec_list if s.key == dims.ARRIVAL[0]][0]
    return (_check_ids(ctx, o) + _check_records(records, tables) + _check_paths(ctx, o, spec_list)
            + _check_wells(ctx, o, openings) + _check_lanes(ctx, o, arrival, openings)
            + _check_well_lanes(ctx, o, openings) + _check_counts(ctx, o))
