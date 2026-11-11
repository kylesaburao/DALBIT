"""The premium set (brief 61 item 29): two looping dances, SkyStep and Float, and one once-off emote, FireworkCheers,
sold for Robux and written to out/premium (ServerStorage.DalbitAnims.premium). The dances are a bar (four beats at
NOMINAL_BPM, as the shop's club dances) so the club's tempo fold carries them; their beats are in PREMIUM_BEATS until the
runtime keys them. All key the whole body.
"""
import math

from ..emit import PREMIUM_DIR, write_animation
from ..rig import arm, BEAT, check, EIGHTH, FOOT_HALF, frame, Reach
from .dances import check_beats

LIFT = 0.6          # SkyStep: the chambered knee's height (studs)
REACH = 0.85        # SkyStep: how far the stepping foot reaches ahead through the air (studs)
TOE_POINT = -35     # SkyStep: the reaching foot's toe pointed down (degrees)
TOE_CLEAR = 0.03    # a toe-down foot's ankle rises this much above its toe's reach (studs)
DRIFT = 0.1         # Float: the body's sideways drift each way (studs)


def on_toe(pitch, x=0.0, z=0.0, extra=0.0):
    """The foot target for a foot pitched toe-down by `pitch` degrees (negative, as frame's lpitch): its ankle rises so
    the toe stays off the floor, plus `extra` studs."""
    return (x, FOOT_HALF * math.sin(math.radians(-pitch)) + TOE_CLEAR + extra, z)


def sky_step():
    """Sky step: light, high steps that climb through the air. On each beat a foot lands softly on its toes with a
    small dip while the opposite knee is chambered high; on the and that foot reaches ahead and up, toe pointed, as if
    onto a stair, the standing heel lifting. The opposite arm reaches up and forward with the step and the other
    swings back; the second two beats lean the chest and look up. Right, left, right, left over a bar."""
    reach_up, swing_back = arm(140, 24, 0, 20, wrist=15), arm(-25, 16, 0, 30)

    def beat(t, s, lean):  # s = +1 the right knee is chambered, the left arm reaches
        lift, home = (0.0, LIFT, -0.25), on_toe(-25)
        return frame(t, root=(0.0, -0.2, 0.0), root_rot=(0, 8 * s, 0), waist=(lean, -6 * s, 2 * s),
                     neck=(-4 - lean, 6 * s, 0),
                     lfoot=lift if s < 0 else home, rfoot=lift if s > 0 else home,
                     lpitch=-25 if s > 0 else 0, rpitch=-25 if s < 0 else 0,
                     left=reach_up if s > 0 else swing_back, right=swing_back if s > 0 else reach_up)

    def and_(t, s, lean):  # the chambered foot reaches ahead and up
        step, home = (0.0, LIFT * 0.5 + on_toe(TOE_POINT)[1], -REACH), on_toe(-40)
        return frame(t, root=(0.0, -0.04, 0.0), root_rot=(0, 4 * s, 0), waist=(lean + 2, -3 * s, 1 * s),
                     neck=(-6 - lean, 3 * s, 0),
                     lfoot=step if s < 0 else home, rfoot=step if s > 0 else home,
                     lpitch=TOE_POINT if s < 0 else -40, rpitch=TOE_POINT if s > 0 else -40,
                     left=arm(110, 30, 0, 25) if s > 0 else arm(-10, 14, 0, 20),
                     right=arm(-10, 14, 0, 20) if s > 0 else arm(110, 30, 0, 25))
    keys = []
    for k, (s, lean) in enumerate(((1, 0), (-1, 0), (1, -6), (-1, -6))):
        keys += [beat(k * BEAT, s, lean), and_(k * BEAT + EIGHTH, s, lean)]
    return 4 * BEAT, True, keys + [beat(4 * BEAT, 1, 0)]


