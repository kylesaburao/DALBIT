"""The phase 6c shop set: six dances (in sets/dances.py's ANIMATIONS and BEATS) and four once-off emotes
(SHOP_EMOTES, build_shop_emotes), all written to out/Shop.
"""
import math

from ..emit import SHOP_DIR, write_animation
from ..npc import GLASS_AT_LIPS
from ..rig import arm, BEAT, check, cross, dot, EIGHTH, FOOT_HALF, frame, norm, Reach, scale, sub, ZERO

# ---------------------------------------------------------------- phase 6c: the shop's moves and emotes
# Bought in the MOON shop (6c decision 25): six dances on the club's beat (in ANIMATIONS and BEATS, like the club
# moves) and four once-off emotes (SHOP_EMOTES). All key the whole body. Written to SHOP_DIR.
HEEL_PIVOT = 18    # HeelTurn: the toes' lift as the feet pivot on their heels (degrees)


def aim(upper, fore=None, wrist=0.0, bend=(0.0, 0.0, -1.0)):
    """The arm() spec whose upper arm points along `upper` and forearm along `fore` (directions in the
    UpperTorso's frame for the right arm: +x out to the side, +y up, -z forward; the left arm mirrors it).
    fore None keeps the arm straight, its elbow's bend plane turned toward `bend`. For the right-angle
    shapes (tutting's, a fist up from a level upper arm) where arm()'s angles are hard to read."""
    u = scale(upper, 1 / norm(upper))
    f = u if fore is None else scale(fore, 1 / norm(fore))
    perp = sub(f, scale(u, dot(f, u)))
    if norm(perp) < 1e-6:
        perp = sub(bend, scale(u, dot(bend, u)))
    b = scale(perp, 1 / norm(perp))
    ey, ez = scale(u, -1), scale(b, -1)   # the upper arm hangs along its -y and its forearm bends toward its -z
    ex = cross(ey, ez)
    m = tuple(tuple((ex, ey, ez)[j][i] for j in range(3)) for i in range(3))
    out = math.degrees(math.asin(max(-1.0, min(1.0, -m[0][1]))))
    if abs(m[0][1]) > 1 - 1e-9:   # the arm straight out to the side: the flex and the turn about it coincide
        flex, turn = math.degrees(math.atan2(-m[1][2], m[2][2])), 0.0
    else:
        flex, turn = math.degrees(math.atan2(m[2][1], m[1][1])), math.degrees(math.atan2(m[0][2], m[0][0]))
    return arm(flex, out, -turn, math.degrees(math.acos(max(-1.0, min(1.0, dot(u, f))))), wrist)


HAND_ON_HIP = aim((1.4, -0.3, 0.3), (-0.3, -1, 0.3))   # the elbow out to the side, the hand on the hip's side


def hardstyle_kick():
    """The hardstyle kick: on the beat one leg kicks out in front, high and nearly straight with the toe up,
    the body leaning back over the bent standing leg and the opposite fist punching up; on the and that foot
    stamps down under the body as the other knee comes up, chambered, both fists drawn in. Right, then left."""
    kick, chamber = (0.0, 1.0, -1.55), (0.0, 0.65, -0.25)
    punch, back, drawn = arm(150, 18, 0, 15), arm(-20, 14, 0, 55), arm(45, 16, 0, 100)

    def out(t, s):  # s = +1 the right leg kicks, the left fist punches
        k = (s * 0.05, kick[1], kick[2])
        return frame(t, root=(-0.05 * s, -0.32, 0.12), root_rot=(7, 4 * s, 0), waist=(4, 0, 2 * s), neck=(-10, 0, 0),
                     lfoot=k if s < 0 else ZERO, rfoot=k if s > 0 else ZERO, lpitch=25 if s < 0 else 0,
                     rpitch=25 if s > 0 else 0, left=punch if s > 0 else back, right=punch if s < 0 else back)

    def switch(t, s):  # s = +1 the right foot stamps down, the left knee comes up
        return frame(t, root=(0.04 * s, -0.12, 0), waist=(-6, 0, 0), neck=(-4, 0, 0),
                     lfoot=chamber if s > 0 else ZERO, rfoot=chamber if s < 0 else ZERO, left=drawn, right=drawn)
    return 2 * BEAT, True, [out(0, 1), switch(EIGHTH, 1), out(BEAT, -1), switch(3 * EIGHTH, -1), out(2 * BEAT, 1)]


