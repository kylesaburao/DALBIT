"""The work set (brief 61 item 104; docs/detail-notes/61/mech-design.md section 4 "Gestures"): the two staff gestures the
house's uploaded animations lack, written to out/work (WORK_DIR; Rojo: ServerStorage.DalbitAnims.work). build_work
builds, checks and writes WORK_ANIMATIONS.

Both are standing once-offs built like the Celeb set (upper(): only the keyed poses are written, so the idle and walk
keep the legs), starting and ending at the standing rest and checked with check_celeb (check_npc plus the two-hand span):
- WorkShake: a bartender's two hard throws of a cocktail shaker held in both hands at shoulder height, driven forward
  and pulled back. It keys the upper body, as Pour and CartPour do. Its length is SHAKE_SECONDS.
- WorkPoint: a one-arm point forward with the held tool (a scanner or a torch) at chest height, raised, held and
  lowered. It keys the holding arm only, as GlassHold and HoldFoodChest do, so it layers over walking and idle.
"""
import os

from ..emit import WORK_DIR, write_animation
from ..npc import BODY_FRONT, stand, UPPER_BODY
from ..rig import add, arm, ARM_RADIUS, mirror_x, Reach, SHOULDER_TOP
from .celeb import check_celeb, HANDS_SIDE_BY_SIDE, RIGHT_ARM, tag

# ---------------------------------------------------------------- WorkShake
SHAKE_SECONDS = 1.2        # the whole gesture; the runtime's Bar.ShakeSeconds in WorkGearConfig holds the same length
SHAKE_RAISE = 0.2          # the shaker comes up from the rest to the pulled-back grip
THROW_SECONDS = 0.3        # one throw: driven forward, then pulled back
SHAKE_SETTLE = 0.2         # after the second throw, a beat at the pulled-back grip before lowering
SHAKER_CENTRE_X = 0.35     # waist frame: the shaker a little right of the chest's middle, held in both hands
SHAKER_Y = SHOULDER_TOP[1] # waist frame: shoulder height
PULLED_BACK = (SHAKER_CENTRE_X, SHAKER_Y + 0.1, -(BODY_FRONT + ARM_RADIUS + 0.35))   # the grip's centre, close to the
                           # chest and a little high, ready to throw
DRIVEN = (SHAKER_CENTRE_X, SHAKER_Y - 0.05, -(BODY_FRONT + ARM_RADIUS + 0.75))        # the grip's centre at the throw's
                           # far end, the arms driven out in front, a little lower
SHAKE_HINT = arm(80, 5, 0, 90)   # the IK's starting guess: the upper arm raised forward, the forearm bent up
SHAKE_LEAN = 4             # degrees: the chest leans into each throw and back from it
SHAKE_WRIST = -10          # the hands tipped up a little round the shaker


def shaker(t, centre, lean):
    """One key of the two-handed grip: the shaker's centre at `centre` (waist frame), the two hands side by side on it
    (their span checked by check_celeb), the chest leaning `lean` degrees (negative forward)."""
    half = (HANDS_SIDE_BY_SIDE / 2, 0.0, 0.0)
    right = add(centre, half)
    left = add(mirror_x(right), (2 * SHAKER_CENTRE_X, 0.0, 0.0))
    return tag(stand(t, waist=(lean, 0, 0), neck=(-lean / 2, 0, 0), lift="raised",
                     right=Reach("waist", right, SHAKE_HINT, wrist=SHAKE_WRIST),
                     left=Reach("waist", left, SHAKE_HINT, wrist=SHAKE_WRIST)),
               pair=HANDS_SIDE_BY_SIDE)


def work_shake():
    """Standing once-off: both hands bring the shaker up to shoulder height, drive it forward hard and pull it back
    twice, the chest leaning into each throw, then lower it to the rest."""
    first = SHAKE_RAISE
    second = first + THROW_SECONDS
    done = second + THROW_SECONDS
    return SHAKE_SECONDS, False, [
        stand(0.0),
        shaker(first, PULLED_BACK, 0),
        shaker(first + THROW_SECONDS / 2, DRIVEN, -SHAKE_LEAN),
        shaker(second, PULLED_BACK, 0),
        shaker(second + THROW_SECONDS / 2, DRIVEN, -SHAKE_LEAN),
        shaker(done, PULLED_BACK, 0),
        shaker(done + SHAKE_SETTLE, PULLED_BACK, 0),
        stand(SHAKE_SECONDS),
    ]


# ---------------------------------------------------------------- WorkPoint
POINT_SECONDS = 1.0        # the whole gesture
POINT_RAISE = 0.3          # the arm comes up to the point
POINT_HOLD = 0.75          # the point is held until here, then the arm lowers to the rest
POINT_AT = (SHOULDER_TOP[0] - 0.3, 1.05, -(BODY_FRONT + ARM_RADIUS + 0.95))  # waist frame, right hand: forward at
                           # chest height, the arm almost straight and angled in a little, the tool's beam ahead
POINT_SETTLE = (0.0, -0.04, 0.03)   # the held point settles this much down and back
POINT_HINT = arm(75, 5, 0, 15)      # the IK's starting guess: the arm raised forward, nearly straight
POINT_WRIST = -5           # the hand level with the forearm, the tool aimed ahead


def work_point():
    """Standing once-off, the holding arm only: the right arm raises the tool forward to chest height, holds the point
    (settling a little) and lowers it to the rest."""
    def aim(t, point):
        return stand(t, lift="raised", right=Reach("waist", point, POINT_HINT, wrist=POINT_WRIST))
    return POINT_SECONDS, False, [
        stand(0.0),
        aim(POINT_RAISE, POINT_AT),
        aim(POINT_HOLD, add(POINT_AT, POINT_SETTLE)),
        stand(POINT_SECONDS),
    ]


# Name -> (builder, body, keyed poses). The names are the uploaded files' names: plain motions, nothing a safety
# classifier could flag; the runtime keys their ids by them in WorkConfig.Gear.
WORK_ANIMATIONS = {
    "WorkShake": (work_shake, "standing", UPPER_BODY),
    "WorkPoint": (work_point, "standing", RIGHT_ARM),
}


def build_work():
    """Builds, checks (check_celeb) and writes WORK_ANIMATIONS into WORK_DIR. Returns whether a check failed."""
    os.makedirs(WORK_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in WORK_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check_celeb(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(WORK_DIR, name, loop, frames, set(keys))
    return failed
