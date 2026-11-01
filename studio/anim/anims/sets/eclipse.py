"""The phase 6e ECLIPSE moves: the club NPCs' easy, energetic and showy dances and Hina's DJ loops and reactions.
Their names, beats and folders are in sets/dances.py.
"""
from ..rig import arm, DECKS, EARCUP, frame, UP_V

# ---------------------------------------------------------------- the phase 6e animations
def bounce():
    """Easy groove. Knees dip on each beat, two dips per loop; shoulders rock toward a
    different side on each dip and the arms bob bent at the elbows."""
    def up(t, rock):
        return frame(t, root=(0, -0.05, 0), waist=(0, rock * 3, 0),
                     left=arm(15, 10, 0, 70), right=arm(15, 10, 0, 70))

    def down(t, rock):
        return frame(t, root=(0, -0.35, 0), waist=(-6, rock * 8, rock * 3), neck=(-10, 0, 0),
                     left=arm(25, 12, 0, 85), right=arm(25, 12, 0, 85))
    return 1.0, True, [up(0.0, 0), down(0.25, 1), up(0.5, 0), down(0.75, -1), up(1.0, 0)]


def two_step():
    """Easy groove. Step right, close left, step left, close right; the body dips as each
    lead foot lands and the bent arms swing against the step. Centred on the spot."""
    c = -0.3  # both feet start a third of a step left so the loop is centred
    swing_r = dict(left=arm(5, 10, 0, 90), right=arm(30, 10, 0, 90))
    swing_l = dict(left=arm(30, 10, 0, 90), right=arm(5, 10, 0, 90))
    return 2.0, True, [
        frame(0.0, root=(c, -0.1, 0), lfoot=(c, 0, 0), rfoot=(c, 0, 0), **swing_l),
        # right foot lifts and travels right
        frame(0.25, root=(c + 0.15, -0.12, 0), root_rot=(0, 0, -2), waist=(0, -6, 0),
              lfoot=(c, 0, 0), rfoot=(c + 0.3, 0.3, 0), **swing_r),
        # right foot lands, dip
        frame(0.5, root=(c + 0.3, -0.35, 0), root_rot=(0, 0, -3), waist=(-4, -10, 2),
              neck=(-8, 0, 0), lfoot=(c, 0, 0), rfoot=(c + 0.6, 0, 0), **swing_r),
        # left foot lifts and closes
        frame(0.75, root=(c + 0.45, -0.12, 0), root_rot=(0, 0, -2), waist=(0, -4, 0),
              lfoot=(c + 0.3, 0.3, 0), rfoot=(c + 0.6, 0, 0), **swing_l),
        frame(1.0, root=(c + 0.6, -0.1, 0), lfoot=(c + 0.6, 0, 0), rfoot=(c + 0.6, 0, 0), **swing_l),
        # left foot lifts and travels back left
        frame(1.25, root=(c + 0.45, -0.12, 0), root_rot=(0, 0, 2), waist=(0, 6, 0),
              lfoot=(c + 0.3, 0.3, 0), rfoot=(c + 0.6, 0, 0), **swing_l),
        # left foot lands, dip
        frame(1.5, root=(c + 0.3, -0.35, 0), root_rot=(0, 0, 3), waist=(-4, 10, -2),
              neck=(-8, 0, 0), lfoot=(c, 0, 0), rfoot=(c + 0.6, 0, 0), **swing_l),
        # right foot lifts and closes
        frame(1.75, root=(c + 0.15, -0.12, 0), root_rot=(0, 0, 2), waist=(0, 4, 0),
              lfoot=(c, 0, 0), rfoot=(c + 0.3, 0.3, 0), **swing_r),
        frame(2.0, root=(c, -0.1, 0), lfoot=(c, 0, 0), rfoot=(c, 0, 0), **swing_l),
    ]


def arm_sway():
    """Easy groove. Hips and chest sway side to side with a dip through the middle; both
    arms float at chest height in front and swing with the sway."""
    def side(t, d):  # d = +1 sway left, -1 sway right
        return frame(t, root=(-0.15 * d, -0.1, 0), root_rot=(0, 0, 3 * d), waist=(0, 4 * d, 4 * d),
                     neck=(0, 0, -4 * d),
                     left=arm(45, 8 + 14 * d, 0, 60), right=arm(45, 8 - 14 * d, 0, 60))

    def mid(t):
        return frame(t, root=(0, -0.3, 0), waist=(-4, 0, 0), neck=(-6, 0, 0),
                     left=arm(50, 8, 0, 70), right=arm(50, 8, 0, 70))
    return 2.0, True, [side(0.0, 1), mid(0.5), side(1.0, -1), mid(1.5), side(2.0, 1)]


