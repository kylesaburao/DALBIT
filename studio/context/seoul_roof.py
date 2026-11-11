"""The stadium roof's section (brief 42, answers 119 to 131 and 137 to 139; b1's): the facade seoul_plan.py loads as
`seoul_roof` (plan key Roof, run last). It owns the roof's contract with its peers: the inputs it reads from the towers,
the rig and the drum, the shell it builds from them (seoul_roof_geom.Shell), the functions peers read, the section's
assembly through the roof's modules and its checks.

API (seoul_plan's section contract; plan studs, z above the street):
- section(ctx) -> dict: w = ctx.rows(); the inputs (inputs(ctx, log=print), printing seoul_stadium.joints_at's lines)
  and their spine curves (spine_curves_of); then each of MODULES in order, `build(w, shell, dims, curves)`; a module
  whose file is not yet written prints `PENDING`; then every part is locked (FLAG_STRUCTURAL).
  Returns w.tables() with LOWEST_KEY (the lowest built z) and MODULE_ROWS ({module: [first, last]}, the 1-based Parts
  rows each present module wrote, first > last when none; seoul_roof_checks names the rows by it) once any part is
  written, else {} (Roof left empty).
- checks(ctx, tables) -> [(bool, str)]: seoul_roof_fit's (the contract's fit against the drum, the terraces, the
  towers, the rings, the rig and the fixtures, and the part estimate), then each module's `checks(ctx, tables, shell,
  dims)`: check_jobs' results joined in order.
- check_jobs(ctx, tables) -> [() -> [(bool, str)]]: checks() as one job for the fit and one per module, which
  seoul_plan.run_sections runs in forked processes. Independent: each reads ctx, tables and inputs(ctx) (built by
  section() before the fork) and writes only memos that hand back what building would (seoul_memo.on_object,
  seoul_stadium_checks' solid memos).
- client(ctx, tables) -> {DRY_ZONE: dry_zone(ctx)}: SeoulShowPlan.Roof (studio/sky's rain reads it, answer 129).
- roof_springs(ctx) -> [{tower, role, point, dir, section}], three per tower (b3 builds the shoes there): tower a
  tower key (s4's, seoul_towers_values.TOWERS: Needle, Gust, SkyGate); role ROLE_SPINE, ROLE_EDGE_L or ROLE_EDGE_R
  (the mouth edge at the face's counter-clockwise or clockwise end, seen from the stage looking at the tower); point
  (x, y, z) where the member's shoe bears: the spine's on the tower's drum-side face at spring_z (s3's truss centre
  height's deck line, lowered by answer 7), on the truss's bearing, set back along the truss's line where the face is
  oblique or turns so its end plate's corners stay on or outside the face over the plate's height (seat_on_face,
  plate_gap), at every tower (SKY GATE's too, brief 43 answer 10, spine_spring); a spine's top is the point's
  z plus half its section's h; an edge's slot_w back along -dir from its beam's end face centre
  (seoul_roof_edges.end_frames: the end plate's outer face, its outer edge on the roof's edge line at the tower edge's
  end, z the deck line less half EDGE_H), so the end face is point + slot_w dir; dir the unit plan direction away from
  the tower along the member; section (w, h) of the member's end. The return's tower's edge_r spring (SKY GATE's) is
  the return's root, landing on the portal column it arrives at (answer 142, return_spring): its end cut parallel to
  the column's arrival face, the seat's SHOE_DEPTH off it (seoul_roof_geom.return_cut), dir that face's outward
  normal, the point the end plate's centre on the cut (SHOE_DEPTH out, so the shoe's back sits on the column), the
  section the cut's width by EDGE_H. The order is stable (per tower in the shell's order, then spine, edge_l,
  edge_r): b3's shoe ids follow it.
- roof_return(ctx) -> {tower, points, section}: the level return (brief 59 item 4) closing the roof from the arrival
  mouth's end E round to its tower's edge at J (seoul_roof_geom's return_edge): tower the key of the tower it lands on
  (SKY GATE), points [E, J] as (x, y, z) with z the deck line S (its top, that tower's deck_z), section (dims.EDGE_W,
  dims.EDGE_H), the mouth edge's. seoul_towers_roof_seat hangs SKY GATE's bronze beams and knee brace from it.
- roof_edge(ctx, tower) -> [(x, y, z)]: where the roof's oak edge stops at that tower, CCW about the stage between
  its face's two end rays (from J at the return's tower: the stretch before J is open sky): on each ray, slot_w off
  the nearest of the tower's outlines through the roof's band there (from the deck line less the spine's depth to the
  skin's top; the outlines sampled either side of each recess step, each recess pocket bridged straight across,
  bridged, answer 11) and dims.BEAM_GAP off each exposed rig member standing in that band (member_keep_off), z the deck
  line S: the centre of the slot's lit band (seoul_towers_fill_cuts.SLOT_H tall about it), whose top a recess soffit
  over a seat clears (seoul_roof_fit).
- roof_envelopes(ctx) -> [{Id, Role, C, S, Yaw}] (seoul_production.rig_envelopes' shape, built once per ctx while its
  tables stay the same, seoul_memo.on_ctx): boxes holding the roof's
  members and shell from their underside to the skin's top: ENV_SPINE runs along spine_curves from each spring
  (short near it, following the spine's rise), ENV_MOUTH and ENV_TOWER_EDGE runs of at most dims.ENVELOPE_SEG, and
  ENV_SHELL square tiles of dims.SHELL_TILE, finer near the towers and the shoes; no box reaches into a shoe (b3's
  shoes, else the fit's stand-ins) by more than Kit.Detail.JOINT_TOL (seoul_roof_envelopes).
- spine_curves(ctx, n=SPINE_SAMPLES) -> [{tower, spring, points, section}]: per tower its spine's centre curve (n + 1
  points from the roof's edge to the stage's centre, on S less half the spine's depth: it rises with the shell, answer
  139), its spring on the face and its section (w, h); s3 hangs the rings from these.
- dry_zone(ctx) -> {DZ_POLYGONS: [[{x, y}, ...], ...], DZ_ZMIN, DZ_ZMAX, DZ_ZTOP}: the roof's plan footprint inside the
  mouths and the return (the open strip beyond the return takes rain) as convex CCW pieces sharing edges (plan studs,
  Fixtures' frame), the dry space from the street (DZ_ZMIN) up to the roof's lowest underside (DZ_ZMAX); studio/sky's
  rain reads it (b1-dryroof). DZ_ZTOP is the shell's highest height over the outline, which nothing of the roof's
  underside stands above: the lasers' BeamLimit stops there.
- shell(ctx, log=None) -> seoul_roof_geom.Shell; inputs(ctx, log=None) -> Inputs: the towers, trusses and shell the
  checks read, built once per ctx (INPUTS_MEMO on the ctx); roof_band(ctx, trusses) -> (z0, z1): the heights the
  towers' outlines are read through.
- The heights (brief 43 answer 7, "halve it all along"): heights(ctx) -> (centre, mouth crown), the shell's S there;
  lowered(top, design_s) maps a design edge height so the edge's underside (S less dims.EDGE_H) rises over the drum's
  top (drum_top(ctx), seoul_stadium_dims.DRUM_TOP) by dims.EDGE_RISE_SHARE of its design rise; the crown is
  dims.DESIGN_CROWN_Z lowered, the centre dims.DESIGN_CENTRE_Z less the crown's drop, and each spine spring's deck line
  (s3's truss centre plus half the spine's depth) lowered (spring_z). The shell's params carry the centre and crown,
  and the arrival: the entry axis (ARRIVAL_DEG, a plan bearing) and the gap the tower edge keeps off an exposed member
  (dims.BEAM_GAP): the return lands on the member face that faces the arrival mouth's end (seoul_roof_geom.landing),
  its end cut shoe_depth() (the seat's SHOE_DEPTH) off that member's arrival face, its shoe seated wholly on that face
  (dims.EDGE_W and shoe_margin(), the seat's SHOE_MARGIN), each seat carrying its tower's exposed members standing in
  the roof's band (band_members).

Peers (each read through its owner):
  the towers' joints (seoul_stadium.joints_at, its lines through `log`); a kit tower (seoul_towers_kit.is_kit) as its
  stone from the kit's face query, face_section(spec, z, cuts=False), and its seat line that stone pushed out by the
  seat's STONE_SHOE_DEPTH plus COPLANAR_SET (seoul_roof_kit_faces), its exposed members the seat's kit_members (no
  facets: nothing steps); an iteration 2 tower's outline at a height (s4's
  seoul_towers_roof_seat.face_band(ctx, key, z0, z1)'s FB_OUTLINE_AT, the facade stepped in where it recesses behind an
  exposed rig member (answers 117, 118, 137), with FB_EDGES_AT and the exposed members' FB_MEMBER_FACES, one call per
  tower over roof_band's heights (face_band reads s3's rig_envelopes itself)), the slot and the shoe depth (its
  SLOT_W, SHOE_DEPTH) and b3's shoes (seoul_towers_roof_seat.shoes(ctx), checks only); the seat module missing
  raises ImportError; the trusses' lines, height and section and SKY GATE's beam 002 from the archive through ctx
  (trusses, seat_beam), never
  through s3's rig functions or tables, as s3's rig reads roof_springs and spine_curves (seoul_production_spines);
  s3's rig_envelopes and Production tables only in checks; the fins' radius (seoul_stadium_dims.FIN_R1); the entry axis
  (seoul_stadium_dims.ARRIVAL's bearing).
"""
from __future__ import annotations

