"""The brief 18 item 16 hard and club moves (written to out/Hardstyle; listed in sets/dances.py's HARDSTYLE)."""
import math

from ..rig import arm, BEAT, EIGHTH, FOOT_HALF, FPS, frame, Reach, ZERO

CUT_POLE = (0.35, -0.5, -0.35)   # CuttingShapes' arm IK: the elbows a little out, forward and down, so
                                 # the forearms lie flat across the chest
GLOW_POLE = (0.45, -0.45, -0.3)  # Liquid's arm IK: the elbows out and down under the raised hands
GLOW_KEY_FRAMES = 5              # Liquid keys every 5 frames: on the 60 fps grid, dense enough that
                                 # linear easing between them reads as a curve


def hakken():
    """Gabber footwork, one kick per eighth on a bouncing standing leg: on the beat the right
    heel kicks forward with the toe up, on the and the right toe flicks back, then the left
    does the same. The body leans in and dips on every beat; the fists pump low in front,
    one driving down on each kick."""
    heel_up, toe_down = 30, -35
    heel = (0.05, FOOT_HALF * math.sin(math.radians(heel_up)) + 0.05, -0.75)    # the heel clears the floor
    toe = (0.0, FOOT_HALF * math.sin(math.radians(-toe_down)) + 0.05, 0.4)      # the pointed toe clears it
    pump, cock = arm(15, 18, 0, 60), arm(25, 18, 0, 105)

    def kick(t, s, down):  # s = +1 the right foot kicks, -1 the left; down: the heel on the beat
        f, pitch = (heel, heel_up) if down else (toe, toe_down)
        f = (s * f[0], f[1], f[2])
        right_pumps = down == (s < 0)   # on the beat the fist against the kick drives down
        return frame(t, root=(-0.06 * s, -0.3 if down else -0.12, 0), waist=(-12 if down else -8, 0, 0),
                     neck=(-14 if down else -2, 0, 0),
                     lfoot=f if s < 0 else ZERO, rfoot=f if s > 0 else ZERO,
                     lpitch=pitch if s < 0 else 0, rpitch=pitch if s > 0 else 0,
                     left=cock if right_pumps else pump, right=pump if right_pumps else cock)
    return 2 * BEAT, True, [kick(0, 1, True), kick(EIGHTH, 1, False), kick(2 * EIGHTH, -1, True),
                            kick(3 * EIGHTH, -1, False), kick(4 * EIGHTH, 1, True)]


def jumpstyle():
    """The hardstyle jump: a hop on every and, and on every beat a landing on one foot with
    the other leg kicked out nearly straight: right forward, right back, left forward, left
    back. The body leans back over a forward kick and forward over a back kick; the arms
    swing against the kicking leg."""
    fwd, back = (0.0, 0.6, -1.35), (0.0, 0.55, 0.85)
    point = -45   # a back kick's foot points, in line with the shin

    def land(t, s, forward):  # s = +1 the right leg kicks, -1 the left
        kick, pitch = (fwd, 0) if forward else (back, point)
        swing_fwd, swing_back = arm(55, 15, 0, 70), arm(-35, 15, 0, 35)
        own, other = (swing_back, swing_fwd) if forward else (swing_fwd, swing_back)
        return frame(t, root=(0, -0.3, 0), root_rot=(6 if forward else -8, 0, 0),
                     waist=(6 if forward else -14, 0, 0), neck=(-6 if forward else 4, 0, 0),
                     lfoot=kick if s < 0 else ZERO, rfoot=kick if s > 0 else ZERO,
                     lpitch=pitch if s < 0 else 0, rpitch=pitch if s > 0 else 0,
                     left=own if s < 0 else other, right=own if s > 0 else other)

    def hop(t, s):  # in the air, the kicking leg (s) drawn back under the body
        tuck, stand = (0.0, 0.5, -0.1), (0.0, 0.25, 0.0)
        return frame(t, root=(0, 0.15, 0), waist=(-4, 0, 0), neck=(-4, 0, 0),
                     lfoot=tuck if s < 0 else stand, rfoot=tuck if s > 0 else stand,
                     left=arm(15, 15, 0, 55), right=arm(15, 15, 0, 55))
    return 4 * BEAT, True, [land(0, 1, True), hop(EIGHTH, 1), land(BEAT, 1, False), hop(3 * EIGHTH, -1),
                            land(2 * BEAT, -1, True), hop(5 * EIGHTH, -1), land(3 * BEAT, -1, False),
                            hop(7 * EIGHTH, 1), land(4 * BEAT, 1, True)]


