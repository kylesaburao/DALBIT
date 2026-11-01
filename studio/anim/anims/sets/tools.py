"""The food tools' hold set (TOOL_ANIMATIONS, written to out/<TOOLS_FOLDER>); build_tools builds, checks and writes it."""
import os

from ..emit import OUT_DIR, write_animation
from ..npc import BODY_FRONT, check_npc, SEATED_LEGS, STANDING_LEGS, upper
from ..rig import add, arm, ARM_RADIUS, Reach, SHOULDER_TOP
from .celeb import HANG
from .dining import mirrored_upper, WAIST_NECK_LEFT, WAIST_NECK_RIGHT

# ---------------------------------------------------------------- brief 37: the food tools' hold
# A food or drink held as a tool (docs/prompts/37-food-tools.md answer 94): relaxed at chest height, the forearm bent
# up from an elbow resting by the ribs and the item held loosely in front, not Roblox's straight tool arm. One gentle
# loop: a slow breath (the chest opens and rises a little, the head counters it so the gaze stays level) and the
# holding hand settling a few hundredths of a stud with it. Built like the Celeb set's GlassHold (upper(): only the
# keyed poses are written) and checked with check_npc both standing and over the seated lap, because it layers over
# walking, idle and seated poses (answers 59 and 101). It keys the waist, the neck and the holding arm only: the legs
# and the free arm stay unkeyed, so the walk's leg stride and arm swing show under it. HoldFoodChestLeft is the
# LEFT-HANDED version (answer 82): the same pose data mirrored through the body's midline (mirrored_upper), not
# re-authored. Its own set, not the food set's: food.py's moves are once-offs at a grill table, starting and ending at
# the seated rest; this is a loop held anywhere, standing or seated.
TOOLS_FOLDER = "tools"     # out/tools (Rojo: ServerStorage.DalbitAnims.tools); provisional: the user names the final
                           # folder through the director, and only this constant changes
TOOLS_DIR = os.path.join(OUT_DIR, TOOLS_FOLDER)

HOLD_LOOP = 4.0            # one slow breath, at a resting breath's pace (about fifteen a minute): "a few seconds"
INHALE_AT = 1.6            # the breath's top: a slower out-breath than in-breath, as at rest
SETTLE_AT = 2.8            # the hand's lowest settle, on the out-breath, after the top so the two don't land together
BREATH_RISE = 0.02         # studs the chest and shoulders rise at the breath's top (upper()'s hop): felt, not seen,
                           # so it reads under a walk's own bob
BREATH_PITCH = 1.0         # degrees the chest opens (pitched back) at the breath's top
BREATH_HEAD = -1.0         # the head's counter-pitch per degree of the chest's, so the gaze stays level
HOLD_HAND = (SHOULDER_TOP[0] - 0.7, 1.0, -(BODY_FRONT + ARM_RADIUS + 0.4))   # waist frame, right hand: in front of
                           # the right side of the chest, the forearm about level and angled in across it, the elbow
                           # by the ribs; lower than GlassHold's and further out from the body, so the item clears the
                           # chest (held loosely, not clutched). Further in, the elbow rises toward the shoulder
HOLD_HINT = arm(15, 5, 0, 100)   # the IK's starting guess: the upper arm by the ribs, the forearm bent up
HOLD_WRIST = -10           # the hand tipped up a little at the wrist, so it doesn't droop off the level forearm
SETTLE = (0.0, -0.03, 0.02)   # the hand's settle at SETTLE_AT: a little down and toward the body, the arm relaxing


def held(t, legs, breath, settle):
    """One key of the hold: breath 0..1 (1 the breath's top), settle 0..1 (1 the hand's lowest settle). legs is the
    base the checks hold the arm off (STANDING_LEGS, or SEATED_LEGS with its lap); they are never keyed."""
    chest = BREATH_PITCH * breath
    hand = add(HOLD_HAND, tuple(settle * d for d in SETTLE))
    return upper(t, legs, (), waist=(chest, 0.0, 0.0), neck=(BREATH_HEAD * chest, 0.0, 0.0), hop=BREATH_RISE * breath,
                 right=Reach("waist", hand, HOLD_HINT, wrist=HOLD_WRIST, pole=HANG))


def hold_food_chest(legs=STANDING_LEGS):
    """The right hand's hold loop: at rest in the hold, the breath's top, the settle, and back."""
    def build():
        return HOLD_LOOP, True, [
            held(0.0, legs, 0.0, 0.0),
            held(INHALE_AT, legs, 1.0, 0.4),
            held(SETTLE_AT, legs, 0.3, 1.0),
            held(HOLD_LOOP, legs, 0.0, 0.0),
        ]
    return build


# Name -> (builder, seated builder (checked only: the written file is the standing one; the keyed poses are the same),
# keyed poses). The names are the uploaded files' names: plain motions, nothing a safety classifier could flag.
TOOL_ANIMATIONS = {
    "HoldFoodChest": (hold_food_chest(), hold_food_chest(SEATED_LEGS), WAIST_NECK_RIGHT),
    "HoldFoodChestLeft": (mirrored_upper(hold_food_chest()), mirrored_upper(hold_food_chest(SEATED_LEGS)),
                          WAIST_NECK_LEFT),
}


def build_tools():
    """Builds, checks (check_npc, standing and seated) and writes TOOL_ANIMATIONS into TOOLS_DIR. Returns whether a
    check failed."""
    os.makedirs(TOOLS_DIR, exist_ok=True)
    failed = False
    for name, (build, build_seated, keys) in TOOL_ANIMATIONS.items():
        period, loop, frames = build()
        for body, checked in (("standing", frames), ("seated", build_seated()[2])):
            errs, info = check_npc(name, body, keys, period, loop, checked)
            status = "ok" if not errs else "FAIL"
            print(f"{name:18s} {period:.2f}s loop={str(loop).lower():5s} keys={len(checked):2d}  {body}, {len(keys)} "
                  f"poses  {info}  {status}")
            for e in errs:
                print("    " + e)
            failed |= bool(errs)
        write_animation(TOOLS_DIR, name, loop, frames, set(keys))
    return failed
