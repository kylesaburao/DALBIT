"""The phase 6b3 Dining set (DINING_ANIMATIONS, written to out/Dining); build_dining builds, checks and writes it."""
import math
import os

from ..emit import DINING_DIR, write_animation
from ..npc import (
    check_npc, CHOPSTICKS_AT_LIPS, GLASS, GRILL_HAND, LEFT_ARM, MOUTH, SHOULDER_Y, sit, STAND_HIP, TABLE_EDGE_Z,
    UPPER_BODY,
)
from ..rig import add, arm, check, FOOT_HALF, FPS, frame, LEG, MIRROR_X, mirror_x, mul, Reach, swap_side, ZERO
from .celeb import RIGHT_ARM, WHOLE_BODY
from .food import LEFT_EDGE
from ..sources import kit_constant, kit_expression

# ---------------------------------------------------------------- 6b3: the Dining set
# Ten animations for 6b3 (docs/prompts/31-6b3-hand-eating.md, 6b3-G; brief 22 item 43), written to out/Dining (Rojo:
# ServerStorage.DalbitAnims.Dining): the tipsy looks (a hiccup, a chaser's relief, an idle sway, a wobbly walk), the
# toast and a swig for whatever the hand holds (each with a LEFT-HANDED mirror), and the NPC diner's missing moves
# (feeding a tablemate, spooning stew). The upper-body ones are built like the 6a set (upper(): only their keys are
# keyed) in its seated fit and pass check_npc. The player's IK arm (6b3-A) owns the hand-side UpperArm, LowerArm and
# Hand while the hand is active, so the tipsy looks key only the UpperTorso and Head, and ToastRaise and Swig (the
# hand side's arm) play with the IK paused for their length. WobblyWalk keys the whole body (frame(), the club
# check): it replaces the walk, in place (the HumanoidRootPart does not move), its planted foot sliding back at
# the default walk's stride speed at rate 1 (WALK_STRIDE), so the runtime plays it at the rate the walk would play.
STRIDE_HIP = kit_constant("StrideHipHeight")
WALK_STRIDE = kit_expression("WalkStride") * STAND_HIP / STRIDE_HIP   # studs a second the default walk covers
                           # at rate 1 on this rig (Kit.ClubLife.WalkStride on a rig of StrideHipHeight, scaled to
                           # STAND_HIP): WobblyWalk's planted foot slides back this fast, so the runtime's
                           # speed / (WalkStride * height scale) rate fits it as it fits the default walk
WOBBLY_CYCLE = kit_constant("Cycle")   # Kit.Food.Tipsy.Walk.Cycle: seconds of
                           # one stride (a step of each foot) at rate 1, each foot planted for half of it
WOBBLY_STEP = WALK_STRIDE * WOBBLY_CYCLE / 2   # studs a planted foot slides back over its half cycle
WOBBLY_DIP = -0.34         # the Root's height under the spot: knees bent, so the long step stays within the leg's reach
WOBBLY_BOB = 0.04          # its dip on each foot's landing
WOBBLY_LIFT = 0.25         # a swinging foot's rise at mid-swing
WOBBLY_LURCH = 0.12        # the body's sideways lurch, right over the first stride and left over the second
WOBBLY_LANDINGS = {"Right": (0.1, -0.05), "Left": (0.05, -0.1)}   # each foot's sideways landing, per stride: both
                           # feet land a little right, then a little left, under the lurch
WOBBLY_PUSH = (0.35, 0.75)  # the share of a foot's cycle (0: it lands) over which its heel rises and its toe points down,
                           # from late in its plant to mid-swing: the push off the toe
WOBBLY_TOE = -30           # the foot's pitch at the push's height (degrees; - points the toe down)
WOBBLY_KEY_FRAMES = 3      # keyed every 3 frames with linear easing, so a planted foot slides back evenly
STRIDE_TOL = 0.05          # studs a second a planted foot's slide may differ from WALK_STRIDE between keys
HOP = 0.1                  # HiccupHop: the upper body's jump at the Waist (studs)
SWIG_LIPS = (0.3, MOUTH[1] - 0.1, MOUTH[2] - 0.5)     # Swig, neck frame: the hand round the bottle, its mouth at the
                           # lips; with the head tipped back the hand stands above them, the bottle tipped up