def shuffle_kick():
    """The shuffle's kick: on the beat one foot flicks out low and diagonally forward with the toe pointed while
    the standing foot swivels heel out under it; on the and the kicking foot snaps home and the other lifts a
    little, ready. The fists pump bent in front of the chest, the one against the kick driving across, the
    hips turning with it."""
    flick, ready = (0.4, 0.4, -0.6), (0.0, 0.3, 0.05)
    swivel = 25   # the standing foot's heel turned out (degrees)

    def kick(t, s):  # s = +1 the right foot kicks
        f = (s * flick[0], flick[1], flick[2])
        across, open_ = arm(55, 4, -35, 95), arm(15, 22, 10, 85)
        return frame(t, root=(-0.06 * s, -0.3, 0), root_rot=(0, -10 * s, 0), waist=(-8, 6 * s, 0), neck=(-8, 4 * s, 0),
                     lfoot=f if s < 0 else ZERO, rfoot=f if s > 0 else ZERO,
                     lpitch=-30 if s < 0 else 0, rpitch=-30 if s > 0 else 0,
                     lturn=-swivel if s > 0 else 0, rturn=swivel if s < 0 else 0,
                     left=across if s > 0 else open_, right=across if s < 0 else open_)

    def home(t, s):  # s = +1 the right foot kicked and comes home; the left lifts
        r = (-s * ready[0], ready[1], ready[2])
        return frame(t, root=(0.04 * s, -0.12, 0), waist=(-5, 0, 0), neck=(-2, 0, 0),
                     lfoot=r if s > 0 else ZERO, rfoot=r if s < 0 else ZERO,
                     left=arm(30, 14, 0, 90), right=arm(30, 14, 0, 90))
    return 2 * BEAT, True, [kick(0, 1), home(EIGHTH, 1), kick(BEAT, -1), home(3 * EIGHTH, -1), kick(2 * BEAT, 1)]


def tutting():
    """Tutting: the arms snap into right-angle shapes on each beat and hold them till the and, then slide on
    to the next: a stacked box (both forearms level across the chest, one above the other), an L (one upper
    arm out level with its forearm straight up, the other forearm pointing forward), a frame (both forearms
    upright in front of the shoulders, hands bent forward) and a zigzag (both upper arms out level, the right
    forearm up and the left down, which swings out in front on the last and). The knees give on each hit, the
    head tilting square to the shape."""
    shapes = (
        dict(right=aim((0.6, -0.45, -1), (-1, 0, -0.4)), left=aim((0.6, -1.6, -1), (-1, 0, -0.4)), neck=(-6, 0, 0)),
        dict(right=aim((1, 0, -0.3), (0, 1, 0), wrist=60), left=aim((0.15, -1, -0.1), (0, 0, -1), wrist=-50),
             neck=(0, -12, 0), waist=(0, -6, 0)),
        dict(right=aim((0.15, -0.15, -1), (0, 1, 0), wrist=70), left=aim((0.15, -0.15, -1), (0, 1, 0), wrist=70),
             neck=(4, 0, 0)),
        dict(right=aim((1, 0.05, -0.25), (0, 1, 0), wrist=60), left=aim((1, 0.05, -0.25), (0, -1, 0), wrist=60),
             neck=(0, 0, -10), waist=(0, 0, -4)),
    )

    def hit(t, k, y):
        return frame(t, root=(0, y, 0), **shapes[k % len(shapes)])
    keys = []
    for k in range(3):
        keys += [hit(k * BEAT, k, -0.28), hit(k * BEAT + EIGHTH, k, -0.14)]
    # the zigzag's lowered forearm swings out in front on its way back to the box, clear of the belly
    via = frame(7 * EIGHTH, root=(0, -0.14, 0), **dict(shapes[3], left=aim((0.8, -0.5, -1), (0, -0.3, -1), wrist=30)))
    return 4 * BEAT, True, keys + [hit(3 * BEAT, 3, -0.28), via, hit(4 * BEAT, 0, -0.28)]


