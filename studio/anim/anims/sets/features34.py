"""The brief 34 features34 set (FEATURES34_ANIMATIONS, written to out/features34); build_features34 builds, checks
and writes it.
"""
import math
import os

from ..emit import FEATURES34_DIR, write_animation
from ..npc import (
    check_npc, COUNTER_EDGE_Z, HEAD_HALF, LEFT_ARM, LIMB_HALF, ON_TOP, REST, SEATED_LEGS, stand, upper, UPPER_BODY,
    work, WORK_Y,
)
from ..rig import add, app, arm, check, fk, frame, HIP_X, mul, Reach, rx, ry, SIDES, solve_arm, THIGH, ZERO
from .celeb import COUNTER_REST, ELBOW_OUT_FREE, HANDS_SIDE_BY_SIDE, RIGHT_ARM, tag, WHOLE_BODY
from .dining import TORSO_HEAD

# ---------------------------------------------------------------- brief 34: the features34 set
# Nine animations for brief 34's area features (docs/prompts/34-area-features.md, "Uploads"), written to
# out/features34 (Rojo: ServerStorage.DalbitAnims.features34; the user named the folder), each from its owner's
# motion spec: the seated poses a player picks at any seat (SeatLeanBack, SeatCrossLegs, SeatChinRest,
# SeatArmOverBack), the glowstick throw (OverarmThrow, with a "Release" KeyframeMarker the runtime spawns the
# glowstick on) and the street and griddle moves (UmbrellaWalk, HandOverHeadWalk, GuitarStrum, GriddleFlip). The
# upper-body ones are built like the 6a set (upper(): only their keys are keyed, so Roblox's sit, idle and walk keep
# every other joint) and pass check_npc; GuitarStrum keys the whole body (frame(), the club check). Held props (the
# umbrella, the guitar, the spatula) are welded by their owners' runtimes, not keyed.
#
# The seated poses are held loops with a slow breath, frame 0 already at the pose (the runtime fades into it). They
# sit in the 6a set's seated fit (SEATED_LEGS, from SEATED_CHIN and SEAT_HIP) with no furniture, so they read at any
# seat, at a table or not.
SEAT_LOOP = 4.0            # a seated pose's loop: one slow breath
SEAT_BREATH = 1.5          # the breath: the chest pitched back this far on the in-breath and forward on the out-breath
SEAT_BREATH_HEAD = -1.0    # the head's counter-pitch per degree of breath, so the gaze stays level
LAP_ARM = arm(15, 5, 0, 40)            # a hand relaxed on the lap or thigh (SeatLeanBack, SeatArmOverBack's right)
LEAN_BACK_WAIST = (15, 0, 0)           # SeatLeanBack: the slouch, the waist pitched back
LEAN_BACK_NECK = (-8, 0, 0)            # the head forward, the gaze kept level
CROSS_HIP_FLEX = 110       # SeatCrossLegs: the right hip's flexion (the sit's 90 and 20 more)
CROSS_HIP_IN = 20          # the right thigh turned in toward the midline, over the left knee
CROSS_HIP_TURN = -20       # the right thigh's roll about its own length, swinging the shin across toward the left
CROSS_KNEE = 50            # the right knee's bend: the shin angles forward and down across the left knee
CROSS_FOOT = -15           # the right foot relaxed, its toe pointed down (plantar)
CROSS_HANDS_HINT = arm(30, -10, -20, 60)   # both hands resting on the crossed right knee, side by side
CROSS_HANDS_AHEAD = -0.45  # their centres this far forward of the knee pivot: on the knee's top, at its front
CHIN_WAIST = (-10, 0, 0)               # SeatChinRest: leaning forward
CHIN_NECK = (-8, 0, -8)                # the head tilted forward and rolled toward the right hand
CHIN_FIST = (0.25, -0.3, -(HEAD_HALF[2] + ON_TOP))   # neck frame: the fist under the chin, in front of the chest
CHIN_HINT = arm(60, -10, 0, 140)       # the chin hand's arm: forward and up, the elbow bent tight
CHIN_TABLE_ARM = arm(40, 5, 0, 80)     # the left forearm lying forward, as on a table's edge
OVER_BACK_WAIST = (8, 15, 0)           # SeatArmOverBack: leaning back and twisted toward the left
OVER_BACK_ARM = arm(-60, 50, -90, 60)  # the left arm out to the side and back over the chair back (the spec's abduct ~70,
                                       # extend ~30, in arm()'s order), turned so the bent forearm hangs behind the back
