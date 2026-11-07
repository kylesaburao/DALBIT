"""The Seoul 2100 stadium's two DJ sets (brief 53, s2): each set's counter, console, desk gear, front lights and reveal,
written through the stage's rows writer and its ring helpers (seoul_stadium_stage), and their checks.

What it owns
- SetNN (seoul_stadium_stage.MODEL_SET, one per dims.DJ_SETS row, the main set first): a long counter spanning the set's
  dims.DJ_SET_FACETS facets round its bearing, at the archive counter's radii (stage.dj_counter.001's) moved by
  dims.PODIUM_SHIFT: a top with a brass inner edge, a cabinet with a recessed kick and a panel joint at the set's
  centre, a Glow task strip under the top's lip (parts named TaskLight<nn>). On it the console (stage.dj_console.001's
  box, lengthened by the players it adds) with dims.DJ_SET_DJS media players, the mixer in the middle and their
  details, a cable grommet behind each player; beyond the players at each end an open laptop on its stand and, past
  it, headphones lying on the top (ECLIPSE's booth's, Build/Club's djGear, in Kit.Detail's sizes). The laptops and
  headphones sit wholly on the counter top, their DJ side DESK_EDGE_CLEAR past the brass edge. Attributes Station (the
  set's number) and FacingYaw (the plan yaw of its bearing: the way its DJs face). One Kit.Light.DjFront light per DJ
  (seoul_stadium_djsets.stand_degs) on the DJ-side face of the cabinet facet holding that DJ's bearing.
- RevealNN (seoul_stadium_stage.MODEL_REVEAL): the set's lighting reveal (stage.lighting_reveal.001's band moved by
  dims.PODIUM_SHIFT), a recessed Glow strip in the parapet's outer face over the set's span, attribute Station.
- The archive's ten counters and consoles (stage.dj_counter.*, stage.dj_console.*) are omitted: the sets stand for
  them (omitted).

API
- build_sets(ctx, w) -> (models {name: Models index}, set records [{REC_SET, REC_ID, REC_MODEL, REC_REVEAL,
  REC_FACING_YAW, REC_CONSOLE (x, y, z)}]).
- omitted(ctx) -> [{id, reason}]: the archive counters and consoles.
- checks(ctx, r) -> list[(bool, str)] on a seoul_stadium_stage.Recorder.
- dj_stand_r(ctx) -> float: the archive counters' stand ring (seoul_stadium_djsets moves it onto the podium): the
  trackpad's radius on stage.dj_counter.001 less ECLIPSE's reach to it.
- gear_layout(console_h, players), desk_layout(frame), DeskFrame, trackpad_from_dj, set_geoms(ctx): for the offline
  test.

Units: archive metres and degrees, as seoul_stadium_stage; the laptop and headphones alone are in studs, Kit.Detail's.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Sequence

import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_djsets as djsets
import seoul_stadium_geom as geom
import seoul_stadium_stage as st

Check = tuple[bool, str]

# --- archive ids and roles -----------------------------------------------------------------------------------------
ROLE_COUNTER = "dj_counter"
ROLE_CONSOLE = "dj_console"
META_STATION = "station_number"
TEMPLATE_STATION = 1      # the archive station whose counter and console every set takes its section from
ARCHIVE_PLAYERS = 2       # the media players stage.dj_console.00n's box holds (two and a mixer)
OMIT_REASON = "brief 53 answer 1: the two DJ sets stand for the ten stations"

# --- set records (build_sets) ----------------------------------------------------------------------------------------
REC_SET, REC_ID, REC_MODEL, REC_REVEAL = "set", "id", "model", "reveal"
REC_FACING_YAW, REC_CONSOLE = "facingYaw", "console"

# components (Meta's ComponentType)
C_REVEAL = "reveal"
C_TOP, C_EDGE, C_CABINET, C_CAB_KICK, C_TASK = "top", "edge", "cabinet", "cabinet_kick", "task_light"
C_CONSOLE = "console_body"
C_PLAYER = "player"
C_GROMMET = "grommet"
C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD = "stand_leg", "stand_top", "laptop", "keys", "trackpad"
C_LAPTOP_LID, C_LAPTOP_SCREEN = "laptop_lid", "laptop_screen"
C_LAPTOP_PARTS = (C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD, C_LAPTOP_LID, C_LAPTOP_SCREEN)
C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND = "ear_cushion", "ear_cup", "cup_ring", "headband"
C_PHONES_PARTS = (C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND)
SIDES = (-1, 1)           # the console's two ends: -1 the DJs' right, +1 their left

# --- finishes (d2's settlement) ---------------------------------------------------------------------------------------
GEAR = rows.FINISH_PALETTE + "Hood"          # the house's gear bodies (Kit.Finish.ClubFixture's swatch)
GEAR_STEEL = rows.FINISH_PALETTE + "Stainless"   # platters and knobs (ClubCable's)
GEAR_FADER = rows.FINISH_PALETTE + "Grate"       # fader slots (ClubMetal's)
GEAR_SCREEN = rows.FINISH_PALETTE + "LedWhite"   # displays (ClubLens's)
GEAR_CABLE = rows.FINISH_PALETTE + "Black"       # cable grommets (ClubCone's)
GEAR_CUSHION = rows.FINISH_PALETTE + "CharcoalWool"  # the ear cushions (Kit's headphones' swatch)

# --- house detail (archive metres) ----------------------------------------------------------------------------------
REVEAL_RECESS = 0.02      # the Glow strip's face behind the parapet's outer face
EDGE_W = 0.03             # the counter top's brass inner (DJ-side) edge
TOP_OVERHANG = 0.08       # the top's lip over the cabinet's DJ face (the task strip sits under it)
CAB_KICK_H = 0.1          # the cabinet's recessed kick
CAB_KICK_RECESS = 0.05    # its depth behind the cabinet face
TASK_H = 0.02             # the task strip under the lip
TASK_SETBACK = 0.03       # its DJ-side face in from the top's inner edge

# --- the console's gear (archive metres), inside the console's box; a along it, b toward the DJ ----------------------
CONSOLE_BODY_H = 0.03     # the body the units stand on
PLATTER_T = 0.015         # a player's platter
HUB_T = 0.015             # its hub on the platter
PLATTER_R = 0.16
HUB_R = 0.05
UNIT_D = 0.55             # the players' and mixer's depth across the console
PLAYER_W = 0.48           # a media player's width along the console
MIXER_W = 0.34            # the mixer's width
UNIT_GAP = 0.02           # between the mixer and a player, and between players
DETAIL_INSET = 0.02       # controls in from a unit's edges
DETAIL_T = 0.01           # faders and screens on a unit's top
FADER_W = 0.02            # a fader slot's width
PITCH_L = 0.2             # a player's pitch fader
CHANNELS = 4              # the mixer's channels (as the house's club mixer)
CHANNEL_FADER_L = 0.12    # a channel fader slot
KNOB_ROWS = 2             # knob rows per channel, beyond the faders
KNOB_R = 0.02
KNOB_H = 0.02
KNOB_GAP = 0.02           # between the faders' far ends and the first knob row, and between rows
SCREEN_W = 0.3            # a player's screen, beyond its platter
SCREEN_D = 0.1
MIX_SCREEN_D = 0.06       # the mixer's screen along its far edge
GROMMET_R = 0.03          # a cable grommet in the counter top behind each player
GROMMET_T = 0.005         # its stand-off proud of the top
GROMMET_GAP = 0.04        # between the console's far edge and the grommet

# --- the laptops and headphones: Kit.Detail's sizes (studs) and these shares of them --------------------------------
DESK_EDGE_CLEAR = 0.05    # archive metres: the laptop's and cups' DJ side off the counter's brass edge
# ECLIPSE's DJ to its gear, which DjgLoad's hand targets are authored from. Kit.ClubLife.Gear.WorkGap and Plan.COUNTER_Z
# are out of seoul_stadium_checks.kit_number's reach, so they stay here; the offline test holds them to gear_points'.
ECLIPSE_WORK_GAP = 0.9    # studs: Kit.ClubLife.Gear.WorkGap
ECLIPSE_COUNTER_Z = 3.6   # studs: Plan.COUNTER_Z, the gear's surface over the DJ's floor
PAD_W_SHARE = 1 / 3       # the trackpad's share of the laptop's width
CUSHION_SHARE = 1 / 3     # the ear cushion's share of the cup's thickness
RING_SHARE = 0.6          # the cup's steel ring's share of the cup's radius
RING_T_SHARE = 1 / 6      # its thickness's share of the cup's thickness
CUP_R_STEP_SHARE = 0.9    # the cup's radius's share of the cushion's
BAND_SEGMENTS = 5         # straight pieces of the headband's arc


# ==================================================================================================== the archive
def _template(ctx: Any, role: str) -> dict[str, Any]:
    """The archive's TEMPLATE_STATION object of a role."""
    found = [o for o in ctx.role(role) if o["metadata"][META_STATION] == TEMPLATE_STATION]
    if len(found) != 1:
        raise ValueError("seoul_stadium_djgear: the archive has %d %s at station %d, expected one"
                         % (len(found), role, TEMPLATE_STATION))
    return found[0]


