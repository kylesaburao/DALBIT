"""The Seoul 2100 stadium's two DJ sets (brief 53, s2): each set's counter, desk gear, front lights and reveal, written
through the stage's rows writer and its ring helpers (seoul_stadium_stage), and their checks.

What it owns
- SetNN (seoul_stadium_stage.MODEL_SET, one per dims.DJ_SETS row, the main set first): a long counter spanning the set's
  dims.DJ_SET_FACETS facets round its bearing, at the archive counter's radii (stage.dj_counter.001's) moved by
  dims.PODIUM_SHIFT: a top with a brass inner edge, a cabinet with a recessed kick and a panel joint at the set's
  centre, a Glow task strip under the top's lip (parts named TaskLight<nn>). On the counter top, ECLIPSE's booth's gear
  in Kit.Detail's sizes and gaps (Build/Club's gearLayout and djGear) laid along the counter's arc (items 15 and 17):
  the mixer on the set's bearing, dims.DJ_SET_DJS media players, half each side of it, DECK_GAP apart, then at each
  end LAPTOP_GAP on an open laptop on its stand and, LAPTOP_GAP past it, headphones lying on the top. Each unit stands
  at its arc length along the gear's DJ-side line (face_r: EQUIP_INSET past the brass edge) from the set's bearing,
  its centre DECK_D / 2 beyond that line on its own bearing, turned to face the stage's centre; so every gap is at
  least Kit's, Kit's exactly on the DJ-side line. A cable grommet in the top behind each player. The laptops'
  trackpads stand at ECLIPSE's height over the DJ's floor (trackpad_from_dj). Attributes Station (the set's number)
  and FacingYaw (the plan yaw of its bearing: the way its DJs face). One Kit.Light.DjFront light per DJ
  (seoul_stadium_djsets.stand_degs, the players' bearings) on the DJ-side face of the cabinet facet holding that DJ's
  bearing.
- RevealNN (seoul_stadium_stage.MODEL_REVEAL): the set's lighting reveal (stage.lighting_reveal.001's band moved by
  dims.PODIUM_SHIFT), a recessed Glow strip in the parapet's outer face over the set's span, attribute Station.
- The archive's ten counters and consoles (stage.dj_counter.*, stage.dj_console.*) are omitted: the sets stand for
  them (omitted).

API
- build_sets(ctx, w) -> (models {name: Models index}, set records [{REC_SET, REC_ID, REC_MODEL, REC_REVEAL,
  REC_FACING_YAW, REC_CONSOLE (x, y, z): the mixer's plan centre and its top}]).
- omitted(ctx) -> [{id, reason}]: the archive counters and consoles.
- checks(ctx, r) -> list[(bool, str)] on a seoul_stadium_stage.Recorder.
- dj_stand_r(ctx) -> float: the archive counters' stand ring (seoul_stadium_djsets moves it onto the podium): the
  trackpad's radius on stage.dj_counter.001 less ECLIPSE's reach to it.
- player_degs(ctx, deg) -> list[float]: a set's media players' bearings (archive degrees), left (counter-clockwise) to
  right as its DJs face outward.
- face_r(ctx, s) -> float, run_length() -> float (studs along the DJ-side line, the outer headphone cups' edges
  apart), run_layout(ctx, top_over_deck) -> list[Unit], trackpad_from_dj, set_geoms(ctx): for the offline test and
  the hand-back.

Units: archive metres and degrees, as seoul_stadium_stage; the gear alone is in studs, Kit.Detail's.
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
TEMPLATE_STATION = 1      # the archive station whose counter every set takes its section from
OMIT_REASON = "brief 53 answer 1: the two DJ sets stand for the ten stations"

# --- set records (build_sets) ----------------------------------------------------------------------------------------
REC_SET, REC_ID, REC_MODEL, REC_REVEAL = "set", "id", "model", "reveal"
REC_FACING_YAW, REC_CONSOLE = "facingYaw", "console"

# components (Meta's ComponentType)
C_REVEAL = "reveal"
C_TOP, C_EDGE, C_CABINET, C_CAB_KICK, C_TASK = "top", "edge", "cabinet", "cabinet_kick", "task_light"
C_MIXER, C_MIX_STRIP, C_CHANNEL_FADER, C_KNOB, C_MIX_CUE, C_METER = (
    "mixer", "mixer_strip", "channel_fader", "knob", "mix_cue", "level_meter")
C_PLAYER, C_JOG, C_JOG_HUB, C_PLAYER_SCREEN, C_BUTTON, C_PITCH = (
    "player", "jog", "jog_hub", "player_screen", "button", "pitch_fader")
C_GROMMET = "grommet"
C_UNIT_PARTS = (C_MIXER, C_MIX_STRIP, C_CHANNEL_FADER, C_KNOB, C_MIX_CUE, C_METER, C_PLAYER, C_JOG, C_JOG_HUB,
                C_PLAYER_SCREEN, C_BUTTON, C_PITCH, C_GROMMET)
C_UNIT_BODIES = (C_MIXER, C_PLAYER)
C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD = "stand_leg", "stand_top", "laptop", "keys", "trackpad"
C_LAPTOP_LID, C_LAPTOP_SCREEN = "laptop_lid", "laptop_screen"
C_LAPTOP_PARTS = (C_STAND_LEG, C_STAND_TOP, C_LAPTOP, C_LAPTOP_KEYS, C_LAPTOP_PAD, C_LAPTOP_LID, C_LAPTOP_SCREEN)
C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND = "ear_cushion", "ear_cup", "cup_ring", "headband"
C_PHONES_PARTS = (C_CUSHION, C_EAR_CUP, C_CUP_RING, C_BAND)
SIDES = (-1, 1)           # the run's two halves: -1 the DJs' right (clockwise), +1 their left

# --- finishes (d2's settlement) ---------------------------------------------------------------------------------------
GEAR = rows.FINISH_PALETTE + "Hood"          # the house's gear bodies (Kit.Finish.ClubFixture's swatch)
GEAR_STEEL = rows.FINISH_PALETTE + "Stainless"   # jog wheels and knobs (ClubCable's)
GEAR_FADER = rows.FINISH_PALETTE + "Grate"       # fader slots (ClubMetal's)
GEAR_SCREEN = rows.FINISH_PALETTE + "LedWhite"   # displays and buttons (ClubLens's)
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
GROMMET_R = 0.03          # a cable grommet in the counter top behind each player
GROMMET_T = 0.005         # its stand-off proud of the top
GROMMET_GAP = 0.04        # between the player's far edge and the grommet

# --- the laptops and headphones: Kit.Detail's sizes (studs) and these shares of them --------------------------------
DESK_EDGE_CLEAR = 0.05    # archive metres: the archive laptop's DJ side off the counter's brass edge (dj_stand_r)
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
PHONES_B_SHARE = 1 / 4    # the cups' line toward the DJ from the gear's centre line, of DECK_D (Club's phonesB)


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
    """A set in archive metres and degrees: its number, id and bearing; the counter's radii and top."""

    n: int
    set_id: str
    deg: float
    r0: float
    r1: float
    top0: float
    top1: float

    @property
    def a0(self) -> float:
        return self.deg - dims.DJ_SET_HALF_DEG

    @property
    def sweep(self) -> float:
        return 2 * dims.DJ_SET_HALF_DEG


