"""The brief 18 item 52 DJ gear set (DJ_ANIMATIONS, written to out/DJ) and studio/club/client/DjGearTimes.luau; build_dj
builds, checks and writes them.
"""
import json
import math
import os
import re
import subprocess
import sys

from ..emit import DJ_DIR, HERE, num, write_animation
from ..npc import box_corners, NPC_SCALE, STAND_HIP
from ..rig import (
    add, app, arm, arm_points, BODY_BOXES, box_distance, check, EAR, EAR_REACH, EARCUP, fingertip, fk, FPS, frame,
    HAND, HIP_X, interpolate, mirror_frame, mirror_x, norm, on_frame, Reach, REACH_TOLERANCE, SHOULDER, SIDES, sub,
    swap_side, UP_V, UPPER_ARM, WRIST, ZERO,
)
from .dances import check_beats
from ..sources import REPO
from luau_bundle import KIT_TOKEN   # studio/gates, on the path through ..sources

# ---------------------------------------------------------------- brief 18 item 52: the DJs' gear
# The ECLIPSE DJs working the booth's gear: each animation is authored in the DJ's HumanoidRootPart
# frame at its spot (Deck, Wait1 south, Wait2 north), facing the room (Kit.ClubLife.B2B.Facing), and
# its hands land on the gear's named points (Club.djGearPoints), which studio/anim/gear_points.luau
# exports from Plan, Kit and Club with the spots, the gear's boxes and the console's box. A world
# point becomes rig studs: minus the spot, turned into the character's frame (it faces -Z with +X to
# its right), divided by NpcScale, and the Root pivot's STAND_HIP above the feet taken off its height.
GEAR_POINTS = os.path.join(HERE, "gear_points.luau")
PLAN_SOURCE = "studio/build/Plan.luau"
PROPS_SOURCE = "studio/build/Build/Props.luau"
CLUB_SOURCE = "studio/build/Build/Club.luau"
LUAU_BUNDLE = os.path.join(REPO, "studio", "gates", "luau_bundle.py")   # runs a .luau with sources as its `...`


def load_gear():
    """gear_points.luau's JSON (run under luau through studio/gates/luau_bundle.py, which hands it Plan, Kit's chunk
    from the shared loader, Props and Club as its `...` in a bundle file: their total passes the OS argument limit)."""
    srcs = [PLAN_SOURCE, KIT_TOKEN, PROPS_SOURCE, CLUB_SOURCE]
    run = subprocess.run([sys.executable, LUAU_BUNDLE, GEAR_POINTS, *srcs], check=True, capture_output=True,
                         text=True, cwd=REPO)
    return json.loads(run.stdout)


GEAR = load_gear()
GEAR_SCALE = GEAR["npcScale"]
assert GEAR_SCALE == NPC_SCALE, "gear_points' NpcScale differs from Kit's"
TOUCH_TOL = GEAR["gear"]["TouchTol"]   # world studs: a contact's fingertip within this of its target
LOAD_SHIFT = GEAR["gear"]["LoadShift"]  # world studs DjgLoad's side step carries the root toward the laptop
FACING = tuple(GEAR["facing"])
RIGHT = (FACING[1], -FACING[0])   # the character's right in plan, a quarter turn clockwise of its facing


def to_rig(p, spot):
    """Plan point p (x, y, z) in rig studs at spot (plan x, y), the DJ standing on GEAR["floor"]."""
    d = (p[0] - spot[0], p[1] - spot[1])
    return ((d[0] * RIGHT[0] + d[1] * RIGHT[1]) / GEAR_SCALE,
            (p[2] - GEAR["floor"]) / GEAR_SCALE - STAND_HIP,
            -(d[0] * FACING[0] + d[1] * FACING[1]) / GEAR_SCALE)


def gear_point(name, spot):
    return to_rig(GEAR["points"][name]["plan"], GEAR["spots"][spot])


def rig_box(centre, half, spot):
    """A plan box (centre, half extents along plan x, y, z) as a rig "hrp" box: the facing is along a
    plan axis, so it stays axis-aligned."""
    c = to_rig(centre, GEAR["spots"][spot])
    hx = abs(half[0] * RIGHT[0]) + abs(half[1] * RIGHT[1])
    hz = abs(half[0] * FACING[0]) + abs(half[1] * FACING[1])
    return ("hrp", c, (hx / GEAR_SCALE, half[2] / GEAR_SCALE, hz / GEAR_SCALE))


def gear_boxes(spot):
    """The desk (the console, Plan.DJ_CLUB from the DJ's floor to its top) and the gear's boxes
    (Club.djGearBoxes) at spot, as (name, frame, centre, half) in rig studs."""
    assert FACING[0] * FACING[1] == 0, "the DJs face along a plan axis"
    x0, y0, x1, y1 = GEAR["desk"]["plan"]
    z0, z1 = GEAR["desk"]["z"]
    out = [("desk",) + rig_box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
                               ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), spot)]
    for name, b in sorted(GEAR["boxes"].items()):
        r = math.radians(b["yaw"])
        a, w, h = b["size"]
        # the box's a runs along plan yaw, its b a quarter turn on
        hx = abs(a * math.cos(r)) / 2 + abs(w * math.sin(r)) / 2
        hy = abs(a * math.sin(r)) / 2 + abs(w * math.cos(r)) / 2
        out.append((name,) + rig_box(b["plan"], (hx, hy, h / 2), spot))
    return out