import functools
import importlib
import importlib.util
import math
import os
import sys
from typing import Any, Callable, NamedTuple, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_envelopes as envs  # noqa: E402
import seoul_roof_fin_holes as fin_holes  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_kit_faces as kit_faces  # noqa: E402
import seoul_roof_pieces as roof_pieces  # noqa: E402
import seoul_roof_ribs_layout as ribs_layout  # noqa: E402
import seoul_roof_skin as skin  # noqa: E402
import seoul_roof_slot as roof_slot  # noqa: E402
import seoul_face_cuts as face_cuts  # noqa: E402
import seoul_memo  # noqa: E402
import seoul_stadium as stadium  # noqa: E402
import seoul_stadium_dims as sdims  # noqa: E402

Log = Callable[[str], None]

# --- the roof's modules, in build order (each build(w, shell, dims, curves=None) and checks(ctx, tables, shell, dims))
MODULES = ("seoul_roof_spines", "seoul_roof_ribs", "seoul_roof_deck", "seoul_roof_skin", "seoul_roof_curb",
           "seoul_roof_edges", "seoul_roof_checks")
FIT_MODULE = "seoul_roof_fit"
LOWEST_KEY = "Lowest"
MODULE_ROWS = "ModuleRows"    # the section's {module: [first, last]} Parts rows
BOUNDS_Z0 = 2                 # seoul_rows bounds() -> (x0, y0, z0, x1, y1, z1)
# The components the plan core's part compaction never removes or joins (seoul_plan_compact reads COMPACT_KEEP; brief 43
# answers 2 and 3): the ribs' node fasteners, the ribs, their fill and caps, the shingles and the raised tiles.
COMPACT_KEEP = (ribs_layout.C_BOLT, ribs_layout.C_NODE_TENON, ribs_layout.C_PLATE, ribs_layout.C_RIB,
                ribs_layout.C_FILL, ribs_layout.C_CAP, skin.K_SHINGLE, skin.K_END, skin.K_RAISED)

# --- the published names ---------------------------------------------------------------------------------------------
ROLE_SPINE, ROLE_EDGE_L, ROLE_EDGE_R = "spine", "edge_l", "edge_r"
SIDE_ROLE = {geom.SPINE: ROLE_SPINE, geom.LEFT: ROLE_EDGE_L, geom.RIGHT: ROLE_EDGE_R}
ARRIVAL_DEG = sdims.ARRIVAL[1]   # the entry axis (archive degrees): the roof's arrival mouth is mirrored about it
K_TOWER, K_ROLE, K_POINT, K_DIR, K_SECTION, K_SPRING, K_POINTS = (
    "tower", "role", "point", "dir", "section", "spring", "points")
ENV_SPINE, ENV_MOUTH, ENV_TOWER_EDGE, ENV_SHELL = envs.ENV_SPINE, envs.ENV_MOUTH, envs.ENV_TOWER_EDGE, envs.ENV_SHELL
E_ID, E_ROLE, E_C, E_S, E_YAW = envs.E_ID, envs.E_ROLE, envs.E_C, envs.E_S, envs.E_YAW  # rig_envelopes' fields
# the dry zone's keys: the same strings as SeoulNames.Roof's
DRY_ZONE, DZ_POLYGONS, DZ_ZMIN, DZ_ZMAX, DZ_ZTOP, DZ_X, DZ_Y = "DryZone", "Polygons", "ZMin", "ZMax", "ZTop", "x", "y"
SPINE_SAMPLES = 32
SPINE_OVER_S = 0.005          # a spine's top stands at most this over S (half the penetration tolerance)
SPINE_UNDER_PASSES = 3        # passes of _under_s (a lowered point lowers its neighbours' chords a little)
SPINE_UNDER_AT = (0.0, 0.25, 0.5, 0.75, 1.0)   # shares along a chord _under_s measures at
FACE_RAY_STEP = 0.5       # degrees between the rays a tower's band face is sampled on, beside its vertices
INPUTS_MEMO = "_seoul_roof_inputs"   # the ctx attribute holding its Inputs (one plan run per ctx)
ENVELOPES_MEMO = "roof_envelopes"   # seoul_memo.on_ctx's name for roof_envelopes' boxes