def omitted(ctx: Any) -> list[dict[str, str]]:
    """The archive's counters and consoles, which the sets stand for."""
    import seoul_stadium as facade  # the omitted records' fields

    ids = sorted(o["id"] for role in (ROLE_COUNTER, ROLE_CONSOLE) for o in ctx.role(role))
    return [{facade.OMITTED_ID: i, facade.OMITTED_REASON: OMIT_REASON} for i in ids]


class SetGeom(NamedTuple):
    """A set in archive metres and degrees: its number, id and bearing; the counter's radii and top; the console's
    centre radius, size along, across and up, and its foot (the counter top)."""

    n: int
    set_id: str
    deg: float
    r0: float
    r1: float
    top0: float
    top1: float
    console_r: float
    console_w: float
    console_d: float
    console_h: float
    console_foot: float

    @property
    def a0(self) -> float:
        return self.deg - dims.DJ_SET_HALF_DEG

    @property
    def sweep(self) -> float:
        return 2 * dims.DJ_SET_HALF_DEG


def _added_players() -> int:
    return dims.DJ_SET_DJS - ARCHIVE_PLAYERS


def set_geoms(ctx: Any) -> list[SetGeom]:
    """Every set's SetGeom, in dims.DJ_SETS order."""
    g = st._geom(ctx, _template(ctx, ROLE_COUNTER)["id"])
    cg = st._geom(ctx, _template(ctx, ROLE_CONSOLE)["id"])
    radial = math.dist(g["center_xy"], cg["center"][:2]) + dims.PODIUM_SHIFT
    width = cg["size"][0] + _added_players() * (PLAYER_W + UNIT_GAP)
    h = cg["size"][2]
    foot = cg["center"][2] - h / 2
    shift = dims.PODIUM_SHIFT
    return [SetGeom(n, set_id, deg, g["inner_radius_m"] + shift, g["outer_radius_m"] + shift, g["z_min"], g["z_max"],
                    radial, width, cg["size"][1], h, foot)
            for n, (set_id, deg) in enumerate(dims.DJ_SETS, start=djsets.FIRST_SET)]