def float_dance():
    """Float: a weightless drift. The body sinks in a soft knee bend, rises onto its toes with the heels hovering and
    drifts to one side, sinks and drifts back; the chest sways against the hips, the head tilting after, while the
    arms trail slow waves, one rising overhead as the other falls, the wrists letting go last."""
    def pose(t, y, x, yaw, roll, up, **kw):  # up: +1 the right arm is overhead, the left low; -1 the reverse
        high, low = arm(150, 55, 0, 12, wrist=25), arm(35, 40, 0, 20, wrist=-20)
        return frame(t, root=(x, y, 0.0), root_rot=(0, yaw, 0), waist=(2, -yaw * 0.6, roll), neck=(-3, -yaw, -roll),
                     left=low if up > 0 else high, right=high if up > 0 else low, **kw)
    toes = dict(lfoot=on_toe(-28, extra=0.05), rfoot=on_toe(-28, extra=0.05), lpitch=-28, rpitch=-28)
    return 4 * BEAT, True, [
        pose(0, -0.3, 0.0, 0, 0, 1),
        pose(BEAT, -0.04, DRIFT, 10, 5, 1, **toes),
        pose(2 * BEAT, -0.3, 0.0, 0, 0, -1),
        pose(3 * BEAT, -0.04, -DRIFT, -10, -5, -1, **toes),
        pose(4 * BEAT, -0.3, 0.0, 0, 0, 1),
    ]


def firework_cheers():
    """Emote: a cup raised high, then a firework. The knees dip and the right hand brings the cup up in front of the
    chest; it rises overhead and the chin lifts; on the burst the legs push and both arms fly open up and out, the
    toes leaving the floor, and the hands flicker as sparks before the arms float down and the stance settles."""
    chest = Reach("waist", (0.5, 1.25, -1.1), arm(55, 8, 0, 100), pole=(0.15, -0.55, -0.1))
    high = arm(158, 20, 0, 22, wrist=-10)
    burst = arm(150, 70, 0, 5, wrist=20)
    spark = arm(135, 82, 0, 12, wrist=-25)
    toes = dict(lfoot=on_toe(-35, extra=0.1), rfoot=on_toe(-35, extra=0.1), lpitch=-35, rpitch=-35)
    return 3.4, False, [
        frame(0.0),
        frame(0.4, root=(0, -0.3, 0), waist=(-4, 0, 0), neck=(2, 0, 0), right=chest, left=arm(20, 18, 0, 40)),
        frame(0.9, root=(0, -0.12, 0), waist=(2, 0, 0), neck=(8, 0, 0), right=high, left=arm(25, 20, 0, 35)),
        frame(1.4, root=(0, -0.1, 0), waist=(4, 0, 0), neck=(14, 0, 0), right=high, left=arm(30, 22, 0, 30)),
        frame(1.55, root=(0, -0.32, 0), waist=(-2, 0, 0), neck=(6, 0, 0), right=high, left=arm(30, 22, 0, 30)),
        frame(1.9, root=(0, 0.0, 0), waist=(6, 0, 0), neck=(16, 0, 0), left=burst, right=burst, **toes),
        frame(2.15, root=(0, -0.04, 0), waist=(4, 0, 0), neck=(14, 0, 0), left=spark, right=spark, **toes),
        frame(2.4, root=(0, -0.06, 0), waist=(3, 0, 0), neck=(12, 0, 0), left=burst, right=burst),
        frame(2.9, root=(0, -0.12, 0), waist=(0, 0, 0), neck=(4, 0, 0), left=arm(35, 40, 0, 15), right=arm(35, 40, 0, 15)),
        frame(3.4),
    ]


# Name -> builder. Names are final: the file and KeyframeSequence carry them.
PREMIUM_DANCES = {"SkyStep": sky_step, "Float": float_dance}
PREMIUM_EMOTES = {"FireworkCheers": firework_cheers}
PREMIUM_ANIMATIONS = {**PREMIUM_DANCES, **PREMIUM_EMOTES}
# The dances' beats in one loop and the phase of the first (the club's BEATS shape).
PREMIUM_BEATS = {"SkyStep": dict(beats=4, phase=0.0), "Float": dict(beats=4, phase=0.0)}


def build_premium():
    """Builds, checks and writes PREMIUM_ANIMATIONS into PREMIUM_DIR (the club check; a dance loops on a whole number of
    beats; an emote must not loop). Returns whether a check failed."""
    failed = False
    for name, build in PREMIUM_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check(name, period, loop, frames)
        if name in PREMIUM_DANCES:
            if not loop:
                errs.append("a premium dance must loop")
            beat_errs, base = check_beats(name, period, loop, frames, PREMIUM_BEATS)
            errs += beat_errs
            if base is not None:
                info += f", {PREMIUM_BEATS[name]['beats']} beats at {base:g} BPM"
        elif loop:
            errs.append("a premium emote loops")
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(PREMIUM_DIR, name, loop, frames)
    return failed