# --- the peers' names ------------------------------------------------------------------------------------------------
PRODUCTION, RIG_ENVELOPES = "seoul_production", "rig_envelopes"
RIG_MODULE = "seoul_production_rig"        # s3's rig values (its flange plates); never its functions
TOWER_VALUES = "seoul_towers_values"       # s4's TOWERS rows: (key, letter, nameKo, nameEn, ...)
TOWER_KEY_COL, TOWER_NAME_COL = 0, 3
ROOF_SEAT, SEAT_SLOT = "seoul_towers_roof_seat", "SLOT_W"
SEAT_SHOE_DEPTH = "SHOE_DEPTH"   # answer 142: a spring landing on a member stands this far out from its face
SEAT_SHOE_MARGIN = "SHOE_MARGIN"   # answer 127's shoe: its lip round the member's section, each side
# face_band(ctx, key, z0, z1)'s fields, each read by its name in the seat module (seat.FB_OUTLINE_AT, ...)
SEAT_BAND, SEAT_OUTLINE_KEY = "face_band", "FB_OUTLINE_AT"
SEAT_EDGES_KEY, SEAT_MEMBERS_KEY = "FB_EDGES_AT", "FB_MEMBER_FACES"
SEAT_MEMBER_FIELDS = ("MF_A", "MF_B", "MF_OUT", "MF_Z0", "MF_Z1")   # a member face's fields, in Member's order
SEAT_KIT_MEMBERS = "kit_members"   # the seat's kit tower members (FB_MEMBER_FACES' records), not housed in stone
SEAT_STONE_SHOE_DEPTH = "STONE_SHOE_DEPTH"   # the seat's shoe depth on a kit tower's stone (b2's ruling: 0)
EDGES_MODULE = "seoul_roof_edges"         # the edge beams' end frames (loaded lazily: its checks read this facade)

class Member(NamedTuple):
    """An exposed rig member standing at a tower's facade (face_band's FB_MEMBER_FACES): its face toward the stage
    (plan ends a, b and outward unit normal out) and its heights."""
    a: geom.Point2
    b: geom.Point2
    out: geom.Point2
    z0: float
    z1: float


class Tower(NamedTuple):
    """A tower as the roof reads it: s4's key and English name, its joint's bearing (archive degrees), its joint
    record, its outline at a height (plan points, CCW), the outline's facets at a height (face_band's FB_EDGES_AT: they
    change where the facade steps in at a recess; None when the outline doesn't step), its exposed rig members and,
    for a kit tower, its whole stone at a height (the outline is then the seat line on its stone without its fins,
    which the spine's spring, the mouths and the tower edge read; None for an iteration 2 tower, whose outline is its
    facade) and its fins."""
    key: str
    name: str
    bearing: float
    joint: dict[str, Any]
    outline_at: Callable[[float], list[geom.Point2]]
    edges_at: Optional[Callable[[float], list]] = None
    members: tuple[Member, ...] = ()
    stone_at: Optional[Callable[[float], list[geom.Point2]]] = None
    fins: Optional[fin_holes.KitFins] = None     # a kit tower's fins: the roof's holes round them


OutlineAt = Callable[[float], list[geom.Point2]]
OutlineSource = tuple[OutlineAt, Optional[Callable[[float], list]], tuple[Member, ...]]


class Truss(NamedTuple):
    """A radial truss as the archive draws it (its chords): its line's plan bearing about the stage (radians), its
    centre height, and its width and depth over the chords."""
    angle: float
    z: float
    w: float
    h: float


class Beam(NamedTuple):
    """A collecting beam from the archive: its plan centre, size (along, across, up) and plan yaw (degrees)."""
    c: geom.Point3
    s: geom.Point3
    yaw: float


class Inputs(NamedTuple):
    towers: list[Tower]          # in the shell's seat order (by spine bearing, CCW)
    trusses: list[Truss]         # one per tower in the same order
    seat_beam: Beam              # SKY GATE's exposed beam 002, proud over its spine's seat (answer 12)
    shell: geom.Shell
    spine_section: list[tuple[float, float]]
    slot_w: float
    spine_springs: list[geom.Point2]      # each spine's spring (spine_spring), on its tower's face


# --------------------------------------------------------------------------------------------- the peers
def _module(name: str) -> Optional[Any]:
    if importlib.util.find_spec(name) is None:
        return None
    return importlib.import_module(name)


def _tower_keys() -> dict[str, str]:
    """s4's English tower names -> their keys."""
    values = _module(TOWER_VALUES)
    if values is None:
        raise ImportError("seoul_roof: %s is missing; the towers' keys come from its TOWERS" % TOWER_VALUES)
    return {row[TOWER_NAME_COL]: row[TOWER_KEY_COL] for row in values.TOWERS}


def _face_band(seat: Any, ctx: Any, key: str, band: tuple[float, float]) -> OutlineSource:
    """The tower's outline at a height (for any z in band), its facets and its exposed members standing in band: s4's
    face_band, one call over band."""
    fb = getattr(seat, SEAT_BAND)(ctx, key, band[0], band[1])
    fields = [getattr(seat, f) for f in SEAT_MEMBER_FIELDS]
    members = tuple(Member(*(m[f] for f in fields)) for m in fb[getattr(seat, SEAT_MEMBERS_KEY)])
    return fb[getattr(seat, SEAT_OUTLINE_KEY)], fb[getattr(seat, SEAT_EDGES_KEY)], members


def _seat() -> Any:
    """s4's roof seat (face_band, its fields and SLOT_W)."""
    seat = _module(ROOF_SEAT)
    if seat is None:
        raise ImportError("seoul_roof: %s is missing; the towers' outlines and the slot come from it" % ROOF_SEAT)
    return seat


def _kit_source(seat: Any, ctx: Any, key: str, band: tuple[float, float]
                ) -> tuple[OutlineSource, OutlineAt, fin_holes.KitFins]:
    """A kit tower's seat line on its stone without its fins (seoul_roof_kit_faces.edge_stone_at: the tower edge, the
    mouths' ends and edge_radius read the shaft and collar; NEEDLE's drum-side fin goes through the roof as a hole), no
    facets (nothing steps), its exposed members standing in band (the roof seat's kit_members: none its whole stone
    houses), its whole stone and its fins (the roof's holes, seoul_roof_fin_holes; a spine's curve ends where it
    meets one, spine_curves_of)."""
    import seoul_towerkit_face as kitface   # lazily: the face query loads the tower modules, which read this facade

    spec, root = kitface.tower_spec(ctx, key), (ctx.root.x, ctx.root.y)
    stone = kit_faces.stone_at(spec, root)
    found = getattr(seat, SEAT_KIT_MEMBERS)(ctx, key, band[0], band[1], stone)
    fields = [getattr(seat, f) for f in SEAT_MEMBER_FIELDS]
    members = tuple(Member(*(m[f] for f in fields)) for m in found[getattr(seat, SEAT_MEMBERS_KEY)])
    by = kit_faces.standoff(float(getattr(seat, SEAT_STONE_SHOE_DEPTH)))
    edge = kit_faces.seat_at(kit_faces.edge_stone_at(spec, root), by)
    return (edge, None, members), stone, fin_holes.KitFins(spec)


def _is_kit(key: str) -> bool:
    import seoul_towers_kit as kit   # lazily: it loads the tower modules

    return kit.is_kit(key)