# ==================================================================================================== the counter
def _reveal(ctx: Any, w: Any, s: SetGeom) -> int:
    model = w.model(st.MODEL_REVEAL % s.n, attrs={st.ATTR_STATION: s.n})
    _, r_mid, r_out = st._wall_radii(ctx)
    g = st._geom(ctx, st.REVEAL_ID)
    st._ring(ctx, w, st.Band(r_mid, r_out - REVEAL_RECESS, g["z_min"], g["z_max"], s.a0, s.sweep), st.GLOW,
             w.meta(st.REVEAL_ID, st.GROUP, C_REVEAL, st.MODEL_REVEAL % s.n), st.GLOW_FLAGS, model)
    return model


def _facet_at(ctx: Any, band: st.Band, deg: float) -> int:
    """The band's facet (its index in ring order) whose middle is nearest the archive bearing deg."""
    cx, cy = st._plan_centre(ctx)
    a0, a1 = band.plan_sweep(ctx)
    segs = geom.ring_trapezoids(cx, cy, ctx.studs(band.r0), ctx.studs(band.r1), dims.STAGE_FACETS,
                                ctx.yaw(st.STAGE_PHASE_DEG), a0, a1)
    return min(range(len(segs)), key=lambda k: abs(st._wrap(segs[k]["mid"] - ctx.yaw(deg))))


def _counter(ctx: Any, w: Any, s: SetGeom, model: int) -> None:
    """The counter: its top (a brass inner edge), its cabinet and recessed kick, the task strip under the top's lip, a
    panel joint on the cabinet's DJ face at the set's centre and a DJ front light per DJ."""
    deck = dims.STAGE_TOP
    cab = s.r0 + TOP_OVERHANG

    def meta(component: str) -> int:
        return w.meta(s.set_id, st.GROUP, component, st.MODEL_SET % s.n)

    st._ring(ctx, w, st.Band(s.r0 + EDGE_W, s.r1, s.top0, s.top1, s.a0, s.sweep), st.BRONZE, meta(C_TOP), "", model)
    st._line(ctx, w, st.Band(s.r0, s.r0 + EDGE_W, s.top0, s.top1, s.a0, s.sweep), st.BRASS, meta(C_EDGE), "", model)
    cabinet = st.Band(cab, s.r1, deck + CAB_KICK_H, s.top0, s.a0, s.sweep)
    pieces = st._ring(ctx, w, cabinet, st.BRONZE, meta(C_CABINET), "", model)
    for deg in djsets.stand_degs(s.deg):
        w.light(pieces[_facet_at(ctx, cabinet, deg) * st.SEGMENT_ROWS], rows.LIGHT_KIT + st.DJ_FRONT, st.FACE_DJ, 0, 0,
                0, "")
    st._ring(ctx, w, st.Band(cab + CAB_KICK_RECESS, s.r1, deck, deck + CAB_KICK_H, s.a0, s.sweep), st.BRONZE,
             meta(C_CAB_KICK), "", model)
    for part in st._line(ctx, w, st.Band(s.r0 + TASK_SETBACK, cab, s.top0 - TASK_H, s.top0, s.a0, s.sweep), st.GLOW,
                         meta(C_TASK), st.GLOW_FLAGS, model):
        w.name(part, st.TASK_LIGHT % s.n)
    st._vertex_joint(ctx, w, s.deg, cab, False, deck + CAB_KICK_H, s.top0 - TASK_H, meta(st.C_JOINT), model)


# ==================================================================================================== the gear
Piece = tuple[str, str, float, float, float, float, float, float, str, str]


def _player_a(j: int) -> float:
    """The centre of the j-th player out from the mixer (0 the nearest), along the console from its centre."""
    return MIXER_W / 2 + UNIT_GAP + PLAYER_W / 2 + j * (PLAYER_W + UNIT_GAP)