# OverarmThrow (once, 0.9 s; keys the upper body, so it plays over a walk or a dance).
THROW_LENGTH = 0.9
THROW_WINDUP_T = 0.25
THROW_RELEASE_T = 0.45     # the "Release" marker: the glowstick leaves the hand
THROW_FOLLOW_T = 0.7
THROW_MARKER = "Release"
THROW_WINDUP_WAIST = (0, -20, 0)       # the torso twisted right
THROW_WINDUP_NECK = (0, 15, 0)         # the head kept toward the throw
THROW_WINDUP_RIGHT = arm(150, 15, -30, 90)   # the upper arm raised up and back, the hand by the ear
THROW_WINDUP_LEFT = arm(80, 10, 0, 20)       # the left arm forward at chest height
THROW_RELEASE_WAIST = (0, 15, 0)       # the torso twisted left
THROW_RELEASE_NECK = (0, -10, 0)
THROW_RELEASE_RIGHT = arm(130, 0, 0, 5)      # the arm straight, forward and 40 degrees above level
THROW_RELEASE_LEFT = arm(-30, 40, 0, 15)     # the left arm swept back to the side
THROW_FOLLOW_WAIST = (-10, 10, 0)      # the torso following through, forward
THROW_FOLLOW_NECK = (-5, -5, 0)
THROW_FOLLOW_RIGHT = Reach("root", (0.1, 0.45, -1.45), arm(35, -30, 0, 15))   # the arm swung down and across: the
                           # hand in front of the belly's middle, as far toward the left hip as the block arm goes
                           # past the torso (solved, then held as angles: the aim, not a contact)
THROW_FOLLOW_LEFT = arm(-15, 25, 0, 15)
THROW_INTO_RELEASE = ("Cubic", "In")   # the wind-up's easing into the release: slow off the cock, fast at the release
THROW_INTO_FOLLOW = ("Cubic", "Out")   # the release's easing into the follow-through (the spec's Quad Out:
                                       # Enum.PoseEasingStyle has no Quad, Cubic Out is its nearest)
# UmbrellaWalk (loop 2 s; keys the right arm and the UpperTorso over the default walk).
UMBRELLA_LOOP = 2.0
UMBRELLA_ARM = arm(50, -10, 0, 90)     # the upper arm forward and a little in, the forearm up: the fist in front of
                                       # the shoulder, at its height
UMBRELLA_WRIST = 45                    # the wrist turned so the fist's long axis (the pole) stands vertical
UMBRELLA_BOB = 3                       # the shoulder's bob, twice a loop
UMBRELLA_WAIST = (-3, 0, 0)            # a slight lean forward under the umbrella
# HandOverHeadWalk (loop 0.8 s; keys the left arm, the head and the UpperTorso over the default walk).
HEAD_COVER_LOOP = 0.8
HEAD_COVER_HAND = (0.0, 2 * HEAD_HALF[1] + ON_TOP, 0.0)   # neck frame: the aim, the palm over the crown's middle;
                           # the block arm reaches the crown's left side (solved, then held as angles)
HEAD_COVER_HINT = arm(150, -10, 0, 100)                  # the arm raised up and a little forward, the elbow bent
HEAD_COVER_POLE = (0.4, 0.6, -0.4)     # its elbow drawn up, out and forward of the shoulder
HEAD_COVER_WRIST = 60                  # the hand tipped in over the crown, palm down
HEAD_COVER_BOB = 4                     # the arm's bob in step with the walk, twice a loop
HEAD_COVER_NECK = (-10, 0, 0)          # the head ducked
HEAD_COVER_WAIST = (-8, 0, 0)          # the body leaning forward into the rain
# GuitarStrum (loop 2 s; whole body, standing; four strums, 0.5 s each).
STRUM_LOOP = 2.0
STRUM = 0.5                # one strum: down on its first half, up on its second
STRUM_KEY = STRUM / 2      # keys every half strum
STRUM_NECK_HAND = arm(40, 30, 0, 60)   # the left hand out at the guitar's neck
CHORD_WRIST = (-10, 5)     # the left wrist's two chords, changing every 1.0 s
STRUM_ARM = arm(25, 15, -60, 80)       # the right forearm across the body over the sound hole
STRUM_DEPTH = 20           # the right forearm and hand rock down this far on each strum
STRUM_NOD = -5             # the head's nod, once per strum pair
STRUM_SWAY = 2             # the hips' roll as the weight shifts foot to foot, once over the loop
# GriddleFlip (once, 1.6 s; standing at the griddle, upper body only).
FLIP_LENGTH = 1.6
FLIP_WINDUP_T = 0.4
FLIP_FLICK_T = 0.7
FLIP_HOLD_T = 1.1
FLIP_WATCH_T = (FLIP_FLICK_T + FLIP_HOLD_T) / 2   # the head up, watching the flip at the top of the hold
SPATULA_HOVER = 0.3        # the spatula's hand this far over the griddle: room for the wind-up's dip
GRIDDLE_SPATULA = (0.8, WORK_Y + SPATULA_HOVER, COUNTER_EDGE_Z - 0.85)   # the spatula's hand over Cook's spot
GRIDDLE_HINT = arm(40, 5, 0, 70)
GRIDDLE_WRIST = -10
GRIDDLE_WAIST = (-3, 0, 0)             # looking down at the griddle (Cook's)
GRIDDLE_NECK = (-25, 0, 0)
FLIP_WINDUP = (-15, -15)   # the wind-up: the elbow and the wrist lowered (degrees)
FLIP_FLICK = (30, 40)      # the flick: the elbow and the wrist raised from the rest
FLIP_WATCH = 10            # the head up from the griddle, watching


