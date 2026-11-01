"""The phase 6b1 food set (FOOD_ANIMATIONS, written to out/Food), built in npc.py's upper-body fit."""
from ..npc import (
    BODY_FRONT, CHOPSTICKS_AT_LIPS, COUNTER_DEPTH, COUNTER_EDGE_Z, COUNTER_HALF_X, GLASS, GLASS_FROM_EDGE,
    GRILL_HAND, GRILL_NEAR_Z, LAP_LEFT, MOUTH, NPC_SCALE, ON_TOP, PLATE, POUR_ABOVE, sit, STAND_HIP, STANDING_LEGS,
    TABLE_EDGE_Z, TABLE_TOP_T, TABLE_TOP_Y, TABLE_TOP_Z, TONGS, upper, UPPER_BODY,
)
from ..rig import add, arm, ELBOW, mirror_x, Reach, scale, WAIST, ZERO

# ---------------------------------------------------------------- the 6b1 set: food animations
# Fifteen more upper-body animations in the 6a set's frame and style (phase 6b1, decision 44): the
# core grill moves and the reactions of a seated diner, the service moves of standing staff. Each
# starts and ends at its body's rest pose and plays once. Tongs, scissors, chopsticks, plates,
# trays, bottles and folders are mimed: the hands carry the reading.
TONGS_LIFT = 0.45          # a pinched piece lifted clear of the grate or plate: the tongs' rise (studs)
STAND_TABLE_Y = (TABLE_TOP_Z + TABLE_TOP_T) / NPC_SCALE - STAND_HIP   # a grill table's top for staff
STAND_TABLE_BOX = ("table", "root",
                   (0.0, (STAND_TABLE_Y - STAND_HIP) / 2, COUNTER_EDGE_Z - COUNTER_DEPTH / 2 / NPC_SCALE),
                   (COUNTER_HALF_X / NPC_SCALE, (STAND_TABLE_Y + STAND_HIP) / 2, COUNTER_DEPTH / 2 / NPC_SCALE))
TRAY_HALF = 0.85           # a held tray: each hand this far either side of the midline
TRAY_CHEST = 1.0           # root-frame height of a tray carried at chest height
TRAY_AHEAD = -1.25         # a carried tray's hands: this far forward of the hip line
LEAD_OUT, LEAD_UP, LEAD_AHEAD = 0.75, 0.25, -0.2   # lead(): the hands this far outside a tray's, over the table, ahead
LIFT_REACH = -1.8          # a service-lift opening: the hands' farthest slide into it
TRAY_ON_TABLE = STAND_TABLE_Y + ON_TOP     # a hand holding a tray's lip set on the table


def waist_y(y):
    """A root-frame height as the waist frame's (the waist pivot stands WAIST[1] above the hip line)."""
    return y - WAIST[1]


def staff(t, **k):
    """Standing keyframe at a grill table: the table's top in front (see STAND_TABLE_BOX)."""
    return upper(t, STANDING_LEGS, (STAND_TABLE_BOX,), **k)


def tong_hand(tip, drop=0.0):
    """The hand that holds tongs whose tips are at `tip` (a root-frame point): a forearm behind it."""
    return (tip[0], tip[1] + drop, tip[2] + TONGS)


MEAT_PLATE = (1.5, TABLE_TOP_Y + ON_TOP, GRILL_NEAR_Z - 0.15)          # raw meat on a plate beside the grill
LEFT_EDGE = Reach("root", mirror_x(add(GLASS, (0.0, 0.0, GLASS_FROM_EDGE / NPC_SCALE))), arm(50, 5, 0, 40))
DIP_DISH = (1.3, TABLE_TOP_Y + ON_TOP, TABLE_EDGE_Z - 0.3)               # the ssamjang dish
HOLD_LEAF = (-0.45, 1.0, TABLE_EDGE_Z - 0.2)                              # the left palm holding the leaf