def running_man():
    """The Melbourne shuffle's running man: on the beat the raised foot steps down in front
    while the standing foot slides back; on the and the back foot's knee comes up as the
    front foot slides back under the body. The arms pump against the legs."""
    front, back, knee, under = (0, 0, -0.4), (0, 0, 0.4), (0, 0.65, -0.2), ZERO
    fwd, bwd = arm(50, 12, 0, 95), arm(-25, 12, 0, 95)

    def step(t, s):  # s = +1 the right foot steps down in front, -1 the left
        return frame(t, root=(0, -0.32, 0), waist=(-8, 6 * s, 0), neck=(-10, 0, 0),
                     lfoot=front if s < 0 else back, rfoot=front if s > 0 else back,
                     left=fwd if s > 0 else bwd, right=fwd if s < 0 else bwd)

    def lift(t, s):  # s = +1 the right knee comes up
        return frame(t, root=(0, -0.1, 0), waist=(-6, -4 * s, 0), neck=(-2, 0, 0),
                     lfoot=knee if s < 0 else under, rfoot=knee if s > 0 else under,
                     left=arm(20, 12, 0, 95), right=arm(20, 12, 0, 95))
    return 2 * BEAT, True, [step(0, 1), lift(EIGHTH, -1), step(BEAT, -1), lift(3 * EIGHTH, 1), step(2 * BEAT, 1)]


def t_step():
    """The Melbourne shuffle's T-step: standing on the right foot with the left knee lifted
    and turned out to the side, the standing foot swivels toe out on the beat and heel out
    on the and while the lifted foot kicks out and in; after two beats the left lands and
    the right lifts. The arms swing loose against the swivel."""
    out_kick, in_kick, toe_out, heel_out = (-0.4, 0.5, 0.0), (-0.15, 0.6, -0.1), -22, 12
    knee_out = 70   # the lifted knee turned out to the side: the T

    def swivel(t, s, beat):  # s = +1 standing on the right foot, -1 on the left
        lifted = out_kick if beat else in_kick
        lifted = (s * lifted[0], lifted[1], lifted[2])
        yaw = s * (toe_out if beat else heel_out)
        return frame(t, root=(0.12 * s, -0.3 if beat else -0.15, 0), root_rot=(0, yaw / 2, -3 * s),
                     feet_yaw=yaw, waist=(-6, -yaw / 2, 3 * s), neck=(-10 if beat else 0, 0, 0),
                     lfoot=lifted if s > 0 else ZERO, rfoot=lifted if s < 0 else ZERO,
                     lturn=knee_out if s > 0 else 0, rturn=-knee_out if s < 0 else 0,
                     left=arm(40, 25, 0, 85) if beat else arm(15, 30, 0, 70),
                     right=arm(15, 30, 0, 70) if beat else arm(40, 25, 0, 85))
    return 4 * BEAT, True, [swivel(0, 1, True), swivel(EIGHTH, 1, False), swivel(BEAT, 1, True),
                            swivel(3 * EIGHTH, 1, False), swivel(2 * BEAT, -1, True), swivel(5 * EIGHTH, -1, False),
                            swivel(3 * BEAT, -1, True), swivel(7 * EIGHTH, -1, False), swivel(4 * BEAT, 1, True)]