def solved(f, side, reach):
    """The arm() spec a Reach solves to on keyframe f's trunk (upper()'s solve), so a move can add angle deltas to it."""
    trunk = fk(f["pose"])
    Rf, pf = trunk[reach.frame]
    target = add(pf, app(Rf, reach.point))
    return solve_arm(side, target, f["pose"], reach.hint, reach.wrist, f["obstacles"], reach.pole)


def nudge(spec, flex=0.0, elbow=0.0, wrist=0.0):
    """An arm() spec with its shoulder flexion, elbow and wrist turned further by these degrees."""
    f, o, e, el, w = spec
    return arm(f + flex, o, e, el + elbow, w + wrist)


def seat_key(t, breath, waist, neck, **k):
    """A seated pose's keyframe at the breath's phase (-1..1): the chest and the head's counter."""
    return upper(t, SEATED_LEGS, (), waist=add(waist, (SEAT_BREATH * breath, 0.0, 0.0)),
                 neck=add(neck, (SEAT_BREATH * SEAT_BREATH_HEAD * breath, 0.0, 0.0)), **k)


def seat_loop(waist, neck, finish=None, **k):
    """A held seated pose breathing once over SEAT_LOOP: in, out, back. finish edits each key (SeatCrossLegs' legs)."""
    quarter = SEAT_LOOP / 4
    keys = [seat_key(i * quarter, b, waist, neck, **k) for i, b in enumerate((0, 1, 0, -1, 0))]
    return SEAT_LOOP, True, [finish(f) if finish is not None else f for f in keys]


def seat_lean_back():
    """Seated loop: a slouch, the waist pitched back, the head forward to keep the gaze level, both hands relaxed on
    the thighs."""
    return seat_loop(LEAN_BACK_WAIST, LEAN_BACK_NECK, left=LAP_ARM, right=LAP_ARM)


CROSS_HIP = mul(mul(ry(CROSS_HIP_IN), rx(CROSS_HIP_FLEX)), ry(CROSS_HIP_TURN))
CROSS_KNEE_AT = add((HIP_X, 0.0, 0.0), app(CROSS_HIP, (0.0, -THIGH, 0.0)))   # root frame: the crossed right knee


def crossed(f):
    """A seated key with the right leg crossed over the left knee (the left keeps the sit's turns)."""
    f["pose"]["RightUpperLeg"] = (CROSS_HIP, ZERO)
    f["pose"]["RightLowerLeg"] = (rx(-CROSS_KNEE), ZERO)
    f["pose"]["RightFoot"] = (rx(CROSS_FOOT), ZERO)
    return f


def seat_cross_legs():
    """Seated loop: the right leg crossed over the left knee, the torso upright, both hands resting on the right
    knee side by side."""
    on_knee = add(CROSS_KNEE_AT, (0.0, LIMB_HALF + ON_TOP, CROSS_HANDS_AHEAD))
    right = Reach("root", add(on_knee, (HANDS_SIDE_BY_SIDE / 2, 0.0, 0.0)), CROSS_HANDS_HINT)
    left = Reach("root", add(on_knee, (-HANDS_SIDE_BY_SIDE / 2, 0.0, 0.0)), CROSS_HANDS_HINT)
    return seat_loop(ZERO, ZERO, finish=crossed, lift="touch", left=left, right=right)


def seat_chin_rest():
    """Seated loop: leaning forward, the right fist under the chin, the head tipped onto it; the left forearm lying
    forward as on a table's edge."""
    return seat_loop(CHIN_WAIST, CHIN_NECK, lift="touch", left=CHIN_TABLE_ARM,
                     right=Reach("neck", CHIN_FIST, CHIN_HINT))