def tongs_place():
    """Seated once-off. The right hand takes a piece of raw meat off the plate beside the grill
    with tongs, carries it over and lays it on the grate; the left hand steadies on the table."""
    plate = tong_hand(MEAT_PLATE)
    grate = tong_hand((GRILL_HAND[0], GRILL_HAND[1], GRILL_HAND[2] - TONGS))
    hint = arm(70, 5, 0, 30)

    def at(t, hand, wrist, waist=-24, left=True, neck=-16):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=LEFT_EDGE if left else LAP_LEFT,
                   right=Reach("root", hand, hint, wrist=wrist))
    return 2.6, False, [
        sit(0.0),
        at(0.45, add(plate, (0.0, TONGS_LIFT / 2, 0.0)), -10, waist=-22),
        at(0.8, plate, -20, waist=-26),
        at(1.05, plate, -28, waist=-26),
        at(1.45, add(plate, (-0.5, TONGS_LIFT, -0.1)), -20),
        at(1.85, add(grate, (0.0, TONGS_LIFT / 2, 0.0)), -25),
        at(2.1, grate, -22),
        at(2.3, add(grate, (0.1, TONGS_LIFT / 2, 0.55)), -5, waist=-14, neck=-12),
        sit(2.6),
    ]


def tongs_flip():
    """Seated once-off. Tongs go to the grate, grip a piece, lift and turn it over with a wrist
    turn, lay it back and withdraw."""
    ready = add(GRILL_HAND, (0.15, 0.1, 0.75))
    hint = arm(70, 0, 0, 30)

    def at(t, hand, wrist, waist=-25, neck=-16):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=LEFT_EDGE,
                   right=Reach("root", hand, hint, wrist=wrist))
    return 2.8, False, [
        sit(0.0),
        at(0.4, ready, -10, waist=-14, neck=-15),
        at(0.85, GRILL_HAND, -20),
        at(1.05, GRILL_HAND, -28),
        at(1.4, add(GRILL_HAND, (0.0, TONGS_LIFT * 0.7, 0.25)), -45),
        at(1.65, add(GRILL_HAND, (-0.05, TONGS_LIFT * 0.8, 0.25)), 20),
        at(1.95, add(GRILL_HAND, (-0.05, 0.0, 0.0)), 10),
        at(2.25, ready, -5, waist=-16),
        sit(2.8),
    ]


def scissors_cut():
    """Seated once-off. The right hand cuts a long strip on the grate into pieces with scissors:
    three snips, moving along the strip; the left hand steadies it with tongs."""
    start = tong_hand((0.95, GRILL_HAND[1], GRILL_HAND[2] - TONGS))
    step = (-0.3, 0.0, 0.0)
    hint = arm(70, 0, 0, 30)
    hold = add(GRILL_HAND, (0.05, 0.0, 0.05))
    over = (0.0, TONGS_LIFT / 2, 0.5)   # both hands hover this far over and behind the grate

    def at(t, n, wrist, waist=-25, hover=False):
        lift = over if hover else ZERO
        return sit(t, waist=(waist, 0, 0), neck=(-16, 0, 0),
                   left=Reach("root", mirror_x(add(hold, lift)), hint, wrist=-15),
                   right=Reach("root", add(add(start, scale(step, n)), lift), hint, wrist=wrist))
    return 3.0, False, [
        sit(0.0),
        at(0.5, 0, -10, waist=-22, hover=True),
        at(0.85, 0, -10),
        at(1.0, 0, -30),
        at(1.15, 0.5, -10),
        at(1.45, 1, -10),
        at(1.6, 1, -30),
        at(1.75, 1.5, -10),
        at(2.05, 2, -10),
        at(2.2, 2, -30),
        at(2.5, 2, -8, waist=-22, hover=True),
        sit(3.0),
    ]


