"""The phase 6b2 Celeb set (CELEB_ANIMATIONS, written to out/Celeb); build_celeb builds, checks and writes it."""
import math
import os

from ..emit import CELEB_DIR, write_animation
from ..npc import (
    BODY_FRONT, check_npc, COUNTER_EDGE_Z, COUNTER_TOP_Y, HEAD_HALF, LIMB_HALF, LIP_GAP, MOUTH, ON_TOP, POUR_ABOVE,
    stand, UPPER_BODY, work, WORK_Y,
)
from ..rig import (
    add, app, arm, ARM_RADIUS, BODY_BOXES, check, EAR, EAR_REACH, ELBOW, fk, FOOT_HALF, frame, mirror_x, norm,
    Reach, REACH_TOLERANCE, scale, SHOULDER_TOP, sub, TREE, ZERO,
)

# ---------------------------------------------------------------- 6b2: the Celeb set
# Ten animations for 6b2 (docs/detail-notes/6b-design.md decisions 22, 44, 48-53, 68, 71; brief 23
# item 6), written to out/Celeb (Rojo: ServerStorage.DalbitAnims.Celeb): the terrace cart bartender's
# work at the cart's counter, a glass held while dancing (an arm override, decision 22), and the
# celebrity visits' moves (the star, the bodyguards, the photographer, the fans). The standing ones
# are built like the 6a set (upper(): only their `keys` are keyed, so Roblox's idle and walk keep the
# legs) and pass check_npc; FanCheer keys the whole body for its bounce (frame(): the Root bobs, the
# HumanoidRootPart stays put) and passes the club animations' check. build_celeb runs them (not npc.py's
# build_upper_set, since FanCheer is whole-body and the set has its own contact checks), through check_npc
# and the same writer. check_celeb adds the set's
# contacts: two hands holding one thing (the bottle, the card handed over) at their span, and the
# bodyguard's hand on his earpiece.
#
# The cart's counter is a work top: the plan stands bar stools at it (BAR_STOOL_SET in
# plans/render_plan.py), so it is COUNTER_Z high and work() models it with the bartender behind it.
RIGHT_ARM = ("RightUpperArm", "RightLowerArm", "RightHand")
WHOLE_BODY = tuple(n for n, _ in TREE)
HANDS_SIDE_BY_SIDE = 2 * LIMB_HALF   # two block hands side by side, touching: their centres this far apart
PAIR_TOL = 2 * REACH_TOLERANCE       # two hands on one thing: their span within both hands' reach tolerance
BOTTLE_GRIPS = HANDS_SIDE_BY_SIDE + 0.1   # CartPour: the right hand on the bottle's shoulder, the left
                                          # cradling its base, this far apart along it
BOTTLE_NECK = 0.35         # CartPour: the bottle's mouth beyond the right hand's grip
POUR_GLASS = (0.65, COUNTER_TOP_Y + POUR_ABOVE, COUNTER_EDGE_Z - 0.6)   # CartPour: the bottle's mouth over the
                                          # glass on the counter (Pour's height over a short glass)
URN_LIP = (0.95, COUNTER_TOP_Y + 0.95, COUNTER_EDGE_Z - 0.85)   # CartLadle: the ladle's hand over the urn's open
                                          # top, the ladle's bowl in the broth (a tea urn about 0.7 tall)
CUP_ON_TOP = (0.05, WORK_Y, COUNTER_EDGE_Z - 0.6)   # CartLadle: the left hand round the cup on the counter
LADLE_OVER_CUP = 0.55      # CartLadle: the ladle's hand this far over the cup's hand while it pours
WIPE_CENTRE = (1.2, WORK_Y, COUNTER_EDGE_Z - 0.85)   # CartWipe: the towel's circles on the counter top, in front of
                                          # the right shoulder where the forearm lies level over it
WIPE_R = 0.2              # CartWipe: their radius
WIPE_STEPS = 6             # CartWipe: keys per circle, linear between them so the hand keeps moving
WIPE_DRIFT = (-0.25, 0.0, 0.05)   # CartWipe: the circles' centre wanders this far left and back over the loop
COUNTER_REST = Reach("root", (-0.8, WORK_Y, COUNTER_EDGE_Z - 0.4), arm(40, 5, 0, 60))   # a free hand flat on
                                          # the counter's edge (Pour's)