def seat_arm_over_back():
    """Seated loop: the left arm hooked over the chair back, the forearm hanging behind it, the torso turned toward
    it and leaning back; the right hand on the lap."""
    return seat_loop(OVER_BACK_WAIST, ZERO, left=OVER_BACK_ARM, right=LAP_ARM)


def overarm_throw():
    """Once-off, upper body: an overarm throw. From the standing rest, the arm cocks back by the ear with the torso
    twisted right, whips forward and up to the release (the "Release" marker) as the torso turns left, follows
    through down across the body, and settles back to rest."""
    return THROW_LENGTH, False, [
        stand(0.0),
        tag(stand(THROW_WINDUP_T, waist=THROW_WINDUP_WAIST, neck=THROW_WINDUP_NECK, left=THROW_WINDUP_LEFT,
                  right=THROW_WINDUP_RIGHT, lift="raised"), out_max=ELBOW_OUT_FREE, ease=THROW_INTO_RELEASE),
        tag(stand(THROW_RELEASE_T, waist=THROW_RELEASE_WAIST, neck=THROW_RELEASE_NECK, left=THROW_RELEASE_LEFT,
                  right=THROW_RELEASE_RIGHT, lift="raised"), out_max=ELBOW_OUT_FREE, ease=THROW_INTO_FOLLOW,
            markers=(THROW_MARKER,)),
        tag(stand(THROW_FOLLOW_T, waist=THROW_FOLLOW_WAIST, neck=THROW_FOLLOW_NECK, left=THROW_FOLLOW_LEFT,
                  right=solved(stand(THROW_FOLLOW_T, waist=THROW_FOLLOW_WAIST), 1, THROW_FOLLOW_RIGHT), lift="touch"),
            out_max=ELBOW_OUT_FREE),
        stand(THROW_LENGTH),
    ]


def umbrella_walk():
    """Walking loop, keys the right arm and the UpperTorso: an umbrella's pole held upright in the fist in front of the
    chest at shoulder height, a slight lean, the shoulder bobbing twice a loop with the steps."""
    def held(t, bob):
        return stand(t, waist=UMBRELLA_WAIST, right=nudge(UMBRELLA_ARM, flex=bob, wrist=UMBRELLA_WRIST - bob))
    quarter = UMBRELLA_LOOP / 4
    return UMBRELLA_LOOP, True, [held(i * quarter, b) for i, b in enumerate((0, UMBRELLA_BOB, 0, UMBRELLA_BOB, 0))]


def hand_over_head_walk():
    """Walking loop, keys the left arm, the head and the UpperTorso: ducking through the rain, the left palm flat over
    the crown, the arm bobbing in step (two steps a loop); the right arm swings with the walk."""
    base = stand(0.0, waist=HEAD_COVER_WAIST, neck=HEAD_COVER_NECK)
    cover = solved(base, -1, Reach("neck", HEAD_COVER_HAND, HEAD_COVER_HINT, wrist=HEAD_COVER_WRIST,
                                   pole=HEAD_COVER_POLE))

    def held(t, bob):
        return tag(stand(t, waist=HEAD_COVER_WAIST, neck=HEAD_COVER_NECK, left=nudge(cover, flex=bob), lift="raised"),
                   out_max=ELBOW_OUT_FREE)
    quarter = HEAD_COVER_LOOP / 4
    return HEAD_COVER_LOOP, True, [held(i * quarter, b)
                                   for i, b in enumerate((0, HEAD_COVER_BOB, 0, HEAD_COVER_BOB, 0))]


