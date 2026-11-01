"""The phase 6a restaurant NPC set (NPC_ANIMATIONS, written to out/ itself): seated customers at a grill table and
standing staff, built in npc.py's upper-body fit.
"""
from ..npc import (
    BODY_FRONT, BOW_DEG, BOWL, CHOPSTICKS_AT_LIPS, COUNTER_EDGE_Z, COUNTER_TOP_Y, GLASS, GLASS_AT_LIPS,
    GLASS_FROM_EDGE, GRILL_HAND, HEAD_AND_ARMS, LEFT_ARM, NPC_SCALE, ON_TOP, PLATE, POUR_ABOVE, seated, SHOULDER_Y,
    sit, stand, TABLE_EDGE_Z, TAP_LIFT, UPPER_BODY, work, WORK_Y,
)
from ..rig import add, arm, ELBOW, HAND, mirror_x, norm, Reach, SHOULDER_TOP, WRIST


def eat():
    """Seated loop. Leaning in, the right hand dips chopsticks to the plate, lifts the food
    to the mouth, chews with a nod and goes back to the plate; the left hand rests by the
    bowl."""
    hover = add(PLATE, (0.0, 0.25, 0.0))
    left = Reach("root", BOWL, arm(40, 5, 0, 50))

    def over_plate(t):
        return sit(t, waist=(-12, 0, 0), neck=(-18, 0, 0), left=left,
                   right=Reach("root", hover, arm(50, 0, 0, 50), wrist=-10))
    return 3.0, True, [
        over_plate(0.0),
        sit(0.5, waist=(-14, 0, 0), neck=(-22, 0, 0), left=left,
            right=Reach("root", PLATE, arm(50, 0, 0, 40), wrist=-15)),
        sit(1.0, waist=(-11, 0, 0), neck=(-14, 0, 0), left=left,
            right=Reach("root", add(hover, (0.05, 0.25, 0.2)), arm(50, 0, 0, 70), wrist=-5)),
        sit(1.5, waist=(-8, 0, 0), neck=(-6, 0, 0), left=left,
            right=Reach("neck", CHOPSTICKS_AT_LIPS, arm(40, 0, 0, 120)), lift="touch"),
        sit(2.0, waist=(-8, 0, 0), neck=(-12, 0, 0), left=left,
            right=Reach("root", add(hover, (0.1, 0.45, 0.3)), arm(45, 0, 0, 80), wrist=-5)),
        sit(2.5, waist=(-10, 0, 0), neck=(-6, 0, 0), left=left,
            right=Reach("root", add(hover, (0.05, 0.15, 0.15)), arm(50, 0, 0, 60), wrist=-10)),
        over_plate(3.0),
    ]


def drink():
    """Seated once-off. The right hand takes a glass from the table, brings it to the lips
    and the head tips back to drink, then sets it down."""
    return 2.5, False, [
        sit(0.0),
        sit(0.5, waist=(-10, 0, 0), neck=(-8, 0, 0), right=Reach("root", GLASS, arm(50, 5, 0, 40))),
        sit(1.0, neck=(6, 0, 0), right=Reach("neck", GLASS_AT_LIPS, arm(40, 5, 0, 120)), lift="touch"),
        sit(1.6, waist=(4, 0, 0), neck=(16, 0, 0), right=Reach("neck", GLASS_AT_LIPS, arm(40, 5, 0, 120)),
            lift="touch"),
        sit(2.0, waist=(-10, 0, 0), neck=(-8, 0, 0), right=Reach("root", GLASS, arm(50, 5, 0, 40))),
        sit(2.5),
    ]


def chat():
    """Seated loop. Turned toward a neighbour on the left, the right hand talks: an open
    hand rising and turning out at chest height, with small nods; halfway the head comes
    back toward the table."""
    def talk(t, head, hand, ext, wrist):
        return sit(t, waist=(-3, 6, 0), neck=head, right=Reach("root", hand, arm(40, 5, ext, 90), wrist=wrist))
    return 4.0, True, [
        talk(0.0, (-3, 22, 0), (0.85, 1.1, -1.15), -15, -10),
        talk(1.0, (-10, 22, 0), (0.5, 1.55, -1.4), 30, 20),
        talk(2.0, (-2, 8, 0), (0.85, 1.05, -1.2), 0, -10),
        talk(3.0, (-9, 16, 0), (0.55, 1.5, -1.45), 25, 15),
        talk(4.0, (-3, 22, 0), (0.85, 1.1, -1.15), -15, -10),
    ]