GEAR_BOX = {spot: gear_boxes(spot) for spot in GEAR["spots"]}
DETAIL = GEAR["detail"]
CHANNELS = len([n for n in GEAR["points"] if re.match(r"Fader\d+$", n)])   # the mixer's channels
CHANNEL = GEAR["gear"]["Channel"]          # the mixer channel each player feeds
ROWS = GEAR["gear"]["KnobRows"]           # the knob rows from the DJ outward: FILTER, LOW (HIGH, beyond reach, unused)
TIP_WEIGHT = 10.0          # arm IK: a fingertip's target outweighs the solver's other pulls this many times
GEAR_POLE = (0.45, -0.1, -0.3)  # arm IK at the gear: the elbow out to the side, just under the shoulder and a
                                # little forward, the forearm running down to the control (not raised from a
                                # dropped elbow)
GEAR_PULL = 2.0            # its pull: strong enough to hold the elbow up against the hint
MIXER_POLE = (0.3, 0.15, -0.2) # at the mixer's middle, between the players: the elbow raised over the player's top
LAPTOP_POLE = (0.15, 0.0, -0.3) # over the laptop on its stand: the elbow level with the shoulder, clear of the base
                                # and of the player beside it
HOVER = 0.35               # rig studs a fingertip hovers over a control before it presses
LIFT = 0.12                # a quick release: the fingertip this far over the control
WIND = 0.9                 # the drop slam's raised hand: this far over the player through the gap beat
FADER_TRAVEL = (DETAIL["CHANNEL_FADER"] / 2 - DETAIL["KNOB_R"]) / GEAR_SCALE   # a fader cap's run either side of
                           # the slot's centre (the cap a knob's radius in from each end)
TWIST = DETAIL["KNOB_R"] / 2 / GEAR_SCALE   # a knob twist: the fingertips circle half the knob's radius
JOG_RING = (DETAIL["JOG_R"] + DETAIL["JOG_R"] / 2) / 2 / GEAR_SCALE   # the platter ring the hand rides (the
                           # Jog<P>_Edge points' radius: midway between the hub and the rim)
PAD_STROKE = DETAIL["LAPTOP_D"] / 8 / GEAR_SCALE   # a trackpad scroll: a quarter of the pad's depth, either way
# The leans, by how far the controls are: (root offset, root pitch, waist pitch); the hips go back as
# the body hinges over the console, and the knees soften.
LEAN = {
    "near": ((0.0, -0.15, 0.1), -5, -10),     # faders, PLAY and CUE, the jog's near edge
    "mid": ((0.0, -0.18, 0.15), -10, -12),    # the cue buttons, the jog's centre, the FILTER row
    "cue": ((0.0, -0.18, 0.15), -12, -15),    # the mixer's cue buttons
    "far": ((0.0, -0.2, 0.2), -15, -15),      # the FILTER row
    "low": ((0.0, -0.2, 0.15), -20, -20),     # the LOW row, the farthest the arms reach
    "up": ((0.0, -0.12, 0.05), -2, -4),       # off the gear: standing tall at the console, a resting hand on its top
}
TOUCH_HINT = arm(55, 30, 0, 60)
LOOK = -4                  # the head's pitch at the gear: a glance down over the lean (the lean does the rest)
CARRY = arm(5, 12, 0, 125)    # a free arm at the console: the forearm up by the chest, clear of it
BESIDE = (SHOULDER[0] + HIP_X) / 2   # at a wait spot, the body stands this far toward the player it works
REST_B = "JogB_Edge"       # the deck one-shots' free right hand hovers over player B's platter
KNOB_HINT = arm(80, 10, 0, 10)   # at the knob rows, a long reach: the arm nearly straight, the elbow's default pull
KNOB_WRIST = -25           # and the hand pitched down less, the fingertips reaching on


def mirror_label(label):
    """A gear point's name with left and right swapped: player A for B, channel n for CHANNELS + 1 - n."""
    swapped = re.sub(r"^(Jog|Play|Cue|Pitch)([AB])", lambda m: m.group(1) + ("B" if m.group(2) == "A" else "A"), label)
    return re.sub(r"^(Fader|MixCue|Knob)(\d)", lambda m: m.group(1) + str(CHANNELS + 1 - int(m.group(2))), swapped)


def player(p, mirror):
    return p if not mirror else ("B" if p == "A" else "A")


def touch(spot, label, off=ZERO, lift=0.0, hint=TOUCH_HINT, wrist=-30.0, pole=None):
    """A Reach whose fingertip is on gear point `label` (plus off, rig studs on its top face) at
    spot, or `lift` over it (a hover: no contact)."""
    p = add(add(gear_point(label, spot), off), (0.0, lift, 0.0))
    if pole is None:
        pole = LAPTOP_POLE if label.startswith("Laptop") else GEAR_POLE
    pull = GEAR_PULL
    if label.startswith("Knob"):
        hint, pull, wrist = (KNOB_HINT if hint is TOUCH_HINT else hint), None, KNOB_WRIST
    return Reach("hrp", p, hint, wrist=wrist, pole=pole, tip=True, weight=TIP_WEIGHT, pull=pull,
                 contact=(label, off) if lift == 0 else None)


def rest_hand(spot, side, x):
    """A free hand resting on the console: the fingertip on its top at rig x, midway across the strip of bare
    top between its DJ edge and the gear (no contact: nothing is pressed)."""
    _, _, dc, dh = GEAR_BOX[spot][0]
    near = min(b[2][2] + b[3][2] for b in GEAR_BOX[spot][1:])   # the gear's face nearest the DJ
    edge = dc[2] + dh[2]                                          # the console's DJ edge
    p = (x, dc[1] + dh[1], (near + edge) / 2)
    return Reach("hrp", p, TOUCH_HINT, wrist=-30.0, pole=GEAR_POLE, tip=True, weight=TIP_WEIGHT, pull=GEAR_PULL)


def ear(side):
    """A hand holding a headphone cup to this side's ear: Hina's DjHeadphone arm (EARCUP), upper arm out to
    the side so the forearm clears the head."""
    return EARCUP