def waacking():
    """Waacking: the arms whip up and fold behind the shoulders, one then the other, landing on each beat: the
    right flung straight up; the right folding back over its shoulder (elbow high) as the left rises in front,
    then the right whipped straight down and out with the left flung up; both thrown out on a diagonal with the
    wrists flicked; the right folding back again, and the pose, the right arm up and the left hand on the hip.
    The hips pop toward the arm that is down and the chin lifts with each throw."""
    hip = HAND_ON_HIP
    up = aim((0.15, 1, -0.1), bend=(0, 0, 1), wrist=30)            # straight up, the arm's block outside the head
    folded = aim((0.7, 1, -0.1), (0.2, -1, 0.5), wrist=-20)        # elbow high, the hand dropped behind the shoulder
    rising = aim((0.8, -0.3, -0.6), (-0.3, 0.9, -0.3), wrist=10)   # the forearm coming up in front
    return 4 * BEAT, True, [
        frame(0, root=(-0.1, -0.3, 0), root_rot=(0, 0, 4), waist=(2, 6, -4), neck=(8, 0, 0), right=up, left=hip),
        frame(EIGHTH, root=(0, -0.14, 0), right=folded, left=rising),
        frame(BEAT, root=(0.1, -0.3, 0), root_rot=(0, 0, -4), waist=(2, -6, 4), neck=(8, 0, 0),
              right=aim((1, -0.9, -0.2), wrist=20), left=up),
        frame(3 * EIGHTH, root=(0, -0.14, 0), right=rising, left=folded),
        frame(2 * BEAT, root=(-0.08, -0.32, 0), root_rot=(0, -6, 3), waist=(4, -8, -4), neck=(10, -20, 0),
              right=aim((0.7, 1.2, -0.3), bend=(0, 0, 1), wrist=40), left=aim((1, -1.1, -0.3), wrist=40)),
        frame(5 * EIGHTH, root=(0, -0.14, 0), right=folded, left=hip),
        frame(3 * BEAT, root=(-0.12, -0.3, 0), root_rot=(0, 0, 5), waist=(4, 10, -5), neck=(14, 12, 0),
              right=aim((0.15, 1, -0.12), bend=(0, 0, 1), wrist=60), left=hip),
        frame(7 * EIGHTH, root=(-0.05, -0.14, 0), waist=(0, 4, 0), neck=(2, 0, 0), right=rising, left=hip),
        frame(4 * BEAT, root=(-0.1, -0.3, 0), root_rot=(0, 0, 4), waist=(2, 6, -4), neck=(8, 0, 0), right=up, left=hip),
    ]