def players_end(players: int) -> float:
    """Archive metres from the console's centre to the outer end of its outermost player."""
    return _player_a(players // 2 - 1) + PLAYER_W / 2


def gear_layout(console_h: float, players: int) -> list[Piece]:
    """The gear on a console `console_h` high (archive metres) with `players` media players, half each side of the
    mixer, in its frame: (component, shape, a, b, z0, z1, la, lb, finish, flags), a along the console, b toward the
    DJ, z up from the console's foot (the counter top); a "cyl" stands upright, la its diameter. The units stand on
    the body; the hubs' tops meet the console's top."""
    unit0 = CONSOLE_BODY_H
    unit1 = console_h - PLATTER_T - HUB_T
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    out: list[Piece] = [("mixer", box, 0, 0, unit0, unit1, MIXER_W, UNIT_D, GEAR, st.DECOR)]
    fader_b = UNIT_D / 2 - DETAIL_INSET - CHANNEL_FADER_L / 2
    span = MIXER_W - 2 * DETAIL_INSET
    for k in range(CHANNELS):
        a = -span / 2 + (k + 1 / 2) * span / CHANNELS
        out.append(("channel_fader", box, a, fader_b, unit1, unit1 + DETAIL_T, FADER_W, CHANNEL_FADER_L,
                    GEAR_FADER, st.DECOR))
        for r in range(KNOB_ROWS):
            b = fader_b - CHANNEL_FADER_L / 2 - (r + 1) * KNOB_GAP - (2 * r + 1) * KNOB_R
            out.append(("knob", cyl, a, b, unit1, unit1 + KNOB_H, 2 * KNOB_R, 2 * KNOB_R, GEAR_STEEL, st.DECOR))
    sb = -(UNIT_D / 2 - DETAIL_INSET - MIX_SCREEN_D / 2)
    out.append(("mixer_screen", box, 0, sb, unit1, unit1 + DETAIL_T, span, MIX_SCREEN_D, GEAR_SCREEN, st.DECOR))
    for side in SIDES:
        for j in range(players // 2):
            out.extend(_player(side * _player_a(j), side, unit0, unit1))
    return out


def _player(a: float, side: int, unit0: float, unit1: float) -> list[Piece]:
    """A media player at a: its body, platter and hub toward the DJ, its screen beyond, its pitch fader outboard."""
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    pb = UNIT_D / 2 - DETAIL_INSET - PLATTER_R
    sb = -(UNIT_D / 2 - DETAIL_INSET - SCREEN_D / 2)
    fa = a + side * (PLAYER_W / 2 - DETAIL_INSET - FADER_W / 2)
    hub0 = unit1 + PLATTER_T
    return [
        (C_PLAYER, box, a, 0, unit0, unit1, PLAYER_W, UNIT_D, GEAR, st.DECOR),
        ("platter", cyl, a, pb, unit1, hub0, 2 * PLATTER_R, 2 * PLATTER_R, GEAR_STEEL, st.DECOR),
        ("hub", cyl, a, pb, hub0, hub0 + HUB_T, 2 * HUB_R, 2 * HUB_R, GEAR, st.DECOR),
        ("player_screen", box, a, sb, unit1, unit1 + DETAIL_T, SCREEN_W, SCREEN_D, GEAR_SCREEN, st.DECOR),
        ("pitch_fader", box, fa, pb, unit1, unit1 + DETAIL_T, FADER_W, PITCH_L, GEAR_FADER, st.DECOR),
    ]


def _grommets(console_d: float, players: int) -> list[Piece]:
    """A cable grommet in the counter top behind each player, beyond the console's far edge."""
    b = -(console_d / 2 + GROMMET_GAP + GROMMET_R)
    return [(C_GROMMET, rows.SHAPE_CYL, side * _player_a(j), b, 0, GROMMET_T, 2 * GROMMET_R, 2 * GROMMET_R,
             GEAR_CABLE, st.DECOR) for side in SIDES for j in range(players // 2)]


class DeskPiece(NamedTuple):
    """A part of a laptop or headphones in the console's frame, in studs: a along the console, b toward the DJ, z its
    centre over the counter top; la, lb, lz its size; turn degrees about the vertical from the console's yaw, roll
    degrees about its length. A "cyl" stands upright, la its diameter."""

    component: str
    shape: str
    a: float
    b: float
    z: float
    la: float
    lb: float
    lz: float
    finish: str
    turn: float = 0.0
    roll: float = 0.0


def _eclipse_row() -> float:
    """Studs along ECLIPSE's gear row from its centre to the end of its player (Build/Club's gearLayout), plus the gap
    beyond it: where its laptop begins."""
    d = sc.kit_detail
    return d("MIXER_W") / 2 + d("DECK_GAP") + d("CDJ_W") + d("LAPTOP_GAP")


class DeskFrame(NamedTuple):
    """Where the desk gear goes round a console, in studs: near_b from the console's centre toward the DJ to
    DESK_EDGE_CLEAR past the counter's brass edge on the console's line; top_over_deck the counter top over the DJ's
    floor; radial the console's centre from the stage's centre; edge_r the radius near_b stands on; row along the
    console from its centre to where each laptop begins."""

    near_b: float
    top_over_deck: float
    radial: float
    edge_r: float
    row: float


def trackpad_from_dj() -> tuple[float, float, float]:
    """ECLIPSE's trackpad from its DJ, studs: to the right, ahead, and its base's top over the DJ's floor
    (Build/Club's Laptop_Pad at Kit.ClubLife.B2B.Deck)."""
    d = sc.kit_detail
    ahead = ECLIPSE_WORK_GAP + d("EQUIP_INSET") + d("DECK_D") / 2 - d("LAPTOP_D") / 4
    return _eclipse_row() + d("LAPTOP_W") / 2, ahead, ECLIPSE_COUNTER_Z + d("LAPTOP_STAND_H") + 2 * d("LAPTOP_T")


def _laptop_near(edge_r: float, row: float) -> float:
    """Studs along a console's line from the stage's centre to a laptop's DJ side: its corner nearest the console
    (`row` along it, the row's nearest to the centre for its depth) on the radius edge_r."""
    return math.sqrt(edge_r ** 2 - row ** 2)


def dj_stand_r(ctx: Any) -> float:
    """The radius, plan studs, a DJ stood at on the archive's counters: ECLIPSE's trackpad on stage.dj_counter.001
    less ECLIPSE's reach to it."""
    g = st._geom(ctx, _template(ctx, ROLE_COUNTER)["id"])
    edge_r = ctx.studs(g["inner_radius_m"] + EDGE_W + DESK_EDGE_CLEAR)
    right, ahead, _ = trackpad_from_dj()
    near = _laptop_near(edge_r, right - sc.kit_detail("LAPTOP_W") / 2)
    return near + sc.kit_detail("LAPTOP_D") / 4 - ahead


def _laptop(frame: DeskFrame, side: int) -> list[DeskPiece]:
    """A laptop at the console's `side` end, its DJ side on _laptop_near and its inner end at frame.row: a stand of
    two legs and a top, the base with its keys and trackpad, the lid hinged on the far edge and open LAPTOP_OPEN, its
    screen toward the DJ. Each part is inset from the one it stands on, so no two share a face plane; the lid clears
    the base by COPLANAR_SET. Its trackpad stands at ECLIPSE's height over the DJ's floor (trackpad_from_dj)."""
    d = sc.kit_detail
    lw, ld, lt, seam = d("LAPTOP_W"), d("LAPTOP_D"), d("LAPTOP_T"), d("SEAM_W")
    leg, line, plate = d("HANDLE_H"), d("CLUB_LINE"), d("COPLANAR_SET")
    height = trackpad_from_dj()[2]
    a, b = side * (frame.row + lw / 2), frame.radial - _laptop_near(frame.edge_r, frame.row) - ld / 2
    top = height - frame.top_over_deck
    sh = top - 2 * lt
    leg_a = lw / 2 - 2 * seam - leg / 2
    box = rows.SHAPE_BOX
    out = [DeskPiece(C_STAND_LEG, box, a + s * leg_a, b, sh / 2, leg, ld - 4 * seam, sh, GEAR_FADER) for s in SIDES]
    out.append(DeskPiece(C_STAND_TOP, box, a, b, sh + lt / 2, lw - 2 * seam, ld - 2 * seam, lt, GEAR_FADER))
    out.append(DeskPiece(C_LAPTOP, box, a, b, sh + 3 * lt / 2, lw, ld, lt, GEAR_STEEL))
    half = ld / 2 - 2 * seam
    out.append(DeskPiece(C_LAPTOP_KEYS, box, a, b - ld / 4, top + plate / 2, lw - 2 * seam, half, plate, GEAR))
    out.append(DeskPiece(C_LAPTOP_PAD, box, a, b + ld / 4, top + plate / 2, lw * PAD_W_SHARE, half, plate, GEAR_FADER))
    deg = d("LAPTOP_OPEN")
    co, si = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    hinge_z = top + abs(co) * lt / 2 + plate
    lid_b, lid_z = b - ld / 2 + co * ld / 2, hinge_z + si * ld / 2
    out.append(DeskPiece(C_LAPTOP_LID, box, a, lid_b, lid_z, lw, ld, lt, GEAR_STEEL, roll=deg))
    off = lt / 2 + line / 2
    out.append(DeskPiece(C_LAPTOP_SCREEN, box, a, lid_b + si * off, lid_z - co * off, lw - 2 * seam, ld - 2 * seam,
                         line, GEAR_SCREEN, roll=deg))
    return out


def _band(pa: float, cup_b: float, cup_r: float, ring_r: float, tall: float) -> list[DeskPiece]:
    """The headband lying between the cups, an arc of ring_r round (pa, cup_b) on the console's side of them, straight
    pieces whose inner corners meet, starting clear of each cup's bounding square."""
    width = tall / 2
    inner = ring_r - width / 2
    start = math.asin(cup_r / inner)
    step = (math.pi - 2 * start) / BAND_SEGMENTS
    out = []
    for k in range(BAND_SEGMENTS):
        t0, t1 = start + k * step, start + (k + 1) * step
        p0 = (pa + inner * math.cos(t0), cup_b - inner * math.sin(t0))
        p1 = (pa + inner * math.cos(t1), cup_b - inner * math.sin(t1))
        tm = (t0 + t1) / 2
        ca, cb = (p0[0] + p1[0]) / 2 + width / 2 * math.cos(tm), (p0[1] + p1[1]) / 2 - width / 2 * math.sin(tm)
        turn = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
        out.append(DeskPiece(C_BAND, rows.SHAPE_BOX, ca, cb, tall / 2, math.dist(p0, p1), width, tall, GEAR, turn))
    return out


def _phones(frame: DeskFrame, side: int) -> list[DeskPiece]:
    """Headphones lying at the console's `side` end past its laptop, their DJ side at frame.near_b: two cups, each a
    cushion, a shell and a steel ring, and the band."""
    d = sc.kit_detail
    ring_r, cup_r, ct, tall = d("PHONES_R"), d("PHONES_CUP_R"), d("PHONES_CUP_T"), d("HANDLE_H")
    pa = side * (frame.row + d("LAPTOP_W") + d("LAPTOP_GAP") + ring_r)
    cup_b = frame.near_b - cup_r
    cyl = rows.SHAPE_CYL
    cushion_t, ring_t = ct * CUSHION_SHARE, ct * RING_T_SHARE
    shell_t = ct - cushion_t
    dia, shell_dia, ring_dia = 2 * cup_r, 2 * cup_r * CUP_R_STEP_SHARE, 2 * cup_r * RING_SHARE
    out = []
    for s in SIDES:
        a = pa + s * ring_r
        out.append(DeskPiece(C_CUSHION, cyl, a, cup_b, cushion_t / 2, dia, dia, cushion_t, GEAR_CUSHION))
        out.append(DeskPiece(C_EAR_CUP, cyl, a, cup_b, cushion_t + shell_t / 2, shell_dia, shell_dia, shell_t, GEAR))
        out.append(DeskPiece(C_CUP_RING, cyl, a, cup_b, ct + ring_t / 2, ring_dia, ring_dia, ring_t, GEAR_STEEL))
    return out + _band(pa, cup_b, cup_r, ring_r, tall)


def desk_layout(frame: DeskFrame) -> list[DeskPiece]:
    """The laptops and headphones at both ends of the console, in its frame (DeskPiece)."""
    return [p for side in SIDES for p in _laptop(frame, side) + _phones(frame, side)]


def _desk_frame(ctx: Any, s: SetGeom) -> DeskFrame:
    edge_r = ctx.studs(s.r0 + EDGE_W + DESK_EDGE_CLEAR)
    radial = ctx.studs(s.console_r)
    row = ctx.studs(players_end(dims.DJ_SET_DJS)) + sc.kit_detail("LAPTOP_GAP")
    return DeskFrame(radial - edge_r, ctx.z(s.top1) - ctx.z(dims.STAGE_TOP), radial, edge_r, row)


def console_box(ctx: Any, s: SetGeom) -> tuple[float, float, float]:
    """The console's plan centre and plan yaw (its local +y, the DJ's side, toward the stage's centre)."""
    a = math.radians(s.deg)
    x, y = ctx.xy(s.console_r * math.cos(a), s.console_r * math.sin(a))
    return x, y, ctx.yaw(s.deg + st.QUARTER_TURN)


def _console(ctx: Any, w: Any, s: SetGeom, model: int) -> tuple[float, float, float]:
    """The console's body (CONSOLE_BODY_H high on the counter top), its gear, the grommets and the laptops and
    headphones. Returns the console's plan centre and its top."""
    x, y, yaw = console_box(ctx, s)
    foot, h = s.console_foot, s.console_h
    u = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    v = (-u[1], u[0])  # toward the DJ

    def meta(component: str) -> int:
        return w.meta(s.set_id, st.GROUP, component, st.MODEL_SET % s.n)

    w.box(x, y, ctx.z(foot + CONSOLE_BODY_H / 2), ctx.studs(s.console_w), ctx.studs(s.console_d),
          ctx.z(foot + CONSOLE_BODY_H) - ctx.z(foot), yaw, finish=GEAR, meta=meta(C_CONSOLE), flags=st.DECOR, model=model)
    for comp, shape, a, b, z0, z1, la, lb, finish, flags in (gear_layout(h, dims.DJ_SET_DJS)
                                                             + _grommets(s.console_d, dims.DJ_SET_DJS)):
        px = x + ctx.studs(a) * u[0] + ctx.studs(b) * v[0]
        py = y + ctx.studs(a) * u[1] + ctx.studs(b) * v[1]
        pz, ph = ctx.z(foot + (z0 + z1) / 2), ctx.z(foot + z1) - ctx.z(foot + z0)
        if shape == rows.SHAPE_CYL:
            w.cyl(px, py, pz, ph, ctx.studs(la), ctx.studs(lb), yaw, st.QUARTER_TURN, finish=finish, meta=meta(comp),
                  flags=flags, model=model)
        else:
            w.box(px, py, pz, ctx.studs(la), ctx.studs(lb), ph, yaw, finish=finish, meta=meta(comp), flags=flags,
                  model=model)
    for p in desk_layout(_desk_frame(ctx, s)):
        px = x + p.a * u[0] + p.b * v[0]
        py = y + p.a * u[1] + p.b * v[1]
        if p.shape == rows.SHAPE_CYL:
            w.cyl(px, py, ctx.z(foot) + p.z, p.lz, p.la, p.lb, yaw, st.QUARTER_TURN, finish=p.finish,
                  meta=meta(p.component), flags=st.DECOR, model=model)
        else:
            w.box(px, py, ctx.z(foot) + p.z, p.la, p.lb, p.lz, yaw + p.turn, 0.0, p.roll, finish=p.finish,
                  meta=meta(p.component), flags=st.DECOR, model=model)
    return x, y, ctx.z(foot + h)


def build_sets(ctx: Any, w: Any) -> tuple[dict[str, int], list[dict[str, Any]]]:
    """Every set's reveal and set models (module docstring)."""
    models: dict[str, int] = {}
    records: list[dict[str, Any]] = []
    for s in set_geoms(ctx):
        reveal = _reveal(ctx, w, s)
        model = w.model(st.MODEL_SET % s.n, attrs={st.ATTR_STATION: s.n, st.ATTR_FACING_YAW: ctx.yaw(s.deg)})
        _counter(ctx, w, s, model)
        console = _console(ctx, w, s, model)
        models[st.MODEL_REVEAL % s.n], models[st.MODEL_SET % s.n] = reveal, model
        records.append({REC_SET: s.n, REC_ID: s.set_id, REC_MODEL: st.MODEL_SET % s.n,
                        REC_REVEAL: st.MODEL_REVEAL % s.n, REC_FACING_YAW: ctx.yaw(s.deg), REC_CONSOLE: console})
    return models, records


# ==================================================================================================== checks
def _check_reveals(ctx: Any, r: Any) -> list[Check]:
    bad = []
    for s in set_geoms(ctx):
        name = st.MODEL_REVEAL % s.n
        mine = [p for p in r.parts if p["model"] == name]
        pts = [c for p in mine if p["source"] == st.REVEAL_ID for c in p["corners"]]
        ok = (len(mine) == dims.DJ_SET_FACETS * st.SEGMENT_ROWS and r.model_attrs.get(name, {}).get(st.ATTR_STATION)
              == s.n and len(pts) > 0 and st._sweep_ok(ctx, pts, s.deg, dims.DJ_SET_HALF_DEG))
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: %d Reveal models, one per DJ set, each %d strip facets over %g degrees centred on "
             "its set, attribute %s (%d wrong: %s)" % (len(dims.DJ_SETS), dims.DJ_SET_FACETS, 2 * dims.DJ_SET_HALF_DEG,
                                                      st.ATTR_STATION, len(bad), bad))]


def _check_sets(ctx: Any, r: Any) -> list[Check]:
    bad = []
    for s in set_geoms(ctx):
        name = st.MODEL_SET % s.n
        attrs = r.model_attrs.get(name, {})
        tops = [p for p in r.parts if p["model"] == name and p["component"] == C_TOP]
        players = [p for p in r.parts if p["model"] == name and p["component"] == C_PLAYER]
        ok = (attrs.get(st.ATTR_STATION) == s.n and abs(attrs.get(st.ATTR_FACING_YAW, math.inf) - ctx.yaw(s.deg))
              <= st.ANGLE_TOL_DEG and len(tops) == dims.DJ_SET_FACETS * st.SEGMENT_ROWS
              and len(players) == dims.DJ_SET_DJS)
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: %d Set models at %s, attributes %s and %s, each a counter over %d facets of the "
             "%d-gon with %d media players (%d wrong: %s)" % (len(dims.DJ_SETS), [d for _, d in dims.DJ_SETS],
                                                              st.ATTR_STATION, st.ATTR_FACING_YAW, dims.DJ_SET_FACETS,
                                                              dims.STAGE_FACETS, dims.DJ_SET_DJS, len(bad), bad))]