def dj(t, spot, lean="near", turn=0.0, dip=0.0, nod=0.0, tilt=0.0, side=0.0, **k):
    """One gear keyframe at spot: the body leant in by `lean`, turned `turn` degrees at the waist
    (+ to its left), dipped `dip` more at the knees, the head nodding `nod` and tilting `tilt`, and
    standing `side` studs to its right of the spot (root and feet: beside the player it works); k
    passes the arms, feet and root on to frame()."""
    (rx_, ry_, rz_), pitch, waist = LEAN[lean or "near"]
    k.setdefault("root", (rx_ + side, ry_ - dip, rz_))
    k.setdefault("root_rot", (pitch, 0.0, 0.0))
    k.setdefault("waist", (waist, turn, 0.0))
    # the head held level in the world against the lean (a DJ over the mixer looks out at the room), then LOOK
    k.setdefault("neck", (-(k["root_rot"][0] + k["waist"][0]) + LOOK - nod, 0.0, tilt))
    for name, sgn in SIDES:
        key = "left" if sgn < 0 else "right"
        if key not in k:
            k[key] = CARRY if lean is None else rest_hand(spot, sgn, k["root"][0] + sgn * (SHOULDER[0] + UPPER_ARM / 2))
    k.setdefault("lfoot", (side, 0.0, 0.0))
    k.setdefault("rfoot", (side, 0.0, 0.0))
    return with_ears(frame(t, gear=[b[1:] for b in GEAR_BOX[spot]], **k), k)


def with_ears(f, arms):
    """The keyframe with the sides whose hand holds a cup to the ear (ear()) listed, for the cup check."""
    f["ears"] = [name for name, sgn in SIDES if arms.get("left" if sgn < 0 else "right") is EARCUP]
    return f


def ready(t, spot="Deck"):
    """The deck pose the deck one-shots start and end in: the fingertips hovering (twice HOVER, so the
    hands come in over the gear) over the players' platters, either side of the mixer."""
    return dj(t, spot, left=touch(spot, "JogA_Edge", lift=2 * HOVER), right=touch(spot, REST_B, lift=2 * HOVER))


def jog_off(angle):
    """A point on the jog ring `angle` degrees round from its near point (+ toward the character's
    right), as an offset from Jog<P>_Edge."""
    r = math.radians(angle)
    return (JOG_RING * math.sin(r), 0.0, JOG_RING * math.cos(r) - JOG_RING)


def twist(angle):
    """A fingertip on a knob's top, `angle` degrees round (0 toward the DJ), as an offset."""
    r = math.radians(angle)
    return (TWIST * math.sin(r), 0.0, TWIST * math.cos(r))


# Each DJ builder returns (period, loop, frames, hit): hit, a one-shot's contact second (the event's
# instant), None for a loop. Authored for player A and channel CHANNEL["A"] where it matters; the B
# variants are their mirror (dj_mirrored): the deck spot stands on the gear's centre line.
def djg_play():
    """PLAY on player A: the left hand lifts, hovers high, comes down on PLAY on the hit and bounces
    off it; a nod lands with it."""
    s = "Deck"
    return 1.0, False, [
        ready(0.0),
        dj(0.3, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA", lift=HOVER + LIFT * 2)),
        dj(0.5, s, nod=8, dip=0.08, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA")),
        dj(0.65, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA", lift=LIFT)),
        ready(1.0),
    ], 0.5


def djg_cue():
    """A CUE tap on player A."""
    s = "Deck"
    return 0.8, False, [
        ready(0.0),
        dj(0.25, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA", lift=HOVER)),
        dj(0.4, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA")),
        dj(0.5, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA", lift=LIFT)),
        ready(0.8),
    ], 0.4


def djg_mix_cue():
    """The headphone cue button of player A's channel."""
    s, c = "Deck", f"MixCue{CHANNEL['A']}"
    return 0.8, False, [
        ready(0.0),
        dj(0.25, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, lift=HOVER, pole=MIXER_POLE)),
        dj(0.4, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, pole=MIXER_POLE)),
        dj(0.5, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, lift=HOVER, pole=MIXER_POLE)),
        ready(0.8),
    ], 0.4


def djg_jog_find():
    """Jogging player A to find the cue: the left hand lands on the platter, turns it back and
    forth, and lifts off."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    keys = [ready(0.0), dj(0.25, s, left=touch(s, "JogA_Edge", lift=HOVER), **rest)]
    for t, a in ((0.4, 0), (0.6, -30), (0.8, 25), (1.0, -20), (1.2, 10)):
        keys.append(dj(t, s, left=touch(s, "JogA_Edge", jog_off(a)), nod=4 if t in (0.6, 1.0) else 0, **rest))
    keys += [dj(1.35, s, left=touch(s, "JogA_Edge", jog_off(10), lift=HOVER), **rest), ready(1.6)]
    return 1.6, False, keys, 0.4


def djg_nudge():
    """A jog nudge on player A: a quick push on the platter's near edge."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    return 0.8, False, [
        ready(0.0),
        dj(0.2, s, left=touch(s, "JogA_Edge", lift=LIFT), **rest),
        dj(0.3, s, left=touch(s, "JogA_Edge"), **rest),
        dj(0.45, s, left=touch(s, "JogA_Edge", jog_off(-25)), **rest),
        dj(0.55, s, left=touch(s, "JogA_Edge", jog_off(-25), lift=LIFT), **rest),
        ready(0.8),
    ], 0.3


def djg_fader():
    """The crossover with player A incoming: its channel's fader up (toward the room) as the
    other's comes down."""
    s, a, b = "Deck", f"Fader{CHANNEL['A']}", f"Fader{CHANNEL['B']}"
    down, up = (0.0, 0.0, FADER_TRAVEL), (0.0, 0.0, -FADER_TRAVEL)
    return 2.0, False, [
        ready(0.0),
        dj(0.4, s, left=touch(s, a, down), right=touch(s, b, up)),
        dj(0.9, s, nod=6, left=touch(s, a, (0.0, 0.0, 0.0)), right=touch(s, b, (0.0, 0.0, 0.0))),
        dj(1.4, s, left=touch(s, a, up), right=touch(s, b, down)),
        dj(1.6, s, left=touch(s, a, up, lift=LIFT), right=touch(s, b, down, lift=LIFT)),
        ready(2.0),
    ], 0.4


def low(ch):
    return f"Knob{ch}_{ROWS[1]}"


def filt(ch):
    return f"Knob{ch}_{ROWS[0]}"


def djg_eq_swap():
    """The EQ swap with player A incoming: the LOW knob of the outgoing channel turned down while
    the incoming one's comes up, leant far in over the mixer (no nod: the head stays clear of it)."""
    s, a, b = "Deck", low(CHANNEL["A"]), low(CHANNEL["B"])
    keys = [ready(0.0), dj(0.3, s, "low", left=touch(s, a, lift=LIFT), right=touch(s, b, lift=LIFT))]
    for t, k in ((0.5, 0), (0.9, 1), (1.3, 2)):
        keys.append(dj(t, s, "low", left=touch(s, a, twist(-60 * k)), right=touch(s, b, twist(60 * k))))
    keys += [dj(1.55, s, "low", left=touch(s, a, twist(-120), lift=LIFT), right=touch(s, b, twist(120), lift=LIFT)),
             ready(2.0)]
    return 2.0, False, keys, 0.5


def djg_filter():
    """A filter ride through a build (loop): both FILTER knobs of the middle channels turned slowly
    one way and back, a nod on each beat."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    keys = []
    for i, ang in enumerate((0, 40, 80, 40, 0)):
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, nod=4 if i % 2 else 0,
                       left=touch(s, a, twist(-ang)), right=touch(s, b, twist(ang))))
    return 2.0, True, keys, None


def djg_ride():
    """Idle riding between mixes (loop): the hands work the middle channels' FILTER knobs in turn, a
    small twist each, the head nodding on the beats."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    keys = []
    for i in range(5):
        la, ra = ((0, 0), (-30, 0), (0, 0), (0, 30), (0, 0))[i]
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, nod=4 if i % 2 else 0,
                       left=touch(s, a, twist(la)), right=touch(s, b, twist(ra))))
    return 2.0, True, keys, None