def guitar_strum():
    """Standing loop, whole body: strumming a guitar. Four strums, the right forearm and hand rocking down and up over
    the sound hole; the left hand on the neck, its wrist changing chord every 1.0 s; a nod every strum pair and the
    weight shifting slowly from foot to foot."""
    keys = []
    steps = round(STRUM_LOOP / STRUM_KEY)
    for i in range(steps + 1):
        t = i * STRUM_KEY
        down = i % 2
        pair = (t % (2 * STRUM)) / (2 * STRUM)                 # 0..1 through the strum pair
        chord = CHORD_WRIST[int(t // (2 * STRUM)) % len(CHORD_WRIST)]
        keys.append(frame(t, root_rot=(0.0, 0.0, STRUM_SWAY * math.sin(2 * math.pi * t / STRUM_LOOP)),
                          neck=(STRUM_NOD * math.sin(math.pi * pair), 0.0, 0.0),
                          left=nudge(STRUM_NECK_HAND, wrist=chord),
                          right=nudge(STRUM_ARM, elbow=-STRUM_DEPTH * down, wrist=-STRUM_DEPTH * down)))
    return STRUM_LOOP, True, keys


def griddle_rest(t, **k):
    """GriddleFlip's rest at the griddle: looking down at it, the spatula's hand on it and the left hand on its edge."""
    k.setdefault("left", COUNTER_REST)
    return work(t, waist=GRIDDLE_WAIST, **k)


def griddle_hand():
    """The spatula's arm at GriddleFlip's rest: the hand on the griddle (Cook's spot), solved on the rest's trunk."""
    return solved(griddle_rest(0.0, neck=GRIDDLE_NECK), 1, Reach("root", GRIDDLE_SPATULA, GRIDDLE_HINT,
                                                                  wrist=GRIDDLE_WRIST))


def griddle_flip():
    """Once-off at the griddle, upper body: the spatula's hand dips, flicks up to flip, holds as the head comes up to
    watch the piece and back down, then returns to the rest; the left hand stays on the griddle's edge."""
    rest = griddle_hand()
    windup = nudge(rest, elbow=FLIP_WINDUP[0], wrist=FLIP_WINDUP[1])
    flick = nudge(rest, elbow=FLIP_FLICK[0], wrist=FLIP_FLICK[1])
    watch = add(GRIDDLE_NECK, (FLIP_WATCH, 0.0, 0.0))
    return FLIP_LENGTH, False, [
        griddle_rest(0.0, neck=GRIDDLE_NECK, right=rest),
        griddle_rest(FLIP_WINDUP_T, neck=GRIDDLE_NECK, right=windup),
        griddle_rest(FLIP_FLICK_T, neck=GRIDDLE_NECK, right=flick, lift="raised"),
        griddle_rest(FLIP_WATCH_T, neck=watch, right=flick, lift="raised"),
        griddle_rest(FLIP_HOLD_T, neck=GRIDDLE_NECK, right=flick, lift="raised"),
        griddle_rest(FLIP_LENGTH, neck=GRIDDLE_NECK, right=rest),
    ]


LEGS = tuple(n + p for n, _ in SIDES for p in ("UpperLeg", "LowerLeg", "Foot"))

# Name -> (builder, body, keyed poses). body: "seated" or "standing" (upper(), check_npc; a once-off starts and ends
# at its rest), "griddle" (upper() at the work top, check_npc; its rest is griddle_rest) or "whole" (frame(), the club
# check; every pose keyed). Names are final: the owners' scripts key the uploaded ids by them.
FEATURES34_ANIMATIONS = {
    "SeatLeanBack": (seat_lean_back, "seated", UPPER_BODY),
    "SeatCrossLegs": (seat_cross_legs, "seated", UPPER_BODY + LEGS),
    "SeatChinRest": (seat_chin_rest, "seated", UPPER_BODY),
    "SeatArmOverBack": (seat_arm_over_back, "seated", UPPER_BODY),
    "OverarmThrow": (overarm_throw, "standing", UPPER_BODY),
    "UmbrellaWalk": (umbrella_walk, "standing", ("UpperTorso",) + RIGHT_ARM),
    "HandOverHeadWalk": (hand_over_head_walk, "standing", TORSO_HEAD + LEFT_ARM),
    "GuitarStrum": (guitar_strum, "whole", WHOLE_BODY),
    "GriddleFlip": (griddle_flip, "griddle", UPPER_BODY),
}


# The set's rest keyframes: the 6a set's, and the griddle's (a once-off GriddleFlip starts and ends there).
FEATURES34_REST = {**REST, "griddle": lambda: griddle_rest(0.0, neck=GRIDDLE_NECK, right=griddle_hand())}


def build_features34():
    """Builds, checks and writes FEATURES34_ANIMATIONS into FEATURES34_DIR. Returns whether a check failed."""
    os.makedirs(FEATURES34_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in FEATURES34_ANIMATIONS.items():
        period, loop, frames = build()
        if body == "whole":
            errs, info = check(name, period, loop, frames)
        else:
            errs, info = check_npc(name, body, keys, period, loop, frames, FEATURES34_REST)
        marks = [f"{m} {f['t']:g}s" for f in frames for m in f.get("markers", ())]
        if marks:
            info += ", marker " + ", ".join(marks)
        status = "ok" if not errs else "FAIL"
        print(f"{name:16s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(FEATURES34_DIR, name, loop, frames, None if body == "whole" else set(keys))
    return failed