def _on_counter(ctx: Any, s: SetGeom, pts: Sequence[Sequence[float]], inset: float = 0.0) -> bool:
    """Every point over the set's counter, at least inset archive metres out from its inner radius."""
    centre = st._plan_centre(ctx)
    lo, hi = ctx.studs(s.r0 + inset), ctx.studs(s.r1)
    return (all(lo - st.LENGTH_TOL <= math.dist(centre, p[:2]) <= hi + st.LENGTH_TOL for p in pts)
            and all(abs(st._wrap(st._plan_deg(ctx, p) - ctx.yaw(s.deg))) <= dims.DJ_SET_HALF_DEG for p in pts))


def _console_ok(ctx: Any, r: Any, s: SetGeom) -> bool:
    """The body on the counter top inside its sector, the gear inside the body's plan and under the console's top,
    the console's local +y (the DJ's side) toward the stage's centre."""
    mine = [p for p in r.parts if p["source"] == s.set_id and p["model"] == st.MODEL_SET % s.n]
    body = [p for p in mine if p["component"] == C_CONSOLE]
    if len(body) != 1:
        return False
    top = ctx.z(s.console_foot + s.console_h)
    fp = st._footprint(body[0]["corners"])
    beside = (C_CONSOLE, C_GROMMET, C_TOP, C_EDGE, C_CABINET, C_CAB_KICK, C_TASK, st.C_JOINT) + C_LAPTOP_PARTS \
        + C_PHONES_PARTS
    gear = [c for p in mine if p["component"] not in beside for c in p["corners"]]
    inside = all(geom.inside_convex(fp, c[:2], -st.LENGTH_TOL) and c[2] <= top + st.LENGTH_TOL for c in gear)
    on = abs(min(c[2] for c in body[0]["corners"]) - ctx.z(s.top1)) <= st.LENGTH_TOL
    x, y, yaw = console_box(ctx, s)
    cx, cy = st._plan_centre(ctx)
    a = math.radians(yaw)
    toward = -math.sin(a) * (cx - x) + math.cos(a) * (cy - y) > 0
    return len(gear) > 0 and inside and on and toward and _on_counter(ctx, s, body[0]["corners"])