def djg_phones_up():
    """Headphone cue (loop): the right hand holds a cup to the ear, the head tilted into it and
    nodding on the beats; the left hand rides player A's channel's FILTER knob."""
    s, k = "Deck", filt(CHANNEL["A"])
    keys = []
    for i in range(5):
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, tilt=-10,
                       right=ear(1), left=touch(s, k, twist((0, -25, 0, 25, 0)[i]))))
    return 2.0, True, keys, None


def djg_load():
    """Loading the next track: two side steps right to the laptop (the right foot out, the left
    closing), the right hand scrolls the trackpad and taps it to load (the hit), and two steps back."""
    s = "Deck"
    step = LOAD_SHIFT / GEAR_SCALE / 2   # two steps of half Kit.ClubLife.Gear.LoadShift each
    lift = 0.25                                          # a stepping foot's lift

    def walk(t, at, moving, frac):
        """A key of the steps: the feet at `at` (left, right offsets along x), the `moving` foot
        lifted midway, the root over the feet's middle (frac of the way from the left foot)."""
        lx, rx_ = at
        lf, rf = (lx, 0, 0), (rx_, 0, 0)
        if moving == "R":
            rf = (rx_, lift, 0)
        elif moving == "L":
            lf = (lx, lift, 0)
        return dj(t, s, None, root=(lx + (rx_ - lx) * frac, -0.2, 0.1), root_rot=ZERO, waist=ZERO, lfoot=lf, rfoot=rf)
    on = dict(root=(2 * step, -0.15, 0.1), lfoot=(2 * step, 0, 0), rfoot=(2 * step, 0, 0))
    near = (0.0, 0.0, PAD_STROKE / 2)   # a scroll from the pad's centre toward the DJ and back
    return 3.0, False, [
        ready(0.0),
        walk(0.2, (0, step / 2), "R", 0.5), walk(0.35, (0, step), None, 0.5),
        walk(0.5, (step / 2, step), "L", 0.5), walk(0.65, (step, step), None, 0.5),
        walk(0.8, (step, step * 1.5), "R", 0.5), walk(0.95, (step, 2 * step), None, 0.5),
        walk(1.1, (step * 1.5, 2 * step), "L", 0.5),
        dj(1.25, s, "mid", right=touch(s, "Laptop_Pad", lift=HOVER), **on),
        dj(1.4, s, "mid", right=touch(s, "Laptop_Pad", near), **on),
        dj(1.55, s, "mid", nod=4, right=touch(s, "Laptop_Pad"), **on),
        dj(1.7, s, "mid", right=touch(s, "Laptop_Pad", lift=LIFT * 2), **on),
        dj(1.85, s, "mid", nod=4, right=touch(s, "Laptop_Pad"), **on),
        dj(2.0, s, "mid", right=touch(s, "Laptop_Pad", lift=HOVER), **on),
        walk(2.15, (step * 1.5, 2 * step), "L", 0.5), walk(2.3, (step, 2 * step), None, 0.5),
        walk(2.45, (step, step * 1.5), "R", 0.5), walk(2.6, (step, step), None, 0.5),
        walk(2.7, (step / 2, step), "L", 0.5), walk(2.8, (0, step), None, 0.5),
        walk(2.9, (0, step / 2), "R", 0.5),
        ready(3.0),
    ], 1.85