def laugh():
    """Seated once-off. Leans back laughing with the head tipped up, the right hand on the
    chest, the shoulders shaking, then settles."""
    chest = Reach("waist", (0.85, 0.75, -(BODY_FRONT + ON_TOP + 0.15)), arm(45, 10, 0, 120))   # right chest
    return 2.0, False, [
        sit(0.0),
        sit(0.3, waist=(10, 0, 0), neck=(14, 0, 0), right=chest, lift="touch"),
        sit(0.5, waist=(6, 0, 3), neck=(9, 0, 0), right=chest, lift="touch"),
        sit(0.7, waist=(11, 0, -3), neck=(15, 0, 0), right=chest, lift="touch"),
        sit(0.9, waist=(6, 0, 3), neck=(9, 0, 0), right=chest, lift="touch"),
        sit(1.1, waist=(9, 0, 0), neck=(8, 0, 0), right=chest, lift="touch"),
        sit(1.5, waist=(2, 0, 0), neck=(2, 0, 0)),
        sit(2.0),
    ]


def toast():
    """Seated once-off (geonbae). The right hand takes a glass, raises it toward the
    table's centre, taps it, drinks with the head back and sets it down."""
    raised = (0.3, SHOULDER_Y - 0.05, TABLE_EDGE_Z - 0.25)
    hint = arm(80, 0, 0, 30)
    return 2.5, False, [
        sit(0.0),
        sit(0.35, waist=(-10, 0, 0), neck=(-8, 0, 0), right=Reach("root", GLASS, arm(50, 5, 0, 40))),
        sit(0.85, waist=(-10, 0, 0), neck=(-4, 0, 0), right=Reach("root", raised, hint), lift="raised"),
        sit(1.0, waist=(-11, 0, 0), neck=(-5, 0, 0), right=Reach("root", add(raised, (0, -0.08, -0.12)), hint),
            lift="raised"),
        sit(1.2, waist=(-10, 0, 0), neck=(-4, 0, 0), right=Reach("root", raised, hint), lift="raised"),
        sit(1.65, waist=(3, 0, 0), neck=(15, 0, 0), right=Reach("neck", GLASS_AT_LIPS, arm(40, 5, 0, 120)),
            lift="touch"),
        sit(2.1, waist=(-10, 0, 0), neck=(-8, 0, 0), right=Reach("root", GLASS, arm(50, 5, 0, 40))),
        sit(2.5),
    ]


def grill():
    """Seated loop. Leaning in, the right hand reaches tongs to the grill, lifts and turns
    the meat, lays it back and withdraws; the left hand steadies on the table's edge."""
    ready = add(GRILL_HAND, (0.15, 0.1, 0.75))
    hint = arm(70, 0, 0, 30)
    left = Reach("root", mirror_x(add(GLASS, (0.0, 0.0, GLASS_FROM_EDGE / NPC_SCALE))), arm(50, 5, 0, 40))

    def sit(t, **k):   # the left hand steadies on the table's edge
        return seated(t, left=left, **k)
    return 3.0, True, [
        sit(0.0, waist=(-12, 0, 0), neck=(-15, 0, 0), right=Reach("root", ready, hint, wrist=-10)),
        sit(0.7, waist=(-26, 0, 0), neck=(-16, 0, 0), right=Reach("root", GRILL_HAND, hint, wrist=-20)),
        sit(1.2, waist=(-25, 0, 0), neck=(-15, 0, 0), right=Reach("root", add(GRILL_HAND, (0.05, 0.2, 0.1)), hint,
                                                                   wrist=-50)),
        sit(1.6, waist=(-26, 0, 0), neck=(-16, 0, 0), right=Reach("root", add(GRILL_HAND, (-0.05, 0, 0)), hint,
                                                                   wrist=10)),
        sit(2.2, waist=(-16, 0, 0), neck=(-16, 0, 0), right=Reach("root", ready, hint, wrist=-5)),
        sit(3.0, waist=(-12, 0, 0), neck=(-15, 0, 0), right=Reach("root", ready, hint, wrist=-10)),
    ]


def bow():
    """Standing once-off: the host's greeting. The hands come together in front, a polite
    bow from the waist, a pause, back up, hands down."""
    clasp = (0.7, 0.25, -1.25)   # waist frame: hands in front of the thighs, as close together as the
                                 # block arms come while the forearms keep ARM_RADIUS off the torso
    hands = dict(right=Reach("waist", clasp, arm(20, 10, 0, 70)),
                 left=Reach("waist", mirror_x(clasp), arm(20, 10, 0, 70)))
    return 2.0, False, [
        stand(0.0),
        stand(0.4, **hands),
        stand(0.9, waist=(-BOW_DEG, 0, 0), neck=(-12, 0, 0), **hands),
        stand(1.3, waist=(-BOW_DEG, 0, 0), neck=(-15, 0, 0), **hands),
        stand(1.7, **hands),
        stand(2.0),
    ]