def ssam_wrap():
    """Seated once-off. The left palm holds a lettuce leaf; the right hand lays meat on it with
    chopsticks, dabs ssamjang from the dish, the leaf folds round them and the parcel goes to
    the mouth."""
    lips = Reach("neck", (-0.1, MOUTH[1] - 0.4, MOUTH[2] - 0.5), arm(40, 5, 0, 120), wrist=-5)
    leaf = Reach("root", HOLD_LEAF, arm(40, 0, 0, 70), wrist=-15)
    parcel = Reach("root", add(HOLD_LEAF, (0.2, 0.25, 0.3)), arm(40, 0, 0, 70), wrist=-45)
    hint = arm(50, 0, 0, 50)
    over_leaf = add(HOLD_LEAF, (0.4, 0.3, 0.45))   # the chopsticks' hand over the leaf, tips on it
    away = add(PLATE, (-0.4, 0.4, 0.3))            # the right hand drawn back while the leaf folds

    def at(t, left, right, wrist=-10, waist=-12, neck=-14, lift=None):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=left,
                   right=Reach("root", right, hint, wrist=wrist), lift=lift)
    return 3.8, False, [
        sit(0.0),
        at(0.5, leaf, add(PLATE, (0.0, 0.3, 0.0))),
        at(0.85, leaf, PLATE, wrist=-15),
        at(1.15, leaf, add(over_leaf, (0.0, 0.2, 0.0)), waist=-14, lift="touch"),
        at(1.4, leaf, over_leaf, lift="touch"),
        at(1.7, leaf, add(DIP_DISH, (0.0, 0.3, 0.0))),
        at(1.95, leaf, DIP_DISH, wrist=-15),
        at(2.3, leaf, over_leaf, lift="touch"),
        at(2.6, parcel, away, wrist=-30),
        sit(3.0, waist=(-8, 0, 0), neck=(-8, 0, 0), left=lips, right=Reach("root", away, hint, wrist=-10),
            lift="touch"),
        sit(3.3, waist=(-6, 0, 0), neck=(-4, 0, 0), left=lips, right=Reach("root", away, hint, wrist=-10),
            lift="touch"),
        sit(3.8),
    ]


def chopsticks_pick():
    """Seated once-off. Chopsticks reach to the grill, pick a cooked piece and bring it to the
    mouth, then back to rest."""
    ready = add(GRILL_HAND, (0.0, 0.2, 0.55))
    reach_pt = (GRILL_HAND[0], GRILL_HAND[1], GRILL_HAND[2] + 0.15)
    hint = arm(70, 0, 0, 30)

    def at(t, hand, wrist, waist=-24, neck=-15, frame="root", arm_hint=hint, lift=None):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=LEFT_EDGE,
                   right=Reach(frame, hand, arm_hint, wrist=wrist), lift=lift)
    return 2.6, False, [
        sit(0.0),
        at(0.4, ready, -10, waist=-14),
        at(0.8, reach_pt, -20),
        at(1.0, reach_pt, -30),
        at(1.4, add(reach_pt, (0.0, 0.3, 0.45)), -10, waist=-14),
        at(1.85, CHOPSTICKS_AT_LIPS, -5, waist=-8, neck=-6, frame="neck", arm_hint=arm(40, 0, 0, 120), lift="touch"),
        at(2.2, CHOPSTICKS_AT_LIPS, -5, waist=-8, neck=-2, frame="neck", arm_hint=arm(40, 0, 0, 120), lift="touch"),
        sit(2.6),
    ]


def tray_hands(y, z, bend=0.0, frame="root"):
    """Both hands of a held tray, at root height y and this far forward: the left and right Reaches
    as keyword arguments. In the root frame a bow does not carry them; in the waist frame they
    turn and bow with the torso."""
    hint = arm(35, 5, 0, 90)
    point = (TRAY_HALF, y if frame == "root" else waist_y(y), z)
    return dict(right=Reach(frame, point, hint, wrist=bend),
                left=Reach(frame, mirror_x(point), hint, wrist=bend))


def lead(t):
    """A standing key between rest and a forward reach (and back): the hands brought up by the
    hips, over the table's edge, so the arms do not swing through the table."""
    point = (TRAY_HALF + LEAD_OUT, TRAY_ON_TABLE + LEAD_UP, LEAD_AHEAD)
    hint = arm(25, 5, 0, 60)
    return staff(t, right=Reach("root", point, hint), left=Reach("root", mirror_x(point), hint))


def tray_set_down():
    """Standing once-off. A walnut tray held flat at chest height in both hands: bend a little,
    set it on the table in front, the hands withdraw."""
    return 3.0, False, [
        staff(0.0),
        lead(0.25),
        staff(0.6, **tray_hands(TRAY_CHEST, TRAY_AHEAD)),
        staff(1.2, waist=(-18, 0, 0), neck=(-12, 0, 0), **tray_hands(TRAY_ON_TABLE + 0.3, TRAY_AHEAD - 0.1)),
        staff(1.55, waist=(-20, 0, 0), neck=(-14, 0, 0), **tray_hands(TRAY_ON_TABLE, TRAY_AHEAD - 0.1)),
        staff(1.9, waist=(-14, 0, 0), neck=(-8, 0, 0), **tray_hands(TRAY_ON_TABLE + 0.2, TRAY_AHEAD)),
        lead(2.5),
        staff(3.0),
    ]