def djg_drop_bass():
    """Drop action (a): both middle channels' LOW knobs cut down through the build's last bar,
    a pull back, then twisted back full in one sharp motion on the drop (the hit), the hands
    flying up off them."""
    s, a, b = "Deck", low(CHANNEL["A"]), low(CHANNEL["B"])
    both = lambda t, ang, lift=0.0, **k: dj(t, s, "low", left=touch(s, a, twist(-ang), lift=lift),
                                            right=touch(s, b, twist(ang), lift=lift), **k)
    return 3.0, False, [
        ready(0.0),
        both(0.3, 0, LIFT),
        both(0.45, 0),
        both(1.0, 90),                            # the cut: the knobs turned down, the hands rolling outward
        both(1.8, 90),
        both(1.9, 105),                           # the wind-up: a small pull further
        both(2.0, 0),                             # the slam on the drop: turned back full in one motion
        dj(2.25, s, "near", left=touch(s, a, lift=2 * HOVER), right=touch(s, b, lift=2 * HOVER)),   # the
                                                  # follow-through: the hands fly up off the knobs, the body rising
        dj(2.6, s, left=touch(s, "JogA_Edge", lift=3 * HOVER), right=touch(s, REST_B, lift=3 * HOVER)),
        ready(3.0),
    ], 2.0


def djg_drop_slam():
    """Drop action (b): the left hand rises high over player A through the gap beat, hovers, and
    comes down on PLAY on the drop (the hit), bouncing up after it."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    return 2.0, False, [
        ready(0.0),
        dj(0.5, s, neck=(8, 0, 0), left=touch(s, "PlayA", lift=WIND, hint=arm(120, 10, 0, 40)), **rest),
        dj(1.3, s, neck=(10, 0, 0), left=touch(s, "PlayA", lift=WIND * 1.1, hint=arm(125, 10, 0, 40)), **rest),
        dj(1.5, s, nod=12, dip=0.15, left=touch(s, "PlayA"), **rest),
        dj(1.7, s, neck=(6, 0, 0), left=touch(s, "PlayA", lift=WIND / 2, hint=arm(100, 10, 0, 40)), **rest),
        ready(2.0),
    ], 1.5


def djg_drop_filter():
    """Drop action (c): both FILTER knobs ridden closed through the build, then snapped open on
    the drop (the hit), the hands flying up."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    both = lambda t, ang, lift=0.0, **k: dj(t, s, "far", left=touch(s, a, twist(-ang), lift=lift),
                                            right=touch(s, b, twist(ang), lift=lift), **k)
    return 3.0, False, [
        ready(0.0),
        both(0.3, 0, HOVER),
        both(0.45, 0),
        both(1.0, -40, nod=6, dip=0.08),
        both(1.5, -80, nod=6, dip=0.08),
        both(1.85, -110, dip=0.12),
        both(2.0, 90, nod=-6),
        dj(2.3, s, "near", neck=(10, 0, 0), root=(0, -0.05, 0.1), left=UP_V, right=UP_V),
        ready(3.0),
    ], 2.0


def djg_prep_jog_a():
    """The upcoming DJ preps player A from the south wait spot (loop, a bar), standing beside it: a
    CUE tap, the jog turned to find the cue, another CUE tap, then a headphone check, the left hand at
    the ear."""
    s = "Wait1"
    k = dict(side=BESIDE)
    cue, hover = touch(s, "CueA"), touch(s, "CueA", lift=HOVER)
    jog_hover = touch(s, "JogA_Edge", lift=HOVER)
    return 2.0, True, [
        dj(0.0, s, "mid", right=jog_hover, **k),
        dj(0.25, s, "mid", right=cue, **k),
        dj(0.4, s, "mid", right=hover, **k),
        dj(0.5, s, "mid", dip=0.1, nod=4, right=touch(s, "JogA_Edge"), **k),
        dj(0.75, s, "mid", right=touch(s, "JogA_Edge", jog_off(-35)), **k),
        dj(1.0, s, "mid", dip=0.1, nod=4, right=touch(s, "JogA_Edge", jog_off(20)), **k),
        dj(1.15, s, "mid", right=hover, **k),
        dj(1.25, s, "mid", right=cue, **k),
        dj(1.5, s, "mid", dip=0.1, nod=4, tilt=10, right=jog_hover, left=ear(-1), **k),
        dj(1.75, s, "mid", tilt=10, right=jog_hover, left=ear(-1), **k),
        dj(2.0, s, "mid", right=jog_hover, **k),
    ], None


def djg_prep_laptop():
    """The upcoming DJ browses the laptop from the north wait spot (loop): the right hand scrolls the
    trackpad (from its centre toward the DJ and back), lifts and taps it, nodding on the beats; the left
    rests on the console."""
    s = "Wait2"
    pad = lambda off=ZERO, lift=0.0: touch(s, "Laptop_Pad", off, lift=lift)
    near = (0.0, 0.0, PAD_STROKE / 2)   # the stroke stays short: the laptop is high, near the face
    return 2.0, True, [
        dj(0.0, s, "mid", right=pad()),
        dj(0.5, s, "mid", dip=0.1, nod=4, right=pad(near)),
        dj(1.0, s, "mid", dip=0.1, nod=4, right=pad()),
        dj(1.25, s, "mid", right=pad(lift=LIFT)),
        dj(1.5, s, "mid", dip=0.1, nod=4, right=pad()),
        dj(2.0, s, "mid", right=pad()),
    ], None


def djg_prep_phones_s():
    """A headphone check at the south wait spot when nothing there is free (loop): the left hand holds
    a cup to the ear, the head tilted and nodding; the right hand rests on the console."""
    s = "Wait1"
    keys = []
    for i in range(5):
        keys.append(dj(i * 0.5, s, "mid", dip=0.1 if i % 2 else 0.0, nod=4 if i % 2 else 0, tilt=10, left=ear(-1)))
    return 2.0, True, keys, None