def heel_turn():
    """Heel turn: from a landing on the beat, the toes lift and the body turns a full circle to its left on
    both heels over two beats, fists tucked at the chest, and lands facing front with the arms flung open low;
    then the right heel taps out in front, toe up, on the fourth beat, and comes home."""
    lift = FOOT_HALF * math.sin(math.radians(HEEL_PIVOT)) + 0.03   # the ankles rise so each heel stays on the floor
    toes_up = (0.0, lift, 0.0)
    tap = (0.05, FOOT_HALF * math.sin(math.radians(30)) + 0.12, -0.65)
    opened, tucked = arm(25, 40, 0, 12), arm(45, 16, -20, 115)

    def land(t, yaw):
        return frame(t, root=(0, -0.3, 0), root_rot=(0, yaw, 0), feet_yaw=yaw, waist=(-4, 0, 0), neck=(-8, 0, 0),
                     left=opened, right=opened)

    def pivot(t, yaw):
        return frame(t, root=(0, -0.02, 0), root_rot=(0, yaw, 0), feet_yaw=yaw, waist=(3, 0, 0), neck=(4, 0, 0),
                     lfoot=toes_up, rfoot=toes_up, lpitch=HEEL_PIVOT, rpitch=HEEL_PIVOT, left=tucked, right=tucked,
                     root_ease="Linear")
    return 4 * BEAT, True, [
        land(0, 0), pivot(EIGHTH, 90), pivot(BEAT, 180), pivot(3 * EIGHTH, 270), land(2 * BEAT, 360),
        frame(5 * EIGHTH, root=(0, -0.1, 0), root_rot=(0, 360, 0), feet_yaw=360, left=arm(20, 25, 0, 40),
              right=arm(20, 25, 0, 40)),
        frame(3 * BEAT, root=(-0.05, -0.32, 0.08), root_rot=(4, 360, 0), feet_yaw=360, waist=(-6, 8, 0), neck=(-14, 8, 0),
              rfoot=tap, rpitch=30, left=arm(15, 30, 0, 30), right=arm(50, 12, 0, 5)),
        frame(7 * EIGHTH, root=(0, -0.1, 0), root_rot=(0, 360, 0), feet_yaw=360, left=arm(20, 30, 0, 25),
              right=arm(20, 30, 0, 25)),
        land(4 * BEAT, 360),
    ]


def steel_stomp():
    """Point choreography for a four-count, sharp and square, every hit on a beat and held to its and, in a
    wide stance: 1 a drop with both straight arms slamming the fists down in front, the head down; 2 the
    right fist punched up on a diagonal, the left hand on the hip, the chin up; 3 the left foot stomps (its
    knee up on the and before) with both arms in goalposts; 4 the right arm points out and down at the crowd,
    the chest turned to it, the left hand on the hip."""
    wide = 0.4
    lw, rw = (-wide, 0.0, 0.0), (wide, 0.0, 0.0)
    hip = HAND_ON_HIP
    slam = aim((-0.1, -1, -0.7))   # straight arms, the fists driven down in front of the thighs
    goal = aim((1, 0, -0.25), (0, 1, 0))

    def pose(t, y, **k):
        k.setdefault("lfoot", lw)
        k.setdefault("rfoot", rw)
        return frame(t, root=(0.0, y, 0.0), **k)
    one = dict(waist=(-12, 0, 0), neck=(-20, 0, 0), left=slam, right=slam)
    two = dict(waist=(6, 0, 0), neck=(10, -10, 0), right=aim((0.8, 1.3, -0.4), bend=(0, 0, 1)), left=hip)
    three = dict(waist=(0, 0, 0), neck=(0, 0, 0), left=goal, right=goal)
    four = dict(root_rot=(0, -12, 0), waist=(-4, -10, 0), neck=(-12, -10, 0), right=arm(65, 18, 0, 0), left=hip)
    knee = (-wide, 0.6, -0.3)
    return 4 * BEAT, True, [
        pose(0, -0.45, **one), pose(EIGHTH, -0.28, **one),
        pose(BEAT, -0.32, **two), pose(3 * EIGHTH, -0.16, **dict(two, lfoot=knee)),
        pose(2 * BEAT, -0.45, **three), pose(5 * EIGHTH, -0.25, **three),
        pose(3 * BEAT, -0.36, **four), pose(7 * EIGHTH, -0.2, **four),
        pose(4 * BEAT, -0.45, **one),
    ]