def plate_clear():
    """Standing once-off. Reaches forward and picks up two plates, stacking them on the left
    forearm, then straightens."""
    hang = (0.0, ELBOW[1], 0.0)
    forearm = (-0.45, 0.85, -1.35)   # the left forearm held level forward, the hand under the stack
    carry = Reach("root", forearm, arm(30, 5, 0, 90), pole=hang)
    plate_a, plate_b = (0.35, TRAY_ON_TABLE, -1.35), (0.65, TRAY_ON_TABLE, -1.3)
    stack = add(forearm, (0.3, 0.35, 0.0))   # over the left forearm, where a plate is set down
    hint = arm(50, 0, 0, 40)

    def at(t, hand, wrist=-10, waist=-20, neck=-12, left=carry):
        return staff(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=left,
                     right=Reach("root", hand, hint, wrist=wrist))
    return 3.6, False, [
        staff(0.0),
        lead(0.25),
        at(0.65, add(plate_a, (0.0, 0.35, 0.0))),
        at(1.0, plate_a, -15),
        at(1.3, add(plate_a, (0.0, 0.4, -0.1))),
        at(1.65, stack),
        at(1.95, add(plate_b, (0.0, 0.15, 0.0))),
        at(2.25, plate_b, -15),
        at(2.55, add(plate_b, (-0.1, 0.4, -0.1))),
        at(2.85, add(stack, (0.0, 0.1, 0.0))),
        at(3.05, add(plate_b, (0.0, 0.2, -0.1)), waist=-12, neck=-8),
        lead(3.35),
        staff(3.6),
    ]


def grate_swap():
    """Standing once-off. Gloved hands lift a hot grate off the grill in front and set it aside
    on the left, take a fresh one and set it down on the grill: a short careful motion."""
    grate_y, grate_z = TRAY_ON_TABLE + 0.1, -1.3
    aside_y = grate_y + 0.3   # the rest on the left stands a little higher than the grill

    def hands(y, z, frame="root"):
        return tray_hands(y, z, frame=frame)
    return 3.8, False, [
        staff(0.0),
        lead(0.25),
        staff(0.65, waist=(-16, 0, 0), neck=(-14, 0, 0), **hands(grate_y, grate_z)),
        staff(1.0, waist=(-18, 0, 0), neck=(-16, 0, 0), **hands(grate_y, grate_z)),
        staff(1.4, waist=(-10, 0, 0), neck=(-12, 0, 0), **hands(grate_y + 0.4, grate_z + 0.1)),
        staff(1.8, waist=(-8, 28, 0), neck=(-12, 0, 0), **hands(aside_y + 0.3, grate_z + 0.1, "waist")),
        staff(2.1, waist=(-8, 28, 0), neck=(-14, 0, 0), **hands(aside_y, grate_z + 0.1, "waist")),
        staff(2.35, waist=(-8, 28, 0), neck=(-14, 0, 0), **hands(aside_y + 0.3, grate_z + 0.1, "waist")),
        staff(2.75, waist=(-10, 0, 0), neck=(-12, 0, 0), **hands(grate_y + 0.4, grate_z + 0.1)),
        staff(3.1, waist=(-18, 0, 0), neck=(-16, 0, 0), **hands(grate_y, grate_z)),
        staff(3.35, waist=(-12, 0, 0), neck=(-8, 0, 0), **hands(grate_y + 0.25, grate_z)),
        lead(3.6),
        staff(3.8),
    ]


def check_present():
    """Standing once-off. Presents a small folder with both hands, forward, a slight bow: the
    respectful two-handed gesture."""
    def held(y, z, wrist=-10):
        hint = arm(30, 10, 0, 70)
        point = (0.6, waist_y(y), z)
        return dict(right=Reach("waist", point, hint, wrist=wrist),
                    left=Reach("waist", mirror_x(point), hint, wrist=wrist))
    return 3.0, False, [
        staff(0.0),
        lead(0.25),
        staff(0.6, neck=(-4, 0, 0), **held(0.9, -1.1)),
        staff(1.1, waist=(-14, 0, 0), neck=(-12, 0, 0), **held(1.2, -1.45)),
        staff(1.7, waist=(-15, 0, 0), neck=(-14, 0, 0), **held(1.2, -1.45)),
        staff(2.2, waist=(-4, 0, 0), neck=(-4, 0, 0), **held(0.9, -1.1)),
        lead(2.6),
        staff(3.0),
    ]