def towers(ctx: Any, band: tuple[float, float], log: Optional[Log] = None) -> list[Tower]:
    """The towers, each outline_at good for any z in band (roof_band): a kit tower's from the kit's face query
    (_kit_source), an iteration 2 tower's from the roof seat's face_band."""
    keys = _tower_keys()
    out = []
    for j in stadium.joints_at(ctx, log):
        key = keys[j.name]
        if _is_kit(key):
            (outline_at, edges_at, members), stone, fins = _kit_source(_seat(), ctx, key, band)
        else:
            (outline_at, edges_at, members), stone, fins = _face_band(_seat(), ctx, key, band), None, None
        out.append(Tower(key, j.name, j.deg, j.record, outline_at, edges_at, members, stone, fins))
    return out


def stone_at(tower: Tower) -> Callable[[float], list[geom.Point2]]:
    """The tower's stone at a height: a kit tower's (seoul_roof_kit_faces.stone_at), else its outline."""
    return tower.outline_at if tower.stone_at is None else tower.stone_at


def slot_w() -> float:
    """The lit glass slot's width: the roof seat's SLOT_W."""
    return float(getattr(_seat(), SEAT_SLOT))


def shoe_depth() -> float:
    """How far a spring landing on a member stands out from its face (answer 142): the roof seat's SHOE_DEPTH."""
    return float(getattr(_seat(), SEAT_SHOE_DEPTH))


def shoe_margin() -> float:
    """A shoe's lip round the member's section it receives, each side (answer 127): the roof seat's SHOE_MARGIN."""
    return float(getattr(_seat(), SEAT_SHOE_MARGIN))


def rig_envelopes(ctx: Any) -> list[dict[str, Any]]:
    """s3's rig boxes, for the checks only: the published functions never call it, as s3's rig reads them."""
    prod = _module(PRODUCTION)
    if prod is None or not hasattr(prod, RIG_ENVELOPES):
        raise ImportError("seoul_roof: %s.%s is missing; the checks read its boxes" % (PRODUCTION, RIG_ENVELOPES))
    return getattr(prod, RIG_ENVELOPES)(ctx)


def _plan_angle(ctx: Any, archive_deg: float) -> float:
    return math.radians(ctx.yaw(archive_deg))


def _bearing(ctx: Any, p: Sequence[float]) -> float:
    return math.atan2(p[1] - ctx.root.y, p[0] - ctx.root.x)


def trusses(ctx: Any) -> list[Truss]:
    """The radial trusses from the archive's chords (dims.ARCHIVE_CHORD), grouped by their lines' bearings: each line
    from the stage's centre through its chords, its centre height and its width and depth over them."""
    groups: dict[int, list[tuple[Any, ...]]] = {}
    for obj in ctx.role(dims.ARCHIVE_CHORD):
        a, b, w, h = ctx.beam(obj)
        key = round(math.degrees(_bearing(ctx, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)))) % 360
        groups.setdefault(key, []).append((a, b, w, h))
    out = []
    for chords in groups.values():
        z0 = min(min(a[2], b[2]) - h / 2 for a, b, _, h in chords)
        z1 = max(max(a[2], b[2]) + h / 2 for a, b, _, h in chords)
        far = max((p for a, b, _, _ in chords for p in (a, b)), key=lambda p: math.hypot(p[0] - ctx.root.x,
                                                                                         p[1] - ctx.root.y))
        out.append(Truss(_bearing(ctx, far), (z0 + z1) / 2, max(c[2] for c in chords), z1 - z0))
    return out


def seat_beam(ctx: Any) -> Beam:
    """The archive's beam standing over SKY GATE's spine seat (dims.SEAT_BEAM), as a box grown by s3's flange plates
    (seoul_production_rig.FLANGE_OUT each side, FLANGE_T in height), the box rig_envelopes gives it."""
    rig = _module(RIG_MODULE)
    if rig is None:
        raise ImportError("seoul_roof: %s is missing; its flange plates size SKY GATE's beam" % RIG_MODULE)
    a, b, w, h = ctx.beam(ctx.objects[dims.SEAT_BEAM])
    c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
    size = (math.dist(a[:2], b[:2]), w + 2 * rig.FLANGE_OUT, h + rig.FLANGE_T)
    return Beam(c, size, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))


def _truss_for(ctx: Any, all_trusses: list[Truss], tower: Tower) -> Truss:
    want = _plan_angle(ctx, tower.bearing)
    return min(all_trusses, key=lambda t: abs(math.remainder(t.angle - want, geom.TURN)))


def _face_rays(ctx: Any, tower: Tower) -> tuple[float, float]:
    half = math.radians(tower.joint[stadium.J_OPENING][stadium.O_HALF])
    a = _plan_angle(ctx, tower.bearing)
    return a - half, a + half


def face_at(ctx: Any, tower: Tower, z: float) -> list[geom.Point2]:
    """The tower's drum-side face at height z between its joint's two end rays, CCW about the stage."""
    a0, a1 = _face_rays(ctx, tower)
    return geom.near_chain((ctx.root.x, ctx.root.y), tower.outline_at(z), a0, a1)


def _steps(tower: Tower, lo: float, hi: float) -> list[float]:
    """Both sides (dims.FIT_TOL apart) of where the outline's facets change between heights lo and hi (bisection;
    none when they are the same at both)."""
    if tower.edges_at is None or tower.edges_at(lo) == tower.edges_at(hi):
        return []
    below = tower.edges_at(lo)
    while hi - lo > dims.FIT_TOL:
        mid = (lo + hi) / 2
        if tower.edges_at(mid) == below:
            lo = mid
        else:
            hi = mid
    return [lo, hi]


def _band_heights(tower: Tower, z0: float, z1: float) -> list[float]:
    """dims.TOWER_SAMPLES heights from z0 to z1 (the roof's band at its edge) and either side of each step between
    them (where the facade steps in at a recess, _steps), in order."""
    zs = [z0 + (z1 - z0) * j / (dims.TOWER_SAMPLES - 1) for j in range(dims.TOWER_SAMPLES)]
    zs += [z for lo, hi in zip(zs, zs[1:]) for z in _steps(tower, lo, hi)]
    return sorted(zs)


def band_outlines(tower: Tower, z0: float, z1: float) -> list[list[geom.Point2]]:
    """The tower's outlines at _band_heights from z0 to z1."""
    return [tower.outline_at(z) for z in _band_heights(tower, z0, z1)]


def _on_loft(edge: Sequence[Any]) -> bool:
    """Whether a face_band edges_at edge (facet, depth or None for a step across it) lies on the loft's own facet."""
    return edge[1] is not None and edge[1] <= 0.0


def bridged(tower: Tower, z: float) -> list[geom.Point2]:
    """The tower's outline at z with each recess pocket bridged (brief 43 answer 11): only the vertices of the edges
    on the loft's own facets (face_band's edges_at, depth 0) kept, so a pocket closes on the straight line between
    its mouth's two corners and the exposed member stands behind it. The outline as it is when nothing steps (no
    edges_at, or fewer than three such vertices)."""
    pts = tower.outline_at(z)
    if tower.edges_at is None:
        return pts
    edges = tower.edges_at(z)
    keep = [p for i, p in enumerate(pts) if _on_loft(edges[i]) or _on_loft(edges[i - 1])]
    return keep if len(keep) >= 3 else pts