def djg_prep_phones_n():
    """A headphone check at the north wait spot when nothing there is free (loop): the right hand
    holds a cup to the ear, the head tilted and nodding, the left arm loose."""
    keys = []
    for i in range(5):
        keys.append(with_ears(frame(i * 0.5, root=(0.0, -0.1 - (0.15 if i % 2 else 0.0), 0.0), waist=(-4, 0, 0),
                                    neck=(-4 - (8 if i % 2 else 0), 0, -10), right=ear(1)), {"right": EARCUP}))
    return 2.0, True, keys, None


# ------------------------------------------------ off the gear at the deck spot: the hype moves and the deck dances
# Authored for the deck spot at the console's edge, in the set's frame and checks: a free hand rests on the console's
# bare top (rest_hand) or is held clear, and every raised arm stays over the gear boxes.
POINT = arm(105, 15, 0, 0)       # the pointing arm: straight, a little above level, out over the console to the crowd
POINT_PUMP = arm(115, 15, 0, 5)  # the point's pump on the beat: the hand jabbed up
WAVE_HIGH = 150                  # the waving arm's raise: up in front, the hand above the head
DANCE_ARM = arm(8, 14, 0, 115)   # a dancing arm at the console: the forearm loosely up by the chest (CARRY's)


def djg_point():
    """Pointing out to the crowd over the console (loop, a bar): the right arm points out, jabbing up on each
    beat with a dip and a nod, the body turned a little toward it; the left hand rests on the console's top."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        keys.append(dj(i * 0.25, s, "up", turn=-6, dip=0.08 if on else 0.0, nod=6 if on else -2,
                       right=POINT_PUMP if on else POINT))
    return 2.0, True, keys, None


def djg_wave():
    """A wave to the crowd (loop, a bar): the right arm raised high in front, swept out and in on the beats,
    the hand flicking, the body swaying with it; the left hand rests on the console's top."""
    s = "Deck"
    keys = []
    for i in range(9):
        on, outward = i % 2 == 0, i % 4 == 0
        keys.append(dj(i * 0.25, s, "up", dip=0.08 if on else 0.0, nod=4 if on else 0, tilt=4 if outward else -2,
                       right=arm(WAVE_HIGH, 50 if outward else 15 if on else 32, 0, 30,
                                 wrist=15 if outward else -15)))
    return 2.0, True, keys, None


def djg_hands_up():
    """The post-drop celebration (ClubShake plays it once after the drop action): from the deck pose both hands
    go up in a V, three pumps up there on the dips, then back down over the decks."""
    s = "Deck"
    up = dict(left=UP_V, right=UP_V, neck=(10, 0, 0))
    pump = dict(left=arm(160, 25, 0, 20), right=arm(160, 25, 0, 20), neck=(-4, 0, 0))
    return 2.0, False, [
        ready(0.0),
        dj(0.3, s, "up", **up),
        dj(0.55, s, "up", dip=0.15, **pump),
        dj(0.8, s, "up", **up),
        dj(1.05, s, "up", dip=0.15, **pump),
        dj(1.3, s, "up", **up),
        dj(1.65, s, left=touch(s, "JogA_Edge", lift=3 * HOVER), right=touch(s, REST_B, lift=3 * HOVER)),
        ready(2.0),
    ], None


def djg_groove():
    """A head-nod groove at the console (loop, a bar): the body bouncing on each beat with a nod, the shoulders
    rocking side to side over the bar; both hands rest lightly on the console's top, off every control."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        rock = (0, 3, 0, -3)[(i // 2) % 4] if on else 0
        keys.append(dj(i * 0.25, s, "up", dip=0.12 if on else 0.0, nod=10 if on else -2, tilt=rock,
                       waist=(-4, rock, rock)))
    return 2.0, True, keys, None


def djg_sway():
    """A relaxed sway (loop, a bar): the weight to the left for two beats and to the right for two, a dip on
    each beat, the shoulders rolling with it and the head easing the other way; the forearms loosely up."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        side = (-1, -1, -1, 0, 1, 1, 1, 0, -1)[i]
        keys.append(dj(i * 0.25, s, None, root=(0.12 * side, -0.2 if on else -0.1, 0.05), root_rot=(0, 0, -2 * side),
                       waist=(-2, 6 * side, 5 * side), neck=(4 if on else 0, -4 * side, -4 * side),
                       left=arm(8, 14 + 4 * side, 0, 115 - 10 * side), right=arm(8, 14 - 4 * side, 0, 115 + 10 * side)))
    return 2.0, True, keys, None


def dj_mirror_frame(f):
    """mirror_frame, with the hands' targets and contacts mirrored too (a contact's control is
    the mirrored point: player B for A, channel CHANNELS + 1 - n for n)."""
    m = mirror_frame(f)
    if "ears" in f:
        m["ears"] = [swap_side(n) for n in f["ears"]]
    if "reach" in f:
        m["reach"] = [(swap_side(n), mirror_x(p)) for n, p in f["reach"]]
        m["aims"] = [(swap_side(n), mirror_x(p), tip) for n, p, tip in f["aims"]]
        m["contact"] = [(swap_side(n), mirror_x(p), (mirror_label(lb), mirror_x(off)))
                        for n, p, (lb, off) in f["contact"]]
    return m


def dj_mirrored(build):
    def build_mirror():
        period, loop, frames, hit = build()
        return period, loop, [dj_mirror_frame(f) for f in frames], hit
    return build_mirror