def _check_consoles(ctx: Any, r: Any) -> list[Check]:
    bad = [st.MODEL_SET % s.n for s in set_geoms(ctx) if not _console_ok(ctx, r, s)]
    return [(len(bad) == 0, "stage: each set's console on its counter, the gear inside the console's box and its DJ "
             "side toward the centre (%d wrong: %s)" % (len(bad), bad))]


def desk_ok(ctx: Any, r: Any, s: SetGeom) -> bool:
    """Every part of the laptops and headphones over the counter top past its brass edge and inside its sector, and
    above the top; a laptop and headphones at each end of the console, the headphones outboard of the laptop."""
    mine = [p for p in r.parts if p["source"] == s.set_id]
    x, y, yaw = console_box(ctx, s)
    u = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))

    def along(c: Sequence[float]) -> float:
        return (c[0] - x) * u[0] + (c[1] - y) * u[1]

    laptop = [c for p in mine if p["component"] in C_LAPTOP_PARTS for c in p["corners"]]
    phones = [c for p in mine if p["component"] in C_PHONES_PARTS for c in p["corners"]]
    for side in SIDES:
        lap = [abs(along(c)) for c in laptop if along(c) * side > 0]
        ph = [abs(along(c)) for c in phones if along(c) * side > 0]
        if len(lap) == 0 or len(ph) == 0 or max(lap) >= min(ph):
            return False
    above = all(c[2] >= ctx.z(s.top1) - st.LENGTH_TOL for c in laptop + phones)
    return above and _on_counter(ctx, s, laptop + phones, EDGE_W)