def bridged_outlines(tower: Tower, z0: float, z1: float) -> list[list[geom.Point2]]:
    """The tower's bridged outlines at _band_heights from z0 to z1: what the roof's edge keeps the slot off."""
    return [bridged(tower, z) for z in _band_heights(tower, z0, z1)]


def member_keep_off(tower: Tower, outlines: Sequence[Sequence[geom.Point2]], z0: float,
                    z1: float) -> list[tuple[list[geom.Point2], float]]:
    """[(polygon, dims.BEAM_GAP)] for seoul_roof_slot.slot_edge: per exposed member standing in z0..z1, its face toward
    the stage swept back (against its outward normal) past the outlines' farthest vertex, so the tower edge stays
    BEAM_GAP in front of the member and off its sides."""
    out = []
    for m in band_members(tower, z0, z1):
        back = max(0.0, max((m.a[0] - v[0]) * m.out[0] + (m.a[1] - v[1]) * m.out[1] for poly in outlines for v in poly))
        a2 = (m.a[0] - m.out[0] * back, m.a[1] - m.out[1] * back)
        b2 = (m.b[0] - m.out[0] * back, m.b[1] - m.out[1] * back)
        poly = [m.a, m.b, b2, a2]
        if geom.polygon_area(poly) < 0:
            poly.reverse()
        out.append((poly, dims.BEAM_GAP))
    return out


def band_members(tower: Tower, z0: float, z1: float) -> list[Member]:
    """The tower's exposed rig members standing in z0..z1."""
    return [m for m in tower.members if m.z0 < z1 and m.z1 > z0]


def tower_edge(ctx: Any, tower: Tower, z0: float, z1: float, slot: float) -> list[geom.Point2]:
    """The roof's edge along the tower: slot off its bridged outlines anywhere from z0 to z1 (bridged_outlines: the
    edge runs straight past each recess pocket, answer 11) and dims.BEAM_GAP off each exposed member standing there
    (member_keep_off), between its face's end rays, on rays FACE_RAY_STEP apart and
    through the faces' and members' vertices, with rays added until no chord comes closer than the slot (the gap at a
    member) less dims.FIT_TOL (seoul_roof_slot.slot_edge), then unfolded for the TOWER_EDGE_W members along it."""
    a0, a1 = _face_rays(ctx, tower)
    outlines = bridged_outlines(tower, z0, z1)
    edge = roof_slot.slot_edge((ctx.root.x, ctx.root.y), outlines, a0, a1, slot, math.radians(FACE_RAY_STEP),
                          dims.FIT_TOL, member_keep_off(tower, outlines, z0, z1))
    return unfolded(edge, dims.TOWER_EDGE_W)


def _band_fold(chain: Sequence[geom.Point2], w: float) -> Optional[int]:
    """The first chord whose mitred quad w in from the chain (the stage on its left, as the members along it are
    built) is not convex, or None."""
    n = len(chain) - 1
    normals = []
    for j in range(n):
        d = geom.unit2((chain[j + 1][0] - chain[j][0], chain[j + 1][1] - chain[j][1]))
        normals.append((-d[1], d[0]))
    inner = []
    for j in range(n + 1):
        if j == 0 or j == n:
            m = normals[0] if j == 0 else normals[n - 1]
        else:
            a, b = normals[j - 1], normals[j]
            k = 1.0 + a[0] * b[0] + a[1] * b[1]
            m = ((a[0] + b[0]) / k, (a[1] + b[1]) / k)
        inner.append((chain[j][0] + m[0] * w, chain[j][1] + m[1] * w))
    for j in range(n):
        if not roof_pieces.convex_ccw([chain[j], chain[j + 1], inner[j + 1], inner[j]]):
            return j
    return None


def _turn_and_bulge(chain: Sequence[geom.Point2], j: int) -> tuple[float, float]:
    """Interior vertex j's turn (the cross product of its chords, positive turning toward the stage) and how far it
    stands off the chord between its neighbours."""
    a, v, b = chain[j - 1], chain[j], chain[j + 1]
    turn = (v[0] - a[0]) * (b[1] - v[1]) - (v[1] - a[1]) * (b[0] - v[0])
    span = math.dist(a, b)
    bulge = abs((b[0] - a[0]) * (v[1] - a[1]) - (b[1] - a[1]) * (v[0] - a[0])) / span if span > geom.EPS else 0.0
    return turn, bulge


def unfolded(chain: Sequence[geom.Point2], w: float) -> list[geom.Point2]:
    """The chain with interior vertices left out until every member band w in from it is convex chord by chord: a
    vertex within dims.FIT_TOL of its predecessor, else, at a folding chord, its end vertex that turns toward the stage
    standing least off its neighbours' chord. Such a vertex bulges toward the tower, so its neighbours' chord lies on
    the stage side of it: the edge only moves away from the tower (the slot never narrows); the ends stay."""
    pts = [chain[0]]
    for p in chain[1:-1]:
        if math.dist(pts[-1], p) > dims.FIT_TOL:
            pts.append(p)
    if len(pts) > 1 and math.dist(pts[-1], chain[-1]) <= dims.FIT_TOL:
        pts.pop()
    pts.append(chain[-1])
    while len(pts) > 2:
        j = _band_fold(pts, w)
        if j is None:
            break
        cands = [(bulge, k) for k in (j, j + 1) if 0 < k < len(pts) - 1
                 for turn, bulge in [_turn_and_bulge(pts, k)] if turn > 0]
        if len(cands) == 0:
            raise ValueError("seoul_roof: the tower edge folds at %s with no vertex turning toward the stage"
                             % (pts[j],))
        pts.pop(min(cands)[1])
    return pts


# --------------------------------------------------------------------------------------------- the shell
def drum_top(ctx: Any) -> float:
    """The drum's fin crown (seoul_stadium_dims.DRUM_TOP), the height answer 7 halves the edge's rise over."""
    return ctx.z(sdims.DRUM_TOP)


def lowered(top: float, design_s: float) -> float:
    """S at a point of the edge from its design S (answer 7): the edge's underside (S less dims.EDGE_H) rises over the
    drum's top by dims.EDGE_RISE_SHARE of its design rise."""
    return top + dims.EDGE_H + dims.EDGE_RISE_SHARE * (design_s - dims.EDGE_H - top)


def heights(ctx: Any) -> tuple[float, float]:
    """(centre, mouth crown): S at the stage's centre and at each mouth's crown. The crown is the design crown lowered
    (lowered); the centre drops by the crown's amount."""
    crown = lowered(drum_top(ctx), dims.DESIGN_CROWN_Z)
    return dims.DESIGN_CENTRE_Z - (dims.DESIGN_CROWN_Z - crown), crown


def spring_z(ctx: Any, truss: Truss, section: tuple[float, float]) -> float:
    """A spine spring's centre height: its design deck line (the truss's centre plus half the spine's depth) lowered,
    less half the depth."""
    h = section[1]
    return lowered(drum_top(ctx), truss.z + h / 2) - h / 2