# Name -> (builder, spot). Rojo maps DJ_DIR to ServerStorage.DalbitAnims.DJ; Kit.ClubLife.Anim keys
# them by these names; DjGearTimes.luau carries their lengths and hits.
DJ_ANIMATIONS = {
    "DjgLoad": (djg_load, "Deck"),
    "DjgMixCueA": (djg_mix_cue, "Deck"), "DjgMixCueB": (dj_mirrored(djg_mix_cue), "Deck"),
    "DjgPhonesUp": (djg_phones_up, "Deck"),
    "DjgJogFindA": (djg_jog_find, "Deck"), "DjgJogFindB": (dj_mirrored(djg_jog_find), "Deck"),
    "DjgCueA": (djg_cue, "Deck"), "DjgCueB": (dj_mirrored(djg_cue), "Deck"),
    "DjgPlayA": (djg_play, "Deck"), "DjgPlayB": (dj_mirrored(djg_play), "Deck"),
    "DjgNudgeA": (djg_nudge, "Deck"), "DjgNudgeB": (dj_mirrored(djg_nudge), "Deck"),
    "DjgFaderA": (djg_fader, "Deck"), "DjgFaderB": (dj_mirrored(djg_fader), "Deck"),
    "DjgEqSwapA": (djg_eq_swap, "Deck"), "DjgEqSwapB": (dj_mirrored(djg_eq_swap), "Deck"),
    "DjgFilter": (djg_filter, "Deck"),
    "DjgRide": (djg_ride, "Deck"),
    "DjgDropBass": (djg_drop_bass, "Deck"),
    "DjgDropSlamA": (djg_drop_slam, "Deck"), "DjgDropSlamB": (dj_mirrored(djg_drop_slam), "Deck"),
    "DjgDropFilter": (djg_drop_filter, "Deck"),
    "DjgPrepJogA": (djg_prep_jog_a, "Wait1"), "DjgPrepJogB": (dj_mirrored(djg_prep_jog_a), "Wait2"),
    "DjgPrepLaptop": (djg_prep_laptop, "Wait2"),
    "DjgPrepPhonesS": (djg_prep_phones_s, "Wait1"),
    "DjgPrepPhonesN": (djg_prep_phones_n, "Wait2"),
    "DjgPoint": (djg_point, "Deck"), "DjgWave": (djg_wave, "Deck"), "DjgHandsUp": (djg_hands_up, "Deck"),
    "DjgGroove": (djg_groove, "Deck"), "DjgSway": (djg_sway, "Deck"),
}
# The loops' beats (as BEATS: the club's tempo rule plays them, DanceBeats), each dip of the body on a beat.
DJ_BEATS = {
    "DjgPhonesUp": dict(beats=4, phase=0.0), "DjgFilter": dict(beats=4, phase=0.0),
    "DjgRide": dict(beats=4, phase=0.0), "DjgPrepJogA": dict(beats=4, phase=0.0),
    "DjgPrepJogB": dict(beats=4, phase=0.0), "DjgPrepLaptop": dict(beats=4, phase=0.0),
    "DjgPrepPhonesS": dict(beats=4, phase=0.0), "DjgPrepPhonesN": dict(beats=4, phase=0.0),
    "DjgPoint": dict(beats=4, phase=0.0), "DjgWave": dict(beats=4, phase=0.0),
    "DjgGroove": dict(beats=4, phase=0.0), "DjgSway": dict(beats=4, phase=0.0),
}
# One-shots that touch no gear: no contact, so no hit (DjgHandsUp: ClubShake plays it after the drop action ends)
HITLESS = {"DjgHandsUp"}
assert all(DJ_ANIMATIONS[n][1] in GEAR["spots"] for n in DJ_ANIMATIONS)
assert abs(GEAR["spots"]["Deck"][1] - GEAR["site"][1]) < 1e-9, "the deck spot is off the gear's centre line: the B mirrors would miss"


def shoulder_of(world, side):
    """This side's shoulder pivot."""
    Rw, pw = world["waist"]
    s = 1 if side == "Right" else -1
    return add(pw, app(Rw, (s * SHOULDER[0], SHOULDER[1], SHOULDER[2])))


FULL_REACH = UPPER_ARM + norm(WRIST) + 2 * norm(HAND)   # shoulder pivot to fingertip, the arm straight