HANG = (0.0, ELBOW[1], 0.0)   # pole: the elbow straight below the shoulder top, as it hangs (CarryTray's)
GLASS_HELD = (SHOULDER_TOP[0] - 0.25, 1.15, -(BODY_FRONT + ARM_RADIUS + 0.15))   # GlassHold, waist frame: the hand
                                          # at chest height in front of the right ribs, the forearm up
CLASP = (0.7, 0.25, -1.25)   # waist frame: hands together in front, as close as the block arms come with the
                             # forearms kept ARM_RADIUS off the torso (Bow's clasp)
CHEEK_V = (0.6, MOUTH[1] + 0.15, MOUTH[2] - LIP_GAP)   # PhotoPose, neck frame: the V's hand by the right cheek
HIP_REST = (-(BODY_BOXES[0][2][0] + ON_TOP), 0.25, 0.05)   # PhotoPose, root frame: the left hand on the hip
AKIMBO_POLE = (0.75, -0.45, 0.2)   # its elbow drawn out to the side and a little back
ELBOW_OUT_FREE = 1.0       # studs: an elbow that must stand out (PhotoPose's akimbo, GuardScan's hand at the
                           # earpiece) may stand this far out from the shoulder; ELBOW_OUT_MAX holds every other
EAR_POLE = (0.55, -0.35, -0.25)   # GuardScan: the earpiece hand's elbow out to the side and a little forward
WAVE_HAND = (1.35, 2.0, -0.85)   # StarWave, waist frame: the waving hand at smile height, out to the right
WAVE_SWING = 0.2           # StarWave: the hand swings this far either way on each wave
CARD = (-0.35, 0.75, -1.2)   # AutographSign, waist frame: the left hand holding the card up at mid-chest
PEN_ABOVE = (0.7, 0.3, -0.05)   # the pen hand's offset from the card's hand: right of it and over it, the
                                  # pen's tip on the card (block hands stacked, not overlapping)
SCRAWL = 0.12              # the signature's strokes: the pen hand's swing either way
OFFER = (HANDS_SIDE_BY_SIDE / 2, 0.85, -1.75)   # waist frame, right hand (mirror for the left): the card
                                  # offered forward in both hands, side by side
CAMERA = (0.55, 0.65, -(HEAD_HALF[2] + ON_TOP + 0.15))   # PaparazziShoot, neck frame, right hand (mirror for the
                                  # left): the camera's sides at eye height, its back just off the face
RECOIL = (0.0, 0.04, 0.08)   # a shot's kick: the camera up and back
GUARD_LOOK = 32            # GuardScan: the head's turn either way (Head's limit is 45)
TOE_RISE = 0.12            # FanCheer: the ankles rise this much onto the toes, the toes kept on the floor
LIGHTSTICK_HIGH = (150, 20, 0, 25)   # FanCheer: the waving arm up and out, the lightstick above the head
LIGHTSTICK_IN = (160, -2, 0, 35)    # and swung in over the head


def tag(f, **extra):
    """A keyframe with the Celeb set's extra marks: pair (the two hands' span), ear (the right hand on
    the earpiece), out_max (an elbow's allowed sideways stand, check_npc), ease ("Linear": the limbs
    keep moving through the key)."""
    f.update(extra)
    return f


def bottle(mouth, tilt):
    """CartPour's two grips for the bottle's mouth at `mouth` (root frame), tipped `tilt` degrees from
    upright toward the character's right (over 90: the mouth below the base, pouring)."""
    axis = (math.sin(math.radians(tilt)), math.cos(math.radians(tilt)), 0.0)   # base -> mouth
    right = sub(mouth, scale(axis, BOTTLE_NECK))
    return right, sub(right, scale(axis, BOTTLE_GRIPS))