def _params(ctx: Any) -> geom.Params:
    centre, crown = heights(ctx)
    return geom.Params(
        centre_z=centre, mouth_crown_z=crown,
        mouth_r=ctx.studs(sdims.FIN_R1) + dims.MOUTH_SWELL, crown_power=dims.CROWN_POWER,
        arch_power=dims.MOUTH_ARCH_POWER, arch_ease=dims.MOUTH_ARCH_EASE, smooth_max=math.radians(dims.SMOOTH_MAX_DEG),
        smooth_grid=dims.SMOOTH_GRID, normal_step=dims.NORMAL_STEP, focus_back=dims.FAN_FOCUS_BACK,
        rib_pitch=dims.RIB_PITCH, fan_ref=dims.FAN_REF_DIST, fan_max=dims.FAN_MAX_RIBS,
        outline_band=dims.OUTLINE_BAND, outline_slope=dims.OUTLINE_SLOPE,
        arrival_axis=geom.wrap(_plan_angle(ctx, ARRIVAL_DEG)),
        landing_gap=dims.BEAM_GAP, landing_depth=shoe_depth(), landing_width=dims.EDGE_W,
        landing_margin=shoe_margin())


def plate_gap(outlines: Sequence[Sequence[geom.Point2]], point: geom.Point2, u: geom.Point2, w: float) -> float:
    """The least signed distance (negative inside) from a spring end's plate to the tower's outlines: its outer face,
    w wide square to the spine's plan direction u through the point, sampled at dims.TOWER_SAMPLES points across on
    each outline (band_outlines over the plate's height)."""
    left = (-u[1], u[0])
    n = dims.TOWER_SAMPLES - 1
    across = [w * (j / n - 0.5) for j in range(n + 1)]
    return min(geom.polygon_distance(poly, (point[0] + left[0] * a, point[1] + left[1] * a))
               for poly in outlines for a in across)


def seat_on_face(tower: Tower, point: geom.Point2, u: geom.Point2, section: tuple[float, float],
                 z: float) -> geom.Point2:
    """The spring moved from its face point along the spine's direction u toward the stage until its end plate's outer
    face (plate_gap over the plate's height, z less to plus half h) lies on or outside the tower's outlines: unmoved
    when the plate already does within dims.FIT_TOL, else set back to within dims.FIT_TOL of touching."""
    w, h = section
    outlines = band_outlines(tower, z - h / 2, z + h / 2)

    def at(d: float) -> geom.Point2:
        return (point[0] + u[0] * d, point[1] + u[1] * d)

    if plate_gap(outlines, point, u, w) >= -dims.FIT_TOL:
        return point
    lo, hi = 0.0, w   # a plate set back by its own width clears any face it can seat on
    if plate_gap(outlines, at(hi), u, w) < 0.0:
        raise ValueError("seoul_roof: %s's spine end plate stays inside its outline set back %g" % (tower.key, hi))
    while hi - lo > dims.FIT_TOL:
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if plate_gap(outlines, at(mid), u, w) >= 0.0 else (mid, hi)
    return at(hi)


def spine_spring(ctx: Any, tower: Tower, truss: Truss, section: tuple[float, float]) -> tuple[geom.Point2, float]:
    """A spine's spring (plan point, centre z): on the tower's face on the truss's line at spring_z, set back along the
    line toward the stage until its end plate's corners stay on or outside the face over the plate's height
    (seat_on_face); a kit tower's on its seat line without its fins (its curve then ends where it meets a fin,
    spine_curves_of). Every tower's spine lands so, SKY GATE's too (brief 43 answer 10)."""
    root = (ctx.root.x, ctx.root.y)
    z = spring_z(ctx, truss, section)
    face = geom.ray_point(root, face_at(ctx, tower, z), truss.angle)
    u = (-math.cos(truss.angle), -math.sin(truss.angle))
    return seat_on_face(tower, face, u, section, z), z


def spine_section(truss: Truss) -> tuple[float, float]:
    """A spine's (w, h): the truss's chords' width and depth, clad in oak each side."""
    return truss.w + 2 * dims.SPINE_CLAD, truss.h + 2 * dims.SPINE_CLAD


def roof_band(ctx: Any, all_trusses: Sequence[Truss]) -> tuple[float, float]:
    """The heights the roof reads the towers' outlines through: from the lowest spring height (spring_z) less the
    deepest member under S, to S's top (heights' centre, S's crown) plus the skin."""
    sections = [spine_section(t) for t in all_trusses]
    low = min(spring_z(ctx, t, w_h) for t, w_h in zip(all_trusses, sections))
    return low - _deepest(sections), heights(ctx)[0] + dims.skin_up()


def inputs(ctx: Any, log: Optional[Log] = None) -> Inputs:
    """The roof's inputs from the archive and the towers alone: never s3's rig functions or tables, which read the
    roof's springs and spines. Built once per ctx (held on it as INPUTS_MEMO, with the lines the build
    logged, which every call's log receives), as a placement (seoul_face_cuts.placing): the towers' specs it reads
    carry none of the face cuts placed from it."""
    memo = getattr(ctx, INPUTS_MEMO, None)
    if memo is None:
        lines: list[str] = []
        with face_cuts.placing(ctx):   # the towers' specs read here carry no exported cuts (seoul_face_cuts)
            memo = (_build_inputs(ctx, lines.append), lines)
        setattr(ctx, INPUTS_MEMO, memo)
    if log is not None:
        for line in memo[1]:
            log(line)
    return memo[0]


def _build_inputs(ctx: Any, log: Log) -> Inputs:
    slot, all_trusses, beam = slot_w(), trusses(ctx), seat_beam(ctx)
    seats = []
    for t in towers(ctx, roof_band(ctx, all_trusses), log):
        truss = _truss_for(ctx, all_trusses, t)
        w_h = spine_section(truss)
        spring, z = spine_spring(ctx, t, truss, w_h)
        deck = z + w_h[1] / 2
        band = (deck - w_h[1], deck + dims.skin_up())
        edge = tower_edge(ctx, t, band[0], band[1], slot)
        members = tuple((m.a, m.b, m.out) for m in band_members(t, band[0], band[1]))
        seat = geom.Seat(t.key, face_at(ctx, t, z), edge, truss.angle, deck, members=members, fins=t.fins)
        seats.append((t, truss, w_h, seat, spring))
    seats.sort(key=lambda s: geom.wrap(s[3].spine_angle))
    shell_ = geom.Shell((ctx.root.x, ctx.root.y), [s[3] for s in seats], _params(ctx))
    return Inputs([s[0] for s in seats], [s[1] for s in seats], beam, shell_, [s[2] for s in seats], slot,
                  [s[4] for s in seats])


def shell(ctx: Any, log: Optional[Log] = None) -> geom.Shell:
    return inputs(ctx, log).shell


# --------------------------------------------------------------------------------------------- published
def _spine_spring(ins: Inputs, i: int) -> dict[str, Any]:
    s, xy = ins.shell, ins.spine_springs[i]
    w, h = ins.spine_section[i]
    d = geom.unit2((s.root[0] - xy[0], s.root[1] - xy[1]))
    return {K_TOWER: s.seats[i].key, K_ROLE: ROLE_SPINE, K_POINT: (xy[0], xy[1], s.seats[i].deck_z - h / 2), K_DIR: d,
            K_SECTION: (w, h)}