SWIG_LEVEL = (0.3, MOUTH[1] - 0.2, MOUTH[2] - 0.6)    # the bottle level, coming up to the lips and going down
TOAST_RAISED = (0.3, SHOULDER_Y - 0.05, TABLE_EDGE_Z - 0.25)   # ToastRaise: the hand toward the table's centre
                           # (6a's Toast's raise)
TOAST_TAP = (0.0, -0.08, -0.12)
TABLE_LEAD = add(GLASS, (0.0, 0.3, 0.0))   # a lead key's hand: over the table's edge where a glass stands   # the tap: the held thing down and in toward the others'
FEED_REACH = (-0.35, 1.85, -1.5)   # FeedTablemate, root frame: the chopsticks offered at mouth height, in front and to
                           # the left; the neighbour (SEAT_PITCH away) leans in to meet them
CUP_UNDER = (-0.1, -0.4, 0.05)   # the left hand cupped under the bite (FeedTablemate) or the spoon (SpoonStew)
POT = (0.3, GRILL_HAND[1], GRILL_HAND[2] + 0.1)    # SpoonStew: the spoon's hand over the pot at the table's centre
                           # (the grill's place; the pot is not modelled as an obstacle, as the grill is not)


def tipsy_rest(t, **k):
    """A seated key of the tipsy looks: only the waist and neck move (no arms keyed)."""
    return sit(t, **k)


def hiccup_hop():
    """Once-off, keys the UpperTorso and Head: a hiccup, the shoulders jumping up with a small catch of the
    breath, the head jerking back, then settling."""
    return 0.8, False, [
        tipsy_rest(0.0),
        tipsy_rest(0.1, hop=HOP, waist=(4, 0, 0), neck=(12, 0, 0)),
        tipsy_rest(0.2, hop=0.0, waist=(-2, 0, 0), neck=(-5, 0, 0)),
        tipsy_rest(0.35, hop=HOP / 3, waist=(1, 0, 0), neck=(3, 0, 0)),
        tipsy_rest(0.55, waist=(-1, 0, 0), neck=(-2, 0, 0)),
        tipsy_rest(0.8),
    ]


def chaser_relief():
    """Once-off, keys the UpperTorso and Head: after the water chaser, a breath in, a long exhale slumping a
    little, a quick shake of the head, back up."""
    return 2.0, False, [
        tipsy_rest(0.0),
        tipsy_rest(0.3, hop=0.04, waist=(6, 0, 0), neck=(10, 0, 0)),
        tipsy_rest(0.75, hop=-0.03, waist=(-6, 0, 0), neck=(-14, 0, 0)),
        tipsy_rest(0.95, waist=(-4, 4, 0), neck=(-8, 22, 0)),
        tipsy_rest(1.15, waist=(-4, -4, 0), neck=(-8, -22, 0)),
        tipsy_rest(1.35, waist=(-4, 3, 0), neck=(-8, 18, 0)),
        tipsy_rest(1.55, waist=(-3, -2, 0), neck=(-6, -10, 0)),
        tipsy_rest(1.75, waist=(-1, 0, 0), neck=(-2, 0, 0)),
        tipsy_rest(2.0),
    ]


def tipsy_sway():
    """Loop, keys the UpperTorso and Head: a slow, loose figure-eight sway of the upper body, the head rolling
    after it a beat late. The default idle or sit keeps the legs and hips (no LowerTorso key)."""
    period, steps = 4.0, 8

    def at(i):
        a = 2 * math.pi * i / steps
        lag = a - math.pi / 4
        return tipsy_rest(period * i / steps, waist=(1.5 * math.sin(2 * a), 2 * math.sin(a), 4 * math.sin(a)),
                          neck=(-2 + 2 * math.sin(2 * lag), 3 * math.sin(lag), -5 * math.sin(lag)))
    frames = [at(i) for i in range(steps)]
    return period, True, frames + [dict(frames[0], t=period)]