def cart_pour():
    """Standing loop at the cart. The right hand lifts a bottle from the counter, the left comes under
    its base for the weight, and both tip it into a glass on the counter: a deeper tip as the glass
    fills, a lift and turn to stop the drip, then the bottle set down and a glance up to the guest."""
    hint_r, hint_l = arm(60, 5, 0, 70), arm(60, 5, 0, 70)
    stand_at = (POUR_GLASS[0] + 0.3, COUNTER_TOP_Y + 0.55, POUR_GLASS[2] + 0.1)   # the bottle's grip, standing

    def held(t, mouth, tilt, waist=(-6, -4, 0), neck=(-18, -6, 0), wrist=-10):
        r, l = bottle(mouth, tilt)
        return tag(work(t, waist=waist, neck=neck, lift="raised",
                        right=Reach("root", r, hint_r, wrist=wrist), left=Reach("root", l, hint_l, wrist=-30)),
                   pair=BOTTLE_GRIPS)

    def down(t, neck=(-14, -4, 0), waist=(-3, -2, 0)):
        return work(t, waist=waist, neck=neck, left=COUNTER_REST, right=Reach("root", stand_at, hint_r))
    return 4.0, True, [
        down(0.0),
        work(0.45, waist=(-4, -3, 0), neck=(-16, -5, 0), left=COUNTER_REST, lift="raised",
             right=Reach("root", add(stand_at, (0.0, 0.3, 0.05)), hint_r)),
        held(0.95, add(POUR_GLASS, (0.1, 0.45, 0.0)), 70),
        held(1.35, POUR_GLASS, 105, wrist=-20),
        held(2.05, add(POUR_GLASS, (0.0, -0.05, 0.0)), 115, wrist=-25),
        held(2.45, add(POUR_GLASS, (0.0, 0.12, 0.0)), 92, wrist=-10),
        held(2.85, add(POUR_GLASS, (0.15, 0.75, 0.0)), 45, waist=(-4, -3, 0)),
        down(3.3),
        down(3.65, neck=(-2, 4, 0), waist=(-1, 2, 0)),
        down(4.0),
    ]


def cart_ladle():
    """Standing loop at the cart. The right hand dips a ladle in the broth urn, scoops, lifts it out
    and carries it to the cup the left hand lifts from the counter, tips it in, tips again for the last
    of it, and takes the ladle back to the urn as the cup goes down."""
    hint = arm(70, 5, 0, 60)
    cup_up = add(CUP_ON_TOP, (0.05, 0.2, -0.05))

    def at(t, r, l, wrist=-10, neck=(-14, -12, 0), waist=(-4, -6, 0)):
        return work(t, waist=waist, neck=neck, lift="raised", right=Reach("root", r, hint, wrist=wrist),
                    left=Reach("root", l, arm(45, 0, 0, 60), wrist=-10))

    def over_cup(dy=0.0):
        return add(cup_up, (0.4, LADLE_OVER_CUP + dy, 0.0))
    return 4.0, True, [
        at(0.0, URN_LIP, CUP_ON_TOP),
        at(0.4, add(URN_LIP, (0.0, -0.15, 0.0)), CUP_ON_TOP, wrist=-30, neck=(-20, -14, 0)),
        at(0.8, add(URN_LIP, (-0.05, -0.12, -0.1)), CUP_ON_TOP, wrist=-15, neck=(-20, -14, 0)),
        at(1.25, add(URN_LIP, (-0.05, 0.3, 0.0)), CUP_ON_TOP, wrist=0, neck=(-16, -10, 0)),
        at(1.85, over_cup(0.1), cup_up, wrist=0, neck=(-18, -2, 0), waist=(-5, -2, 0)),
        at(2.25, over_cup(), cup_up, wrist=40, neck=(-20, 0, 0), waist=(-5, -2, 0)),
        at(2.65, over_cup(-0.05), cup_up, wrist=55, neck=(-20, 0, 0), waist=(-5, -2, 0)),
        at(3.05, over_cup(0.1), cup_up, wrist=5, neck=(-18, -2, 0), waist=(-5, -2, 0)),
        at(3.55, add(URN_LIP, (0.0, 0.2, 0.0)), CUP_ON_TOP, wrist=-5),
        at(4.0, URN_LIP, CUP_ON_TOP),
    ]