def _check_desk(ctx: Any, r: Any) -> list[Check]:
    bad = [st.MODEL_SET % s.n for s in set_geoms(ctx) if not desk_ok(ctx, r, s)]
    return [(len(bad) == 0, "stage: each set's laptops and headphones at both ends of its console, on the counter top "
             "(%d wrong: %s)" % (len(bad), bad))]


def _front_light_ok(ctx: Any, r: Any, lt: dict[str, Any], part: dict[str, Any], deg: float) -> bool:
    """A DJ front light on a cabinet part holding the DJ's bearing, whose FACE_DJ face (its corners' mean there,
    against the part's centre) points at the stage's centre."""
    if lt["class"] != rows.LIGHT_KIT + st.DJ_FRONT or part["component"] != C_CABINET or lt["face"] != st.FACE_DJ:
        return False
    pts = [c[:2] for c in part["corners"]]
    mid = (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))
    cx, cy = st._plan_centre(ctx)
    inner = [q for q in pts if math.dist(q, (cx, cy)) < math.dist(mid, (cx, cy))]
    face = (sum(q[0] for q in inner) / len(inner) - mid[0], sum(q[1] for q in inner) / len(inner) - mid[1])
    row = r.w.part(part["index"])
    yaw = math.radians(row[rows.COLUMNS[rows.KEY_PARTS].index("yaw")])
    back = (math.cos(yaw - math.pi / 2), math.sin(yaw - math.pi / 2))
    held = abs(st._wrap(st._plan_deg(ctx, mid) - ctx.yaw(deg))) <= st._facet_deg() / 2 + st.ANGLE_TOL_DEG
    return held and face[0] * back[0] + face[1] * back[1] > 0


def _check_front_lights(ctx: Any, r: Any) -> list[Check]:
    bad = []
    for s in set_geoms(ctx):
        name = st.MODEL_SET % s.n
        mine = [(lt, p) for lt in r.lights for p in r.parts if p["index"] == lt["part"] and p["model"] == name]
        degs = djsets.stand_degs(s.deg)
        ok = len(mine) == len(degs) and all(
            any(_front_light_ok(ctx, r, lt, p, deg) for lt, p in mine) for deg in degs)
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: one %s light per DJ on each set's cabinet, on the facet holding that DJ's bearing "
             "and its DJ-side face (%d lights, %d wrong: %s)" % (st.DJ_FRONT, len(r.lights), len(bad), bad))]


def checks(ctx: Any, r: Any) -> list[Check]:
    """The sets' checks on the stage's Recorder."""
    return (_check_reveals(ctx, r) + _check_sets(ctx, r) + _check_consoles(ctx, r) + _check_desk(ctx, r)
            + _check_front_lights(ctx, r))