def wobbly_walk():
    """Whole-body loop, two strides: an unsteady walk in place. Each foot is planted for half a stride and
    slides back at WALK_STRIDE (rate 1), then swings forward lifted; the knees stay bent, the body bobs on each
    landing and lurches right over the first stride and left over the second, the feet landing under it; the
    hips twist with the step, the chest and head roll loose against them, the arms swing wide and floppy."""
    period = 2 * WOBBLY_CYCLE
    n = round(period * FPS / WOBBLY_KEY_FRAMES)

    def foot(side, t):
        offset = 0.0 if side == "Right" else 0.5   # the right foot lands at t = 0, the left half a stride later
        u = t / WOBBLY_CYCLE + offset
        stride, p = int(u) % 2, u - int(u)
        lands = WOBBLY_LANDINGS[side]
        lo, hi = WOBBLY_PUSH
        pitch = WOBBLY_TOE * math.sin(math.pi * (p - lo) / (hi - lo)) if lo < p < hi else 0.0
        rise = FOOT_HALF * math.sin(math.radians(-pitch))   # the heel up on the toe, the toe kept on the floor
        if p < 0.5:   # planted: sliding back evenly (the heel rising off it at the end)
            return (lands[stride], rise, -WOBBLY_STEP / 2 + WOBBLY_STEP * p / 0.5), pitch
        s = (p - 0.5) / 0.5   # swinging forward to the next landing
        ease = 0.5 - 0.5 * math.cos(math.pi * s)
        nxt = lands[(stride + 1) % 2]
        return (lands[stride] + (nxt - lands[stride]) * ease, max(rise, WOBBLY_LIFT * math.sin(math.pi * s)),
                WOBBLY_STEP / 2 - WOBBLY_STEP * ease), pitch

    def at(t):
        a = 2 * math.pi * t / WOBBLY_CYCLE     # the stride's phase: 0 the right foot lands
        b = 2 * math.pi * t / period            # the loop's: the lurch right, then left
        swing = math.cos(a)                     # +1 the right foot forward, so the left arm forward
        (rfoot, rpitch), (lfoot, lpitch) = foot("Right", t), foot("Left", t)
        return frame(t, root=(WOBBLY_LURCH * math.sin(b), WOBBLY_DIP - WOBBLY_BOB * math.cos(2 * a), 0.0),
                     root_rot=(-4, 6 * swing, -4 * math.sin(b)),
                     waist=(-2 + 2 * math.cos(2 * a), -5 * swing, 3 * math.sin(b) + 2 * math.sin(a)),
                     neck=(3 * math.sin(2 * a + 1), 4 * math.sin(b), 6 * math.sin(b - 0.8)),
                     right=arm(8 - 22 * swing, 16, 0, 25 + 10 * swing),
                     left=arm(8 + 22 * swing, 16, 0, 25 - 10 * swing),
                     rfoot=rfoot, lfoot=lfoot, rpitch=rpitch, lpitch=lpitch, ease="Linear", root_ease="Linear")
    frames = [at(period * i / n) for i in range(n)]
    return period, True, frames + [dict(frames[0], t=period)]


def sit_lead(t, **k):
    """A seated key between rest and a raised hand (and back): the hand brought forward over the table's edge
    (TABLE_LEAD), so the arm does not swing through the torso."""
    return sit(t, waist=(-6, 0, 0), right=Reach("root", TABLE_LEAD, arm(50, 5, 0, 60)), **k)


def toast_raise():
    """Once-off, keys the waist, neck and the right arm: whatever is in the hand raised toward the table's centre,
    a small tap in toward the others', a moment held up, back down."""
    hint = arm(80, 0, 0, 30)

    def up(t, d=ZERO, waist=-10, neck=-4):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), right=Reach("root", add(TOAST_RAISED, d), hint),
                   lift="raised")
    lead = sit_lead
    return 1.8, False, [
        sit(0.0),
        lead(0.25),
        up(0.5),
        up(0.65, TOAST_TAP, waist=-11, neck=-5),
        up(0.8),
        up(1.1, (0.0, 0.06, 0.0), waist=-8, neck=-2),
        lead(1.4),
        sit(1.8),
    ]