def fist_pump():
    """Energetic. Right fist punches the air twice per loop, the body dropping and the
    head nodding on each hit; the left fist pumps low at the side."""
    def cock(t):
        return frame(t, root=(0, -0.1, 0), neck=(4, 0, 0),
                     right=arm(95, 25, 0, 110), left=arm(25, 15, 0, 95))

    def hit(t):
        return frame(t, root=(0, -0.35, 0), waist=(-4, 0, 3), neck=(-10, 0, 0),
                     right=arm(165, 15, 0, 10), left=arm(40, 15, 0, 75))
    return 1.0, True, [cock(0.0), hit(0.25), cock(0.5), hit(0.75), cock(1.0)]


def shuffle():
    """Energetic. Running-man shuffle in place: a knee comes up while the standing foot
    slides back, the lifted foot lands in front, then the other side. Arms pump opposite
    to the legs."""
    def knee_up(t, s):  # s = -1 left knee up, +1 right knee up
        up, stand = (0, 0.6, -0.25), (0, 0, 0)
        return frame(t, root=(0, -0.1, 0), waist=(-8, 6 * s, 0), neck=(-4, 0, 0),
                     lfoot=up if s < 0 else stand, rfoot=up if s > 0 else stand,
                     left=arm(40 if s > 0 else -15, 10, 0, 90), right=arm(40 if s < 0 else -15, 10, 0, 90))

    def land(t, s):  # the foot that was up lands in front
        front, back = (0, 0, -0.4), (0, 0, 0)
        return frame(t, root=(0, -0.3, -0.2), waist=(-10, 0, 0), neck=(-8, 0, 0),
                     lfoot=front if s < 0 else back, rfoot=front if s > 0 else back,
                     left=arm(15, 10, 0, 90), right=arm(15, 10, 0, 90))
    return 1.0, True, [knee_up(0.0, -1), land(0.25, -1), knee_up(0.5, 1), land(0.75, 1), knee_up(1.0, -1)]


def jump():
    """Energetic. Crouch with arms swung back, spring up with the arms thrown up and the
    feet tucked, land soft in a crouch, stand. The body rises a stud above the spot and
    comes back down to it."""
    return 1.0, True, [
        frame(0.0, root=(0, -0.1, 0)),
        frame(0.2, root=(0, -0.5, -0.15), waist=(-15, 0, 0), neck=(5, 0, 0),
              left=arm(-30, 10, 0, 20), right=arm(-30, 10, 0, 20)),
        frame(0.45, root=(0, 1.0, 0), waist=(4, 0, 0), neck=(10, 0, 0),
              lfoot=(0, 1.2, 0.1), rfoot=(0, 1.2, 0.1), left=UP_V, right=UP_V),
        frame(0.7, root=(0, -0.55, -0.1), waist=(-12, 0, 0), neck=(-6, 0, 0),
              left=arm(40, 20, 0, 60), right=arm(40, 20, 0, 60)),
        frame(1.0, root=(0, -0.1, 0)),
    ]


def spin():
    """Showy. One full turn on the spot with the arms out, a dip with the arms pulled in,
    then a ta-da with both arms up, and back to arms out. The turn is linear; the feet
    pivot with the body."""
    out = arm(10, 70, 0, 20)
    turn = [frame(i * 0.25, root=(0, -0.15, 0), root_rot=(0, 90 * i, 0), feet_yaw=90 * i,
                  left=out, right=out, root_ease="Linear") for i in range(5)]
    return 2.0, True, turn + [
        frame(1.25, root=(0, -0.4, 0), waist=(-6, 0, 0), neck=(-10, 0, 0),
              left=arm(30, 15, 0, 90), right=arm(30, 15, 0, 90)),
        frame(1.5, root=(0, -0.05, 0), waist=(4, 0, 0), neck=(10, 0, 0),
              left=arm(160, 35, 0, 5), right=arm(160, 35, 0, 5)),
        frame(2.0, root=(0, -0.15, 0), left=out, right=out, root_ease="Linear"),
    ]


def hands_up_wave():
    """Showy. Both arms straight up, the whole body sweeping left and right with them and
    dipping through the middle; the hands flick on each sweep."""
    def sweep(t, d):  # d = +1 sweep left, -1 sweep right
        return frame(t, root=(-0.15 * d, -0.1, 0), root_rot=(0, 0, 3 * d), waist=(2, 0, 6 * d),
                     neck=(8, 0, 2 * d),
                     left=arm(165, 25 + 20 * d, 0, 10, wrist=15), right=arm(165, 25 - 20 * d, 0, 10, wrist=15))

    def mid(t):
        return frame(t, root=(0, -0.35, 0), waist=(-2, 0, 0), neck=(-4, 0, 0),
                     left=arm(160, 25, 0, 20, wrist=-15), right=arm(160, 25, 0, 20, wrist=-15))
    return 2.0, True, [sweep(0.0, 1), mid(0.5), sweep(1.0, -1), mid(1.5), sweep(2.0, 1)]