def cart_wipe():
    """Standing loop at the cart. The right hand wipes the counter with a towel in steady circles that
    wander left and back across the top, the body swaying with them; the left hand rests on the
    counter's edge."""
    n = 2 * WIPE_STEPS
    period = n * 0.2
    hint = arm(50, 5, 0, 60)
    keys = []
    for k in range(n + 1):
        a = 2 * math.pi * (k % WIPE_STEPS) / WIPE_STEPS
        centre = add(WIPE_CENTRE, scale(WIPE_DRIFT, math.sin(math.pi * k / n)))
        hand = add(centre, (WIPE_R * math.cos(a), 0.0, -WIPE_R * math.sin(a)))
        sway = math.cos(a)
        keys.append(tag(work(round(k * 0.2, 6), waist=(-3, -3 + 2 * sway, -1.5 * sway), neck=(-22, -4 + 3 * sway, 0),
                             left=COUNTER_REST, right=Reach("root", hand, hint, wrist=-10)), ease="Linear"))
    return period, True, keys


def glass_hold():
    """Arm override loop, keys the right arm only (decision 22): a glass held at chest height, the
    elbow by the ribs and the forearm up, with a slight sway; the dance underneath drives the rest."""
    hint = arm(10, 5, 0, 110)

    def held(t, d):
        return stand(t, right=Reach("waist", add(GLASS_HELD, d), hint, pole=HANG), lift="touch")
    return 2.0, True, [held(0.0, ZERO), held(1.0, (0.02, -0.03, -0.02)), held(2.0, ZERO)]


def star_wave():
    """Standing once-off: a celebrity's warm wave to the fans. A small dip of the shoulder before the
    hand rises to smile height, the upper body turning a little toward the fans on the left, three
    waves, and the hand coming down as the body turns back."""
    hint = arm(80, 10, 0, 110)

    def wave(t, dx, turn=8, tilt=4):
        return stand(t, waist=(1, turn, 0), neck=(4, turn, tilt), lift="raised",
                     right=Reach("waist", add(WAVE_HAND, (dx, 0.0, 0.0)), hint, wrist=10))
    return 2.0, False, [
        stand(0.0),
        stand(0.25, waist=(-2, -2, 0), neck=(-3, -2, 0), right=arm(20, 6, 0, 40)),
        wave(0.55, WAVE_SWING, 6, 2),
        wave(0.8, -WAVE_SWING),
        wave(1.05, WAVE_SWING),
        wave(1.3, -WAVE_SWING, 9, 5),
        wave(1.5, 0.0, 9, 5),
        stand(1.75, waist=(0, 3, 0), neck=(0, 4, 2), right=arm(15, 8, 0, 35)),
        stand(2.0),
    ]


def autograph_sign():
    """Standing once-off. The left hand brings a card up to the chest, the right signs it with a pen
    in quick strokes and a flourish, then both hands offer it forward with a small bow (a polite
    two-handed hand-over), and come back down."""
    card = Reach("waist", CARD, arm(40, 0, 0, 100), wrist=-20)
    hint = arm(50, 0, 0, 100)

    def pen(t, dx, dy=0.0, waist=(-5, 0, 0), neck=(-22, 0, 0)):
        return stand(t, waist=waist, neck=neck, lift="raised", left=card,
                     right=Reach("waist", add(add(CARD, PEN_ABOVE), (dx, dy, 0.0)), hint, wrist=-25))

    def offer(t, dz=0.0, waist=(-10, 0, 0), neck=(-8, 0, 0)):
        point = add(OFFER, (0.0, 0.0, dz))
        f = stand(t, waist=waist, neck=neck, lift="raised",
                  right=Reach("waist", point, arm(70, 0, 0, 40), wrist=-15),
                  left=Reach("waist", mirror_x(point), arm(70, 0, 0, 40), wrist=-15))
        return tag(f, pair=HANDS_SIDE_BY_SIDE)
    return 3.0, False, [
        stand(0.0),
        stand(0.35, waist=(-3, 0, 0), neck=(-12, 0, 0), left=card, right=arm(25, 5, 0, 60), lift="raised"),
        pen(0.6, -SCRAWL, 0.05),
        tag(pen(0.75, SCRAWL), ease="Linear"),
        tag(pen(0.9, -SCRAWL * 0.5, -0.03), ease="Linear"),
        tag(pen(1.05, SCRAWL), ease="Linear"),
        pen(1.2, SCRAWL * 1.5, 0.15),
        pen(1.45, SCRAWL * 0.5, 0.2, neck=(-10, 0, 0)),
        offer(1.85, 0.1),
        offer(2.1, waist=(-14, 0, 0), neck=(-12, 0, 0)),
        offer(2.45, waist=(-13, 0, 0), neck=(-10, 0, 0)),
        stand(2.75, waist=(-2, 0, 0), neck=(-2, 0, 0), right=arm(15, 6, 0, 40), left=arm(15, 6, 0, 40)),
        stand(3.0),
    ]