def swig():
    """Once-off, keys the waist, neck and the right arm: the bottle in the hand brought up to the mouth, the head
    tipped back for two gulps, the bottle down."""
    level = Reach("neck", SWIG_LEVEL, arm(60, 5, 0, 110))
    tipped = Reach("neck", SWIG_LIPS, arm(90, 5, 0, 120), wrist=20)
    return 2.4, False, [
        sit(0.0),
        sit(0.4, neck=(4, 0, 0), right=level, lift="touch"),
        sit(0.7, waist=(5, 0, 0), neck=(22, 0, 0), right=tipped, lift="raised"),
        sit(1.0, waist=(6, 0, 0), neck=(25, 0, 0), right=tipped, lift="raised"),
        sit(1.2, waist=(5, 0, 0), neck=(22, 0, 0), right=tipped, lift="raised"),
        sit(1.4, waist=(6, 0, 0), neck=(25, 0, 0), right=tipped, lift="raised"),
        sit(1.7, neck=(-2, 0, 0), right=level, lift="touch"),
        sit_lead(2.0),
        sit(2.4),
    ]


def feed_tablemate():
    """Once-off, keys the waist, neck and both arms (NPC, seated): chopsticks pick a cooked piece off the grill,
    the body turns to the neighbour on the left and offers it at their mouth, the left hand cupped under it; a
    moment, back, to rest."""
    ready = add(GRILL_HAND, (0.0, 0.2, 0.55))
    pick = (GRILL_HAND[0], GRILL_HAND[1], GRILL_HAND[2] + 0.15)
    hint = arm(70, 0, 0, 30)
    offer_hint = arm(80, -20, 0, 60)
    cup = Reach("root", add(FEED_REACH, CUP_UNDER), arm(60, 10, 0, 90))

    def at(t, hand, wrist, waist=(-24, 0, 0), neck=(-15, 0, 0), left=LEFT_EDGE, lift=None):
        return sit(t, waist=waist, neck=neck, left=left, right=Reach("root", hand, hint, wrist=wrist), lift=lift)

    def offering(t, d=ZERO):
        return sit(t, waist=(-8, 18, 0), neck=(-4, 28, 0), lift="raised",
                   right=Reach("root", add(FEED_REACH, d), offer_hint, wrist=-10),
                   left=Reach("root", add(add(FEED_REACH, d), CUP_UNDER), cup.hint))
    return 3.5, False, [
        sit(0.0),
        at(0.4, ready, -10, waist=(-14, 0, 0)),
        at(0.8, pick, -20),
        at(1.0, pick, -30),
        at(1.35, add(pick, (0.0, 0.3, 0.45)), -10, waist=(-14, 0, 0)),
        offering(1.9),
        offering(2.3, (0.0, 0.03, -0.05)),
        offering(2.6),
        at(3.0, add(pick, (0.0, 0.3, 0.45)), -10, waist=(-10, 0, 0)),
        sit(3.5),
    ]


def spoon_stew():
    """Once-off, keys the waist, neck and both arms (NPC, seated): the spoon dips into the stew pot at the table's
    centre and scoops, the left hand comes under it as it travels to the mouth, a sip, back to rest."""
    hint = arm(70, 0, 0, 30)
    lips_hint = arm(40, 0, 0, 120)

    def at(t, hand, wrist, waist=-24, neck=-15, frame="root", arm_hint=hint, left=LEFT_EDGE, lift=None):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=left,
                   right=Reach(frame, hand, arm_hint, wrist=wrist), lift=lift)
    under_lips = Reach("neck", add(CHOPSTICKS_AT_LIPS, CUP_UNDER), arm(50, 5, 0, 110))
    return 3.0, False, [
        sit(0.0),
        at(0.4, add(POT, (0.0, 0.2, 0.5)), -5, waist=-14),
        at(0.8, POT, -35),
        at(1.05, add(POT, (0.0, -0.05, 0.1)), 5),
        at(1.4, add(POT, (0.0, 0.3, 0.5)), 0, waist=-14),
        at(1.85, CHOPSTICKS_AT_LIPS, 0, waist=-8, neck=-6, frame="neck", arm_hint=lips_hint, left=under_lips,
           lift="touch"),
        at(2.2, CHOPSTICKS_AT_LIPS, 10, waist=-8, neck=-2, frame="neck", arm_hint=lips_hint, left=under_lips,
           lift="touch"),
        sit(3.0),
    ]