def set_geoms(ctx: Any) -> list[SetGeom]:
    """Every set's SetGeom, in dims.DJ_SETS order."""
    g = st._geom(ctx, _template(ctx, ROLE_COUNTER)["id"])
    shift = dims.PODIUM_SHIFT
    return [SetGeom(n, set_id, deg, g["inner_radius_m"] + shift, g["outer_radius_m"] + shift, g["z_min"], g["z_max"])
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

    st._ring(ctx, w, st.Band(s.r0 + EDGE_W, s.r1, s.top0, s.top1, s.a0, s.sweep), st.BRONZE, meta(C_TOP), st.LOCKED, model)
    st._line(ctx, w, st.Band(s.r0, s.r0 + EDGE_W, s.top0, s.top1, s.a0, s.sweep), st.BRASS, meta(C_EDGE), st.LOCKED, model)
    cabinet = st.Band(cab, s.r1, deck + CAB_KICK_H, s.top0, s.a0, s.sweep)
    pieces = st._ring(ctx, w, cabinet, st.BRONZE, meta(C_CABINET), st.LOCKED, model)
    for deg in djsets.stand_degs(ctx, s.deg):
        w.light(pieces[_facet_at(ctx, cabinet, deg) * st.SEGMENT_ROWS], rows.LIGHT_KIT + st.DJ_FRONT, st.FACE_DJ, 0, 0,
                0, "")
    st._ring(ctx, w, st.Band(cab + CAB_KICK_RECESS, s.r1, deck, deck + CAB_KICK_H, s.a0, s.sweep), st.BRONZE,
             meta(C_CAB_KICK), st.LOCKED, model)
    for part in st._line(ctx, w, st.Band(s.r0 + TASK_SETBACK, cab, s.top0 - TASK_H, s.top0, s.a0, s.sweep), st.GLOW,
                         meta(C_TASK), st.GLOW_FLAGS, model):
        w.name(part, st.TASK_LIGHT % s.n)
    st._vertex_joint(ctx, w, s.deg, cab, False, deck + CAB_KICK_H, s.top0 - TASK_H, meta(st.C_JOINT), model)


# ==================================================================================================== the gear
class DeskPiece(NamedTuple):
    """A part of a unit in the unit's frame, in studs: a along the arc (counter-clockwise), b toward the DJ from the
    gear's centre line, z its centre over the counter top; la, lb, lz its size; turn degrees about the vertical from
    the unit's yaw, roll degrees about its length. A "cyl" stands upright, la its diameter."""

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


class Unit(NamedTuple):
    """A unit of the run: its body's component, its studs along the DJ-side line from the set's bearing
    (counter-clockwise positive) and its pieces."""

    component: str
    a: float
    pieces: list[DeskPiece]


def _spread(a0: float, a1: float, n: int) -> list[float]:
    """n equal cells' centres from a0 to a1 (Build/Props' spread)."""
    w = (a1 - a0) / n
    return [a0 + (i + 0.5) * w for i in range(n)]


def _player_a(j: int) -> float:
    """Studs from the mixer's centre to the j-th player's out from it (0 the nearest), along the run."""
    d = sc.kit_detail
    return d("MIXER_W") / 2 + d("DECK_GAP") + d("CDJ_W") / 2 + j * (d("CDJ_W") + d("DECK_GAP"))


def _laptop_a() -> float:
    d = sc.kit_detail
    return _player_a(dims.DJ_SET_DJS // 2 - 1) + d("CDJ_W") / 2 + d("LAPTOP_GAP") + d("LAPTOP_W") / 2


def _phones_a() -> float:
    d = sc.kit_detail
    return _laptop_a() + d("LAPTOP_W") / 2 + d("LAPTOP_GAP") + d("PHONES_CUP_R") + d("PHONES_R")


def run_length() -> float:
    """Studs along the DJ-side line from one end's outer headphone cup's edge to the other's."""
    d = sc.kit_detail
    return 2 * (_phones_a() + d("PHONES_R") + d("PHONES_CUP_R"))


def _mixer() -> list[DeskPiece]:
    """ECLIPSE's mixer (Props.mixer and Club.djGear): its body, the brass fader strip, per channel a fader slot toward
    the DJ, its knob rows beyond and a cue button between, and the level meter along the far edge."""
    d = sc.kit_detail
    dd, ei, ft, mw, h = d("DECK_D"), d("EQUIP_INSET"), d("FADER_T"), d("MIXER_W"), d("MIXER_H")
    cf, kr, kh, br = d("CHANNEL_FADER"), d("KNOB_R"), d("KNOB_H"), d("BUTTON_R")
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    out = [DeskPiece(C_MIXER, box, 0, 0, h / 2, mw, dd, h, GEAR),
           DeskPiece(C_MIX_STRIP, box, 0, 0, h + ft / 2, d("FADER_W"), d("FADER_L"), ft, st.BRASS)]
    fader_b = dd / 2 - ei - cf / 2
    knob_b = [-b for b in _spread(0, dd / 2 - ei, int(d("MIXER_KNOBS")))]
    cue_b = ((fader_b - cf / 2) + (knob_b[0] + kr)) / 2
    for a in _spread(-mw / 2, mw / 2, int(d("MIXER_CHANNELS"))):
        out.append(DeskPiece(C_CHANNEL_FADER, box, a, fader_b, h + ft / 2, d("FADER_W"), cf, ft, GEAR_FADER))
        out.extend(DeskPiece(C_KNOB, cyl, a, b, h + kh / 2, 2 * kr, 2 * kr, kh, GEAR_STEEL) for b in knob_b)
        out.append(DeskPiece(C_MIX_CUE, cyl, a, cue_b, h + ft / 2, 2 * br, 2 * br, ft, GEAR_SCREEN))
    out.append(DeskPiece(C_METER, box, 0, -(dd / 2 - ei / 2), h + ft / 2, mw - 2 * ei, d("CLUB_LINE"), ft, GEAR_SCREEN))
    return out


def _player(side: int, grommet: tuple[float, float, float]) -> list[DeskPiece]:
    """ECLIPSE's media player (Club.djGear) on the run's `side`: its body, the jog wheel and hub toward the DJ, the
    screen beyond, play and cue buttons at its end toward the mixer, the pitch fader at its outer end; and a cable
    grommet (gap past the far edge, radius, height: studs) in the counter top behind it."""
    d = sc.kit_detail
    dd, ei, ft, h, w = d("DECK_D"), d("EQUIP_INSET"), d("FADER_T"), d("CDJ_H"), d("CDJ_W")
    jr, jt, br, sd = d("JOG_R"), d("JOG_T"), d("BUTTON_R"), d("CDJ_SCREEN_D")
    box, cyl = rows.SHAPE_BOX, rows.SHAPE_CYL
    jog_b, inset, play_b = dd / 2 - ei - jr, w / 2 - ei / 2, dd / 2 - ei
    gap, gr, gt = grommet
    out = [DeskPiece(C_PLAYER, box, 0, 0, h / 2, w, dd, h, GEAR),
           DeskPiece(C_JOG, cyl, 0, jog_b, h + jt / 2, 2 * jr, 2 * jr, jt, GEAR_STEEL),
           DeskPiece(C_JOG_HUB, cyl, 0, jog_b, h + jt + jt / 2, jr, jr, jt, GEAR),
           DeskPiece(C_PLAYER_SCREEN, box, 0, -(dd / 2 - ei - sd / 2), h + ft / 2, d("CDJ_SCREEN_W"), sd, ft,
                     GEAR_SCREEN),
           DeskPiece(C_PITCH, box, side * inset, jog_b, h + ft / 2, d("FADER_W"), 2 * jr, ft, GEAR_FADER),
           DeskPiece(C_GROMMET, cyl, 0, -(dd / 2 + gap + gr), gt / 2, 2 * gr, 2 * gr, gt, GEAR_CABLE)]
    for b in (play_b, play_b - (2 * br + d("SEAM_W"))):
        out.append(DeskPiece(C_BUTTON, cyl, -side * inset, b, h + ft / 2, 2 * br, 2 * br, ft, GEAR_SCREEN))
    return out


def _eclipse_row() -> float:
    """Studs along ECLIPSE's gear row from its centre to the end of its player (Build/Club's gearLayout), plus the gap
    beyond it: where its laptop begins."""
    d = sc.kit_detail
    return d("MIXER_W") / 2 + d("DECK_GAP") + d("CDJ_W") + d("LAPTOP_GAP")


def trackpad_from_dj() -> tuple[float, float, float]:
    """ECLIPSE's trackpad from its DJ, studs: to the right, ahead, and its base's top over the DJ's floor
    (Build/Club's Laptop_Pad at Kit.ClubLife.B2B.Deck)."""
    d = sc.kit_detail
    ahead = ECLIPSE_WORK_GAP + d("EQUIP_INSET") + d("DECK_D") / 2 - d("LAPTOP_D") / 4
    return _eclipse_row() + d("LAPTOP_W") / 2, ahead, ECLIPSE_COUNTER_Z + d("LAPTOP_STAND_H") + 2 * d("LAPTOP_T")


def _laptop_near(edge_r: float, row: float) -> float:
    """Studs along a straight row's line from the stage's centre to a laptop's DJ side: its corner nearest the row's
    centre (`row` along it, the row's nearest to the centre for its depth) on the radius edge_r."""
    return math.sqrt(edge_r ** 2 - row ** 2)


def dj_stand_r(ctx: Any) -> float:
    """The radius, plan studs, a DJ stood at on the archive's counters: ECLIPSE's trackpad on stage.dj_counter.001
    less ECLIPSE's reach to it."""
    g = st._geom(ctx, _template(ctx, ROLE_COUNTER)["id"])
    edge_r = ctx.studs(g["inner_radius_m"] + EDGE_W + DESK_EDGE_CLEAR)
    right, ahead, _ = trackpad_from_dj()
    near = _laptop_near(edge_r, right - sc.kit_detail("LAPTOP_W") / 2)
    return near + sc.kit_detail("LAPTOP_D") / 4 - ahead


def _laptop(top_over_deck: float) -> list[DeskPiece]:
    """A laptop centred on its unit, its trackpad at ECLIPSE's height over the DJ's floor (trackpad_from_dj): a stand of
    two legs and a top, the base with its keys and trackpad, the lid hinged on the far edge and open LAPTOP_OPEN, its
    screen toward the DJ. Each part is inset from the one it stands on, so no two share a face plane; the lid clears
    the base by COPLANAR_SET."""
    d = sc.kit_detail
    lw, ld, lt, seam = d("LAPTOP_W"), d("LAPTOP_D"), d("LAPTOP_T"), d("SEAM_W")
    leg, line, plate = d("HANDLE_H"), d("CLUB_LINE"), d("COPLANAR_SET")
    top = trackpad_from_dj()[2] - top_over_deck
    sh = top - 2 * lt
    leg_a = lw / 2 - 2 * seam - leg / 2
    box = rows.SHAPE_BOX
    out = [DeskPiece(C_STAND_LEG, box, s * leg_a, 0, sh / 2, leg, ld - 4 * seam, sh, GEAR_FADER) for s in SIDES]
    out.append(DeskPiece(C_STAND_TOP, box, 0, 0, sh + lt / 2, lw - 2 * seam, ld - 2 * seam, lt, GEAR_FADER))
    out.append(DeskPiece(C_LAPTOP, box, 0, 0, sh + 3 * lt / 2, lw, ld, lt, GEAR_STEEL))
    half = ld / 2 - 2 * seam
    out.append(DeskPiece(C_LAPTOP_KEYS, box, 0, -ld / 4, top + plate / 2, lw - 2 * seam, half, plate, GEAR))
    out.append(DeskPiece(C_LAPTOP_PAD, box, 0, ld / 4, top + plate / 2, lw * PAD_W_SHARE, half, plate, GEAR_FADER))
    deg = d("LAPTOP_OPEN")
    co, si = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    hinge_z = top + abs(co) * lt / 2 + plate
    lid_b, lid_z = -ld / 2 + co * ld / 2, hinge_z + si * ld / 2
    out.append(DeskPiece(C_LAPTOP_LID, box, 0, lid_b, lid_z, lw, ld, lt, GEAR_STEEL, roll=deg))
    off = lt / 2 + line / 2
    out.append(DeskPiece(C_LAPTOP_SCREEN, box, 0, lid_b + si * off, lid_z - co * off, lw - 2 * seam, ld - 2 * seam,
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

def _phones() -> list[DeskPiece]:
    """Headphones lying centred on their unit, the cups' line PHONES_B_SHARE of DECK_D toward the DJ (Club's phonesB):
    two cups, each a cushion, a shell and a steel ring, and the band beyond them."""
    d = sc.kit_detail
    ring_r, cup_r, ct, tall = d("PHONES_R"), d("PHONES_CUP_R"), d("PHONES_CUP_T"), d("HANDLE_H")
    cup_b = d("DECK_D") * PHONES_B_SHARE
    cyl = rows.SHAPE_CYL
    cushion_t, ring_t = ct * CUSHION_SHARE, ct * RING_T_SHARE
    shell_t = ct - cushion_t
    dia, shell_dia, ring_dia = 2 * cup_r, 2 * cup_r * CUP_R_STEP_SHARE, 2 * cup_r * RING_SHARE
    out = []
    for s in SIDES:
        a = s * ring_r
        out.append(DeskPiece(C_CUSHION, cyl, a, cup_b, cushion_t / 2, dia, dia, cushion_t, GEAR_CUSHION))
        out.append(DeskPiece(C_EAR_CUP, cyl, a, cup_b, cushion_t + shell_t / 2, shell_dia, shell_dia, shell_t, GEAR))
        out.append(DeskPiece(C_CUP_RING, cyl, a, cup_b, ct + ring_t / 2, ring_dia, ring_dia, ring_t, GEAR_STEEL))
    return out + _band(0.0, cup_b, cup_r, ring_r, tall)


def run_layout(ctx: Any, top_over_deck: float) -> list[Unit]:
    """The run on a counter top `top_over_deck` studs over the DJ's floor: the mixer, then per side its players out
    from the mixer, its laptop and its headphones."""
    grommet = (ctx.studs(GROMMET_GAP), ctx.studs(GROMMET_R), ctx.studs(GROMMET_T))
    out = [Unit(C_MIXER, 0.0, _mixer())]
    for side in SIDES:
        out.extend(Unit(C_PLAYER, side * _player_a(j), _player(side, grommet)) for j in range(dims.DJ_SET_DJS // 2))
        out.append(Unit(C_LAPTOP, side * _laptop_a(), _laptop(top_over_deck)))
        out.append(Unit(C_EAR_CUP, side * _phones_a(), _phones()))
    return out


def face_r(ctx: Any, s: SetGeom) -> float:
    """The gear's DJ-side line, plan studs from the stage's centre: EQUIP_INSET past the counter's brass edge."""
    return ctx.studs(s.r0 + EDGE_W) + sc.kit_detail("EQUIP_INSET")


def _unit_deg(ctx: Any, s: SetGeom, a: float) -> float:
    """The archive bearing of the unit `a` studs along the DJ-side line from the set's bearing."""
    return s.deg + math.degrees(a / face_r(ctx, s))


def player_degs(ctx: Any, deg: float) -> list[float]:
    """A set's media players' bearings (archive degrees), left (counter-clockwise) to right as its DJs face out."""
    s = set_geoms(ctx)[0]._replace(deg=deg)
    return sorted((_unit_deg(ctx, s, u.a) for u in run_layout(ctx, 0.0) if u.component == C_PLAYER), reverse=True)


def unit_frame(ctx: Any, s: SetGeom, a: float) -> tuple[float, float, float]:
    """A unit's plan centre (DECK_D / 2 beyond the DJ-side line on its bearing) and plan yaw (its local +b, the DJ's
    side, toward the stage's centre)."""
    deg = _unit_deg(ctx, s, a)
    cx, cy = st._plan_centre(ctx)
    r, b = face_r(ctx, s) + sc.kit_detail("DECK_D") / 2, math.radians(ctx.yaw(deg))
    return cx + r * math.cos(b), cy + r * math.sin(b), ctx.yaw(deg + st.QUARTER_TURN)


def _gear(ctx: Any, w: Any, s: SetGeom, model: int) -> tuple[float, float, float]:
    """The run on the counter top. Returns the mixer's plan centre and its top."""
    top = ctx.z(s.top1)

    def meta(component: str) -> int:
        return w.meta(s.set_id, st.GROUP, component, st.MODEL_SET % s.n)

    for unit in run_layout(ctx, top - ctx.z(dims.STAGE_TOP)):
        x, y, yaw = unit_frame(ctx, s, unit.a)
        u = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
        v = (-u[1], u[0])  # toward the DJ
        for p in unit.pieces:
            px, py = x + p.a * u[0] + p.b * v[0], y + p.a * u[1] + p.b * v[1]
            if p.shape == rows.SHAPE_CYL:
                w.cyl(px, py, top + p.z, p.lz, p.la, p.lb, yaw, st.QUARTER_TURN, finish=p.finish,
                      meta=meta(p.component), flags=st.DECOR, model=model)
            else:
                w.box(px, py, top + p.z, p.la, p.lb, p.lz, yaw + p.turn, 0.0, p.roll, finish=p.finish,
                      meta=meta(p.component), flags=st.DECOR, model=model)
    x, y, _ = unit_frame(ctx, s, 0.0)
    return x, y, top + sc.kit_detail("MIXER_H")


def build_sets(ctx: Any, w: Any) -> tuple[dict[str, int], list[dict[str, Any]]]:
    """Every set's reveal and set models (module docstring)."""
    models: dict[str, int] = {}
    records: list[dict[str, Any]] = []
    for s in set_geoms(ctx):
        reveal = _reveal(ctx, w, s)
        model = w.model(st.MODEL_SET % s.n, attrs={st.ATTR_STATION: s.n, st.ATTR_FACING_YAW: ctx.yaw(s.deg)})
        _counter(ctx, w, s, model)
        mixer = _gear(ctx, w, s, model)
        models[st.MODEL_REVEAL % s.n], models[st.MODEL_SET % s.n] = reveal, model
        records.append({REC_SET: s.n, REC_ID: s.set_id, REC_MODEL: st.MODEL_SET % s.n,
                        REC_REVEAL: st.MODEL_REVEAL % s.n, REC_FACING_YAW: ctx.yaw(s.deg), REC_CONSOLE: mixer})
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

def _faces_centre(ctx: Any, part: dict[str, Any], r: float) -> bool:
    """The box's two corners nearest the stage's centre equally far from it, the face between them on radius r: it
    stands square to its bearing, its DJ side on r."""
    centre = st._plan_centre(ctx)
    near = sorted(st._footprint(part["corners"]), key=lambda q: math.dist(q, centre))[:2]
    mid = ((near[0][0] + near[1][0]) / 2, (near[0][1] + near[1][1]) / 2)
    return (abs(math.dist(near[0], centre) - math.dist(near[1], centre)) <= st.LENGTH_TOL
            and abs(math.dist(mid, centre) - r) <= st.LENGTH_TOL)


def _units_ok(ctx: Any, r: Any, s: SetGeom) -> bool:
    """One mixer and a player per DJ, every unit's part on the counter top inside the set's sector, each body square
    to its bearing with its DJ side on face_r."""
    mine = [p for p in r.parts if p["source"] == s.set_id and p["model"] == st.MODEL_SET % s.n]
    bodies = [p for p in mine if p["component"] in C_UNIT_BODIES]
    mixers = [p for p in bodies if p["component"] == C_MIXER]
    if len(mixers) != 1 or len(bodies) != 1 + dims.DJ_SET_DJS:
        return False
    pts = [c for p in mine if p["component"] in C_UNIT_PARTS for c in p["corners"]]
    above = all(c[2] >= ctx.z(s.top1) - st.LENGTH_TOL for c in pts)
    square = all(_faces_centre(ctx, p, face_r(ctx, s)) for p in bodies)
    return above and square and _on_counter(ctx, s, pts, EDGE_W)


def _check_units(ctx: Any, r: Any) -> list[Check]:
    bad = [st.MODEL_SET % s.n for s in set_geoms(ctx) if not _units_ok(ctx, r, s)]
    return [(len(bad) == 0, "stage: each set's mixer and %d players on its counter top along the arc, each square to "
             "its bearing with its DJ side EQUIP_INSET past the brass edge (%d wrong: %s)"
             % (dims.DJ_SET_DJS, len(bad), bad))]


def desk_ok(ctx: Any, r: Any, s: SetGeom) -> bool:
    """Every part of the laptops and headphones over the counter top past its brass edge and inside its sector, and
    above the top; a laptop and headphones at each end of the run, the headphones outboard of the laptop."""
    mine = [p for p in r.parts if p["source"] == s.set_id]

    def along(c: Sequence[float]) -> float:
        return st._wrap(st._plan_deg(ctx, c) - ctx.yaw(s.deg))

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
    return [(len(bad) == 0, "stage: each set's laptops and headphones at both ends of its run, on the counter top "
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
        degs = djsets.stand_degs(ctx, s.deg)
        ok = len(mine) == len(degs) and all(
            any(_front_light_ok(ctx, r, lt, p, deg) for lt, p in mine) for deg in degs)
        if not ok:
            bad.append(name)
    return [(len(bad) == 0, "stage: one %s light per DJ on each set's cabinet, on the facet holding that DJ's bearing "
             "and its DJ-side face (%d lights, %d wrong: %s)" % (st.DJ_FRONT, len(r.lights), len(bad), bad))]


def checks(ctx: Any, r: Any) -> list[Check]:
    """The sets' checks on the stage's Recorder."""
    return (_check_reveals(ctx, r) + _check_sets(ctx, r) + _check_units(ctx, r) + _check_desk(ctx, r)
            + _check_front_lights(ctx, r))