def photo_pose():
    """Standing loop: a camera-ready pose held still, a V by the right cheek, the left hand on the hip,
    the head tilted to the V and the hips' line leaning; only a slow breath moves it."""
    v_hint, hip_hint = arm(40, 0, 0, 140), arm(10, 40, -30, 100)

    def pose(t, breath):
        f = stand(t, waist=(1.5 * breath, -6, 4 + breath), neck=(2 + 2 * breath, 8, -10), lift="raised",
                  right=Reach("neck", add(CHEEK_V, (0.0, 0.02 * breath, 0.0)), v_hint, wrist=15),
                  left=Reach("root", HIP_REST, hip_hint, pole=AKIMBO_POLE))
        return tag(f, out_max=ELBOW_OUT_FREE)
    return 3.0, True, [pose(0.0, 0), pose(1.4, 1), pose(3.0, 0)]


def guard_scan():
    """Standing loop: a bodyguard, hands clasped in front, the head turning slowly to scan one way,
    holding, then the other; once a loop the right hand goes up to the earpiece, the head tipped to
    listen, and back to the clasp."""
    clasp = dict(right=Reach("waist", CLASP, arm(20, 10, 0, 70)), left=Reach("waist", mirror_x(CLASP), arm(20, 10, 0, 70)))
    ear = Reach("neck", EAR, arm(40, 40, 0, 140), wrist=-10, pole=EAR_POLE)

    def look(t, yaw, pitch=0, **hands):
        return stand(t, neck=(pitch, yaw, 0), waist=(0, yaw / 8, 0), **(hands or clasp))
    return 8.0, True, [
        look(0.0, 0),
        look(1.3, GUARD_LOOK),
        look(2.3, GUARD_LOOK - 4, -2),
        look(3.6, 0, 1),
        look(4.9, -GUARD_LOOK),
        look(5.6, -GUARD_LOOK + 6),
        tag(stand(6.1, neck=(-6, -12, -8), right=ear, left=clasp["left"], lift="raised"), ear=True,
            out_max=ELBOW_OUT_FREE),
        tag(stand(6.7, neck=(-8, -10, -8), right=ear, left=clasp["left"], lift="raised"), ear=True,
            out_max=ELBOW_OUT_FREE),
        look(7.2, -6, -2),
        look(8.0, 0),
    ]


def paparazzi_shoot():
    """Standing once-off: a photographer raises a camera to the face in both hands, leaning in, fires
    two quick shots (a small kick each), and lowers it."""
    hint = arm(70, 0, 0, 120)

    def cam(t, kick=ZERO, waist=(-6, 0, 0), neck=(-2, 0, 0)):
        p = add(CAMERA, kick)
        return tag(stand(t, waist=waist, neck=neck, lift="raised",
                         right=Reach("neck", p, hint, wrist=10), left=Reach("neck", mirror_x(p), hint, wrist=10)),
                   pair=2 * CAMERA[0])
    return 2.0, False, [
        stand(0.0),
        stand(0.25, waist=(-2, 0, 0), right=arm(35, 5, 0, 70), left=arm(35, 5, 0, 70), lift="raised"),
        cam(0.5, (0.0, -0.05, 0.0), waist=(-8, 0, 0), neck=(-4, 0, 0)),
        cam(0.7),
        cam(0.8, RECOIL, waist=(-4, 0, 0), neck=(1, 0, 0)),
        cam(0.95),
        cam(1.15, RECOIL, waist=(-4, 0, 0), neck=(1, 0, 0)),
        cam(1.3),
        stand(1.65, waist=(-2, 0, 0), neck=(-4, 0, 0), right=arm(25, 5, 0, 60), left=arm(25, 5, 0, 60)),
        stand(2.0),
    ]