def mirror_upper(f):
    """An upper() keyframe reflected through the body's midline (mirror_frame's for a seated or standing key):
    the pose's joints swapped and mirrored, each reached hand's side swapped and its target mirrored in x."""
    pose = {swap_side(k): (mul(mul(MIRROR_X, R), MIRROR_X), mirror_x(p)) for k, (R, p) in f["pose"].items()}
    return dict(f, pose=pose, reach=[(swap_side(side), mirror_x(target)) for side, target in f["reach"]])


def mirrored_upper(build):
    """The builder of an upper-body animation with left and right swapped (the LEFT-HANDED versions)."""
    def build_mirror():
        period, loop, frames = build()
        return period, loop, [mirror_upper(f) for f in frames]
    return build_mirror


TORSO_HEAD = ("UpperTorso", "Head")
WAIST_NECK_RIGHT = TORSO_HEAD + RIGHT_ARM
WAIST_NECK_LEFT = TORSO_HEAD + LEFT_ARM

# Name -> (builder, body, keyed poses). body: "seated" (upper() at the 6-seat table, check_npc; a once-off starts and
# ends at the seated rest) or "whole" (frame(), the club check; every pose keyed). Names are final: 6b3's scripts key
# the animation ids by them (Kit.Npc.Anim).
DINING_ANIMATIONS = {
    "HiccupHop": (hiccup_hop, "seated", TORSO_HEAD),
    "ChaserRelief": (chaser_relief, "seated", TORSO_HEAD),
    "TipsySway": (tipsy_sway, "seated", TORSO_HEAD),
    "WobblyWalk": (wobbly_walk, "whole", WHOLE_BODY),
    "ToastRaise": (toast_raise, "seated", WAIST_NECK_RIGHT),
    "ToastRaiseL": (mirrored_upper(toast_raise), "seated", WAIST_NECK_LEFT),
    "Swig": (swig, "seated", WAIST_NECK_RIGHT),
    "SwigL": (mirrored_upper(swig), "seated", WAIST_NECK_LEFT),
    "FeedTablemate": (feed_tablemate, "seated", UPPER_BODY),
    "SpoonStew": (spoon_stew, "seated", UPPER_BODY),
}


def check_stride(frames):
    """WobblyWalk: between two keys where a foot stays planted, it slides straight back at WALK_STRIDE."""
    errs, worst = [], 0.0
    for a, b in zip(frames, frames[1:]):
        for side in ("Left", "Right"):
            fa, fb = a["feet"][side], b["feet"][side]
            if abs(fa[1] + LEG) > 1e-9 or abs(fb[1] + LEG) > 1e-9:
                continue
            speed = (fb[2] - fa[2]) / (b["t"] - a["t"])
            worst = max(worst, abs(speed - WALK_STRIDE), abs(fb[0] - fa[0]) / (b["t"] - a["t"]))
            if abs(speed - WALK_STRIDE) > STRIDE_TOL or abs(fb[0] - fa[0]) > 1e-9:
                errs.append(f"t={a['t']:g}->{b['t']:g}: the planted {side} foot slides {speed:.2f} studs/s"
                            f" (WALK_STRIDE {WALK_STRIDE:g})")
    return errs, f"stride error {worst:.3f} studs/s"


def build_dining():
    """Builds, checks and writes DINING_ANIMATIONS into DINING_DIR. Returns whether a check failed."""
    os.makedirs(DINING_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in DINING_ANIMATIONS.items():
        period, loop, frames = build()
        if body == "whole":
            errs, info = check(name, period, loop, frames)
            serrs, sinfo = check_stride(frames)
            errs, info = errs + serrs, info + ", " + sinfo
        else:
            errs, info = check_npc(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(DINING_DIR, name, loop, frames, None if body == "whole" else set(keys))
    return failed