def finger_heart():
    """Emote: the Korean finger heart. The right hand comes up in front of the right shoulder at chin height,
    wrist bent so the thumb and forefinger face out, the head tilted toward it; it pops out toward the viewer
    twice with a little knee bounce, holds, and drops."""
    near = Reach("waist", (0.8, 1.8, -1.2), arm(70, 10, 0, 110), wrist=-25, pole=(0.15, -0.55, -0.1))
    far = Reach("waist", (0.75, 1.95, -1.6), arm(85, 10, 0, 80), wrist=-25, pole=(0.15, -0.55, -0.1))
    tilt = dict(waist=(0, 4, -4), neck=(4, 6, -14))
    return 2.4, False, [
        frame(0.0),
        frame(0.4, root=(0, -0.12, 0), right=near, **tilt),
        frame(0.7, root=(0, -0.26, 0), right=far, waist=(-2, 6, -6), neck=(2, 8, -18)),
        frame(1.0, root=(0, -0.12, 0), right=near, **tilt),
        frame(1.3, root=(0, -0.26, 0), right=far, waist=(-2, 6, -6), neck=(2, 8, -18)),
        frame(1.9, root=(0, -0.14, 0), right=far, waist=(0, 6, -6), neck=(4, 8, -16)),
        frame(2.15, root=(0, -0.12, 0), right=arm(45, 18, 0, 55), waist=(0, 2, -2), neck=(0, 2, -4)),
        frame(2.4),
    ]


def cap_flick():
    """Emote: flicking the twisted cap off a soju bottle. The left fist brings the bottle up in front of the
    chest and the right hand comes to its cap, the head bent over to aim; the right wrist cocks back, holds a
    moment, and snaps through past the cap; the head and chest come up watching it fly, then the right fist
    pumps beside the head."""
    bottle = Reach("waist", (-0.3, 0.95, -1.15), arm(45, 5, 0, 95), pole=(0.1, -0.6, -0.2))
    cap = Reach("waist", (0.35, 1.45, -1.2), arm(60, 5, -20, 110), wrist=-10, pole=(0.25, -0.6, -0.1))
    cocked = Reach("waist", (0.55, 1.5, -1.1), arm(60, 8, -10, 110), wrist=-45, pole=(0.25, -0.6, -0.1))
    flicked = Reach("waist", (-0.1, 1.6, -1.35), arm(70, 5, -30, 95), wrist=40, pole=(0.25, -0.6, -0.1))
    aim_ = dict(waist=(-10, 4, 0), neck=(-22, 6, 0))
    return 2.6, False, [
        frame(0.0),
        frame(0.45, root=(0, -0.14, 0), left=bottle, right=cap, **aim_),
        frame(0.85, root=(0, -0.16, 0), left=bottle, right=cocked, waist=(-12, 4, 0), neck=(-24, 6, 0)),
        frame(1.05, root=(0, -0.18, 0), left=bottle, right=cocked, waist=(-13, 4, 0), neck=(-25, 6, 0)),
        frame(1.15, root=(0, -0.16, 0), left=bottle, right=flicked, waist=(-8, 2, 0), neck=(-10, 4, 0)),
        frame(1.5, root=(0, -0.1, 0), left=bottle, right=arm(120, 15, 0, 40, wrist=30), waist=(4, -4, 0),
              neck=(18, -8, 0)),
        frame(1.95, root=(0, -0.3, 0), left=arm(35, 10, 0, 80), right=arm(150, 18, 0, 85), waist=(-2, 0, 2),
              neck=(-6, 0, 0)),
        frame(2.6),
    ]