def fan_cheer():
    """Whole-body loop: an excited fan bouncing on the toes, two bounces to each wave of the
    lightstick held high in the right hand, the left hand by the chest, the head bobbing; the Root
    dips and rises and returns to its start, the feet stay planted."""
    toe = -math.degrees(math.asin(TOE_RISE / FOOT_HALF))   # the foot pitched so its toe stays on the floor
    chest = Reach("waist", (-0.55, 1.0, -(BODY_FRONT + ARM_RADIUS + 0.2)), arm(30, 5, 0, 120), wrist=-10)

    def up(t, stick, turn):
        return frame(t, root=(0, -0.02, 0), waist=(3, turn, 0), neck=(8, turn, 0), right=arm(*stick, wrist=10),
                     left=chest, lfoot=(0, TOE_RISE, 0), rfoot=(0, TOE_RISE, 0), lpitch=toe, rpitch=toe)

    def dip(t, stick, turn):
        return frame(t, root=(0, -0.32, 0), waist=(-4, turn, 0), neck=(-4, turn, 0), right=arm(*stick, wrist=-5),
                     left=chest)
    mid = tuple((a + b) / 2 for a, b in zip(LIGHTSTICK_HIGH, LIGHTSTICK_IN))
    return 1.0, True, [
        up(0.0, LIGHTSTICK_HIGH, 3), dip(0.25, mid, 0), up(0.5, LIGHTSTICK_IN, -3), dip(0.75, mid, 0),
        up(1.0, LIGHTSTICK_HIGH, 3),
    ]


# Name -> (builder, body, keyed poses). body: "standing" (upper(), check_npc; a once-off starts and ends at
# the standing rest) or "whole" (frame(), the club check; every pose keyed). Names are final: 6b2's
# scripts key the animation ids by them.
CELEB_ANIMATIONS = {
    "CartPour": (cart_pour, "standing", UPPER_BODY),
    "CartLadle": (cart_ladle, "standing", UPPER_BODY),
    "CartWipe": (cart_wipe, "standing", UPPER_BODY),
    "GlassHold": (glass_hold, "standing", RIGHT_ARM),
    "StarWave": (star_wave, "standing", UPPER_BODY),
    "AutographSign": (autograph_sign, "standing", UPPER_BODY),
    "PhotoPose": (photo_pose, "standing", UPPER_BODY),
    "GuardScan": (guard_scan, "standing", UPPER_BODY),
    "PaparazziShoot": (paparazzi_shoot, "standing", UPPER_BODY),
    "FanCheer": (fan_cheer, "whole", WHOLE_BODY),
}


def check_celeb(name, body, keys, period, loop, frames):
    """check_npc (or, for a whole-body one, the club check), plus the set's contacts: a pair key's two
    hand centres their span apart (within PAIR_TOL), an ear key's right hand within EAR_REACH of the
    earpiece (EAR, the ear's outer face)."""
    if body == "whole":
        errs, info = check(name, period, loop, frames)
    else:
        errs, info = check_npc(name, body, keys, period, loop, frames)
    pair, ear = None, None
    for f in frames:
        w = fk(f["pose"])
        if "pair" in f:
            miss = abs(norm(sub(w["RightArm"][2], w["LeftArm"][2])) - f["pair"])
            pair = max(pair or 0.0, miss)
            if miss > PAIR_TOL:
                errs.append(f"t={f['t']}: the hands' span is {miss:.2f} off the {f['pair']:.2f} they hold")
        if f.get("ear"):
            Rn, pn = w["neck"]
            d = norm(sub(w["RightArm"][2], add(pn, app(Rn, EAR))))
            ear = max(ear or 0.0, d)
            if d > EAR_REACH:
                errs.append(f"t={f['t']}: the hand is {d:.2f} from the earpiece")
    if pair is not None:
        info += f", pair span error {pair:.3f}"
    if ear is not None:
        info += f", hand-to-earpiece {ear:.2f}"
    return errs, info


def build_celeb():
    """Builds, checks and writes CELEB_ANIMATIONS into CELEB_DIR. Returns whether a check failed."""
    os.makedirs(CELEB_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in CELEB_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check_celeb(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(CELEB_DIR, name, loop, frames, None if body == "whole" else set(keys))
    return failed
