"""The brief 74 eating set (EATING_ANIMATIONS, written to out/eating); build_eating builds, checks and writes it."""
import os

from ..emit import EATING_DIR, write_animation
from ..npc import BODY_FRONT, check_npc, GLASS, LEFT_ARM, MOUTH, ON_TOP, sit, TABLE_EDGE_Z, TABLE_TOP_Y
from ..rig import add, arm, Reach
from .celeb import RIGHT_ARM
from .dining import mirrored_upper, TORSO_HEAD

# ---------------------------------------------------------------- brief 74: eating with depth
# Fourteen once-offs and two loops for the eating reactions (docs/detail-notes/74/eating-depth-design.md section 3),
# written to out/eating (Rojo: ServerStorage.DalbitAnims.eating). A seated diner plays them over the default sit: the player's
# bite and sip reactions (neck and waist; the hot huff and the blow also the hand's arm, with the hand's IK paused, as
# the Dining set's toast and swig do), the fullness sigh and pat, the pour's free hand, and an NPC diner's raised
# eyebrow. Built like the Dining set (sit(): only the keyed poses are written) and checked with check_npc. The arm
# ones have LEFT-HANDED mirrors (mirrored_upper), never re-authored. Every key is the seated rest or a pose from it;
# the neck-only ones key the Head and keep the waist at rest. The uploaded files carry plain motion names
# (emit.FILE_NAMES), per docs/ops/rules.md "Asset names".
FAN_AT = (0.75, 2.05, -1.15)    # QuickFan, root frame: the hand fanning in front of the face (FanSmoke's)
BLOW_HAND = (0.3, MOUTH[1] - 0.45, MOUTH[2] - 0.55)   # BlowCool, neck frame: the held piece raised to just in front of
                           # the lips
BLOW_LEVEL = (0.45, MOUTH[1] - 0.9, MOUTH[2] - 0.7)   # the piece a little lower and out, coming up and going down
BLOW_LEAD = add(GLASS, (0.0, 0.3, 0.0))               # root frame: over the table's edge where a glass stands, so
                           # the arm clears the lap and the table on its way up
PAT_HAND = (0.85, 0.75, -(BODY_FRONT + ON_TOP + 0.15))   # SlowPat, waist frame: the right hand flat on the front
POUR_HAND = (0.35, TABLE_TOP_Y + 0.9, TABLE_EDGE_Z)   # PourAssist, root frame: the pouring hand's forearm over the
                           # table's edge, toward another's glass
POUR_STEADY = (-0.35, -0.05, 0.3)   # the free hand's place against that forearm, near the wrist (the standing pour's)
POUR_LOOP = 1.6            # PourAssist's period: the hand eases in against the forearm and back, a quiet hold


def crisp_bite():
    """Two firm ticks of the head, the shoulders giving a little with each."""
    def tick(t, neck, waist=0):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0))
    return 0.8, False, [
        sit(0.0),
        tick(0.1, -8, -2),
        tick(0.2, 1),
        tick(0.4, -9, -2),
        tick(0.5, 1),
        tick(0.65, -2),
        sit(0.8),
    ]


def chew_nod():
    """The head dipping slightly three times, slow and even."""
    return 1.0, False, [
        sit(0.0),
        sit(0.15, neck=(-4, 0, 0)),
        sit(0.3, neck=(1, 0, 0)),
        sit(0.5, neck=(-4, 0, 0)),
        sit(0.65, neck=(1, 0, 0)),
        sit(0.85, neck=(-3, 0, 0)),
        sit(1.0),
    ]


def spoon_slurp():
    """Leaning in, holding, drawing back with the head up."""
    return 0.9, False, [
        sit(0.0),
        sit(0.3, waist=(-10, 0, 0), neck=(-6, 0, 0)),
        sit(0.5, waist=(-10, 0, 0), neck=(-8, 0, 0)),
        sit(0.7, waist=(3, 0, 0), neck=(4, 0, 0)),
        sit(0.9),
    ]


def sip_exhale():
    """The head tipped back a little, then a breath out with the shoulders settling."""
    return 1.0, False, [
        sit(0.0),
        sit(0.2, waist=(2, 0, 0), neck=(7, 0, 0), hop=0.03),
        sit(0.55, waist=(-5, 0, 0), neck=(-6, 0, 0), hop=-0.03),
        sit(0.8, waist=(-2, 0, 0), neck=(-2, 0, 0)),
        sit(1.0),
    ]


def quick_fan():
    """The right hand waved in front of the face, fanning, the head turned a little away."""
    def at(t, dx, neck=(4, -10, 0)):
        return sit(t, neck=neck, lift="raised", right=Reach("root", add(FAN_AT, (dx, 0.0, 0.0)), arm(100, 10, 0, 80)))
    return 1.2, False, [
        sit(0.0),
        at(0.2, 0.0),
        at(0.35, 0.55),
        at(0.5, -0.15),
        at(0.65, 0.55),
        at(0.8, -0.15),
        at(0.95, 0.3, neck=(2, -6, 0)),
        sit(1.2),
    ]


def wince_shake():
    """A short recoil, then a quick shake of the head each way, back up."""
    return 1.0, False, [
        sit(0.0),
        sit(0.1, waist=(4, 0, 0), neck=(8, 0, 0)),
        sit(0.3, waist=(2, 3, 0), neck=(2, 22, 0)),
        sit(0.5, waist=(2, -3, 0), neck=(2, -22, 0)),
        sit(0.7, waist=(1, 2, 0), neck=(0, 12, 0)),
        sit(0.85, neck=(0, -4, 0)),
        sit(1.0),
    ]