def stomp():
    """The fist-pump stomp: on the and a knee comes up high with that fist cocked at the
    shoulder; on the beat the foot stomps down, the body drops and the fist punches up.
    Right, then left."""
    knee = (0, 0.75, -0.3)
    up, cocked, low = arm(165, 15, 0, 15), arm(95, 25, 0, 115), arm(30, 15, 0, 95)

    def hit(t, s):  # s = +1 the right foot stomps and the right fist punches
        return frame(t, root=(0, -0.42, 0), waist=(-10, 0, 3 * s), neck=(-14, 0, 0),
                     left=up if s < 0 else low, right=up if s > 0 else low)

    def lift(t, s):  # s = +1 the right knee comes up
        return frame(t, root=(-0.08 * s, -0.1, 0), waist=(2, 0, -2 * s), neck=(6, 0, 0),
                     lfoot=knee if s < 0 else ZERO, rfoot=knee if s > 0 else ZERO,
                     left=cocked if s < 0 else low, right=cocked if s > 0 else low)
    return 2 * BEAT, True, [hit(0, 1), lift(EIGHTH, -1), hit(BEAT, -1), lift(3 * EIGHTH, 1), hit(2 * BEAT, 1)]


def jacking():
    """House jacking: on every beat the chest pumps forward and down with the knees bending
    and the hips going back, on the and it rolls up as the hips come through; the roll leans
    to the left on beats one and two and to the right on three and four. The arms hang bent
    and loose, swinging with the jack, the head nodding."""
    def jack(t, s):  # s = +1 rolling to the left
        return frame(t, root=(0.04 * s, -0.36, 0.12), root_rot=(-6, 0, 2 * s), waist=(-18, 6 * s, 5 * s),
                     neck=(-10, 0, 0), left=arm(40, 15, 0, 95), right=arm(40, 15, 0, 95))

    def roll(t, s):
        return frame(t, root=(0.06 * s, -0.08, -0.04), root_rot=(2, 0, 3 * s), waist=(4, 10 * s, 6 * s),
                     neck=(4, 0, 0), left=arm(15, 18, 0, 65), right=arm(15, 18, 0, 65))
    return 4 * BEAT, True, [jack(0, 1), roll(EIGHTH, 1), jack(BEAT, 1), roll(3 * EIGHTH, -1),
                            jack(2 * BEAT, -1), roll(5 * EIGHTH, -1), jack(3 * BEAT, -1), roll(7 * EIGHTH, 1),
                            jack(4 * BEAT, 1)]


def cutting_shapes():
    """Cutting shapes: the right foot crosses in front of the left on the beat, the hips
    turning into it; on the and it kicks out to the side, lands home on the next beat, and
    the left crosses on the beat after. The forearms cut flat across the chest against the
    step, one hand slicing in past the midline while the other opens out to the side."""
    cross, kick = (-0.55, 0, -0.45), (0.35, 0.35, -0.1)

    def cut(side, inward):   # a hand at chest height (waist frame): across the midline, or out wide
        point = (-0.3, 0.95, -1.05) if inward else (1.75, 1.1, -0.55)
        return Reach("waist", (side * point[0], point[1], point[2]), arm(70, 10 if inward else 50, 0, 60),
                     pole=CUT_POLE)

    def crossed(t, s):  # s = +1 the right foot crosses over
        c = (s * cross[0], cross[1], cross[2])
        return frame(t, root=(0, -0.32, 0), root_rot=(0, 18 * s, 0), waist=(-6, 8 * s, 0), neck=(-10, -12 * s, 0),
                     lfoot=c if s < 0 else ZERO, rfoot=c if s > 0 else ZERO,
                     left=cut(-1, s > 0), right=cut(1, s < 0))

    def kicked(t, s):
        k = (s * kick[0], kick[1], kick[2])
        return frame(t, root=(-0.08 * s, -0.12, 0), root_rot=(0, -6 * s, 0), waist=(-4, -6 * s, 0),
                     lfoot=k if s < 0 else ZERO, rfoot=k if s > 0 else ZERO,
                     left=cut(-1, s < 0), right=cut(1, s > 0))

    def home(t):  # both feet home, the dip of the landing, both hands in front
        return frame(t, root=(0, -0.3, 0), waist=(-6, 0, 0), neck=(-10, 0, 0),
                     left=Reach("waist", (-0.75, 0.9, -1.05), arm(60, 20, 0, 70), pole=CUT_POLE),
                     right=Reach("waist", (0.75, 0.9, -1.05), arm(60, 20, 0, 70), pole=CUT_POLE))
    return 4 * BEAT, True, [crossed(0, 1), kicked(EIGHTH, 1), home(BEAT), kicked(3 * EIGHTH, -1),
                            crossed(2 * BEAT, -1), kicked(5 * EIGHTH, -1), home(3 * BEAT),
                            kicked(7 * EIGHTH, 1), crossed(4 * BEAT, 1)]