def pour_two_handed():
    """Standing once-off. The respectful pour: the bottle in the right hand tips into a glass on
    the table in front, the left hand touching the right forearm near the wrist."""
    glass = (0.35, STAND_TABLE_Y + POUR_ABOVE + 0.25, -1.4)
    hint, steady_hint = arm(60, 5, 0, 70), arm(40, 5, 0, 90)

    def at(t, lift, wrist, waist=-8, neck=-18):
        hand = add(glass, (0.0, lift, 0.0))
        return staff(t, waist=(waist, 0, 0), neck=(neck, 0, 0),
                     right=Reach("root", hand, hint, wrist=wrist),
                     left=Reach("root", add(hand, (-0.35, -0.05, 0.3)), steady_hint, wrist=-10), lift="touch")
    return 3.8, False, [
        staff(0.0),
        lead(0.25),
        at(0.7, 0.3, -10),
        at(1.15, 0.15, 10, waist=-10),
        at(1.55, 0.0, 45),
        at(2.35, 0.0, 52),
        at(2.75, 0.15, 10),
        at(3.1, 0.3, -10, waist=-4),
        lead(3.45),
        staff(3.8),
    ]


def lift_load():
    """Standing once-off. Facing a service-lift opening: a tray held at chest height slides
    forward into it, the hands withdraw."""
    return 3.0, False, [
        staff(0.0),
        lead(0.25),
        staff(0.6, **tray_hands(TRAY_CHEST, TRAY_AHEAD)),
        staff(1.3, waist=(-12, 0, 0), neck=(-6, 0, 0), **tray_hands(TRAY_CHEST, LIFT_REACH)),
        staff(1.6, waist=(-12, 0, 0), neck=(-6, 0, 0), **tray_hands(TRAY_CHEST, LIFT_REACH)),
        staff(2.1, waist=(-4, 0, 0), **tray_hands(TRAY_CHEST - 0.1, TRAY_AHEAD + 0.1)),
        lead(2.5),
        staff(3.0),
    ]


def lift_unload():
    """Standing once-off. Reaches into the lift, draws a tray out flat and turns a little with it
    held at chest height as for carrying."""
    return 3.4, False, [
        staff(0.0),
        lead(0.25),
        staff(0.65, waist=(-12, 0, 0), neck=(-6, 0, 0), **tray_hands(TRAY_CHEST, LIFT_REACH)),
        staff(0.95, waist=(-12, 0, 0), neck=(-6, 0, 0), **tray_hands(TRAY_CHEST, LIFT_REACH)),
        staff(1.6, waist=(-4, 0, 0), **tray_hands(TRAY_CHEST, TRAY_AHEAD)),
        staff(2.1, waist=(-2, 20, 0), neck=(0, 10, 0), **tray_hands(TRAY_CHEST, TRAY_AHEAD, frame="waist")),
        staff(2.5, waist=(-2, 20, 0), neck=(0, 10, 0), **tray_hands(TRAY_CHEST, TRAY_AHEAD, frame="waist")),
        lead(2.95),
        staff(3.4),
    ]