def cook():
    """Standing loop at a work top. Looking down at the griddle, the right hand works a
    spatula (scrape, flip, press) while the left presses and steadies."""
    spat = (0.8, WORK_Y, COUNTER_EDGE_Z - 0.85)
    press = (-0.9, WORK_Y, COUNTER_EDGE_Z - 0.75)
    rh, lh = arm(40, 5, 0, 70), arm(40, 5, 0, 70)

    def at(t, r, l, wrist=-10, neck=-25, lift="worktop"):
        return work(t, waist=(-3, 0, 0), neck=(neck, 0, 0), right=Reach("root", r, rh, wrist=wrist),
                    left=Reach("root", l, lh, wrist=-10), lift=lift)
    return 3.0, True, [
        at(0.0, spat, press),
        at(0.5, add(spat, (-0.1, 0, -0.2)), press, wrist=-15),
        at(1.0, add(spat, (0, 0.35, -0.2)), press, wrist=35, lift="raised"),
        at(1.4, add(spat, (0.05, 0, -0.1)), press, neck=-28),
        at(1.9, add(spat, (0.05, 0, -0.1)), add(press, (0.1, 0, -0.3))),
        at(2.4, add(spat, (0.1, 0, 0.0)), press),
        at(3.0, spat, press),
    ]


def pour():
    """Standing loop at the bar. The right hand shakes a shaker up by the right shoulder,
    swinging it back over the shoulder and forward again, then pours into a glass on the
    counter; the left hand rests on the counter's edge throughout."""
    shake_fwd, shake_back = (0.95, 2.1, -1.1), (1.2, 2.4, -0.7)   # the shaker's swing beside the head
    glass = (0.75, COUNTER_TOP_Y + POUR_ABOVE, COUNTER_EDGE_Z - 0.6)
    left = Reach("root", (-0.8, WORK_Y, COUNTER_EDGE_Z - 0.4), arm(40, 5, 0, 60))

    def shake(t, b):
        return work(t, waist=(0, 3 if b else -2, 0), neck=(-4, 0, 0), left=left, lift="raised",
                    right=Reach("root", shake_back if b else shake_fwd, arm(100, 20, 0, 120), wrist=-10))

    def pouring(t, wrist, lift=0.0):
        return work(t, waist=(-6, 0, 0), neck=(-18, 0, 0), left=left,
                    right=Reach("root", add(glass, (0, lift, 0)), arm(60, 5, 0, 70), wrist=wrist))
    return 4.0, True, [shake(i * 0.25, i % 2 == 1) for i in range(7)] + [
        pouring(2.0, -10, 0.15), pouring(2.4, 45), pouring(3.0, 50), pouring(3.4, 0, 0.2),
        shake(4.0, False),
    ]


def carry_tray():
    """Standing loop, keys the left arm only: the elbow hanging by the waist beside the
    torso, the forearm level forward with the hand under a tray, a small bob; the walk or
    idle underneath moves everything else."""
    hang = (0.0, ELBOW[1], 0.0)   # pole: the elbow straight below the shoulder top, as it hangs
    forearm = norm(WRIST) + norm(HAND)
    tray = (-SHOULDER_TOP[0], SHOULDER_TOP[1] + ELBOW[1], -forearm)   # waist frame: level forward of it
    hint = arm(0, 5, 0, 90)

    def held(t, dy):
        return stand(t, left=Reach("waist", add(tray, (0, dy, 0)), hint, pole=hang))
    return 2.0, True, [held(0.0, 0), held(0.5, -0.04), held(1.0, 0), held(1.5, -0.04), held(2.0, 0)]


def tablet():
    """Standing loop, keys the head and arms: a tablet held at chest height in the left hand,
    the right forefinger tapping it, the head down to it with a glance up."""
    pad = Reach("root", (-0.5, 1.15, -1.3), arm(30, -5, 0, 100), wrist=-30)
    tap = (0.45, 1.2, -1.3)
    hint = arm(30, -5, 0, 100)

    def at(t, lift, dx=0.0, neck=(-25, 0, 0)):
        return stand(t, neck=neck, left=pad, right=Reach("root", add(tap, (dx, lift, 0)), hint, wrist=-20))
    return 3.0, True, [
        at(0.0, TAP_LIFT), at(0.3, 0), at(0.6, TAP_LIFT), at(0.9, 0, 0.1), at(1.2, TAP_LIFT, 0.1),
        at(1.8, TAP_LIFT, 0.05, neck=(-3, 8, 0)), at(2.4, TAP_LIFT), at(2.7, 0), at(3.0, TAP_LIFT),
    ]


# Name -> (builder, body, keyed poses). Names are final:
# the NPC script keys its animation ids by them.
NPC_ANIMATIONS = {
    "Eat": (eat, "seated", UPPER_BODY),
    "Drink": (drink, "seated", UPPER_BODY),
    "Chat": (chat, "seated", UPPER_BODY),
    "Laugh": (laugh, "seated", UPPER_BODY),
    "Toast": (toast, "seated", UPPER_BODY),
    "Grill": (grill, "seated", UPPER_BODY),
    "Bow": (bow, "standing", UPPER_BODY),
    "Cook": (cook, "standing", UPPER_BODY),
    "Pour": (pour, "standing", UPPER_BODY),
    "CarryTray": (carry_tray, "standing", LEFT_ARM),
    "Tablet": (tablet, "standing", HEAD_AND_ARMS),
}