def deep_bow():
    """Emote: a deep, respectful bow to ninety degrees, from the hips with the back straight, distinct from the
    host's short greeting (Bow). The body straightens first, arms straight at the sides; it folds forward, the
    hips going back over the heels and the hands sliding down the front of the thighs; holds a long moment
    with the eyes to the floor; and rises slowly."""
    tall = arm(0, 4, 0, 4)
    return 3.4, False, [
        frame(0.0),
        frame(0.4, root=(0, -0.04, 0), left=tall, right=tall, neck=(2, 0, 0)),
        frame(1.2, root=(0, -0.12, 0.42), root_rot=(-52, 0, 0), waist=(-38, 0, 0), neck=(-6, 0, 0),
              left=arm(62, 2, 0, 8), right=arm(62, 2, 0, 8)),
        frame(2.2, root=(0, -0.12, 0.42), root_rot=(-52, 0, 0), waist=(-38, 0, 0), neck=(-8, 0, 0),
              left=arm(62, 2, 0, 8), right=arm(62, 2, 0, 8)),
        frame(2.9, root=(0, -0.08, 0.06), root_rot=(-6, 0, 0), waist=(-4, 0, 0), neck=(-2, 0, 0), left=tall, right=tall),
        frame(3.4),
    ]


def cheers_to_all():
    """Emote: a glass raised to everyone around. The right hand lifts a glass high, the left arm opening out;
    the body turns a full circle to its left in small steps, a foot lifting between each quarter, the glass
    pumping toward each side in turn; facing front again, the glass comes to the lips for a drink and down."""
    glass, pumped, opened = arm(150, 20, 0, 45, wrist=-10), arm(162, 22, 0, 30, wrist=-10), arm(45, 38, 0, 35)
    lifted = (0.0, 0.25, 0.0)
    keys = [frame(0.0),
            frame(0.5, root=(0, -0.12, 0), neck=(8, 0, 0), right=glass, left=opened),
            frame(0.8, root=(0, -0.28, 0), neck=(4, 0, 0), right=pumped, left=opened)]
    for q in range(1, 9):   # each eighth of the turn: a step on the odd ones, the glass pumped on the quarters
        yaw, t = 45 * q, 0.8 + 0.4 * q
        if q % 2:
            foot = dict(lfoot=lifted) if q % 4 == 1 else dict(rfoot=lifted)
            keys.append(frame(t, root=(0, -0.1, 0), root_rot=(0, yaw, 0), feet_yaw=yaw, neck=(6, 0, 0),
                              right=glass, left=opened, **foot))
        else:
            keys.append(frame(t, root=(0, -0.28, 0), root_rot=(0, yaw, 0), feet_yaw=yaw, neck=(4, 0, 0),
                              right=pumped, left=opened))
    sip = Reach("neck", GLASS_AT_LIPS, arm(60, 10, 0, 130), wrist=-20)
    return 5.4, False, keys + [
        frame(4.6, root=(0, -0.1, 0), root_rot=(0, 360, 0), feet_yaw=360, waist=(4, 0, 0), neck=(18, 0, 0),
              right=sip, left=arm(20, 15, 0, 40)),
        frame(5.4, root_rot=(0, 360, 0), feet_yaw=360),
    ]


# Name -> builder. Names are final: the club keys its Kit ids as Anim_<Name>.
# The shop's once-off emotes (phase 6c): whole-body, starting and ending at the standing rest pose, with the
# club animations' checks but no beats (they play once, off the tempo).
SHOP_EMOTES = {"FingerHeart": finger_heart, "CapFlick": cap_flick, "DeepBow": deep_bow, "CheersToAll": cheers_to_all}
# The phase 6c shop's dances (in ANIMATIONS) and emotes (SHOP_EMOTES), written to SHOP_DIR.
SHOP = ["Tutting", "Waacking", "ShuffleKick", "HeelTurn", "SteelStomp", "HardstyleKick",
        "FingerHeart", "CapFlick", "DeepBow", "CheersToAll"]


def build_shop_emotes():
    """Builds, checks and writes SHOP_EMOTES into SHOP_DIR (the club check; an emote must not loop). Returns whether a
    check failed."""
    failed = False
    for name, build in SHOP_EMOTES.items():
        period, loop, frames = build()
        errs, info = check(name, period, loop, frames)
        if loop:
            errs.append("a shop emote loops")
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {info}, emote  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(SHOP_DIR, name, loop, frames)
    return failed