def burn_laugh():
    """Seated once-off. A startled lean back from the grill, both hands up, then a laugh with
    the hand to the chest and the shoulders shaking."""
    up = (1.2, 1.5, -0.9)   # both hands thrown up beside the shoulders, palms out
    startle = dict(right=Reach("root", up, arm(70, 25, 0, 100), wrist=-30),
                   left=Reach("root", mirror_x(up), arm(70, 25, 0, 100), wrist=-30))
    chest = Reach("waist", (0.85, 0.75, -(BODY_FRONT + ON_TOP + 0.15)), arm(45, 10, 0, 120))
    return 2.8, False, [
        sit(0.0),
        sit(0.15, waist=(14, 0, 0), neck=(12, 0, 0), lift="touch", **startle),
        sit(0.45, waist=(12, 0, 0), neck=(10, 0, 0), lift="touch", **startle),
        sit(0.8, waist=(10, 0, 0), neck=(14, 0, 0), right=chest, lift="touch"),
        sit(1.0, waist=(6, 0, 4), neck=(9, 0, 0), right=chest, lift="touch"),
        sit(1.2, waist=(11, 0, -4), neck=(15, 0, 0), right=chest, lift="touch"),
        sit(1.4, waist=(6, 0, 4), neck=(9, 0, 0), right=chest, lift="touch"),
        sit(1.6, waist=(11, 0, -4), neck=(15, 0, 0), right=chest, lift="touch"),
        sit(1.9, waist=(8, 0, 0), neck=(8, 0, 0), right=chest, lift="touch"),
        sit(2.3, waist=(2, 0, 0), neck=(2, 0, 0)),
        sit(2.8),
    ]


def fan_smoke():
    """Seated once-off. The right hand waves in front of the face a few times, fanning smoke
    away, with a small cough-like dip."""
    fan = (0.75, 2.05, -1.15)

    def at(t, dx, waist=4, neck=(8, -10, 0), dy=0.0):
        return sit(t, waist=(waist, 0, 0), neck=neck, lift="raised",
                   right=Reach("root", add(fan, (dx, dy, 0.0)), arm(100, 10, 0, 80), wrist=0))
    return 2.6, False, [
        sit(0.0),
        at(0.4, 0.0),
        at(0.65, 0.55),
        at(0.9, -0.15),
        at(1.15, 0.55),
        at(1.4, -0.15),
        at(1.6, 0.4, waist=-8, neck=(-14, -10, 0), dy=-0.1),
        at(1.8, 0.4, waist=-2, neck=(2, -10, 0), dy=-0.1),
        at(2.0, 0.3, waist=-8, neck=(-12, -10, 0), dy=-0.1),
        sit(2.6, waist=(0, 0, 0)),
    ]


def first_bite_nod():
    """Seated once-off. Chewing, the eyes up, then a slow appreciative nod or two with a hand
    to the chest."""
    chest = Reach("waist", (0.85, 0.75, -(BODY_FRONT + ON_TOP + 0.15)), arm(45, 10, 0, 120))
    return 2.8, False, [
        sit(0.0),
        sit(0.2, waist=(-4, 0, 0), neck=(-4, 0, 0)),
        sit(0.4, waist=(-2, 0, 0), neck=(1, 0, 0)),
        sit(0.6, waist=(-4, 0, 0), neck=(-4, 0, 0)),
        sit(0.8, waist=(-2, 0, 0), neck=(1, 0, 0)),
        sit(1.0, waist=(0, 0, 0), neck=(10, 0, 0), right=chest, lift="touch"),
        sit(1.4, waist=(-2, 0, 0), neck=(-14, 0, 0), right=chest, lift="touch"),
        sit(1.8, waist=(0, 0, 0), neck=(8, 0, 0), right=chest, lift="touch"),
        sit(2.2, waist=(-2, 0, 0), neck=(-12, 0, 0), right=chest, lift="touch"),
        sit(2.5, waist=(0, 0, 0), neck=(3, 0, 0)),
        sit(2.8),
    ]


# The 6b1 food set. Names are final: the NPC script keys its animation ids by them.
FOOD_ANIMATIONS = {name: (build, body, UPPER_BODY) for name, build, body in (
    ("TongsPlace", tongs_place, "seated"), ("TongsFlip", tongs_flip, "seated"),
    ("ScissorsCut", scissors_cut, "seated"), ("SsamWrap", ssam_wrap, "seated"),
    ("ChopsticksPick", chopsticks_pick, "seated"),
    ("TraySetDown", tray_set_down, "standing"), ("PlateClear", plate_clear, "standing"),
    ("GrateSwap", grate_swap, "standing"), ("CheckPresent", check_present, "standing"),
    ("PourTwoHanded", pour_two_handed, "standing"), ("LiftLoad", lift_load, "standing"),
    ("LiftUnload", lift_unload, "standing"),
    ("BurnLaugh", burn_laugh, "seated"), ("FanSmoke", fan_smoke, "seated"),
    ("FirstBiteNod", first_bite_nod, "seated"))}