def berlin_sway():
    """Minimal techno: the weight sways onto the right foot for two beats and onto the left
    for two, the free heel lifting off the floor; the knees give and the head nods on every
    beat. Arms low and loosely bent, the hands by the hips, the shoulders rolling a little
    with the sway."""
    heel = (0, FOOT_HALF * math.sin(math.radians(20)) + 0.04, 0.05)

    def nod(t, s, second):  # s = +1 weight on the right foot
        h = (s * -0.04, heel[1], heel[2]) if second else ZERO
        return frame(t, root=(0.1 * s, -0.24, 0), root_rot=(0, -3 * s, -2 * s), waist=(-3, -4 * s, -3 * s),
                     neck=(-12, 0, 0), lfoot=h if s > 0 else ZERO, rfoot=h if s < 0 else ZERO,
                     lpitch=-20 if second and s > 0 else 0, rpitch=-20 if second and s < 0 else 0,
                     left=arm(12, 10, 0, 45), right=arm(18, 10, 0, 60))

    def rise(t, s):
        return frame(t, root=(0.08 * s, -0.12, 0), root_rot=(0, -2 * s, -1 * s), waist=(0, -2 * s, -2 * s),
                     neck=(2, 0, 0), left=arm(8, 10, 0, 40), right=arm(12, 10, 0, 50))
    return 4 * BEAT, True, [nod(0, 1, False), rise(EIGHTH, 1), nod(BEAT, 1, True), rise(3 * EIGHTH, 0),
                            nod(2 * BEAT, -1, False), rise(5 * EIGHTH, -1), nod(3 * BEAT, -1, True),
                            rise(7 * EIGHTH, 0), nod(4 * BEAT, 1, False)]


def liquid():
    """Liquid arms: the hands orbit each other in front of the chest and face, one
    turn per bar: both sweep across together, the near hand rising over as the far one
    passes under it, the forearms crossing and parting. Many keys with linear easing keep the
    path flowing; the body bobs on every beat and the chest turns toward the hands. The
    wrists stay straight, so a held glowstick (the gear, ClubDance.sticks) runs along its forearm."""
    keys = round(4 * BEAT * FPS / GLOW_KEY_FRAMES)
    wide, rise, centre_x, centre_y, reach, depth = 0.6, 0.5, 0.45, 1.35, -1.15, 0.15

    def at(k):
        a = 2 * math.pi * k / keys
        bob = -0.2 - 0.08 * math.cos(2 * math.pi * k * GLOW_KEY_FRAMES / FPS / BEAT)   # lowest on the beat
        right = (centre_x + wide * math.cos(a), centre_y + rise * math.sin(a), reach + depth * math.cos(a))
        left = (-centre_x + wide * math.cos(a), centre_y - rise * math.sin(a), reach - depth * math.cos(a))
        return frame(k * GLOW_KEY_FRAMES / FPS, root=(0, bob, 0), waist=(0, -8 * math.cos(a), 0),
                     neck=(-6 - 6 * math.cos(2 * math.pi * k * GLOW_KEY_FRAMES / FPS / BEAT), -6 * math.cos(a), 0),
                     right=Reach("waist", right, arm(80, 20, 0, 70), pole=GLOW_POLE),
                     left=Reach("waist", left, arm(80, 20, 0, 70), pole=GLOW_POLE),
                     root_ease="Linear", ease="Linear")
    return 4 * BEAT, True, [at(k) for k in range(keys + 1)]