def dj_decks():
    """Hina's loop. Hands on the decks, head nodding twice per loop with a small knee bob;
    the right hand nudges a jog wheel, then the left hand rides a fader."""
    return 1.0, True, [
        frame(0.0, left=DECKS, right=DECKS),
        frame(0.25, root=(0, -0.22, 0), waist=(-6, 0, 0), neck=(-14, 0, 0),
              left=DECKS, right=arm(40, 4, 12, 45, wrist=-10)),
        frame(0.5, left=DECKS, right=arm(40, 4, -6, 45, wrist=-10)),
        frame(0.75, root=(0, -0.22, 0), waist=(-6, 0, 0), neck=(-14, 0, 0),
              left=arm(42, 4, 10, 50, wrist=-10), right=DECKS),
        frame(1.0, left=DECKS, right=DECKS),
    ]


def dj_headphone():
    """Hina's loop. Right hand presses the headphone cup to her ear, head tilted into it
    and nodding; the left hand works the jog wheel."""
    tilt = (0, 0, -10)
    nod = (-12, 0, -10)

    def held(t, down, jog):
        return frame(t, root=(0, -0.22 if down else -0.1, 0), waist=(-5 if down else -2, 0, 0),
                     neck=nod if down else tilt, right=EARCUP,
                     left=arm(40, 4, jog, 45, wrist=-10))
    return 2.0, True, [held(0.0, False, 0), held(0.25, True, 10), held(0.5, False, -6),
                       held(0.75, True, 10), held(1.0, False, 0), held(1.25, True, 10),
                       held(1.5, False, -6), held(1.75, True, 10), held(2.0, False, 0)]


def dj_hands_up():
    """Hina's loop. Both hands leave the decks and go up in a V, two bounces up there,
    then back down to the decks for a nod."""
    return 2.0, True, [
        frame(0.0, left=DECKS, right=DECKS),
        frame(0.4, root=(0, -0.05, 0), waist=(4, 0, 0), neck=(10, 0, 0), left=UP_V, right=UP_V),
        frame(0.7, root=(0, -0.3, 0), waist=(-2, 0, 0), neck=(-6, 0, 0),
              left=arm(160, 25, 0, 20), right=arm(160, 25, 0, 20)),
        frame(1.0, root=(0, -0.05, 0), waist=(4, 0, 0), neck=(10, 0, 0), left=UP_V, right=UP_V),
        frame(1.3, root=(0, -0.3, 0), waist=(-2, 0, 0), neck=(-6, 0, 0),
              left=arm(160, 25, 0, 20), right=arm(160, 25, 0, 20)),
        frame(1.7, root=(0, -0.22, 0), waist=(-6, 0, 0), neck=(-12, 0, 0), left=DECKS, right=DECKS),
        frame(2.0, left=DECKS, right=DECKS),
    ]


def dj_point():
    """Hina's one-shot reaction. Right arm leaves the decks and points out at the crowd,
    pulsing twice with the beat, then returns to the decks. Starts and ends in the decks
    pose so it blends with the loops."""
    point = arm(105, 15, 0, 0)
    return 1.5, False, [
        frame(0.0, left=DECKS, right=DECKS),
        frame(0.3, waist=(2, 8, 0), neck=(5, 8, 0), left=DECKS, right=point),
        frame(0.6, root=(0, -0.25, 0), waist=(-3, 8, 0), neck=(-6, 8, 0), left=DECKS,
              right=arm(112, 15, 0, 0)),
        frame(0.9, waist=(2, 8, 0), neck=(5, 8, 0), left=DECKS, right=arm(102, 15, 0, 0)),
        frame(1.2, root=(0, -0.2, 0), waist=(-3, 4, 0), neck=(-6, 4, 0), left=DECKS, right=point),
        frame(1.5, left=DECKS, right=DECKS),
    ]


def dj_wave():
    """Hina's one-shot reaction. Right upper arm out to the side, forearm up, palm to the
    crowd, waving side to side three times, then back to the decks."""
    def wave(t, elbow):
        return frame(t, waist=(2, 0, 3), neck=(4, 0, 4), left=DECKS, right=arm(20, 80, 90, elbow))
    return 2.0, False, [
        frame(0.0, left=DECKS, right=DECKS),
        wave(0.35, 70), wave(0.6, 105), wave(0.85, 70), wave(1.1, 105), wave(1.35, 70),
        frame(1.7, root=(0, -0.2, 0), neck=(-8, 0, 0), left=DECKS, right=DECKS),
        frame(2.0, left=DECKS, right=DECKS),
    ]