def _edge_spring(ins: Inputs, frame: Any) -> dict[str, Any]:
    """An edge's spring: its end face's centre (seoul_roof_edges.EndFrame.face) less slot_w along its dir."""
    f, d = frame.face, frame.dir
    point = (f[0] - ins.slot_w * d[0], f[1] - ins.slot_w * d[1], f[2])
    return {K_TOWER: frame.tower, K_ROLE: frame.role, K_POINT: point, K_DIR: (d[0], d[1]),
            K_SECTION: (dims.EDGE_W, dims.EDGE_H)}


def _return_of(shell: geom.Shell) -> tuple[int, list[geom.Point2]]:
    """(the index of the tower the shell's return lands on, its [E, J])."""
    n = len(shell.seats)
    for k in range(n):
        ends = shell.return_edge(k)
        if ends is not None:
            return (k + 1) % n, ends
    raise ValueError("seoul_roof: the shell has no return (its params carry no arrival axis)")


def return_spring(ins: Inputs) -> dict[str, Any]:
    """The return's root at J (edge_r of the tower it lands on), landing on the member the return arrives at (answer
    142): its end is cut parallel to that member's arrival face, shoe_depth() off it (seoul_roof_geom.return_cut), so
    dir is the face's outward normal and the point the end plate's centre on the cut at the deck line less half EDGE_H,
    shoe_depth() out from the face; the section the cut's width along the face by EDGE_H."""
    i, _ = _return_of(ins.shell)
    k = (i - 1) % len(ins.shell.seats)
    face = ins.shell.return_face(k)
    if face is None:
        raise ValueError("seoul_roof: the return lands on no member face (the shell has no landing depth)")
    j, inner = ins.shell.return_cut(k, dims.EDGE_W)
    z = ins.shell.seats[i].deck_z - dims.EDGE_H / 2
    point = ((j[0] + inner[0]) / 2, (j[1] + inner[1]) / 2, z)
    return {K_TOWER: ins.shell.seats[i].key, K_ROLE: ROLE_EDGE_R, K_POINT: point, K_DIR: face[1],
            K_SECTION: (math.dist(j, inner), dims.EDGE_H)}


def springs_of(ins: Inputs) -> list[dict[str, Any]]:
    edges = _module(EDGES_MODULE)
    if edges is None:
        raise ImportError("seoul_roof: %s is missing; the edge springs are its beams' ends" % EDGES_MODULE)
    frames = {(f.tower, f.role): f for f in edges.end_frames(ins.shell, dims)}
    root = return_spring(ins)
    out = []
    for i, seat in enumerate(ins.shell.seats):
        out.append(_spine_spring(ins, i))
        for role in (ROLE_EDGE_L, ROLE_EDGE_R):
            is_root = (seat.key, role) == (root[K_TOWER], root[K_ROLE])
            out.append(root if is_root else _edge_spring(ins, frames[(seat.key, role)]))
    return out


def roof_springs(ctx: Any) -> list[dict[str, Any]]:
    return springs_of(inputs(ctx))


def _index(ins: Inputs, tower: str) -> int:
    for i, t in enumerate(ins.towers):
        if t.key == tower:
            return i
    raise KeyError("seoul_roof: no tower %r (the keys are %s)" % (tower, [t.key for t in ins.towers]))


def roof_edge(ctx: Any, tower: str) -> list[geom.Point3]:
    ins = inputs(ctx)
    i = _index(ins, tower)
    z = ins.shell.seats[i].deck_z
    return [(p[0], p[1], z) for p in ins.shell.tower_edge(i)]


def roof_return_of(ins: Inputs) -> dict[str, Any]:
    i, ends = _return_of(ins.shell)
    z = ins.shell.seats[i].deck_z
    return {K_TOWER: ins.shell.seats[i].key, K_POINTS: [(p[0], p[1], z) for p in ends],
            K_SECTION: (dims.EDGE_W, dims.EDGE_H)}


def roof_return(ctx: Any) -> dict[str, Any]:
    return roof_return_of(inputs(ctx))


def _under_s(shell: Any, pts: list[tuple[float, float, float]], w: float, h: float) -> list[tuple[float, float, float]]:
    """A spine's centre points lowered so its flat top, w wide and straight between them, stands at most SPINE_OVER_S
    over S, on S's cross slope and over its hollows (the deck's layer starts at S); by far less than its depth."""
    out = list(pts)
    for _ in range(SPINE_UNDER_PASSES):
        drop = [0.0] * len(out)
        for k, (a, b) in enumerate(zip(out, out[1:])):
            length = math.dist(a[:2], b[:2])
            if length <= 0.0:
                continue
            across = (-(b[1] - a[1]) / length * w / 2, (b[0] - a[0]) / length * w / 2)
            over = max(a[2] + (b[2] - a[2]) * t + h / 2 - shell.height(a[0] + (b[0] - a[0]) * t + side * across[0],
                                                                       a[1] + (b[1] - a[1]) * t + side * across[1])
                       for t in SPINE_UNDER_AT for side in (-1.0, 1.0))
            if over > SPINE_OVER_S:
                drop[k], drop[k + 1] = max(drop[k], over), max(drop[k + 1], over)
        drop[0] = 0.0     # the spring end keeps its height: the spines' soffit there is the dry zone's top
        out = [(p[0], p[1], p[2] - d) for p, d in zip(out, drop)]
    return out


Plate = list[geom.Point2]
EndRule = Callable[[Plate, float, float], bool]


def _plate(c: Sequence[float], u: geom.Point2, w: float) -> Plate:
    """The spine's end face centred at c in plan, square to its plan direction u: w across, dims.FIT_TOL along."""
    left, half = (-u[1] * w / 2, u[0] * w / 2), dims.FIT_TOL / 2
    return [(c[0] + su * u[0] * half + sl * left[0], c[1] + su * u[1] * half + sl * left[1])
            for su, sl in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def _near_member(members: Sequence[Member], clear: float) -> EndRule:
    """An end rule: the end face (plate, z0, z1) comes within clear in plan of an exposed rig member's face whose
    heights come within clear of its own."""
    def near(plate: Plate, z0: float, z1: float) -> bool:
        for m in members:
            if max(m.z0 - z1, z0 - m.z1) >= clear:
                continue
            d = min([geom._point_segment(q, m.a, m.b) for q in plate]
                    + [geom._point_segment(e, plate[k], plate[(k + 1) % len(plate)]) for e in (m.a, m.b)
                       for k in range(len(plate))])
            if d < clear:
                return True
        return False
    return near


def _cut_end(pts: Sequence[tuple[float, float, float]], wh: tuple[float, float], stops: EndRule
             ) -> list[tuple[float, float, float]]:
    """The centre curve from where its end face last meets stops on (walking from the stage's centre out): the last
    point whose end face does, then bisection on the segment after it to within dims.FIT_TOL, the next point left
    out when the end lies past the segment's middle (so no bay is a sliver); the curve unchanged when no point's
    does."""
    u = geom.unit2((pts[-1][0] - pts[0][0], pts[-1][1] - pts[0][1]))

    def hit(c: Sequence[float]) -> bool:
        return stops(_plate(c, u, wh[0]), c[2] - wh[1] / 2, c[2] + wh[1] / 2)

    inside = [k for k, p in enumerate(pts) if hit(p)]
    if len(inside) == 0:
        return list(pts)
    k = inside[-1]
    if k + 1 >= len(pts):
        raise ValueError("seoul_roof: a spine's curve ends inside its stop (a kit fin or a rig member's clearance)")
    a, b = pts[k], pts[k + 1]

    def at(t: float) -> tuple[float, float, float]:
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)

    lo, hi = 0.0, 1.0
    while (hi - lo) * math.dist(a[:2], b[:2]) > dims.FIT_TOL:
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if hit(at(mid)) else (lo, mid)
    rest = pts[k + 2:] if hi > 0.5 else pts[k + 1:]
    return [at(hi)] + list(rest)