def check_gear(name, spot, frames, hit, loop):
    """The DJ set's own checks: each contact's fingertip within TOUCH_TOL (world studs) of its control's
    point (the contact's label and offset, recomputed from the export: a mirrored animation is checked
    against its own player's points); every other aimed hand within REACH_TOLERANCE of its aim; a
    one-shot's hit on a keyframe with a contact; a hand holding a cup to the ear within EAR_REACH of it;
    DjgLoad's root travel Kit.ClubLife.Gear.LoadShift; along the path, the forearms and hands out of the
    desk and gear boxes and the torso and head out of them too."""
    errs = []
    boxes = GEAR_BOX[spot]
    worst_touch, worst_stretch, worst_clear, worst_ear = 0.0, 0.0, 9.0, 0.0
    for f in frames:
        w = fk(f["pose"])
        for side, target, (label, off) in f.get("contact", ()):
            want = add(gear_point(label, spot), off)
            if norm(sub(want, target)) > 1e-6:
                errs.append(f"t={f['t']}: the {side} contact's target is off {label}")
            pe, pwr, ph = w[side + "Arm"]
            miss = norm(sub(fingertip(pwr, ph), want)) * GEAR_SCALE
            worst_touch = max(worst_touch, miss)
            if miss > TOUCH_TOL:
                errs.append(f"t={f['t']}: {side} fingertip {miss:.3f} from {label}")
            worst_stretch = max(worst_stretch, norm(sub(want, shoulder_of(w, side))) / FULL_REACH)
        for side in f.get("ears", ()):
            Rn, pn = w["neck"]
            s = 1 if side == "Right" else -1
            cup = norm(sub(w[side + "Arm"][2], add(pn, app(Rn, (s * EAR[0], EAR[1], EAR[2])))))
            worst_ear = max(worst_ear, cup)
            if cup > EAR_REACH:
                errs.append(f"t={f['t']}: {side} hand {cup:.2f} from the headphone cup")
        for side, target, tip in f.get("aims", ()):
            if tip:
                continue
            miss = norm(sub(w[side + "Arm"][2], target))
            if miss > REACH_TOLERANCE:
                errs.append(f"t={f['t']}: {side} hand {miss:.2f} from its aim")
    if name == "DjgLoad":
        travel = max(abs(f["pose"]["LowerTorso"][1][0]) for f in frames) * GEAR_SCALE
        if abs(travel - LOAD_SHIFT) > 1e-6:
            errs.append(f"the side step travels {travel:.3f}, not Kit.ClubLife.Gear.LoadShift {LOAD_SHIFT}")
    if hit is not None:
        at = [f for f in frames if abs(f["t"] - hit) < 1e-9]
        if not at or not at[0].get("contact"):
            errs.append(f"hit {hit} is not a keyframe with a contact")
        if not on_frame(hit):
            errs.append(f"hit {hit} is not on a {FPS} fps frame")
    elif not loop and name not in HITLESS:
        errs.append("a one-shot without a hit")
    for i in range(len(frames) - 1):
        for step in range(9):
            ws = fk(interpolate(frames[i]["pose"], frames[i + 1]["pose"], step / 8))
            span = f"t={frames[i]['t']}->{frames[i + 1]['t']}"
            for side, _ in SIDES:
                pe, pwr, ph = ws[side + "Arm"]
                for p in arm_points(pe, pwr, ph):
                    for on, fr, c, h in boxes:
                        d = box_distance(p, ws[fr], c, h)
                        worst_clear = min(worst_clear, d)
                        if d < -1e-6:
                            errs.append(f"{span}: {side} forearm/hand inside the {on}")
            for fr, c, h in BODY_BOXES[1:]:
                for p in box_corners(ws[fr], c, h):
                    for on, ofr, oc, oh in boxes:
                        if box_distance(p, ws[ofr], oc, oh) < 0:
                            errs.append(f"{span}: the {fr} box enters the {on}")
    info = f"touch {worst_touch:.3f}, stretch {worst_stretch:.2f}, gear clearance {worst_clear:.2f}"
    if worst_ear:
        info += f", hand-to-cup {worst_ear:.2f}"
    return sorted(set(errs)), info, worst_touch, worst_stretch


DJ_GEAR_TIMES = os.path.join(REPO, "studio", "club", "client", "DjGearTimes.luau")


def dj_gear_times_luau(meta):
    lines = ["--!strict",
             "-- DjGearTimes: generated by studio/anim/build_anims.py from its DJ_ANIMATIONS; never edit by hand,",
             "-- change the data there and re-run it. For each DJ gear animation (brief 18 item 52): length, its",
             "-- seconds as authored; hit, a one-shot's contact second (start it at the event's time minus hit, so the",
             "-- hand lands on the event); loop; beats, a loop's beats at the authored 120 BPM (DanceBeats has its",
             "-- phase, for the club's tempo rule).",
             "export type Time = { length: number, hit: number?, loop: boolean, beats: number? }",
             "local times: { [string]: Time } = {"]
    for name in DJ_ANIMATIONS:
        length, loop, hit = meta[name]
        h = "nil" if hit is None else num(hit)
        b = DJ_BEATS[name]["beats"] if name in DJ_BEATS else "nil"
        lines.append(f"\t{name} = {{ length = {num(length)}, hit = {h}, loop = {'true' if loop else 'false'},"
                     f" beats = {b} }},")
    return "\n".join(lines + ["}", "return table.freeze(times) :: { [string]: Time }", ""])


def build_dj(periods):
    """Builds, checks and writes DJ_ANIMATIONS and DjGearTimes.luau; their loops' periods go in periods for
    DanceBeats. Cross-checks Kit: the one-shots are Kit.ClubLife.GearOnce, the loops have HardCycle entries
    of their beats and are in BounceSkip. Returns whether a check failed."""
    os.makedirs(DJ_DIR, exist_ok=True)
    failed, meta = False, {}
    kit = GEAR["gear"]
    once = {n for n in DJ_ANIMATIONS if n not in DJ_BEATS}
    if once != set(kit["Once"]):
        print(f"Kit.ClubLife.GearOnce differs from the DJ one-shots: {sorted(once ^ set(kit['Once']))}  FAIL")
        failed = True
    for name, entry in DJ_BEATS.items():
        if kit["HardCycle"].get(name) != entry["beats"] or name not in kit["BounceSkip"]:
            print(f"{name}: Kit.ClubLife.HardCycle is not its {entry['beats']} beats, or it is not in BounceSkip  FAIL")
            failed = True
    worst = {}
    for name, (build, spot) in DJ_ANIMATIONS.items():
        period, loop, frames, hit = build()
        meta[name] = (period, loop, hit)
        errs, info = check(name, period, loop, frames)
        gerrs, ginfo, touch_err, stretch = check_gear(name, spot, frames, hit, loop)
        errs += gerrs
        info += ", " + ginfo
        worst[name] = (touch_err, stretch)
        if loop:
            periods[name] = period
            beat_errs, base = check_beats(name, period, loop, frames, DJ_BEATS)
            errs += beat_errs
            if base is not None:
                info += f", {DJ_BEATS[name]['beats']} beats at {base:g} BPM"
        else:
            info += f", hit {hit:g}" if hit is not None else ", no hit"
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {spot}, {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(DJ_DIR, name, loop, frames)
    print(f"DJ set: worst fingertip miss {max(t for t, _ in worst.values()):.3f} studs (TouchTol {TOUCH_TOL}),"
          f" worst stretch {max(s for _, s in worst.values()):.2f} of the arm")
    with open(DJ_GEAR_TIMES, "w", encoding="utf-8") as fh:
        fh.write(dj_gear_times_luau(meta))
    return failed