def blow_cool():
    """The right hand raising a held piece to just in front of the lips, two soft breaths with the head dipping, the
    hand back down."""
    lead = Reach("root", BLOW_LEAD, arm(50, 5, 0, 60))
    level = Reach("neck", BLOW_LEVEL, arm(60, 5, 0, 110))
    held = Reach("neck", BLOW_HAND, arm(70, 5, 0, 120), wrist=10)
    return 1.0, False, [
        sit(0.0),
        sit(0.15, right=lead),
        sit(0.3, neck=(2, 0, 0), right=level, lift="touch"),
        sit(0.4, neck=(-2, 0, 0), right=held, lift="touch"),
        sit(0.5, neck=(-7, 0, 0), right=held, lift="touch"),
        sit(0.6, neck=(0, 0, 0), right=held, lift="touch"),
        sit(0.7, neck=(-7, 0, 0), right=held, lift="touch"),
        sit(0.8, neck=(-1, 0, 0), right=level, lift="touch"),
        sit(0.9, right=lead),
        sit(1.0),
    ]


def slow_sigh():
    """A slow breath in with the shoulders rising, a long breath out settling lower than rest, back."""
    return 2.0, False, [
        sit(0.0),
        sit(0.6, waist=(3, 0, 0), neck=(4, 0, 0), hop=0.03),
        sit(1.4, waist=(-8, 0, 0), neck=(-10, 0, 0), hop=-0.04),
        sit(1.75, waist=(-3, 0, 0), neck=(-3, 0, 0)),
        sit(2.0),
    ]


def slow_pat():
    """The right hand brought to the front of the waist and tapped twice, the body settling back and the head down a
    little, then the hand back to the lap."""
    on = Reach("waist", PAT_HAND, arm(45, 10, 0, 120))
    tap = Reach("waist", add(PAT_HAND, (0.0, -0.08, 0.0)), arm(45, 10, 0, 120))

    def at(t, hand, waist=-4, neck=-4):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), right=hand, lift="touch")
    return 2.0, False, [
        sit(0.0),
        at(0.4, on),
        at(0.7, tap),
        at(0.9, on),
        at(1.1, tap),
        at(1.3, on, waist=-6, neck=-8),
        at(1.65, on, waist=-2, neck=-3),
        sit(2.0),
    ]


def pour_assist():
    """Loop, the left arm only: the left hand held against the pouring forearm near its wrist, easing a little
    in and back, a quiet steady hold."""
    steady = add(POUR_HAND, POUR_STEADY)
    hint = arm(40, 5, 0, 90)

    def at(t, d=0.0):
        return sit(t, left=Reach("root", add(steady, (0.0, 0.0, d)), hint, wrist=-10), lift="touch")
    return POUR_LOOP, True, [at(0.0), at(POUR_LOOP / 2, 0.06), at(POUR_LOOP)]


def turn_aside_sip():
    """The torso and head turning a little to the left, away from the table's company, held, and back."""
    return 1.2, False, [
        sit(0.0),
        sit(0.3, waist=(2, 14, 0), neck=(4, 24, 0)),
        sit(0.8, waist=(2, 14, 0), neck=(6, 26, 0)),
        sit(1.2),
    ]


def skeptic_tilt():
    """The head tilted to one side with a small turn, held a moment, back."""
    return 1.0, False, [
        sit(0.0),
        sit(0.3, neck=(2, 6, 12)),
        sit(0.7, neck=(2, 6, 12)),
        sit(1.0),
    ]


HEAD = ("Head",)
HEAD_RIGHT = HEAD + RIGHT_ARM
HEAD_LEFT = HEAD + LEFT_ARM

# Name -> (builder, keyed poses). Every one is seated. The names are the Kit.Npc.Anim keys Kit.Food.Eat.React.Clips
# names; the uploaded files' names are emit.FILE_NAMES'.
EATING_ANIMATIONS = {
    "CrispBite": (crisp_bite, TORSO_HEAD),
    "ChewNod": (chew_nod, HEAD),
    "SpoonSlurp": (spoon_slurp, TORSO_HEAD),
    "SipExhale": (sip_exhale, TORSO_HEAD),
    "QuickFan": (quick_fan, HEAD_RIGHT),
    "QuickFanL": (mirrored_upper(quick_fan), HEAD_LEFT),
    "WinceShake": (wince_shake, TORSO_HEAD),
    "BlowCool": (blow_cool, HEAD_RIGHT),
    "BlowCoolL": (mirrored_upper(blow_cool), HEAD_LEFT),
    "SlowSigh": (slow_sigh, TORSO_HEAD),
    "SlowPat": (slow_pat, TORSO_HEAD + RIGHT_ARM),
    "SlowPatL": (mirrored_upper(slow_pat), TORSO_HEAD + LEFT_ARM),
    "PourAssist": (pour_assist, LEFT_ARM),
    "PourAssistL": (mirrored_upper(pour_assist), RIGHT_ARM),
    "TurnAsideSip": (turn_aside_sip, TORSO_HEAD),
    "SkepticTilt": (skeptic_tilt, HEAD),
}


def build_eating():
    """Builds, checks (check_npc) and writes EATING_ANIMATIONS into EATING_DIR. Returns whether a check failed."""
    os.makedirs(EATING_DIR, exist_ok=True)
    failed = False
    for name, (build, keys) in EATING_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check_npc(name, "seated", keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  seated, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(EATING_DIR, name, loop, frames, set(keys))
    return failed