def spine_curves_of(ins: Inputs, n: int = SPINE_SAMPLES) -> list[dict[str, Any]]:
    """Each spine's centre: S less half its depth, eased over dims.SPINE_EASE from its spring's height where the two
    differ (a spring set back off the tower edge's line, seat_on_face), and kept under S (_under_s); cut (_cut_end,
    its spring then the cut) where it leaves a kit tower's fin (seoul_roof_fin_holes' blocked rule, COPLANAR_SET off
    the stone: NEEDLE's) or first comes within dims.FIXTURE_CLEAR (the spines' rig clearance) of an exposed rig
    member of its tower (SKY GATE's beam 002)."""
    out = []
    holes = fin_holes.of(ins.shell, dims.TOWER_SAMPLES)
    for i in range(len(ins.towers)):
        w, h = ins.spine_section[i]
        sp, z = ins.spine_springs[i], ins.shell.seats[i].deck_z - h / 2
        line = ins.shell.spine(i, n)
        off = z - (line[0][2] - h / 2)
        pts = [(p[0], p[1], p[2] - h / 2 + off * max(0.0, 1.0 - math.dist(p[:2], line[0][:2]) / dims.SPINE_EASE))
               for p in line]
        under = _under_s(ins.shell, pts, w, h)
        near = _near_member(ins.towers[i].members, dims.FIXTURE_CLEAR)
        kept = _cut_end(under, (w, h), lambda pl, z0, z1: holes.blocked(pl, z0, z1) or near(pl, z0, z1))
        spring = (sp[0], sp[1], z) if len(kept) == len(under) else kept[0]
        out.append({K_TOWER: ins.shell.seats[i].key, K_SPRING: spring, K_POINTS: kept, K_SECTION: (w, h)})
    return out


def spine_curves(ctx: Any, n: int = SPINE_SAMPLES) -> list[dict[str, Any]]:
    return spine_curves_of(inputs(ctx), n)


def _deepest(spine_sections: Sequence[tuple[float, float]]) -> float:
    return max([h for _, h in spine_sections] + [dims.EDGE_H + dims.EDGE_LIGHT_T, dims.TOWER_EDGE_H, dims.RIB_H])


def depth_max(ins: Inputs) -> float:
    """The deepest member under S (the roof's underside is S less this, at worst)."""
    return _deepest(ins.spine_section)


def dry_zone_of(ins: Inputs) -> dict[str, Any]:
    s = ins.shell
    outline = s.outline(dims.EDGE_SAMPLES)
    pieces = roof_pieces.convex_pieces(s.root, outline)
    under = min(s.height(*p) for p in outline) - depth_max(ins)
    return {DZ_POLYGONS: [[{DZ_X: p[0], DZ_Y: p[1]} for p in piece] for piece in pieces],
            DZ_ZMIN: dims.STREET_Z, DZ_ZMAX: under, DZ_ZTOP: max(s.height(*p) for p in [s.root] + outline)}


def dry_zone(ctx: Any) -> dict[str, Any]:
    return dry_zone_of(inputs(ctx))


def roof_envelopes(ctx: Any) -> list[dict[str, Any]]:
    """The roof's boxes: the spines along spine_curves_of from their springs; the shell's tiles split near the towers'
    outlines through the shell's height near them; none reaches into a shoe (seoul_roof_fit.seat_boxes' shoes). Built once per ctx while its tables stay the same (seoul_memo.on_ctx,
    ENVELOPES_MEMO); a copy each call."""
    return seoul_memo.on_ctx(ctx, ENVELOPES_MEMO, lambda: _build_envelopes(ctx))


def _build_envelopes(ctx: Any) -> list[dict[str, Any]]:
    ins = inputs(ctx)
    z0 = min(s.deck_z for s in ins.shell.seats) - depth_max(ins)
    z1 = ins.shell.params.mouth_crown_z + dims.skin_up()
    keep = envs.Keep([poly for t in ins.towers for poly in band_outlines(t, z0, z1)], ins.slot_w)
    spines = [envs.SpineLine([c[K_SPRING]] + list(c[K_POINTS]), c[K_SECTION][0], c[K_SECTION][1])
              for c in spine_curves_of(ins)]
    fit = importlib.import_module(FIT_MODULE)
    seats = [envs.Box(*box) for name, box, _ in fit.seat_boxes(ctx, ins, springs_of(ins))
             if not name.endswith(fit.END_SUFFIX)]
    return envs.envelopes(ins.shell, spines, keep, seats)


# --------------------------------------------------------------------------------------------- the section
def section(ctx: Any) -> dict[str, Any]:
    w = ctx.rows()
    ins = inputs(ctx, log=print)
    curves = spine_curves_of(ins)
    ranges: dict[str, list[int]] = {}
    for name in MODULES:
        mod = stadium.sibling(name)
        if mod is not None:
            first = w.count() + 1
            mod.build(w, ins.shell, dims, curves)
            ranges[name] = [first, w.count()]
    if w.count() == 0:
        return {}
    w.structural_all()
    tables = w.tables()
    tables[LOWEST_KEY] = w.bounds()[BOUNDS_Z0]
    tables[MODULE_ROWS] = ranges
    return tables


def _fit_checks(ctx: Any) -> list[tuple[bool, str]]:
    fit = importlib.import_module(FIT_MODULE)
    ins = inputs(ctx)
    return fit.checks(ctx, ctx.tables, ins, springs_of(ins), spine_curves_of(ins), depth_max(ins), rig_envelopes(ctx))


def _module_checks(ctx: Any, tables: dict[str, Any], name: str) -> list[tuple[bool, str]]:
    mod = stadium.sibling(name, log=None)
    return [] if mod is None else mod.checks(ctx, tables, inputs(ctx).shell, dims)


def check_jobs(ctx: Any, tables: dict[str, Any]) -> list[Callable[[], list[tuple[bool, str]]]]:
    return [functools.partial(_fit_checks, ctx)] + [functools.partial(_module_checks, ctx, tables, name)
                                                    for name in MODULES]


def checks(ctx: Any, tables: dict[str, Any]) -> list[tuple[bool, str]]:
    return [check for job in check_jobs(ctx, tables) for check in job()]


def client(ctx: Any, tables: dict[str, Any]) -> dict[str, Any]:
    return {DRY_ZONE: dry_zone(ctx)}
