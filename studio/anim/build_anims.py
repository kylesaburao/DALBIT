#!/usr/bin/env python3
"""Dalbit animations: the one source of truth for the 23 club animations (phase 6e and
brief 18 item 16), the 32 DJ gear animations (brief 18 item 52, DJ_ANIMATIONS), the 11
restaurant NPC animations (phase 6a, "the 6a set" below), the 15 food animations (phase 6b1,
FOOD_ANIMATIONS), the 10 Celeb set animations (phase 6b2, CELEB_ANIMATIONS), the 10 shop moves and
emotes (phase 6c, SHOP: six dances in ANIMATIONS and four once-off emotes, SHOP_EMOTES), the 10 Dining set
animations (phase 6b3, DINING_ANIMATIONS) and the 9 features34 animations (brief 34, FEATURES34_ANIMATIONS).

Run:  python3 studio/anim/build_anims.py
It checks every animation (see `check`) and writes studio/anim/out/<Name>.rbxmx (the brief 18
item 16 dances, HARDSTYLE, in out/Hardstyle: Rojo maps that folder to ServerStorage.DalbitAnims.Hardstyle;
the DJ gear set in out/DJ; the 6b1 food set in out/Food; the 6b2 Celeb set in out/Celeb; the 6c shop set in
out/Shop; the 6b3 Dining set in out/Dining; the brief 34 set in out/features34; a FILE_NAMES animation under its uploaded name), each file one KeyframeSequence for an
R15 rig; studio/club/client/DanceBeats.luau, each club animation's (and DJ gear loop's) loop length, beats and beat
phase (see BEATS, DJ_BEATS); and studio/club/client/DjGearTimes.luau, each DJ gear animation's length and hit. Generated files are
never hand-edited; change the data here and re-run.

Rig model
---------
A Pose's CFrame is its Motor6D's Transform, applied in the joint's C0 frame. R15 rig
attachments carry no rotation, so every joint frame is axis-aligned with the character at
rest: +X is the character's right, +Y up, +Z back (the character faces -Z). The pose
named after a part drives the joint that connects that part to its parent; the
`LowerTorso` pose drives the Root joint (HumanoidRootPart -> LowerTorso), so whole-body
dips, sways, jumps and spins live there. The `HumanoidRootPart` pose is only the tree's
root and stays identity.

Rotation conventions used in the pose data (degrees):
  angles(x, y, z)  = Roblox CFrame.Angles order (Rx * Ry * Rz).
  pitch  +x        = lean or look back; -x = lean forward, nod down.
  yaw    +y        = turn to the character's left.
  roll   +z        = tilt to the character's left.
  arm(flex, out, ext, elbow, wrist)
      shoulder = Rx(flex) * Rz(side*out) * Ry(-side*ext), side = +1 right, -1 left.
      flex  = raise the arm forward (90 horizontal forward, 180 straight up),
      out   = raise it sideways away from the body (negative = toward the midline),
      ext   = external rotation about the upper arm (turns a bent forearm outward),
      elbow = elbow flexion (forearm forward / toward the face),
      wrist = wrist pitch.
  Legs are solved by two-bone IK from the root offset and per-foot targets, so feet stay
  where the data puts them (planted unless the move lifts them).

The segment lengths below model Roblox's default block R15 rig. They are used for the leg
IK and for the self-checks; avatars with other proportions keep the same joint angles, so
their planted feet can slide by a few hundredths of a stud on the deepest dips.
"""

import hashlib
import json
import math
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "out")
HARDSTYLE_DIR = os.path.join(OUT_DIR, "Hardstyle")   # the brief 18 item 16 dances (HARDSTYLE)
DJ_DIR = os.path.join(OUT_DIR, "DJ")                 # the brief 18 item 52 gear animations (DJ_ANIMATIONS)
FOOD_DIR = os.path.join(OUT_DIR, "Food")             # the phase 6b1 food animations (FOOD_ANIMATIONS)
CELEB_DIR = os.path.join(OUT_DIR, "Celeb")           # the phase 6b2 Celeb set (CELEB_ANIMATIONS; the user named the folder)
SHOP_DIR = os.path.join(OUT_DIR, "Shop")             # the phase 6c shop's moves and emotes (SHOP)
DINING_DIR = os.path.join(OUT_DIR, "Dining")         # the phase 6b3 Dining set (DINING_ANIMATIONS; the user named the folder)
FEATURES34_DIR = os.path.join(OUT_DIR, "features34")  # brief 34's area features (FEATURES34_ANIMATIONS; the user named the folder)

FPS = 60  # Animation Editor frame rate; every keyframe time sits on a frame.

# ---------------------------------------------------------------- rig model (studs)
HIP_X = 0.5        # hip pivots sit this far either side of the Root pivot
THIGH = 0.83       # hip -> knee
SHIN = 0.94        # knee -> ankle
LEG = THIGH + SHIN
WAIST = (0.0, 0.4, 0.0)       # Root pivot -> waist pivot
NECK = (0.0, 1.6, 0.0)        # waist pivot -> neck pivot
SHOULDER = (1.0, 1.35, 0.0)   # waist pivot -> right shoulder pivot (mirror x for left)
ELBOW = (0.5, -0.75, 0.0)     # shoulder pivot -> elbow pivot, right arm (mirror x for left)
WRIST = (0.0, -0.85, 0.0)     # elbow -> wrist
HAND = (0.0, -0.15, 0.0)      # wrist -> hand centre
EAR = (0.95, 0.6, 0.0)        # neck pivot -> outer face of the right headphone cup
# Collision boxes: (frame, centre, half size). Frames: "root" = LowerTorso, "waist" =
# UpperTorso, "neck" = Head.
BODY_BOXES = (
    ("root", (0.0, 0.0, 0.0), (1.0, 0.4, 0.5)),
    ("waist", (0.0, 0.8, 0.0), (1.0, 0.8, 0.5)),
    ("neck", (0.0, 0.6, 0.0), (0.6, 0.6, 0.6)),
)
ARM_RADIUS = 0.35   # forearm/hand centreline must stay this far outside every body box
                    # (a block arm is 1 stud thick; 0.35 allows a sliver of sleeve overlap)

# Natural range per joint: largest total rotation (degrees) the checks accept.
JOINT_LIMIT = {
    "UpperTorso": 40, "Head": 45, "UpperArm": 175, "LowerArm": 150, "Hand": 70,
    "UpperLeg": 115, "LowerLeg": 140, "Foot": 50,
}
FOOT_TOLERANCE = 0.02   # IK feet must land within this of their targets (studs)
FOOT_HALF = 0.5         # half a block foot's length: its toe and heel either side of the ankle,
                        # which the floor check keeps above the floor when a foot pitches
FLOOR_SLACK = 0.05      # between keyframes a toe or heel may graze this far into the floor (the
                        # joint blend drifts a planted foot by a few hundredths)
EAR_REACH = 0.25        # DjHeadphone: hand centre within this of the headphone cup

PRIORITY_ACTION = 2     # Enum.AnimationPriority.Action
EASE = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
DIRECTION = {"In": 0, "Out": 1, "InOut": 2}

# R15 pose tree: (pose name, parent pose name), parents first.
TREE = (
    ("HumanoidRootPart", None),
    ("LowerTorso", "HumanoidRootPart"),
    ("UpperTorso", "LowerTorso"),
    ("Head", "UpperTorso"),
    ("LeftUpperArm", "UpperTorso"), ("LeftLowerArm", "LeftUpperArm"), ("LeftHand", "LeftLowerArm"),
    ("RightUpperArm", "UpperTorso"), ("RightLowerArm", "RightUpperArm"), ("RightHand", "RightLowerArm"),
    ("LeftUpperLeg", "LowerTorso"), ("LeftLowerLeg", "LeftUpperLeg"), ("LeftFoot", "LeftLowerLeg"),
    ("RightUpperLeg", "LowerTorso"), ("RightLowerLeg", "RightUpperLeg"), ("RightFoot", "RightLowerLeg"),
)
SIDES = (("Left", -1), ("Right", 1))

# ---------------------------------------------------------------- 3x3 math
I3 = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))


def mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def tr(m):
    return tuple(tuple(m[j][i] for j in range(3)) for i in range(3))


def app(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def scale(a, s):
    return tuple(x * s for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    return math.sqrt(dot(a, a))


def rx(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def ry(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def rz(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def angles(x=0.0, y=0.0, z=0.0):
    """CFrame.Angles(x, y, z) in degrees: Rx * Ry * Rz."""
    return mul(mul(rx(x), ry(y)), rz(z))


def axis_angle(axis, deg):
    x, y, z = scale(axis, 1 / norm(axis))
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    t = 1 - c
    return ((t * x * x + c, t * x * y - s * z, t * x * z + s * y),
            (t * x * y + s * z, t * y * y + c, t * y * z - s * x),
            (t * x * z - s * y, t * y * z + s * x, t * z * z + c))


def align(a, b):
    """Smallest rotation taking direction a onto direction b."""
    a, b = scale(a, 1 / norm(a)), scale(b, 1 / norm(b))
    c = max(-1.0, min(1.0, dot(a, b)))
    ax = cross(a, b)
    if norm(ax) < 1e-9:
        return I3
    return axis_angle(ax, math.degrees(math.acos(c)))


def rot_angle(m):
    c = max(-1.0, min(1.0, (m[0][0] + m[1][1] + m[2][2] - 1) / 2))
    return math.degrees(math.acos(c))


def to_quat(m):
    t = m[0][0] + m[1][1] + m[2][2]
    if t > 0:
        s = math.sqrt(t + 1) * 2
        q = (0.25 * s, (m[2][1] - m[1][2]) / s, (m[0][2] - m[2][0]) / s, (m[1][0] - m[0][1]) / s)
    elif m[0][0] > m[1][1] and m[0][0] > m[2][2]:
        s = math.sqrt(1 + m[0][0] - m[1][1] - m[2][2]) * 2
        q = ((m[2][1] - m[1][2]) / s, 0.25 * s, (m[0][1] + m[1][0]) / s, (m[0][2] + m[2][0]) / s)
    elif m[1][1] > m[2][2]:
        s = math.sqrt(1 + m[1][1] - m[0][0] - m[2][2]) * 2
        q = ((m[0][2] - m[2][0]) / s, (m[0][1] + m[1][0]) / s, 0.25 * s, (m[1][2] + m[2][1]) / s)
    else:
        s = math.sqrt(1 + m[2][2] - m[0][0] - m[1][1]) * 2
        q = ((m[1][0] - m[0][1]) / s, (m[0][2] + m[2][0]) / s, (m[1][2] + m[2][1]) / s, 0.25 * s)
    return q


def from_quat(q):
    w, x, y, z = q
    return ((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
            (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
            (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)))


def slerp(a, b, t):
    """Shortest-path rotation blend, as CFrame:Lerp does between keyframes."""
    qa, qb = to_quat(a), to_quat(b)
    d = sum(x * y for x, y in zip(qa, qb))
    if d < 0:
        qb, d = tuple(-x for x in qb), -d
    if d > 0.9995:
        q = tuple(x + (y - x) * t for x, y in zip(qa, qb))
    else:
        th = math.acos(d)
        q = tuple((math.sin((1 - t) * th) * x + math.sin(t * th) * y) / math.sin(th) for x, y in zip(qa, qb))
    n = math.sqrt(sum(x * x for x in q))
    return from_quat(tuple(x / n for x in q))


# ---------------------------------------------------------------- pose builders
def arm(flex=0.0, out=0.0, ext=0.0, elbow=0.0, wrist=0.0):
    return (flex, out, ext, elbow, wrist)


def arm_rotations(spec, side):
    flex, out, ext, elbow, wrist = spec
    shoulder = mul(mul(rx(flex), rz(side * out)), ry(-side * ext))
    return shoulder, rx(elbow), rx(wrist)


def leg_ik(side, root_pos, root_rot, foot, feet_yaw, turn=0.0):
    """Hip, knee and ankle rotations that put this ankle at its target with the foot flat.

    foot = (dx, dy, dz) offset of the ankle from its rest spot, in the ground frame turned
    by feet_yaw (degrees, about the vertical through the Root pivot). turn (degrees) turns
    this foot, and the knee with it, further about the vertical without moving the ankle:
    + turns it to the character's left."""
    ground = ry(feet_yaw)
    facing = ry(feet_yaw + turn)
    rest_ankle = (side * HIP_X, -LEG, 0.0)
    target = app(ground, add(rest_ankle, foot))
    hip = add(root_pos, app(root_rot, (side * HIP_X, 0.0, 0.0)))
    v = app(tr(root_rot), sub(target, hip))
    d = norm(v)
    if d > LEG + 1e-6:
        raise ValueError(f"foot target out of reach by {d - LEG:.3f} studs")
    cos_int = max(-1.0, min(1.0, (THIGH ** 2 + SHIN ** 2 - d * d) / (2 * THIGH * SHIN)))
    bend = 180.0 - math.degrees(math.acos(cos_int))
    knee = rx(-bend)
    # Keep the knee pointing the way the feet face, relative to the pelvis.
    face = mul(tr(root_rot), facing)
    rest_leg = app(face, add((0.0, -THIGH, 0.0), app(knee, (0.0, -SHIN, 0.0))))
    hip_rot = mul(align(rest_leg, v), face)
    ankle = mul(tr(mul(mul(root_rot, hip_rot), knee)), facing)
    return hip_rot, knee, ankle


def frame(t, *, root=(0.0, -0.1, 0.0), root_rot=(0.0, 0.0, 0.0), waist=(0.0, 0.0, 0.0),
          neck=(0.0, 0.0, 0.0), left=None, right=None, lfoot=(0.0, 0.0, 0.0),
          rfoot=(0.0, 0.0, 0.0), feet_yaw=0.0, root_ease="Cubic", lpitch=0.0, rpitch=0.0,
          lturn=0.0, rturn=0.0, ease="Cubic", gear=()):
    """One keyframe. root is the body offset in studs (default: knees just soft). lpitch and
    rpitch tip each foot about its ankle from flat (degrees): + lifts the toe (a heel strike),
    - points it down (a toe tap); lturn and rturn turn each foot and its knee (leg_ik's
    turn). An arm is an arm() spec or a Reach (its hand placed by IK, kept clear of the
    body). ease is the limbs' easing into the next keyframe ("Cubic" eases in and out of
    every key; "Linear" keeps a flowing path moving through them); root_ease the Root's. gear
    lists boxes (frame, centre, half) a Reach arm keeps GEAR_CLEAR out of (the DJ set's desk and gear)."""
    relax = arm(5, 8, 0, 15)
    left = left if left is not None else relax
    right = right if right is not None else relax
    rr = angles(*root_rot)
    pose = {"HumanoidRootPart": (I3, (0.0, 0.0, 0.0)),
            "LowerTorso": (rr, tuple(root)),
            "UpperTorso": (angles(*waist), (0.0, 0.0, 0.0)),
            "Head": (angles(*neck), (0.0, 0.0, 0.0))}
    for name, side in SIDES:
        spec = right if side > 0 else left
        s, e, w = arm_rotations(relax if isinstance(spec, Reach) else spec, side)
        pose[name + "UpperArm"] = (s, (0.0, 0.0, 0.0))
        pose[name + "LowerArm"] = (e, (0.0, 0.0, 0.0))
        pose[name + "Hand"] = (w, (0.0, 0.0, 0.0))
        h, k, a = leg_ik(side, root, rr, rfoot if side > 0 else lfoot, feet_yaw, rturn if side > 0 else lturn)
        pose[name + "UpperLeg"] = (h, (0.0, 0.0, 0.0))
        pose[name + "LowerLeg"] = (k, (0.0, 0.0, 0.0))
        pose[name + "Foot"] = (mul(a, rx(rpitch if side > 0 else lpitch)), (0.0, 0.0, 0.0))
    trunk = fk(pose)
    reached, contact, aims = [], [], []
    for name, side in SIDES:
        spec = right if side > 0 else left
        if isinstance(spec, Reach):
            Rf, pf = trunk[spec.frame]
            target = add(pf, app(Rf, spec.point))
            reach = spec
            spec = solve_arm(side, target, pose, spec.hint, spec.wrist, (), spec.pole, tip=spec.tip,
                             weight=spec.weight, gear=gear, pull=spec.pull)
            s, e, w = arm_rotations(spec, side)
            pose[name + "UpperArm"], pose[name + "LowerArm"], pose[name + "Hand"] = (s, ZERO), (e, ZERO), (w, ZERO)
            reached.append((name, target))
            aims.append((name, target, reach.tip))
            if reach.contact is not None:
                contact.append((name, target, reach.contact))
    targets = {"Left": app(ry(feet_yaw), add((-HIP_X, -LEG, 0.0), lfoot)),
               "Right": app(ry(feet_yaw), add((HIP_X, -LEG, 0.0), rfoot))}
    out = {"t": t, "pose": pose, "root_ease": root_ease, "ease": ease, "feet": targets}
    if reached:
        out["reach"], out["contact"], out["aims"] = reached, contact, aims
    return out


# Shared arm poses
RELAX = arm(5, 8, 0, 15)                       # loose, hanging, slight bend
DECKS = arm(40, 4, 0, 45, wrist=-10)           # forearms level over the decks, hands flat
EARCUP = arm(0, 70, 45, 150)                   # upper arm out to the side, hand on the ear cup
UP_V = arm(165, 25, 0, 10)                     # straight up in a V


def mirror_feet(f):
    return (-f[0], f[1], f[2])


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


# ---------------------------------------------------------------- brief 18 item 16: the hard and club moves
# Authored at NOMINAL_BPM, each hit (the dip, the landing, the stomp) on a beat from t = 0; the
# club plays them at the track's tempo (DanceBeats).
NOMINAL_BPM = 120     # every club animation is authored at this tempo (Bounce: two dips in 1.0 s);
                      # the club's tempo fold carries them to a track's 125 to 150 BPM
BEAT = 60 / NOMINAL_BPM
EIGHTH = BEAT / 2
MIRROR_X = ((-1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
CUT_POLE = (0.35, -0.5, -0.35)   # CuttingShapes' arm IK: the elbows a little out, forward and down, so
                                 # the forearms lie flat across the chest
GLOW_POLE = (0.45, -0.45, -0.3)  # Liquid's arm IK: the elbows out and down under the raised hands
GLOW_KEY_FRAMES = 5              # Liquid keys every 5 frames: on the 60 fps grid, dense enough that
                                 # linear easing between them reads as a curve


def swap_side(name):
    if name.startswith("Left"):
        return "Right" + name[len("Left"):]
    if name.startswith("Right"):
        return "Left" + name[len("Right"):]
    return name


def mirror_frame(f):
    """The keyframe reflected through the body's midline (left and right swapped): each joint
    rotation conjugated by the x reflection, offsets and foot targets mirrored in x."""
    pose = {swap_side(k): (mul(mul(MIRROR_X, R), MIRROR_X), mirror_feet(p)) for k, (R, p) in f["pose"].items()}
    feet = {swap_side(k): mirror_feet(v) for k, v in f["feet"].items()}
    return dict(f, pose=pose, feet=feet)


def mirrored(build):
    """The builder of build's animation with left and right swapped, for a face-to-face partner."""
    def build_mirror():
        period, loop, frames = build()
        return period, loop, [mirror_frame(f) for f in frames]
    return build_mirror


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
ANIMATIONS = {
    "Bounce": bounce, "TwoStep": two_step, "ArmSway": arm_sway,
    "FistPump": fist_pump, "Shuffle": shuffle, "Jump": jump,
    "Spin": spin, "HandsUpWave": hands_up_wave,
    "DjDecks": dj_decks, "DjHeadphone": dj_headphone, "DjHandsUp": dj_hands_up,
    "DjPoint": dj_point, "DjWave": dj_wave,
    "Hakken": hakken, "Jumpstyle": jumpstyle, "JumpstyleMirror": mirrored(jumpstyle),
    "RunningMan": running_man, "TStep": t_step, "Stomp": stomp, "Jacking": jacking,
    "CuttingShapes": cutting_shapes, "BerlinSway": berlin_sway, "Liquid": liquid,
    "Tutting": tutting, "Waacking": waacking, "ShuffleKick": shuffle_kick, "HeelTurn": heel_turn,
    "SteelStomp": steel_stomp, "HardstyleKick": hardstyle_kick,
}
# The brief 18 item 16 dances (the hard, club and arm moves), written to HARDSTYLE_DIR.
HARDSTYLE = ["Hakken", "Jumpstyle", "JumpstyleMirror", "RunningMan", "TStep", "Stomp", "Jacking",
             "CuttingShapes", "BerlinSway", "Liquid"]
# Name -> the file and KeyframeSequence name it is written under, where they differ: the uploaded file and its
# KeyframeSequence keep the name they were uploaded under (a file under studio/anim/out is never renamed or removed:
# Rojo watches the folder).
FILE_NAMES = {"Liquid": "Glowsticks"}
# The shop's once-off emotes (phase 6c): whole-body, starting and ending at the standing rest pose, with the
# club animations' checks but no beats (they play once, off the tempo).
SHOP_EMOTES = {"FingerHeart": finger_heart, "CapFlick": cap_flick, "DeepBow": deep_bow, "CheersToAll": cheers_to_all}
# The phase 6c shop's dances (in ANIMATIONS) and emotes (SHOP_EMOTES), written to SHOP_DIR.
SHOP = ["Tutting", "Waacking", "ShuffleKick", "HeelTurn", "SteelStomp", "HardstyleKick",
        "FingerHeart", "CapFlick", "DeepBow", "CheersToAll"]
# Moves allowed to lift both feet / rise above the spot.
AIRBORNE = {"Jump", "Jumpstyle", "JumpstyleMirror"}

# Name -> the beats in one loop as authored, and its phase: the seconds into the loop where
# beat 0 (a hit: a dip, a landing, a stomp) falls; the club lines that beat up with the
# track's (DanceBeats). Counted from each move's keyframes at NOMINAL_BPM.
BEATS = {
    "Bounce": dict(beats=2, phase=0.25), "TwoStep": dict(beats=4, phase=0.0),
    "ArmSway": dict(beats=4, phase=0.0), "FistPump": dict(beats=2, phase=0.25),
    "Shuffle": dict(beats=2, phase=0.25), "Jump": dict(beats=2, phase=0.2),
    "Spin": dict(beats=4, phase=0.25), "HandsUpWave": dict(beats=4, phase=0.0),
    "DjDecks": dict(beats=2, phase=0.25), "DjHeadphone": dict(beats=4, phase=0.25),
    "DjHandsUp": dict(beats=4, phase=0.2), "DjPoint": dict(beats=3, phase=0.1),
    "DjWave": dict(beats=4, phase=0.2),
    "Hakken": dict(beats=2, phase=0.0), "Jumpstyle": dict(beats=4, phase=0.0),
    "JumpstyleMirror": dict(beats=4, phase=0.0), "RunningMan": dict(beats=2, phase=0.0),
    "TStep": dict(beats=4, phase=0.0), "Stomp": dict(beats=2, phase=0.0),
    "Jacking": dict(beats=4, phase=0.0), "CuttingShapes": dict(beats=4, phase=0.0),
    "BerlinSway": dict(beats=4, phase=0.0), "Liquid": dict(beats=4, phase=0.0),
    "Tutting": dict(beats=4, phase=0.0), "Waacking": dict(beats=4, phase=0.0),
    "ShuffleKick": dict(beats=2, phase=0.0), "HeelTurn": dict(beats=4, phase=0.0),
    "SteelStomp": dict(beats=4, phase=0.0), "HardstyleKick": dict(beats=2, phase=0.0),
}
# Hina's DjHandsUp and DjPoint pulse 0.6 s apart, a little slower than NOMINAL_BPM's beat: their
# phase puts the first pulse's run-up on a beat, and the beat-check of their dips is waived.
LOOSE_HITS = {"DjHandsUp", "DjPoint"}
TEMPO_FOLD = 2     # a base tempo may sit at NOMINAL_BPM, half it or double it (a move counted
                   # in half or double time)

# ---------------------------------------------------------------- forward kinematics
def fk(pose):
    """World (rig-rest frame) rotation and pivot position of every joint."""
    world = {"root": (pose["LowerTorso"][0], pose["LowerTorso"][1]), "hrp": (I3, (0.0, 0.0, 0.0))}
    R0, p0 = world["root"]
    Rw = mul(R0, pose["UpperTorso"][0])
    pw = add(p0, app(R0, add(WAIST, pose["UpperTorso"][1])))   # a Waist offset (the hiccup's hop) lifts the torso
    world["waist"] = (Rw, pw)
    world["neck"] = (mul(Rw, pose["Head"][0]), add(pw, app(Rw, NECK)))
    for name, s in SIDES:
        Rs = mul(Rw, pose[name + "UpperArm"][0])
        ps = add(pw, app(Rw, (s * SHOULDER[0], SHOULDER[1], SHOULDER[2])))
        Re = mul(Rs, pose[name + "LowerArm"][0])
        pe = add(ps, app(Rs, (s * ELBOW[0], ELBOW[1], ELBOW[2])))
        Rh = mul(Re, pose[name + "Hand"][0])
        pwr = add(pe, app(Re, WRIST))
        ph = add(pwr, app(Rh, HAND))
        world[name + "Arm"] = (pe, pwr, ph)
        Rt = mul(R0, pose[name + "UpperLeg"][0])
        phip = add(p0, app(R0, (s * HIP_X, 0.0, 0.0)))
        Rk = mul(Rt, pose[name + "LowerLeg"][0])
        pk = add(phip, app(Rt, (0.0, -THIGH, 0.0)))
        pa = add(pk, app(Rk, (0.0, -SHIN, 0.0)))
        Rf = mul(Rk, pose[name + "Foot"][0])
        world[name + "Leg"] = (app(tr(R0), sub(pk, p0)), pa, Rf)  # knee kept in the pelvis frame
    return world


def box_distance(point, frame_rt, centre, half):
    R, p = frame_rt
    local = sub(app(tr(R), sub(point, p)), centre)
    outside = [max(0.0, abs(c) - h) for c, h in zip(local, half)]
    if any(outside):
        return norm(outside)
    return -min(h - abs(c) for c, h in zip(local, half))


def interpolate(a, b, u):
    return {k: (slerp(a[k][0], b[k][0], u), add(a[k][1], scale(sub(b[k][1], a[k][1]), u))) for k in a}


def sole(world, side):
    """The ankle and the foot's toe and heel ends (FOOT_HALF either side, along the foot)."""
    _, pa, Rf = world[side + "Leg"]
    return [pa] + [add(pa, app(Rf, (0.0, 0.0, d))) for d in (-FOOT_HALF, FOOT_HALF)]


def on_frame(t):
    return abs(t * FPS - round(t * FPS)) < 1e-6


def check_beats(name, period, loop, frames, table=None):
    """BEATS: a whole number of beats per loop, its base tempo NOMINAL_BPM or a TEMPO_FOLD
    fold of it, each beat on a 60 fps frame, the phase on a frame in [0, period), and every
    dip of the body (a keyframe lower than both its neighbours) on a beat."""
    entry = (BEATS if table is None else table).get(name)
    if entry is None:
        return ["no BEATS entry"], None
    errs = []
    beats, phase = entry["beats"], entry["phase"]
    if not isinstance(beats, int) or beats < 1:
        return [f"beats {beats!r} is not a whole number"], None
    beat = period / beats
    base = 60 / beat
    if not any(abs(base - NOMINAL_BPM * f) < 1e-6 for f in (1 / TEMPO_FOLD, 1, TEMPO_FOLD)):
        errs.append(f"base tempo {base:g} BPM is not {NOMINAL_BPM} or a fold of it")
    if not on_frame(beat):
        errs.append(f"a beat of {beat:g} s is not on {FPS} fps frames")
    if not (0 <= phase < period) or not on_frame(phase):
        errs.append(f"phase {phase} is not a {FPS} fps frame in [0, {period})")
    if name not in LOOSE_HITS:
        ys = [f["pose"]["LowerTorso"][1][1] for f in frames]
        n = len(frames) - 1 if loop else len(frames)
        for i in range(n):
            if not loop and i in (0, len(frames) - 1):
                continue
            before, after = ys[(i - 1) % n], ys[(i + 1) % n]
            if ys[i] < before - 1e-9 and ys[i] < after - 1e-9:
                k = (frames[i]["t"] - phase) / beat
                if abs(k - round(k)) > 1e-6:
                    errs.append(f"the dip at t={frames[i]['t']} is off the beat (phase {phase})")
    return errs, base


def check(name, period, loop, frames):
    errs = []
    times = [f["t"] for f in frames]
    if abs(times[0]) > 1e-9 or abs(times[-1] - period) > 1e-9 or times != sorted(times):
        errs.append(f"keyframe times must run 0..{period}")
    for t in times:
        if abs(t * FPS - round(t * FPS)) > 1e-6:
            errs.append(f"time {t} is not on a {FPS} fps frame")
    first, last = frames[0]["pose"], frames[-1]["pose"]
    for k in first:
        if rot_angle(mul(tr(first[k][0]), last[k][0])) > 1e-4 or norm(sub(first[k][1], last[k][1])) > 1e-6:
            errs.append(f"{k}: last keyframe differs from the first")
    if name not in AIRBORNE:
        for f in frames:
            if f["pose"]["LowerTorso"][1][1] > 0.0 + 1e-9:
                errs.append(f"t={f['t']}: body rises above the spot")
    worst_clear, worst_foot, ear = 9.0, 0.0, None
    for i, f in enumerate(frames):
        w = fk(f["pose"])
        for side in ("Left", "Right"):
            pa = w[side + "Leg"][1]
            worst_foot = max(worst_foot, norm(sub(pa, f["feet"][side])))
            if min(p[1] for p in sole(w, side)) < -LEG - 1e-6:
                errs.append(f"t={f['t']}: {side} foot below the floor")
        for jn, (R, _) in f["pose"].items():
            kind = jn.replace("Left", "").replace("Right", "")
            lim = JOINT_LIMIT.get(kind)
            if lim is not None and rot_angle(R) > lim + 1e-6:
                errs.append(f"t={f['t']}: {jn} turned {rot_angle(R):.0f} deg > {lim}")
            # elbows only flex (+X), knees only flex (-X); R[2][1] is the sine of that turn
            if kind == "LowerArm" and R[2][1] < -1e-6:
                errs.append(f"t={f['t']}: {jn} hyperextends")
            if kind == "LowerLeg" and R[2][1] > 1e-6:
                errs.append(f"t={f['t']}: {jn} hyperextends")
        if name == "DjHeadphone":
            Rn, pn = w["neck"]
            d = norm(sub(w["RightArm"][2], add(pn, app(Rn, EAR))))
            ear = d if ear is None else max(ear, d)
        # sample the path to the next keyframe (easing only retimes it)
        if i + 1 < len(frames):
            for step in range(9):
                u = step / 8
                pose = interpolate(f["pose"], frames[i + 1]["pose"], u)
                ws = fk(pose)
                for side in ("Left", "Right"):
                    pe, pwr, ph = ws[side + "Arm"]
                    pts = [add(pe, scale(sub(pwr, pe), k / 4)) for k in range(5)] + [ph]
                    for p in pts:
                        for fr, c, h in BODY_BOXES:
                            d = box_distance(p, ws[fr], c, h)
                            worst_clear = min(worst_clear, d)
                            if d < ARM_RADIUS:
                                errs.append(f"t={f['t']}->{frames[i + 1]['t']}: {side} forearm/hand"
                                            f" inside {ARM_RADIUS} of the {fr} box")
                    if abs(ws[side + "Leg"][0][0]) < 0.2:
                        errs.append(f"t={f['t']}->{frames[i + 1]['t']}: {side} knee crosses the midline")
                    if min(p[1] for p in sole(ws, side)) < -LEG - FLOOR_SLACK:
                        errs.append(f"t={f['t']}->{frames[i + 1]['t']}: {side} foot dips into the floor")
    if worst_foot > FOOT_TOLERANCE:
        errs.append(f"feet miss their targets by {worst_foot:.3f}")
    drift = norm((frames[-1]["pose"]["LowerTorso"][1][0] - frames[0]["pose"]["LowerTorso"][1][0], 0,
                  frames[-1]["pose"]["LowerTorso"][1][2] - frames[0]["pose"]["LowerTorso"][1][2]))
    if loop and drift > 1e-9:
        errs.append(f"root drifts {drift:.3f} over the loop")
    if ear is not None and ear > EAR_REACH:
        errs.append(f"hand is {ear:.2f} from the headphone cup")
    info = f"clearance {worst_clear:.2f}, foot error {worst_foot:.4f}"
    if ear is not None:
        info += f", hand-to-cup {ear:.2f}"
    return sorted(set(errs)), info


# ---------------------------------------------------------------- the 6a set: restaurant NPCs
# Eleven animations for phase 6a's customers (seated at a grill table) and staff
# (standing). Each keys only the joints in its `keys`; its other poses are left out, and the
# parents of keyed poses are written as Weight 0 containers (see pose_xml). They play at
# Action priority over Roblox's default walk, idle and sit, which keep driving everything
# not keyed: seated legs stay seated, a server's legs keep walking.
#
# Heights and reaches come from the place's plan (plans/render_plan.py) and the NPC scale
# (studio/build/Kit.luau). The pose data works in the unscaled rig's studs, like the rest of
# this file: NPCs are scaled NPC_SCALE whole and their animations with them, so a world
# length divides by NPC_SCALE. The frame is the Root pivot's: the hip line, +X right, +Y up,
# the character facing -Z.
REPO = os.path.dirname(os.path.dirname(HERE))


def read_constant(rel_path, name, pattern):
    """One numeric constant from a source file, so the value keeps its one source of truth."""
    with open(os.path.join(REPO, rel_path), encoding="utf-8") as fh:
        hits = re.findall(pattern.format(name=re.escape(name)), fh.read(), re.M)
    if len(hits) != 1:
        raise ValueError(f"{rel_path}: expected one {name}, found {len(hits)}")
    return float(hits[0])


def plan_value(name):
    return read_constant("plans/render_plan.py", name, r"^{name}\s*=\s*([-0-9.]+)\s*(?:#|$)")


NPC_SCALE = read_constant("studio/build/Kit.luau", "NpcScale", r"^\s*{name}\s*=\s*([0-9.]+),")
SEAT_Z, TABLE_TOP_Z, TABLE_TOP_T = plan_value("SEAT_Z"), plan_value("TABLE_TOP_Z"), plan_value("TABLE_TOP_T")
CHAIR_GAP, CHAIR_DEPTH, TABLE_DEPTH = plan_value("CHAIR_GAP"), plan_value("CHAIR_DEPTH"), plan_value("TABLE_DEPTH")
SEAT_PITCH, HOOD_R, GRILL_R = plan_value("SEAT_PITCH"), plan_value("HOOD_R"), plan_value("GRILL_R")
COUNTER_Z = plan_value("COUNTER_Z")
TABLE_SEATS_PER_SIDE = 3   # README section 11: a grill table seats three per long side
SEATED_CHIN = 2.73         # Kit.luau: a seated R15's chin stands SEAT_Z + 2.73 (measured at kit lock)
STAND_HIP = 2.0            # Roblox's block R15 Humanoid.HipHeight: standing hip pivots above the floor
LIMB_HALF = 0.5            # half a block limb's thickness (arms and legs are 1 stud thick)
BODY_FRONT = BODY_BOXES[1][2][2]   # the UpperTorso's front face, forward of the waist pivot
HEAD_HALF = BODY_BOXES[2][2]
SHOULDER_Y = WAIST[1] + SHOULDER[1]   # shoulder pivots above the hips, upright

# Seated at a 6-seat grill table, at the middle seat of a long side.
SEAT_HIP = SEATED_CHIN - (WAIST[1] + NECK[1])   # hips over the seat top (the chin is the neck pivot)
TABLE_TOP_Y = (TABLE_TOP_Z + TABLE_TOP_T - SEAT_Z) / NPC_SCALE - SEAT_HIP
TABLE_UNDER_Y = TABLE_TOP_Y - TABLE_TOP_T / NPC_SCALE
TABLE_EDGE_Z = -(CHAIR_GAP + CHAIR_DEPTH / 2) / NPC_SCALE   # the Seat holds the hips over the chair's centre
TABLE_HALF_X = SEAT_PITCH * TABLE_SEATS_PER_SIDE / 2 / NPC_SCALE
GRILL_Z = TABLE_EDGE_Z - TABLE_DEPTH / 2 / NPC_SCALE        # the grill sits at the table's centre
GRILL_NEAR_Z = GRILL_Z + HOOD_R * GRILL_R / NPC_SCALE       # the grill's edge nearest the guest
TABLE_BOX = ("table", "root", (0.0, (TABLE_TOP_Y + TABLE_UNDER_Y) / 2, TABLE_EDGE_Z - TABLE_DEPTH / 2 / NPC_SCALE),
             (TABLE_HALF_X, (TABLE_TOP_Y - TABLE_UNDER_Y) / 2, TABLE_DEPTH / 2 / NPC_SCALE))
LAP_TOP_Y = LIMB_HALF                                        # thighs level forward from the hips
LAP_FRONT_Z = -(THIGH + LIMB_HALF)                          # the knees' front
LAP_BOX = ("lap", "root", (0.0, 0.0, (LAP_FRONT_Z - BODY_FRONT) / 2),   # the thighs in front of the torso
           (HIP_X + LIMB_HALF, LIMB_HALF, (BODY_FRONT + LAP_FRONT_Z) / -2))
SEATED_LEGS = (rx(90), rx(-90), (LAP_BOX,))   # thighs level, shins straight down: the default sit as the
                                               # checks model it, with the lap the arms keep off

# Standing at a work top (kitchen work tops, the bar, the pass: all COUNTER_Z high).
COUNTER_STAND_GAP = 0.3    # world studs from the torso's front to a work top's edge: where the NPC
                           # script stands a cook or bartender
COUNTER_DEPTH = 2.0        # world studs; only bounds the obstacle (hands stay near its front)
COUNTER_HALF_X = 2.5       # world studs of work top either side of the worker; hands stay well inside
COUNTER_TOP_Y = COUNTER_Z / NPC_SCALE - STAND_HIP
COUNTER_EDGE_Z = -(BODY_FRONT + COUNTER_STAND_GAP / NPC_SCALE)
COUNTER_BOX = ("counter", "root",
               (0.0, (COUNTER_TOP_Y - STAND_HIP) / 2, COUNTER_EDGE_Z - COUNTER_DEPTH / 2 / NPC_SCALE),
               (COUNTER_HALF_X / NPC_SCALE, (COUNTER_TOP_Y + STAND_HIP) / 2, COUNTER_DEPTH / 2 / NPC_SCALE))
STANDING_LEGS = (I3, I3, ())

# Hands and the (mimed) things they hold. No props exist; the hands carry the reading.
REST_MARGIN = 0.05         # a resting hand's centreline sits this much beyond ARM_RADIUS of a surface,
                           # so the cubic path between keys keeps clear of it
ON_TOP = ARM_RADIUS + REST_MARGIN   # a hand resting on a top: its centre this far above it
MOUTH = (0.0, HEAD_HALF[1] / 2, -HEAD_HALF[2])   # neck frame: the head's front face, a quarter up
LIP_GAP = 0.45             # a hand holding chopsticks or a glass to the lips stays this far in front of
                           # them: the sticks or the glass span the gap
TONGS = norm(WRIST) + norm(HAND)   # tongs about a forearm long
PLATE_FROM_CHEST = 1.5     # world studs from the chest to the plate (the 6a brief: 1.5 to 2)
GLASS_FROM_EDGE = 0.2      # world studs: a glass stands just inside the table's edge
POUR_ABOVE = 0.6           # the shaker's hand over the counter when pouring: tipped, its mouth just
                           # over a short glass
TAP_LIFT = 0.12            # a fingertip tap on the tablet: the hand lifts this much between taps
BOW_DEG = 30               # the host's greeting bow from the waist (the 6a brief: about 30 degrees)
REACH_REG = 0.002          # arm IK: studs of hand error worth one degree away from the hinted pose
REACH_TOLERANCE = 0.1      # a solved hand lands this close to its target (it misses only where the IK
                           # holds the arm clear of the body; a tenth of a block hand's width)
CLEAR_WEIGHT = 5           # arm IK: clearance outweighs the hand's target this many times
UPPER_ARM = norm(ELBOW)    # shoulder pivot to elbow
SHOULDER_TOP = (SHOULDER[0] + ELBOW[0], SHOULDER[1], SHOULDER[2])   # waist frame, right arm: the upper
                           # arm's top centre at rest, straight above the hanging elbow
ELBOW_POLE = (0.1, -0.8 * UPPER_ARM, -0.3)   # where the IK draws a working elbow (from SHOULDER_TOP):
                           # hanging nearly straight down beside the ribs, a little out and forward,
                           # as a seated diner's or a worker's elbow sits
ELBOW_PULL = 0.15          # arm IK: the elbow's pull toward its pole against the hand's target (1);
                           # weak enough that the hand still lands
TOP_PULL = 0.5             # arm IK: the upper arm's top kept from rising above the shoulder (no sideways raise),
                           # so the arm turns forward and the elbow stays low rather than winging out
PATH_SLACK = 0.05          # upper-arm lengths a limit leaves below the best a key can do, for the cubic
                           # path between keys
ELBOW_DROP = {None: 0.4, "touch": 0.15, "raised": None,
              "worktop": (SHOULDER_Y - COUNTER_TOP_Y - ON_TOP) / UPPER_ARM - PATH_SLACK}
                           # how many upper-arm lengths a keyed elbow stays below the shoulder top (a
                           # hanging arm: -ELBOW[1] / UPPER_ARM). Working arms 0.4: elbows down by the
                           # ribs; less reads as a raised, winged arm. A hand at the lips or on the chest
                           # ("touch") 0.15: with the block rig's 1-stud forearm kept ARM_RADIUS off the
                           # torso, the elbow can sink no lower and still bring the hand to the body. A
                           # raised arm (a toast, a shake, a spatula's flip) is not held down. At a work
                           # top ("worktop", every work() key) the top is about elbow height for a scaled
                           # NPC, so the forearms lie level just over it: the elbow as low as that allows
ELBOW_OUT_MAX = 0.25       # an elbow strays at most this far (studs) out to the side of the shoulder
                           # top: a quarter of the block arm's width

PLATE = (0.85, TABLE_TOP_Y + ON_TOP, -BODY_FRONT - PLATE_FROM_CHEST / NPC_SCALE)
BOWL = (-0.9, TABLE_TOP_Y + ON_TOP, TABLE_EDGE_Z - GLASS_FROM_EDGE / NPC_SCALE)
GLASS = (0.95, TABLE_TOP_Y + ON_TOP, TABLE_EDGE_Z - GLASS_FROM_EDGE / NPC_SCALE)
CHOPSTICKS_AT_LIPS = (0.2, MOUTH[1] - 0.3, MOUTH[2] - LIP_GAP)     # neck frame
GLASS_AT_LIPS = (0.35, MOUTH[1] - 0.55, MOUTH[2] - LIP_GAP)           # neck frame
GRILL_BITE = 0.35          # the tongs' tips reach this far past the grill's near edge (its near side,
                           # where a guest turns the meat)
GRILL_HAND = (0.45, TABLE_TOP_Y + ON_TOP + 0.15, GRILL_NEAR_Z + TONGS - GRILL_BITE)
WORK_Y = COUNTER_TOP_Y + ON_TOP


class Reach:
    """An arm placed by IK: the hand centre at `point` in `frame` ("root", "waist" or
    "neck", so a hand at the lips follows the head), solved near the `hint` arm with the
    elbow drawn toward `pole` (an offset from the shoulder top in the waist frame, right arm;
    mirrored for the left). frame "hrp" is the HumanoidRootPart's, fixed in the world while the
    Root bobs or leans. tip places the fingertip (the wrist plus twice HAND: the block hand's end)
    instead of the hand centre; weight scales the target against the solver's other pulls;
    contact (the DJ set) names the gear control the fingertip touches, as (point name, offset
    from it in the rig frame), for the contact check; pull, the elbow's pull toward its pole
    (default ELBOW_PULL)."""

    def __init__(self, frame, point, hint, wrist=0.0, pole=None, tip=False, weight=1.0, contact=None, pull=None):
        self.frame, self.point, self.hint, self.wrist = frame, point, hint, wrist
        self.pole = pole if pole is not None else ELBOW_POLE
        self.tip, self.weight, self.contact, self.pull = tip, weight, contact, pull


def arm_top(world, pose, name, side):
    """The upper arm's top centre: it swings about the shoulder pivot (the arm's inner top
    edge), so a sideways raise lifts it and the arm reads as winged."""
    Rw, pw = world["waist"]
    Rs = mul(Rw, pose[name + "UpperArm"][0])
    pivot = add(pw, app(Rw, (side * SHOULDER[0], SHOULDER[1], SHOULDER[2])))
    return add(pivot, app(Rs, (side * ELBOW[0], 0.0, 0.0)))


def elbow_place(world, name, side):
    """The elbow's drop below the shoulder top (straight down, in upper-arm lengths) and its
    sideways offset outward from it (studs, across the UpperTorso)."""
    Rw, pw = world["waist"]
    pe = world[name + "Arm"][0]
    top = add(pw, app(Rw, (side * SHOULDER_TOP[0],) + SHOULDER_TOP[1:]))
    return (top[1] - pe[1]) / UPPER_ARM, side * app(tr(Rw), sub(pe, top))[0]


def arm_points(pe, pwr, ph):
    """The forearm's centreline from elbow to wrist, and the hand centre: the points the
    clearance checks hold off the body and the furniture."""
    return [add(pe, scale(sub(pwr, pe), k / 4)) for k in range(5)] + [ph]


def fingertip(pwr, ph):
    """The block hand's end: the wrist plus twice HAND (the hand centre is HAND from the wrist)."""
    return add(ph, sub(ph, pwr))


def solve_arm(side, target, pose, hint, wrist, obstacles, pole, tip=False, weight=1.0, gear=(), pull=None):
    """Shoulder and elbow angles (arm() order) that put this hand's centre (with tip, its
    fingertip) on target, with the forearm and hand held REST_MARGIN beyond ARM_RADIUS of the
    body and the furniture and GEAR_CLEAR out of the gear boxes, the elbow as near its pole as
    the reach allows, and the angles near the hint (damped least squares)."""
    name = "Right" if side > 0 else "Left"
    boxes = list(BODY_BOXES) + [o[1:] for o in obstacles]
    Rw, pw = fk(pose)["waist"]
    top_rest = add(pw, app(Rw, (side * SHOULDER_TOP[0],) + SHOULDER_TOP[1:]))
    elbow_goal = add(top_rest, app(Rw, (side * pole[0],) + pole[1:]))

    def residual(q):
        p = dict(pose)
        s, e, w = arm_rotations(arm(*q, wrist), side)
        p[name + "UpperArm"], p[name + "LowerArm"], p[name + "Hand"] = (s, ZERO), (e, ZERO), (w, ZERO)
        world = fk(p)
        pe, pwr, ph = world[name + "Arm"]
        if tip or weight != 1.0:
            r = list(scale(sub(fingertip(pwr, ph) if tip else ph, target), weight))
        else:
            r = list(sub(ph, target))
        r += [REACH_REG * (a - b) for a, b in zip(q, hint)]
        r += [(ELBOW_PULL if pull is None else pull) * x for x in sub(pe, elbow_goal)]
        r.append(TOP_PULL * max(0.0, dot(sub(arm_top(world, p, name, side), top_rest), app(Rw, (0.0, 1.0, 0.0)))))
        for pt in arm_points(pe, pwr, ph):
            for fr, c, h in boxes:
                r.append(CLEAR_WEIGHT * max(0.0, ARM_RADIUS + REST_MARGIN - box_distance(pt, world[fr], c, h)))
            for fr, c, h in gear:
                r.append(CLEAR_WEIGHT * max(0.0, GEAR_CLEAR - box_distance(pt, world[fr], c, h)))
        return r

    def cost(r):
        return sum(x * x for x in r)

    q = list(hint[:4])
    r = residual(q)
    damping = 1e-4
    for _ in range(150):
        jac = []
        for k in range(4):
            qk = list(q)
            qk[k] += 1e-4
            jac.append([(a - b) * 1e4 for a, b in zip(residual(qk), r)])   # d r / d q[k], per degree
        a = [[sum(x * y for x, y in zip(jac[i], jac[j])) + (damping if i == j else 0.0) for j in range(4)]
             for i in range(4)]
        b = [-sum(x * y for x, y in zip(jac[i], r)) for i in range(4)]
        dq = solve_linear(a, b)
        big = max(abs(x) for x in dq)
        if big > 20:
            dq = [x * 20 / big for x in dq]
        trial = [x + d for x, d in zip(q, dq)]
        trial[3] = max(0.0, min(JOINT_LIMIT["LowerArm"], trial[3]))
        rt = residual(trial)
        if cost(rt) < cost(r):
            q, r, damping = trial, rt, damping / 3
            if big < 1e-6:
                break
        else:
            damping *= 4
            if damping > 1e6:
                break
    return arm(*q, wrist)


def solve_linear(a, b):
    n = len(b)
    m = [row[:] + [b[i]] for i, row in enumerate(a)]
    for c in range(n):
        p = max(range(c, n), key=lambda r: abs(m[r][c]))
        m[c], m[p] = m[p], m[c]
        for r in range(n):
            if r != c:
                f = m[r][c] / m[c][c]
                m[r] = [x - f * y for x, y in zip(m[r], m[c])]
    return [m[i][n] / m[i][i] for i in range(n)]


ZERO = (0.0, 0.0, 0.0)


def upper(t, legs, furniture, waist=ZERO, neck=ZERO, left=RELAX, right=RELAX, lift=None, hop=0.0):
    """One keyframe of the 6a set. The Root stays at rest (the default track owns it); legs
    are the modelled base pose (hip and knee turns, and the boxes the arms keep off: the
    lap); each arm is an arm() spec or a Reach, whose arm keeps clear of the body, the legs'
    boxes and the furniture boxes. lift marks a key whose arm must rise: "touch" (a hand at
    the lips or on the chest) or "raised" (a toast, a shake); it sets the elbow-height
    check's limit (ELBOW_DROP). hop lifts the UpperTorso this far (studs) at the Waist joint: a shrug of the whole
    upper body (the Dining set's hiccup), its arms and head carried with it."""
    obstacles = legs[2] + furniture
    pose = {"HumanoidRootPart": (I3, ZERO), "LowerTorso": (I3, ZERO),
            "UpperTorso": (angles(*waist), (0.0, hop, 0.0)), "Head": (angles(*neck), ZERO)}
    for name, side in SIDES:
        pose[name + "UpperLeg"], pose[name + "LowerLeg"] = (legs[0], ZERO), (legs[1], ZERO)
        pose[name + "Foot"] = (I3, ZERO)
        s, e, w = arm_rotations(RELAX, side)
        pose[name + "UpperArm"], pose[name + "LowerArm"], pose[name + "Hand"] = (s, ZERO), (e, ZERO), (w, ZERO)
    trunk = fk(pose)
    reached = []
    for name, side in SIDES:
        spec = right if side > 0 else left
        if isinstance(spec, Reach):
            Rf, pf = trunk[spec.frame]
            target = add(pf, app(Rf, spec.point))
            spec = solve_arm(side, target, pose, spec.hint, spec.wrist, obstacles, spec.pole)
            reached.append((name, target))
        s, e, w = arm_rotations(spec, side)
        pose[name + "UpperArm"], pose[name + "LowerArm"], pose[name + "Hand"] = (s, ZERO), (e, ZERO), (w, ZERO)
    return {"t": t, "pose": pose, "root_ease": "Cubic", "feet": None, "reach": reached, "obstacles": obstacles,
            "furniture": furniture, "lift": lift}


def sit(t, **k):
    k.setdefault("left", LAP_LEFT)
    k.setdefault("right", LAP_RIGHT)
    return upper(t, SEATED_LEGS, (TABLE_BOX,), **k)


seated = sit


def stand(t, **k):
    return upper(t, STANDING_LEGS, (), **k)


def work(t, **k):
    """Standing at a work top."""
    k.setdefault("lift", "worktop")
    return upper(t, STANDING_LEGS, (COUNTER_BOX,), **k)


def mirror_x(p):
    return (-p[0], p[1], p[2])


# Seated rest: hands resting on the knees (the once-off customer animations
# start and end here). Standing rest: RELAX.
LAP_HAND = (HIP_X + LIMB_HALF, LAP_TOP_Y + ON_TOP, LAP_FRONT_Z + 0.15)   # just behind the knees' front
LAP_RIGHT = Reach("root", LAP_HAND, arm(35, 5, 0, 55))
LAP_LEFT = Reach("root", mirror_x(LAP_HAND), arm(35, 5, 0, 55))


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


ARM_POSES = tuple(n + p for n, _ in SIDES for p in ("UpperArm", "LowerArm", "Hand"))
UPPER_BODY = ("UpperTorso", "Head") + ARM_POSES          # waist, neck, shoulders, elbows, wrists
HEAD_AND_ARMS = ("Head",) + ARM_POSES
LEFT_ARM = ("LeftUpperArm", "LeftLowerArm", "LeftHand")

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
RESTAURANT_ANIMATIONS = {**NPC_ANIMATIONS, **FOOD_ANIMATIONS}   # every upper-body animation, by name
REST = {"seated": lambda: sit(0.0), "standing": lambda: stand(0.0),
        "griddle": lambda: griddle_rest(0.0, neck=GRIDDLE_NECK, right=griddle_hand())}   # (the features34 set's)


def box_corners(frame_rt, centre, half):
    R, p = frame_rt
    return [add(p, app(R, add(centre, (sx * half[0], sy * half[1], sz * half[2]))))
            for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]


def check_npc(name, body, keys, period, loop, frames):
    errs = []
    obstacles = frames[0]["obstacles"]
    times = [f["t"] for f in frames]
    if abs(times[0]) > 1e-9 or abs(times[-1] - period) > 1e-9 or times != sorted(times):
        errs.append(f"keyframe times must run 0..{period}")
    for t in times:
        if abs(t * FPS - round(t * FPS)) > 1e-6:
            errs.append(f"time {t} is not on a {FPS} fps frame")

    def same(a, b, k):
        return rot_angle(mul(tr(a[k][0]), b[k][0])) <= 1e-4 and norm(sub(a[k][1], b[k][1])) <= 1e-6
    first, last = frames[0]["pose"], frames[-1]["pose"]
    for k in keys:
        if not same(first, last, k):
            errs.append(f"{k}: last keyframe differs from the first")
    if not loop:
        rest = REST[body]()["pose"]
        for k in keys:
            if not same(first, rest, k):
                errs.append(f"{k}: a once-off must start and end at the {body} rest pose")
    arms = [s for s, _ in SIDES if s + "UpperArm" in keys]
    worst_clear, worst_obstacle, worst_reach, worst_drop, worst_out = 9.0, 9.0, 0.0, 9.0, -9.0
    for i, f in enumerate(frames):
        for jn in keys:
            R = f["pose"][jn][0]
            kind = jn.replace("Left", "").replace("Right", "")
            lim = JOINT_LIMIT.get(kind)
            if lim is not None and rot_angle(R) > lim + 1e-6:
                errs.append(f"t={f['t']}: {jn} turned {rot_angle(R):.0f} deg > {lim}")
            if kind == "LowerArm" and R[2][1] < -1e-6:
                errs.append(f"t={f['t']}: {jn} hyperextends")
        w = fk(f["pose"])
        for side, target in f["reach"]:
            miss = norm(sub(w[side + "Arm"][2], target))
            worst_reach = max(worst_reach, miss)
            if miss > REACH_TOLERANCE:
                errs.append(f"t={f['t']}: {side} hand misses its target by {miss:.2f}")
        if i + 1 == len(frames):
            continue
        for step in range(9):
            ws = fk(interpolate(f["pose"], frames[i + 1]["pose"], step / 8))
            span = f"t={f['t']}->{frames[i + 1]['t']}"
            for side in arms:
                pe, pwr, ph = ws[side + "Arm"]
                for p in arm_points(pe, pwr, ph):
                    for fr, c, h in BODY_BOXES:
                        d = box_distance(p, ws[fr], c, h)
                        worst_clear = min(worst_clear, d)
                        if d < ARM_RADIUS:
                            errs.append(f"{span}: {side} forearm/hand inside {ARM_RADIUS} of the {fr} box")
                    for on, fr, c, h in obstacles:
                        d = box_distance(p, ws[fr], c, h)
                        worst_obstacle = min(worst_obstacle, d)
                        if d < ARM_RADIUS:
                            errs.append(f"{span}: {side} forearm/hand inside {ARM_RADIUS} of the {on}")
            ends = (f["lift"], frames[i + 1]["lift"])
            need = None if "raised" in ends else min(ELBOW_DROP[e] for e in ends)
            for side in arms:
                drop, out = elbow_place(ws, side, dict(SIDES)[side])
                worst_drop, worst_out = min(worst_drop, drop), max(worst_out, out)
                if need is not None and drop < need - 1e-6:
                    errs.append(f"{span}: {side} elbow only {drop:.2f} upper arms below the shoulder (< {need})")
                out_max = max(g.get("out_max", ELBOW_OUT_MAX) for g in (f, frames[i + 1]))   # (the Celeb set's akimbo)
                if out > out_max + 1e-6:
                    errs.append(f"{span}: {side} elbow {out:.2f} out from the shoulder (> {out_max})")
            for fr, c, h in BODY_BOXES[1:]:
                for p in box_corners(ws[fr], c, h):
                    for on, ofr, oc, oh in frames[0]["furniture"]:
                        if box_distance(p, ws[ofr], oc, oh) < 0:
                            errs.append(f"{span}: the {fr} box enters the {on}")
    info = f"clearance {worst_clear:.2f}"
    if obstacles:
        info += f", furniture {worst_obstacle:.2f}"
    if any(f["reach"] for f in frames):
        info += f", reach error {worst_reach:.3f}"
    if arms:
        info += f", elbow drop {worst_drop:.2f} out {worst_out:+.2f}"
    return sorted(set(errs)), info


# ---------------------------------------------------------------- brief 18 item 52: the DJs' gear
# The ECLIPSE DJs working the booth's gear: each animation is authored in the DJ's HumanoidRootPart
# frame at its spot (Deck, Wait1 south, Wait2 north), facing the room (Kit.ClubLife.B2B.Facing), and
# its hands land on the gear's named points (Club.djGearPoints), which studio/anim/gear_points.luau
# exports from Plan, Kit and Club with the spots, the gear's boxes and the console's box. A world
# point becomes rig studs: minus the spot, turned into the character's frame (it faces -Z with +X to
# its right), divided by NpcScale, and the Root pivot's STAND_HIP above the feet taken off its height.
GEAR_POINTS = os.path.join(HERE, "gear_points.luau")
GEAR_SOURCES = ("studio/build/Plan.luau", "studio/build/Kit.luau", "studio/build/Build/Props.luau",
                "studio/build/Build/Club.luau")


def load_gear():
    """gear_points.luau's JSON (run under luau, the sources passed in as its header says)."""
    srcs = []
    for rel in GEAR_SOURCES:
        with open(os.path.join(REPO, rel), encoding="utf-8") as fh:
            srcs.append(fh.read())
    run = subprocess.run(["luau", GEAR_POINTS, "-a", *srcs], check=True, capture_output=True, text=True, cwd=REPO)
    return json.loads(run.stdout)


GEAR = load_gear()
GEAR_SCALE = GEAR["npcScale"]
assert GEAR_SCALE == NPC_SCALE, "gear_points' NpcScale differs from Kit.luau's"
TOUCH_TOL = GEAR["gear"]["TouchTol"]   # world studs: a contact's fingertip within this of its target
LOAD_SHIFT = GEAR["gear"]["LoadShift"]  # world studs DjgLoad's side step carries the root toward the laptop
GEAR_CLEAR = 0.1           # arm IK: rig studs the forearm and hand keep out of the desk and gear boxes
                           # (the checks allow 0: a hand that touches a control stands just above it)
FACING = tuple(GEAR["facing"])
RIGHT = (FACING[1], -FACING[0])   # the character's right in plan, a quarter turn clockwise of its facing


def to_rig(p, spot):
    """Plan point p (x, y, z) in rig studs at spot (plan x, y), the DJ standing on GEAR["floor"]."""
    d = (p[0] - spot[0], p[1] - spot[1])
    return ((d[0] * RIGHT[0] + d[1] * RIGHT[1]) / GEAR_SCALE,
            (p[2] - GEAR["floor"]) / GEAR_SCALE - STAND_HIP,
            -(d[0] * FACING[0] + d[1] * FACING[1]) / GEAR_SCALE)


def gear_point(name, spot):
    return to_rig(GEAR["points"][name]["plan"], GEAR["spots"][spot])


def rig_box(centre, half, spot):
    """A plan box (centre, half extents along plan x, y, z) as a rig "hrp" box: the facing is along a
    plan axis, so it stays axis-aligned."""
    c = to_rig(centre, GEAR["spots"][spot])
    hx = abs(half[0] * RIGHT[0]) + abs(half[1] * RIGHT[1])
    hz = abs(half[0] * FACING[0]) + abs(half[1] * FACING[1])
    return ("hrp", c, (hx / GEAR_SCALE, half[2] / GEAR_SCALE, hz / GEAR_SCALE))


def gear_boxes(spot):
    """The desk (the console, Plan.DJ_CLUB from the DJ's floor to its top) and the gear's boxes
    (Club.djGearBoxes) at spot, as (name, frame, centre, half) in rig studs."""
    assert FACING[0] * FACING[1] == 0, "the DJs face along a plan axis"
    x0, y0, x1, y1 = GEAR["desk"]["plan"]
    z0, z1 = GEAR["desk"]["z"]
    out = [("desk",) + rig_box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
                               ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), spot)]
    for name, b in sorted(GEAR["boxes"].items()):
        r = math.radians(b["yaw"])
        a, w, h = b["size"]
        # the box's a runs along plan yaw, its b a quarter turn on
        hx = abs(a * math.cos(r)) / 2 + abs(w * math.sin(r)) / 2
        hy = abs(a * math.sin(r)) / 2 + abs(w * math.cos(r)) / 2
        out.append((name,) + rig_box(b["plan"], (hx, hy, h / 2), spot))
    return out


GEAR_BOX = {spot: gear_boxes(spot) for spot in GEAR["spots"]}
DETAIL = GEAR["detail"]
CHANNELS = len([n for n in GEAR["points"] if re.match(r"Fader\d+$", n)])   # the mixer's channels
CHANNEL = GEAR["gear"]["Channel"]          # the mixer channel each player feeds
ROWS = GEAR["gear"]["KnobRows"]           # the knob rows from the DJ outward: FILTER, LOW (HIGH, beyond reach, unused)
TIP_WEIGHT = 10.0          # arm IK: a fingertip's target outweighs the solver's other pulls this many times
GEAR_POLE = (0.45, -0.1, -0.3)  # arm IK at the gear: the elbow out to the side, just under the shoulder and a
                                # little forward, the forearm running down to the control (not raised from a
                                # dropped elbow)
GEAR_PULL = 2.0            # its pull: strong enough to hold the elbow up against the hint
MIXER_POLE = (0.3, 0.15, -0.2) # at the mixer's middle, between the players: the elbow raised over the player's top
LAPTOP_POLE = (0.15, 0.0, -0.3) # over the laptop on its stand: the elbow level with the shoulder, clear of the base
                                # and of the player beside it
HOVER = 0.35               # rig studs a fingertip hovers over a control before it presses
LIFT = 0.12                # a quick release: the fingertip this far over the control
WIND = 0.9                 # the drop slam's raised hand: this far over the player through the gap beat
FADER_TRAVEL = (DETAIL["CHANNEL_FADER"] / 2 - DETAIL["KNOB_R"]) / GEAR_SCALE   # a fader cap's run either side of
                           # the slot's centre (the cap a knob's radius in from each end)
TWIST = DETAIL["KNOB_R"] / 2 / GEAR_SCALE   # a knob twist: the fingertips circle half the knob's radius
JOG_RING = (DETAIL["JOG_R"] + DETAIL["JOG_R"] / 2) / 2 / GEAR_SCALE   # the platter ring the hand rides (the
                           # Jog<P>_Edge points' radius: midway between the hub and the rim)
PAD_STROKE = DETAIL["LAPTOP_D"] / 8 / GEAR_SCALE   # a trackpad scroll: a quarter of the pad's depth, either way
# The leans, by how far the controls are: (root offset, root pitch, waist pitch); the hips go back as
# the body hinges over the console, and the knees soften.
LEAN = {
    "near": ((0.0, -0.15, 0.1), -5, -10),     # faders, PLAY and CUE, the jog's near edge
    "mid": ((0.0, -0.18, 0.15), -10, -12),    # the cue buttons, the jog's centre, the FILTER row
    "cue": ((0.0, -0.18, 0.15), -12, -15),    # the mixer's cue buttons
    "far": ((0.0, -0.2, 0.2), -15, -15),      # the FILTER row
    "low": ((0.0, -0.2, 0.15), -20, -20),     # the LOW row, the farthest the arms reach
    "up": ((0.0, -0.12, 0.05), -2, -4),       # off the gear: standing tall at the console, a resting hand on its top
}
TOUCH_HINT = arm(55, 30, 0, 60)
LOOK = -4                  # the head's pitch at the gear: a glance down over the lean (the lean does the rest)
CARRY = arm(5, 12, 0, 125)    # a free arm at the console: the forearm up by the chest, clear of it
BESIDE = (SHOULDER[0] + HIP_X) / 2   # at a wait spot, the body stands this far toward the player it works
REST_B = "JogB_Edge"       # the deck one-shots' free right hand hovers over player B's platter
KNOB_HINT = arm(80, 10, 0, 10)   # at the knob rows, a long reach: the arm nearly straight, the elbow's default pull
KNOB_WRIST = -25           # and the hand pitched down less, the fingertips reaching on


def mirror_label(label):
    """A gear point's name with left and right swapped: player A for B, channel n for CHANNELS + 1 - n."""
    swapped = re.sub(r"^(Jog|Play|Cue|Pitch)([AB])", lambda m: m.group(1) + ("B" if m.group(2) == "A" else "A"), label)
    return re.sub(r"^(Fader|MixCue|Knob)(\d)", lambda m: m.group(1) + str(CHANNELS + 1 - int(m.group(2))), swapped)


def player(p, mirror):
    return p if not mirror else ("B" if p == "A" else "A")


def touch(spot, label, off=ZERO, lift=0.0, hint=TOUCH_HINT, wrist=-30.0, pole=None):
    """A Reach whose fingertip is on gear point `label` (plus off, rig studs on its top face) at
    spot, or `lift` over it (a hover: no contact)."""
    p = add(add(gear_point(label, spot), off), (0.0, lift, 0.0))
    if pole is None:
        pole = LAPTOP_POLE if label.startswith("Laptop") else GEAR_POLE
    pull = GEAR_PULL
    if label.startswith("Knob"):
        hint, pull, wrist = (KNOB_HINT if hint is TOUCH_HINT else hint), None, KNOB_WRIST
    return Reach("hrp", p, hint, wrist=wrist, pole=pole, tip=True, weight=TIP_WEIGHT, pull=pull,
                 contact=(label, off) if lift == 0 else None)


def rest_hand(spot, side, x):
    """A free hand resting on the console: the fingertip on its top at rig x, midway across the strip of bare
    top between its DJ edge and the gear (no contact: nothing is pressed)."""
    _, _, dc, dh = GEAR_BOX[spot][0]
    near = min(b[2][2] + b[3][2] for b in GEAR_BOX[spot][1:])   # the gear's face nearest the DJ
    edge = dc[2] + dh[2]                                          # the console's DJ edge
    p = (x, dc[1] + dh[1], (near + edge) / 2)
    return Reach("hrp", p, TOUCH_HINT, wrist=-30.0, pole=GEAR_POLE, tip=True, weight=TIP_WEIGHT, pull=GEAR_PULL)


def ear(side):
    """A hand holding a headphone cup to this side's ear: Hina's DjHeadphone arm (EARCUP), upper arm out to
    the side so the forearm clears the head."""
    return EARCUP


def dj(t, spot, lean="near", turn=0.0, dip=0.0, nod=0.0, tilt=0.0, side=0.0, **k):
    """One gear keyframe at spot: the body leant in by `lean`, turned `turn` degrees at the waist
    (+ to its left), dipped `dip` more at the knees, the head nodding `nod` and tilting `tilt`, and
    standing `side` studs to its right of the spot (root and feet: beside the player it works); k
    passes the arms, feet and root on to frame()."""
    (rx_, ry_, rz_), pitch, waist = LEAN[lean or "near"]
    k.setdefault("root", (rx_ + side, ry_ - dip, rz_))
    k.setdefault("root_rot", (pitch, 0.0, 0.0))
    k.setdefault("waist", (waist, turn, 0.0))
    # the head held level in the world against the lean (a DJ over the mixer looks out at the room), then LOOK
    k.setdefault("neck", (-(k["root_rot"][0] + k["waist"][0]) + LOOK - nod, 0.0, tilt))
    for name, sgn in SIDES:
        key = "left" if sgn < 0 else "right"
        if key not in k:
            k[key] = CARRY if lean is None else rest_hand(spot, sgn, k["root"][0] + sgn * (SHOULDER[0] + UPPER_ARM / 2))
    k.setdefault("lfoot", (side, 0.0, 0.0))
    k.setdefault("rfoot", (side, 0.0, 0.0))
    return with_ears(frame(t, gear=[b[1:] for b in GEAR_BOX[spot]], **k), k)


def with_ears(f, arms):
    """The keyframe with the sides whose hand holds a cup to the ear (ear()) listed, for the cup check."""
    f["ears"] = [name for name, sgn in SIDES if arms.get("left" if sgn < 0 else "right") is EARCUP]
    return f


def ready(t, spot="Deck"):
    """The deck pose the deck one-shots start and end in: the fingertips hovering (twice HOVER, so the
    hands come in over the gear) over the players' platters, either side of the mixer."""
    return dj(t, spot, left=touch(spot, "JogA_Edge", lift=2 * HOVER), right=touch(spot, REST_B, lift=2 * HOVER))


def jog_off(angle):
    """A point on the jog ring `angle` degrees round from its near point (+ toward the character's
    right), as an offset from Jog<P>_Edge."""
    r = math.radians(angle)
    return (JOG_RING * math.sin(r), 0.0, JOG_RING * math.cos(r) - JOG_RING)


def twist(angle):
    """A fingertip on a knob's top, `angle` degrees round (0 toward the DJ), as an offset."""
    r = math.radians(angle)
    return (TWIST * math.sin(r), 0.0, TWIST * math.cos(r))


# Each DJ builder returns (period, loop, frames, hit): hit, a one-shot's contact second (the event's
# instant), None for a loop. Authored for player A and channel CHANNEL["A"] where it matters; the B
# variants are their mirror (dj_mirrored): the deck spot stands on the gear's centre line.
def djg_play():
    """PLAY on player A: the left hand lifts, hovers high, comes down on PLAY on the hit and bounces
    off it; a nod lands with it."""
    s = "Deck"
    return 1.0, False, [
        ready(0.0),
        dj(0.3, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA", lift=HOVER + LIFT * 2)),
        dj(0.5, s, nod=8, dip=0.08, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA")),
        dj(0.65, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "PlayA", lift=LIFT)),
        ready(1.0),
    ], 0.5


def djg_cue():
    """A CUE tap on player A."""
    s = "Deck"
    return 0.8, False, [
        ready(0.0),
        dj(0.25, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA", lift=HOVER)),
        dj(0.4, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA")),
        dj(0.5, s, right=touch(s, REST_B, lift=HOVER), left=touch(s, "CueA", lift=LIFT)),
        ready(0.8),
    ], 0.4


def djg_mix_cue():
    """The headphone cue button of player A's channel."""
    s, c = "Deck", f"MixCue{CHANNEL['A']}"
    return 0.8, False, [
        ready(0.0),
        dj(0.25, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, lift=HOVER, pole=MIXER_POLE)),
        dj(0.4, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, pole=MIXER_POLE)),
        dj(0.5, s, "cue", right=touch(s, REST_B, lift=HOVER), left=touch(s, c, lift=HOVER, pole=MIXER_POLE)),
        ready(0.8),
    ], 0.4


def djg_jog_find():
    """Jogging player A to find the cue: the left hand lands on the platter, turns it back and
    forth, and lifts off."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    keys = [ready(0.0), dj(0.25, s, left=touch(s, "JogA_Edge", lift=HOVER), **rest)]
    for t, a in ((0.4, 0), (0.6, -30), (0.8, 25), (1.0, -20), (1.2, 10)):
        keys.append(dj(t, s, left=touch(s, "JogA_Edge", jog_off(a)), nod=4 if t in (0.6, 1.0) else 0, **rest))
    keys += [dj(1.35, s, left=touch(s, "JogA_Edge", jog_off(10), lift=HOVER), **rest), ready(1.6)]
    return 1.6, False, keys, 0.4


def djg_nudge():
    """A jog nudge on player A: a quick push on the platter's near edge."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    return 0.8, False, [
        ready(0.0),
        dj(0.2, s, left=touch(s, "JogA_Edge", lift=LIFT), **rest),
        dj(0.3, s, left=touch(s, "JogA_Edge"), **rest),
        dj(0.45, s, left=touch(s, "JogA_Edge", jog_off(-25)), **rest),
        dj(0.55, s, left=touch(s, "JogA_Edge", jog_off(-25), lift=LIFT), **rest),
        ready(0.8),
    ], 0.3


def djg_fader():
    """The crossover with player A incoming: its channel's fader up (toward the room) as the
    other's comes down."""
    s, a, b = "Deck", f"Fader{CHANNEL['A']}", f"Fader{CHANNEL['B']}"
    down, up = (0.0, 0.0, FADER_TRAVEL), (0.0, 0.0, -FADER_TRAVEL)
    return 2.0, False, [
        ready(0.0),
        dj(0.4, s, left=touch(s, a, down), right=touch(s, b, up)),
        dj(0.9, s, nod=6, left=touch(s, a, (0.0, 0.0, 0.0)), right=touch(s, b, (0.0, 0.0, 0.0))),
        dj(1.4, s, left=touch(s, a, up), right=touch(s, b, down)),
        dj(1.6, s, left=touch(s, a, up, lift=LIFT), right=touch(s, b, down, lift=LIFT)),
        ready(2.0),
    ], 0.4


def low(ch):
    return f"Knob{ch}_{ROWS[1]}"


def filt(ch):
    return f"Knob{ch}_{ROWS[0]}"


def djg_eq_swap():
    """The EQ swap with player A incoming: the LOW knob of the outgoing channel turned down while
    the incoming one's comes up, leant far in over the mixer (no nod: the head stays clear of it)."""
    s, a, b = "Deck", low(CHANNEL["A"]), low(CHANNEL["B"])
    keys = [ready(0.0), dj(0.3, s, "low", left=touch(s, a, lift=LIFT), right=touch(s, b, lift=LIFT))]
    for t, k in ((0.5, 0), (0.9, 1), (1.3, 2)):
        keys.append(dj(t, s, "low", left=touch(s, a, twist(-60 * k)), right=touch(s, b, twist(60 * k))))
    keys += [dj(1.55, s, "low", left=touch(s, a, twist(-120), lift=LIFT), right=touch(s, b, twist(120), lift=LIFT)),
             ready(2.0)]
    return 2.0, False, keys, 0.5


def djg_filter():
    """A filter ride through a build (loop): both FILTER knobs of the middle channels turned slowly
    one way and back, a nod on each beat."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    keys = []
    for i, ang in enumerate((0, 40, 80, 40, 0)):
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, nod=4 if i % 2 else 0,
                       left=touch(s, a, twist(-ang)), right=touch(s, b, twist(ang))))
    return 2.0, True, keys, None


def djg_ride():
    """Idle riding between mixes (loop): the hands work the middle channels' FILTER knobs in turn, a
    small twist each, the head nodding on the beats."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    keys = []
    for i in range(5):
        la, ra = ((0, 0), (-30, 0), (0, 0), (0, 30), (0, 0))[i]
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, nod=4 if i % 2 else 0,
                       left=touch(s, a, twist(la)), right=touch(s, b, twist(ra))))
    return 2.0, True, keys, None


def djg_phones_up():
    """Headphone cue (loop): the right hand holds a cup to the ear, the head tilted into it and
    nodding on the beats; the left hand rides player A's channel's FILTER knob."""
    s, k = "Deck", filt(CHANNEL["A"])
    keys = []
    for i in range(5):
        keys.append(dj(i * 0.5, s, "far", dip=0.08 if i % 2 else 0.0, tilt=-10,
                       right=ear(1), left=touch(s, k, twist((0, -25, 0, 25, 0)[i]))))
    return 2.0, True, keys, None


def djg_load():
    """Loading the next track: two side steps right to the laptop (the right foot out, the left
    closing), the right hand scrolls the trackpad and taps it to load (the hit), and two steps back."""
    s = "Deck"
    step = LOAD_SHIFT / GEAR_SCALE / 2   # two steps of half Kit.ClubLife.Gear.LoadShift each
    lift = 0.25                                          # a stepping foot's lift

    def walk(t, at, moving, frac):
        """A key of the steps: the feet at `at` (left, right offsets along x), the `moving` foot
        lifted midway, the root over the feet's middle (frac of the way from the left foot)."""
        lx, rx_ = at
        lf, rf = (lx, 0, 0), (rx_, 0, 0)
        if moving == "R":
            rf = (rx_, lift, 0)
        elif moving == "L":
            lf = (lx, lift, 0)
        return dj(t, s, None, root=(lx + (rx_ - lx) * frac, -0.2, 0.1), root_rot=ZERO, waist=ZERO, lfoot=lf, rfoot=rf)
    on = dict(root=(2 * step, -0.15, 0.1), lfoot=(2 * step, 0, 0), rfoot=(2 * step, 0, 0))
    near = (0.0, 0.0, PAD_STROKE / 2)   # a scroll from the pad's centre toward the DJ and back
    return 3.0, False, [
        ready(0.0),
        walk(0.2, (0, step / 2), "R", 0.5), walk(0.35, (0, step), None, 0.5),
        walk(0.5, (step / 2, step), "L", 0.5), walk(0.65, (step, step), None, 0.5),
        walk(0.8, (step, step * 1.5), "R", 0.5), walk(0.95, (step, 2 * step), None, 0.5),
        walk(1.1, (step * 1.5, 2 * step), "L", 0.5),
        dj(1.25, s, "mid", right=touch(s, "Laptop_Pad", lift=HOVER), **on),
        dj(1.4, s, "mid", right=touch(s, "Laptop_Pad", near), **on),
        dj(1.55, s, "mid", nod=4, right=touch(s, "Laptop_Pad"), **on),
        dj(1.7, s, "mid", right=touch(s, "Laptop_Pad", lift=LIFT * 2), **on),
        dj(1.85, s, "mid", nod=4, right=touch(s, "Laptop_Pad"), **on),
        dj(2.0, s, "mid", right=touch(s, "Laptop_Pad", lift=HOVER), **on),
        walk(2.15, (step * 1.5, 2 * step), "L", 0.5), walk(2.3, (step, 2 * step), None, 0.5),
        walk(2.45, (step, step * 1.5), "R", 0.5), walk(2.6, (step, step), None, 0.5),
        walk(2.7, (step / 2, step), "L", 0.5), walk(2.8, (0, step), None, 0.5),
        walk(2.9, (0, step / 2), "R", 0.5),
        ready(3.0),
    ], 1.85


def djg_drop_bass():
    """Drop action (a): both middle channels' LOW knobs cut down through the build's last bar,
    a pull back, then twisted back full in one sharp motion on the drop (the hit), the hands
    flying up off them."""
    s, a, b = "Deck", low(CHANNEL["A"]), low(CHANNEL["B"])
    both = lambda t, ang, lift=0.0, **k: dj(t, s, "low", left=touch(s, a, twist(-ang), lift=lift),
                                            right=touch(s, b, twist(ang), lift=lift), **k)
    return 3.0, False, [
        ready(0.0),
        both(0.3, 0, LIFT),
        both(0.45, 0),
        both(1.0, 90),                            # the cut: the knobs turned down, the hands rolling outward
        both(1.8, 90),
        both(1.9, 105),                           # the wind-up: a small pull further
        both(2.0, 0),                             # the slam on the drop: turned back full in one motion
        dj(2.25, s, "near", left=touch(s, a, lift=2 * HOVER), right=touch(s, b, lift=2 * HOVER)),   # the
                                                  # follow-through: the hands fly up off the knobs, the body rising
        dj(2.6, s, left=touch(s, "JogA_Edge", lift=3 * HOVER), right=touch(s, REST_B, lift=3 * HOVER)),
        ready(3.0),
    ], 2.0


def djg_drop_slam():
    """Drop action (b): the left hand rises high over player A through the gap beat, hovers, and
    comes down on PLAY on the drop (the hit), bouncing up after it."""
    s = "Deck"
    rest = dict(right=touch(s, REST_B, lift=HOVER))
    return 2.0, False, [
        ready(0.0),
        dj(0.5, s, neck=(8, 0, 0), left=touch(s, "PlayA", lift=WIND, hint=arm(120, 10, 0, 40)), **rest),
        dj(1.3, s, neck=(10, 0, 0), left=touch(s, "PlayA", lift=WIND * 1.1, hint=arm(125, 10, 0, 40)), **rest),
        dj(1.5, s, nod=12, dip=0.15, left=touch(s, "PlayA"), **rest),
        dj(1.7, s, neck=(6, 0, 0), left=touch(s, "PlayA", lift=WIND / 2, hint=arm(100, 10, 0, 40)), **rest),
        ready(2.0),
    ], 1.5


def djg_drop_filter():
    """Drop action (c): both FILTER knobs ridden closed through the build, then snapped open on
    the drop (the hit), the hands flying up."""
    s, a, b = "Deck", filt(CHANNEL["A"]), filt(CHANNEL["B"])
    both = lambda t, ang, lift=0.0, **k: dj(t, s, "far", left=touch(s, a, twist(-ang), lift=lift),
                                            right=touch(s, b, twist(ang), lift=lift), **k)
    return 3.0, False, [
        ready(0.0),
        both(0.3, 0, HOVER),
        both(0.45, 0),
        both(1.0, -40, nod=6, dip=0.08),
        both(1.5, -80, nod=6, dip=0.08),
        both(1.85, -110, dip=0.12),
        both(2.0, 90, nod=-6),
        dj(2.3, s, "near", neck=(10, 0, 0), root=(0, -0.05, 0.1), left=UP_V, right=UP_V),
        ready(3.0),
    ], 2.0


def djg_prep_jog_a():
    """The upcoming DJ preps player A from the south wait spot (loop, a bar), standing beside it: a
    CUE tap, the jog turned to find the cue, another CUE tap, then a headphone check, the left hand at
    the ear."""
    s = "Wait1"
    k = dict(side=BESIDE)
    cue, hover = touch(s, "CueA"), touch(s, "CueA", lift=HOVER)
    jog_hover = touch(s, "JogA_Edge", lift=HOVER)
    return 2.0, True, [
        dj(0.0, s, "mid", right=jog_hover, **k),
        dj(0.25, s, "mid", right=cue, **k),
        dj(0.4, s, "mid", right=hover, **k),
        dj(0.5, s, "mid", dip=0.1, nod=4, right=touch(s, "JogA_Edge"), **k),
        dj(0.75, s, "mid", right=touch(s, "JogA_Edge", jog_off(-35)), **k),
        dj(1.0, s, "mid", dip=0.1, nod=4, right=touch(s, "JogA_Edge", jog_off(20)), **k),
        dj(1.15, s, "mid", right=hover, **k),
        dj(1.25, s, "mid", right=cue, **k),
        dj(1.5, s, "mid", dip=0.1, nod=4, tilt=10, right=jog_hover, left=ear(-1), **k),
        dj(1.75, s, "mid", tilt=10, right=jog_hover, left=ear(-1), **k),
        dj(2.0, s, "mid", right=jog_hover, **k),
    ], None


def djg_prep_laptop():
    """The upcoming DJ browses the laptop from the north wait spot (loop): the right hand scrolls the
    trackpad (from its centre toward the DJ and back), lifts and taps it, nodding on the beats; the left
    rests on the console."""
    s = "Wait2"
    pad = lambda off=ZERO, lift=0.0: touch(s, "Laptop_Pad", off, lift=lift)
    near = (0.0, 0.0, PAD_STROKE / 2)   # the stroke stays short: the laptop is high, near the face
    return 2.0, True, [
        dj(0.0, s, "mid", right=pad()),
        dj(0.5, s, "mid", dip=0.1, nod=4, right=pad(near)),
        dj(1.0, s, "mid", dip=0.1, nod=4, right=pad()),
        dj(1.25, s, "mid", right=pad(lift=LIFT)),
        dj(1.5, s, "mid", dip=0.1, nod=4, right=pad()),
        dj(2.0, s, "mid", right=pad()),
    ], None


def djg_prep_phones_s():
    """A headphone check at the south wait spot when nothing there is free (loop): the left hand holds
    a cup to the ear, the head tilted and nodding; the right hand rests on the console."""
    s = "Wait1"
    keys = []
    for i in range(5):
        keys.append(dj(i * 0.5, s, "mid", dip=0.1 if i % 2 else 0.0, nod=4 if i % 2 else 0, tilt=10, left=ear(-1)))
    return 2.0, True, keys, None


def djg_prep_phones_n():
    """A headphone check at the north wait spot when nothing there is free (loop): the right hand
    holds a cup to the ear, the head tilted and nodding, the left arm loose."""
    keys = []
    for i in range(5):
        keys.append(with_ears(frame(i * 0.5, root=(0.0, -0.1 - (0.15 if i % 2 else 0.0), 0.0), waist=(-4, 0, 0),
                                    neck=(-4 - (8 if i % 2 else 0), 0, -10), right=ear(1)), {"right": EARCUP}))
    return 2.0, True, keys, None


# ------------------------------------------------ off the gear at the deck spot: the hype moves and the deck dances
# Authored for the deck spot at the console's edge, in the set's frame and checks: a free hand rests on the console's
# bare top (rest_hand) or is held clear, and every raised arm stays over the gear boxes.
POINT = arm(105, 15, 0, 0)       # the pointing arm: straight, a little above level, out over the console to the crowd
POINT_PUMP = arm(115, 15, 0, 5)  # the point's pump on the beat: the hand jabbed up
WAVE_HIGH = 150                  # the waving arm's raise: up in front, the hand above the head
DANCE_ARM = arm(8, 14, 0, 115)   # a dancing arm at the console: the forearm loosely up by the chest (CARRY's)


def djg_point():
    """Pointing out to the crowd over the console (loop, a bar): the right arm points out, jabbing up on each
    beat with a dip and a nod, the body turned a little toward it; the left hand rests on the console's top."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        keys.append(dj(i * 0.25, s, "up", turn=-6, dip=0.08 if on else 0.0, nod=6 if on else -2,
                       right=POINT_PUMP if on else POINT))
    return 2.0, True, keys, None


def djg_wave():
    """A wave to the crowd (loop, a bar): the right arm raised high in front, swept out and in on the beats,
    the hand flicking, the body swaying with it; the left hand rests on the console's top."""
    s = "Deck"
    keys = []
    for i in range(9):
        on, outward = i % 2 == 0, i % 4 == 0
        keys.append(dj(i * 0.25, s, "up", dip=0.08 if on else 0.0, nod=4 if on else 0, tilt=4 if outward else -2,
                       right=arm(WAVE_HIGH, 50 if outward else 15 if on else 32, 0, 30,
                                 wrist=15 if outward else -15)))
    return 2.0, True, keys, None


def djg_hands_up():
    """The post-drop celebration (ClubShake plays it once after the drop action): from the deck pose both hands
    go up in a V, three pumps up there on the dips, then back down over the decks."""
    s = "Deck"
    up = dict(left=UP_V, right=UP_V, neck=(10, 0, 0))
    pump = dict(left=arm(160, 25, 0, 20), right=arm(160, 25, 0, 20), neck=(-4, 0, 0))
    return 2.0, False, [
        ready(0.0),
        dj(0.3, s, "up", **up),
        dj(0.55, s, "up", dip=0.15, **pump),
        dj(0.8, s, "up", **up),
        dj(1.05, s, "up", dip=0.15, **pump),
        dj(1.3, s, "up", **up),
        dj(1.65, s, left=touch(s, "JogA_Edge", lift=3 * HOVER), right=touch(s, REST_B, lift=3 * HOVER)),
        ready(2.0),
    ], None


def djg_groove():
    """A head-nod groove at the console (loop, a bar): the body bouncing on each beat with a nod, the shoulders
    rocking side to side over the bar; both hands rest lightly on the console's top, off every control."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        rock = (0, 3, 0, -3)[(i // 2) % 4] if on else 0
        keys.append(dj(i * 0.25, s, "up", dip=0.12 if on else 0.0, nod=10 if on else -2, tilt=rock,
                       waist=(-4, rock, rock)))
    return 2.0, True, keys, None


def djg_sway():
    """A relaxed sway (loop, a bar): the weight to the left for two beats and to the right for two, a dip on
    each beat, the shoulders rolling with it and the head easing the other way; the forearms loosely up."""
    s = "Deck"
    keys = []
    for i in range(9):
        on = i % 2 == 0
        side = (-1, -1, -1, 0, 1, 1, 1, 0, -1)[i]
        keys.append(dj(i * 0.25, s, None, root=(0.12 * side, -0.2 if on else -0.1, 0.05), root_rot=(0, 0, -2 * side),
                       waist=(-2, 6 * side, 5 * side), neck=(4 if on else 0, -4 * side, -4 * side),
                       left=arm(8, 14 + 4 * side, 0, 115 - 10 * side), right=arm(8, 14 - 4 * side, 0, 115 + 10 * side)))
    return 2.0, True, keys, None


def dj_mirror_frame(f):
    """mirror_frame, with the hands' targets and contacts mirrored too (a contact's control is
    the mirrored point: player B for A, channel CHANNELS + 1 - n for n)."""
    m = mirror_frame(f)
    if "ears" in f:
        m["ears"] = [swap_side(n) for n in f["ears"]]
    if "reach" in f:
        m["reach"] = [(swap_side(n), mirror_x(p)) for n, p in f["reach"]]
        m["aims"] = [(swap_side(n), mirror_x(p), tip) for n, p, tip in f["aims"]]
        m["contact"] = [(swap_side(n), mirror_x(p), (mirror_label(lb), mirror_x(off)))
                        for n, p, (lb, off) in f["contact"]]
    return m


def dj_mirrored(build):
    def build_mirror():
        period, loop, frames, hit = build()
        return period, loop, [dj_mirror_frame(f) for f in frames], hit
    return build_mirror


# Name -> (builder, spot). Rojo maps DJ_DIR to ServerStorage.DalbitAnims.DJ; Kit.ClubLife.Anim keys
# them by these names; DjGearTimes.luau carries their lengths and hits.
DJ_ANIMATIONS = {
    "DjgLoad": (djg_load, "Deck"),
    "DjgMixCueA": (djg_mix_cue, "Deck"), "DjgMixCueB": (dj_mirrored(djg_mix_cue), "Deck"),
    "DjgPhonesUp": (djg_phones_up, "Deck"),
    "DjgJogFindA": (djg_jog_find, "Deck"), "DjgJogFindB": (dj_mirrored(djg_jog_find), "Deck"),
    "DjgCueA": (djg_cue, "Deck"), "DjgCueB": (dj_mirrored(djg_cue), "Deck"),
    "DjgPlayA": (djg_play, "Deck"), "DjgPlayB": (dj_mirrored(djg_play), "Deck"),
    "DjgNudgeA": (djg_nudge, "Deck"), "DjgNudgeB": (dj_mirrored(djg_nudge), "Deck"),
    "DjgFaderA": (djg_fader, "Deck"), "DjgFaderB": (dj_mirrored(djg_fader), "Deck"),
    "DjgEqSwapA": (djg_eq_swap, "Deck"), "DjgEqSwapB": (dj_mirrored(djg_eq_swap), "Deck"),
    "DjgFilter": (djg_filter, "Deck"),
    "DjgRide": (djg_ride, "Deck"),
    "DjgDropBass": (djg_drop_bass, "Deck"),
    "DjgDropSlamA": (djg_drop_slam, "Deck"), "DjgDropSlamB": (dj_mirrored(djg_drop_slam), "Deck"),
    "DjgDropFilter": (djg_drop_filter, "Deck"),
    "DjgPrepJogA": (djg_prep_jog_a, "Wait1"), "DjgPrepJogB": (dj_mirrored(djg_prep_jog_a), "Wait2"),
    "DjgPrepLaptop": (djg_prep_laptop, "Wait2"),
    "DjgPrepPhonesS": (djg_prep_phones_s, "Wait1"),
    "DjgPrepPhonesN": (djg_prep_phones_n, "Wait2"),
    "DjgPoint": (djg_point, "Deck"), "DjgWave": (djg_wave, "Deck"), "DjgHandsUp": (djg_hands_up, "Deck"),
    "DjgGroove": (djg_groove, "Deck"), "DjgSway": (djg_sway, "Deck"),
}
# The loops' beats (as BEATS: the club's tempo rule plays them, DanceBeats), each dip of the body on a beat.
DJ_BEATS = {
    "DjgPhonesUp": dict(beats=4, phase=0.0), "DjgFilter": dict(beats=4, phase=0.0),
    "DjgRide": dict(beats=4, phase=0.0), "DjgPrepJogA": dict(beats=4, phase=0.0),
    "DjgPrepJogB": dict(beats=4, phase=0.0), "DjgPrepLaptop": dict(beats=4, phase=0.0),
    "DjgPrepPhonesS": dict(beats=4, phase=0.0), "DjgPrepPhonesN": dict(beats=4, phase=0.0),
    "DjgPoint": dict(beats=4, phase=0.0), "DjgWave": dict(beats=4, phase=0.0),
    "DjgGroove": dict(beats=4, phase=0.0), "DjgSway": dict(beats=4, phase=0.0),
}
# One-shots that touch no gear: no contact, so no hit (DjgHandsUp: ClubShake plays it after the drop action ends)
HITLESS = {"DjgHandsUp"}
assert all(DJ_ANIMATIONS[n][1] in GEAR["spots"] for n in DJ_ANIMATIONS)
assert abs(GEAR["spots"]["Deck"][1] - GEAR["site"][1]) < 1e-9, "the deck spot is off the gear's centre line: the B mirrors would miss"


def shoulder_of(world, side):
    """This side's shoulder pivot."""
    Rw, pw = world["waist"]
    s = 1 if side == "Right" else -1
    return add(pw, app(Rw, (s * SHOULDER[0], SHOULDER[1], SHOULDER[2])))


FULL_REACH = UPPER_ARM + norm(WRIST) + 2 * norm(HAND)   # shoulder pivot to fingertip, the arm straight


def check_gear(name, spot, frames, hit, loop):
    """The DJ set's own checks: each contact's fingertip within TOUCH_TOL (world studs) of its control's
    point (the contact's label and offset, recomputed from the export: a mirrored animation is checked
    against its own player's points); every other aimed hand within REACH_TOLERANCE of its aim; a
    one-shot's hit on a keyframe with a contact; a hand holding a cup to the ear within EAR_REACH of it;
    DjgLoad's root travel Kit.ClubLife.Gear.LoadShift; along the path, the forearms and hands out of the
    desk and gear boxes and the torso and head out of them too."""
    errs = []
    boxes = GEAR_BOX[spot]
    worst_touch, worst_stretch, worst_clear, worst_ear = 0.0, 0.0, 9.0, 0.0
    for f in frames:
        w = fk(f["pose"])
        for side, target, (label, off) in f.get("contact", ()):
            want = add(gear_point(label, spot), off)
            if norm(sub(want, target)) > 1e-6:
                errs.append(f"t={f['t']}: the {side} contact's target is off {label}")
            pe, pwr, ph = w[side + "Arm"]
            miss = norm(sub(fingertip(pwr, ph), want)) * GEAR_SCALE
            worst_touch = max(worst_touch, miss)
            if miss > TOUCH_TOL:
                errs.append(f"t={f['t']}: {side} fingertip {miss:.3f} from {label}")
            worst_stretch = max(worst_stretch, norm(sub(want, shoulder_of(w, side))) / FULL_REACH)
        for side in f.get("ears", ()):
            Rn, pn = w["neck"]
            s = 1 if side == "Right" else -1
            cup = norm(sub(w[side + "Arm"][2], add(pn, app(Rn, (s * EAR[0], EAR[1], EAR[2])))))
            worst_ear = max(worst_ear, cup)
            if cup > EAR_REACH:
                errs.append(f"t={f['t']}: {side} hand {cup:.2f} from the headphone cup")
        for side, target, tip in f.get("aims", ()):
            if tip:
                continue
            miss = norm(sub(w[side + "Arm"][2], target))
            if miss > REACH_TOLERANCE:
                errs.append(f"t={f['t']}: {side} hand {miss:.2f} from its aim")
    if name == "DjgLoad":
        travel = max(abs(f["pose"]["LowerTorso"][1][0]) for f in frames) * GEAR_SCALE
        if abs(travel - LOAD_SHIFT) > 1e-6:
            errs.append(f"the side step travels {travel:.3f}, not Kit.ClubLife.Gear.LoadShift {LOAD_SHIFT}")
    if hit is not None:
        at = [f for f in frames if abs(f["t"] - hit) < 1e-9]
        if not at or not at[0].get("contact"):
            errs.append(f"hit {hit} is not a keyframe with a contact")
        if not on_frame(hit):
            errs.append(f"hit {hit} is not on a {FPS} fps frame")
    elif not loop and name not in HITLESS:
        errs.append("a one-shot without a hit")
    for i in range(len(frames) - 1):
        for step in range(9):
            ws = fk(interpolate(frames[i]["pose"], frames[i + 1]["pose"], step / 8))
            span = f"t={frames[i]['t']}->{frames[i + 1]['t']}"
            for side, _ in SIDES:
                pe, pwr, ph = ws[side + "Arm"]
                for p in arm_points(pe, pwr, ph):
                    for on, fr, c, h in boxes:
                        d = box_distance(p, ws[fr], c, h)
                        worst_clear = min(worst_clear, d)
                        if d < -1e-6:
                            errs.append(f"{span}: {side} forearm/hand inside the {on}")
            for fr, c, h in BODY_BOXES[1:]:
                for p in box_corners(ws[fr], c, h):
                    for on, ofr, oc, oh in boxes:
                        if box_distance(p, ws[ofr], oc, oh) < 0:
                            errs.append(f"{span}: the {fr} box enters the {on}")
    info = f"touch {worst_touch:.3f}, stretch {worst_stretch:.2f}, gear clearance {worst_clear:.2f}"
    if worst_ear:
        info += f", hand-to-cup {worst_ear:.2f}"
    return sorted(set(errs)), info, worst_touch, worst_stretch


DJ_GEAR_TIMES = os.path.join(REPO, "studio", "club", "client", "DjGearTimes.luau")


def dj_gear_times_luau(meta):
    lines = ["--!strict",
             "-- DjGearTimes: generated by studio/anim/build_anims.py from its DJ_ANIMATIONS; never edit by hand,",
             "-- change the data there and re-run it. For each DJ gear animation (brief 18 item 52): length, its",
             "-- seconds as authored; hit, a one-shot's contact second (start it at the event's time minus hit, so the",
             "-- hand lands on the event); loop; beats, a loop's beats at the authored 120 BPM (DanceBeats has its",
             "-- phase, for the club's tempo rule).",
             "export type Time = { length: number, hit: number?, loop: boolean, beats: number? }",
             "local times: { [string]: Time } = {"]
    for name in DJ_ANIMATIONS:
        length, loop, hit = meta[name]
        h = "nil" if hit is None else num(hit)
        b = DJ_BEATS[name]["beats"] if name in DJ_BEATS else "nil"
        lines.append(f"\t{name} = {{ length = {num(length)}, hit = {h}, loop = {'true' if loop else 'false'},"
                     f" beats = {b} }},")
    return "\n".join(lines + ["}", "return table.freeze(times) :: { [string]: Time }", ""])


# ---------------------------------------------------------------- 6b2: the Celeb set
# Ten animations for 6b2 (docs/detail-notes/6b-design.md decisions 22, 44, 48-53, 68, 71; brief 23
# item 6), written to out/Celeb (Rojo: ServerStorage.DalbitAnims.Celeb): the terrace cart bartender's
# work at the cart's counter, a glass held while dancing (an arm override, decision 22), and the
# celebrity visits' moves (the star, the bodyguards, the photographer, the fans). The standing ones
# are built like the 6a set (upper(): only their `keys` are keyed, so Roblox's idle and walk keep the
# legs) and pass check_npc; FanCheer keys the whole body for its bounce (frame(): the Root bobs, the
# HumanoidRootPart stays put) and passes the club animations' check. build_celeb runs them (not main's
# restaurant loop, since FanCheer is whole-body and the set has its own contact checks), through check_npc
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
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames, None if body == "whole" else set(keys)))
    return failed


# ---------------------------------------------------------------- 6b3: the Dining set
# Ten animations for 6b3 (docs/prompts/31-6b3-hand-eating.md, 6b3-G; brief 22 item 43), written to out/Dining (Rojo:
# ServerStorage.DalbitAnims.Dining): the tipsy looks (a hiccup, a chaser's relief, an idle sway, a wobbly walk), the
# toast and a swig for whatever the hand holds (each with a LEFT-HANDED mirror), and the NPC diner's missing moves
# (feeding a tablemate, spooning stew). The upper-body ones are built like the 6a set (upper(): only their keys are
# keyed) in its seated fit and pass check_npc. The player's IK arm (6b3-A) owns the hand-side UpperArm, LowerArm and
# Hand while the hand is active, so the tipsy looks key only the UpperTorso and Head, and ToastRaise and Swig (the
# hand side's arm) play with the IK paused for their length. WobblyWalk keys the whole body (frame(), the club
# check): it replaces the walk, in place (the HumanoidRootPart does not move), its planted foot sliding back at
# the default walk's stride speed at rate 1 (WALK_STRIDE), so the runtime plays it at the rate the walk would play.
def read_expression(rel_path, name):
    """One arithmetic constant from a source file (a Kit value written as a sum, such as WalkStride), evaluated."""
    with open(os.path.join(REPO, rel_path), encoding="utf-8") as fh:
        hits = re.findall(rf"^\s*{re.escape(name)}\s*=\s*([-0-9.*/+() ]+?)\s*,", fh.read(), re.M)
    if len(hits) != 1:
        raise ValueError(f"{rel_path}: expected one {name}, found {len(hits)}")
    return float(eval(hits[0], {"__builtins__": {}}))   # the pattern admits only numbers and arithmetic


KIT = "studio/build/Kit.luau"
STRIDE_HIP = read_constant(KIT, "StrideHipHeight", r"^\s*{name}\s*=\s*([0-9.]+),")
WALK_STRIDE = read_expression(KIT, "WalkStride") * STAND_HIP / STRIDE_HIP   # studs a second the default walk covers
                           # at rate 1 on this rig (Kit.ClubLife.WalkStride on a rig of StrideHipHeight, scaled to
                           # STAND_HIP): WobblyWalk's planted foot slides back this fast, so the runtime's
                           # speed / (WalkStride * height scale) rate fits it as it fits the default walk
WOBBLY_CYCLE = read_constant(KIT, "Cycle", r"^\s*{name}\s*=\s*([0-9.]+),")   # Kit.Food.Tipsy.Walk.Cycle: seconds of
                           # one stride (a step of each foot) at rate 1, each foot planted for half of it
WOBBLY_STEP = WALK_STRIDE * WOBBLY_CYCLE / 2   # studs a planted foot slides back over its half cycle
WOBBLY_DIP = -0.34         # the Root's height under the spot: knees bent, so the long step stays within the leg's reach
WOBBLY_BOB = 0.04          # its dip on each foot's landing
WOBBLY_LIFT = 0.25         # a swinging foot's rise at mid-swing
WOBBLY_LURCH = 0.12        # the body's sideways lurch, right over the first stride and left over the second
WOBBLY_LANDINGS = {"Right": (0.1, -0.05), "Left": (0.05, -0.1)}   # each foot's sideways landing, per stride: both
                           # feet land a little right, then a little left, under the lurch
WOBBLY_PUSH = (0.35, 0.75)  # the share of a foot's cycle (0: it lands) over which its heel rises and its toe points down,
                           # from late in its plant to mid-swing: the push off the toe
WOBBLY_TOE = -30           # the foot's pitch at the push's height (degrees; - points the toe down)
WOBBLY_KEY_FRAMES = 3      # keyed every 3 frames with linear easing, so a planted foot slides back evenly
STRIDE_TOL = 0.05          # studs a second a planted foot's slide may differ from WALK_STRIDE between keys
HOP = 0.1                  # HiccupHop: the upper body's jump at the Waist (studs)
SWIG_LIPS = (0.3, MOUTH[1] - 0.1, MOUTH[2] - 0.5)     # Swig, neck frame: the hand round the bottle, its mouth at the
                           # lips; with the head tipped back the hand stands above them, the bottle tipped up
SWIG_LEVEL = (0.3, MOUTH[1] - 0.2, MOUTH[2] - 0.6)    # the bottle level, coming up to the lips and going down
TOAST_RAISED = (0.3, SHOULDER_Y - 0.05, TABLE_EDGE_Z - 0.25)   # ToastRaise: the hand toward the table's centre
                           # (6a's Toast's raise)
TOAST_TAP = (0.0, -0.08, -0.12)
TABLE_LEAD = add(GLASS, (0.0, 0.3, 0.0))   # a lead key's hand: over the table's edge where a glass stands   # the tap: the held thing down and in toward the others'
FEED_REACH = (-0.35, 1.85, -1.5)   # FeedTablemate, root frame: the chopsticks offered at mouth height, in front and to
                           # the left; the neighbour (SEAT_PITCH away) leans in to meet them
CUP_UNDER = (-0.1, -0.4, 0.05)   # the left hand cupped under the bite (FeedTablemate) or the spoon (SpoonStew)
POT = (0.3, GRILL_HAND[1], GRILL_HAND[2] + 0.1)    # SpoonStew: the spoon's hand over the pot at the table's centre
                           # (the grill's place; the pot is not modelled as an obstacle, as the grill is not)


def tipsy_rest(t, **k):
    """A seated key of the tipsy looks: only the waist and neck move (no arms keyed)."""
    return sit(t, **k)


def hiccup_hop():
    """Once-off, keys the UpperTorso and Head: a hiccup, the shoulders jumping up with a small catch of the
    breath, the head jerking back, then settling."""
    return 0.8, False, [
        tipsy_rest(0.0),
        tipsy_rest(0.1, hop=HOP, waist=(4, 0, 0), neck=(12, 0, 0)),
        tipsy_rest(0.2, hop=0.0, waist=(-2, 0, 0), neck=(-5, 0, 0)),
        tipsy_rest(0.35, hop=HOP / 3, waist=(1, 0, 0), neck=(3, 0, 0)),
        tipsy_rest(0.55, waist=(-1, 0, 0), neck=(-2, 0, 0)),
        tipsy_rest(0.8),
    ]


def chaser_relief():
    """Once-off, keys the UpperTorso and Head: after the water chaser, a breath in, a long exhale slumping a
    little, a quick shake of the head, back up."""
    return 2.0, False, [
        tipsy_rest(0.0),
        tipsy_rest(0.3, hop=0.04, waist=(6, 0, 0), neck=(10, 0, 0)),
        tipsy_rest(0.75, hop=-0.03, waist=(-6, 0, 0), neck=(-14, 0, 0)),
        tipsy_rest(0.95, waist=(-4, 4, 0), neck=(-8, 22, 0)),
        tipsy_rest(1.15, waist=(-4, -4, 0), neck=(-8, -22, 0)),
        tipsy_rest(1.35, waist=(-4, 3, 0), neck=(-8, 18, 0)),
        tipsy_rest(1.55, waist=(-3, -2, 0), neck=(-6, -10, 0)),
        tipsy_rest(1.75, waist=(-1, 0, 0), neck=(-2, 0, 0)),
        tipsy_rest(2.0),
    ]


def tipsy_sway():
    """Loop, keys the UpperTorso and Head: a slow, loose figure-eight sway of the upper body, the head rolling
    after it a beat late. The default idle or sit keeps the legs and hips (no LowerTorso key)."""
    period, steps = 4.0, 8

    def at(i):
        a = 2 * math.pi * i / steps
        lag = a - math.pi / 4
        return tipsy_rest(period * i / steps, waist=(1.5 * math.sin(2 * a), 2 * math.sin(a), 4 * math.sin(a)),
                          neck=(-2 + 2 * math.sin(2 * lag), 3 * math.sin(lag), -5 * math.sin(lag)))
    frames = [at(i) for i in range(steps)]
    return period, True, frames + [dict(frames[0], t=period)]


def wobbly_walk():
    """Whole-body loop, two strides: an unsteady walk in place. Each foot is planted for half a stride and
    slides back at WALK_STRIDE (rate 1), then swings forward lifted; the knees stay bent, the body bobs on each
    landing and lurches right over the first stride and left over the second, the feet landing under it; the
    hips twist with the step, the chest and head roll loose against them, the arms swing wide and floppy."""
    period = 2 * WOBBLY_CYCLE
    n = round(period * FPS / WOBBLY_KEY_FRAMES)

    def foot(side, t):
        offset = 0.0 if side == "Right" else 0.5   # the right foot lands at t = 0, the left half a stride later
        u = t / WOBBLY_CYCLE + offset
        stride, p = int(u) % 2, u - int(u)
        lands = WOBBLY_LANDINGS[side]
        lo, hi = WOBBLY_PUSH
        pitch = WOBBLY_TOE * math.sin(math.pi * (p - lo) / (hi - lo)) if lo < p < hi else 0.0
        rise = FOOT_HALF * math.sin(math.radians(-pitch))   # the heel up on the toe, the toe kept on the floor
        if p < 0.5:   # planted: sliding back evenly (the heel rising off it at the end)
            return (lands[stride], rise, -WOBBLY_STEP / 2 + WOBBLY_STEP * p / 0.5), pitch
        s = (p - 0.5) / 0.5   # swinging forward to the next landing
        ease = 0.5 - 0.5 * math.cos(math.pi * s)
        nxt = lands[(stride + 1) % 2]
        return (lands[stride] + (nxt - lands[stride]) * ease, max(rise, WOBBLY_LIFT * math.sin(math.pi * s)),
                WOBBLY_STEP / 2 - WOBBLY_STEP * ease), pitch

    def at(t):
        a = 2 * math.pi * t / WOBBLY_CYCLE     # the stride's phase: 0 the right foot lands
        b = 2 * math.pi * t / period            # the loop's: the lurch right, then left
        swing = math.cos(a)                     # +1 the right foot forward, so the left arm forward
        (rfoot, rpitch), (lfoot, lpitch) = foot("Right", t), foot("Left", t)
        return frame(t, root=(WOBBLY_LURCH * math.sin(b), WOBBLY_DIP - WOBBLY_BOB * math.cos(2 * a), 0.0),
                     root_rot=(-4, 6 * swing, -4 * math.sin(b)),
                     waist=(-2 + 2 * math.cos(2 * a), -5 * swing, 3 * math.sin(b) + 2 * math.sin(a)),
                     neck=(3 * math.sin(2 * a + 1), 4 * math.sin(b), 6 * math.sin(b - 0.8)),
                     right=arm(8 - 22 * swing, 16, 0, 25 + 10 * swing),
                     left=arm(8 + 22 * swing, 16, 0, 25 - 10 * swing),
                     rfoot=rfoot, lfoot=lfoot, rpitch=rpitch, lpitch=lpitch, ease="Linear", root_ease="Linear")
    frames = [at(period * i / n) for i in range(n)]
    return period, True, frames + [dict(frames[0], t=period)]


def sit_lead(t, **k):
    """A seated key between rest and a raised hand (and back): the hand brought forward over the table's edge
    (TABLE_LEAD), so the arm does not swing through the torso."""
    return sit(t, waist=(-6, 0, 0), right=Reach("root", TABLE_LEAD, arm(50, 5, 0, 60)), **k)


def toast_raise():
    """Once-off, keys the waist, neck and the right arm: whatever is in the hand raised toward the table's centre,
    a small tap in toward the others', a moment held up, back down."""
    hint = arm(80, 0, 0, 30)

    def up(t, d=ZERO, waist=-10, neck=-4):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), right=Reach("root", add(TOAST_RAISED, d), hint),
                   lift="raised")
    lead = sit_lead
    return 1.8, False, [
        sit(0.0),
        lead(0.25),
        up(0.5),
        up(0.65, TOAST_TAP, waist=-11, neck=-5),
        up(0.8),
        up(1.1, (0.0, 0.06, 0.0), waist=-8, neck=-2),
        lead(1.4),
        sit(1.8),
    ]


def swig():
    """Once-off, keys the waist, neck and the right arm: the bottle in the hand brought up to the mouth, the head
    tipped back for two gulps, the bottle down."""
    level = Reach("neck", SWIG_LEVEL, arm(60, 5, 0, 110))
    tipped = Reach("neck", SWIG_LIPS, arm(90, 5, 0, 120), wrist=20)
    return 2.4, False, [
        sit(0.0),
        sit(0.4, neck=(4, 0, 0), right=level, lift="touch"),
        sit(0.7, waist=(5, 0, 0), neck=(22, 0, 0), right=tipped, lift="raised"),
        sit(1.0, waist=(6, 0, 0), neck=(25, 0, 0), right=tipped, lift="raised"),
        sit(1.2, waist=(5, 0, 0), neck=(22, 0, 0), right=tipped, lift="raised"),
        sit(1.4, waist=(6, 0, 0), neck=(25, 0, 0), right=tipped, lift="raised"),
        sit(1.7, neck=(-2, 0, 0), right=level, lift="touch"),
        sit_lead(2.0),
        sit(2.4),
    ]


def feed_tablemate():
    """Once-off, keys the waist, neck and both arms (NPC, seated): chopsticks pick a cooked piece off the grill,
    the body turns to the neighbour on the left and offers it at their mouth, the left hand cupped under it; a
    moment, back, to rest."""
    ready = add(GRILL_HAND, (0.0, 0.2, 0.55))
    pick = (GRILL_HAND[0], GRILL_HAND[1], GRILL_HAND[2] + 0.15)
    hint = arm(70, 0, 0, 30)
    offer_hint = arm(80, -20, 0, 60)
    cup = Reach("root", add(FEED_REACH, CUP_UNDER), arm(60, 10, 0, 90))

    def at(t, hand, wrist, waist=(-24, 0, 0), neck=(-15, 0, 0), left=LEFT_EDGE, lift=None):
        return sit(t, waist=waist, neck=neck, left=left, right=Reach("root", hand, hint, wrist=wrist), lift=lift)

    def offering(t, d=ZERO):
        return sit(t, waist=(-8, 18, 0), neck=(-4, 28, 0), lift="raised",
                   right=Reach("root", add(FEED_REACH, d), offer_hint, wrist=-10),
                   left=Reach("root", add(add(FEED_REACH, d), CUP_UNDER), cup.hint))
    return 3.5, False, [
        sit(0.0),
        at(0.4, ready, -10, waist=(-14, 0, 0)),
        at(0.8, pick, -20),
        at(1.0, pick, -30),
        at(1.35, add(pick, (0.0, 0.3, 0.45)), -10, waist=(-14, 0, 0)),
        offering(1.9),
        offering(2.3, (0.0, 0.03, -0.05)),
        offering(2.6),
        at(3.0, add(pick, (0.0, 0.3, 0.45)), -10, waist=(-10, 0, 0)),
        sit(3.5),
    ]


def spoon_stew():
    """Once-off, keys the waist, neck and both arms (NPC, seated): the spoon dips into the stew pot at the table's
    centre and scoops, the left hand comes under it as it travels to the mouth, a sip, back to rest."""
    hint = arm(70, 0, 0, 30)
    lips_hint = arm(40, 0, 0, 120)

    def at(t, hand, wrist, waist=-24, neck=-15, frame="root", arm_hint=hint, left=LEFT_EDGE, lift=None):
        return sit(t, waist=(waist, 0, 0), neck=(neck, 0, 0), left=left,
                   right=Reach(frame, hand, arm_hint, wrist=wrist), lift=lift)
    under_lips = Reach("neck", add(CHOPSTICKS_AT_LIPS, CUP_UNDER), arm(50, 5, 0, 110))
    return 3.0, False, [
        sit(0.0),
        at(0.4, add(POT, (0.0, 0.2, 0.5)), -5, waist=-14),
        at(0.8, POT, -35),
        at(1.05, add(POT, (0.0, -0.05, 0.1)), 5),
        at(1.4, add(POT, (0.0, 0.3, 0.5)), 0, waist=-14),
        at(1.85, CHOPSTICKS_AT_LIPS, 0, waist=-8, neck=-6, frame="neck", arm_hint=lips_hint, left=under_lips,
           lift="touch"),
        at(2.2, CHOPSTICKS_AT_LIPS, 10, waist=-8, neck=-2, frame="neck", arm_hint=lips_hint, left=under_lips,
           lift="touch"),
        sit(3.0),
    ]


def mirror_upper(f):
    """An upper() keyframe reflected through the body's midline (mirror_frame's for a seated or standing key):
    the pose's joints swapped and mirrored, each reached hand's side swapped and its target mirrored in x."""
    pose = {swap_side(k): (mul(mul(MIRROR_X, R), MIRROR_X), mirror_x(p)) for k, (R, p) in f["pose"].items()}
    return dict(f, pose=pose, reach=[(swap_side(side), mirror_x(target)) for side, target in f["reach"]])


def mirrored_upper(build):
    """The builder of an upper-body animation with left and right swapped (the LEFT-HANDED versions)."""
    def build_mirror():
        period, loop, frames = build()
        return period, loop, [mirror_upper(f) for f in frames]
    return build_mirror


TORSO_HEAD = ("UpperTorso", "Head")
WAIST_NECK_RIGHT = TORSO_HEAD + RIGHT_ARM
WAIST_NECK_LEFT = TORSO_HEAD + LEFT_ARM

# Name -> (builder, body, keyed poses). body: "seated" (upper() at the 6-seat table, check_npc; a once-off starts and
# ends at the seated rest) or "whole" (frame(), the club check; every pose keyed). Names are final: 6b3's scripts key
# the animation ids by them (Kit.Npc.Anim).
DINING_ANIMATIONS = {
    "HiccupHop": (hiccup_hop, "seated", TORSO_HEAD),
    "ChaserRelief": (chaser_relief, "seated", TORSO_HEAD),
    "TipsySway": (tipsy_sway, "seated", TORSO_HEAD),
    "WobblyWalk": (wobbly_walk, "whole", WHOLE_BODY),
    "ToastRaise": (toast_raise, "seated", WAIST_NECK_RIGHT),
    "ToastRaiseL": (mirrored_upper(toast_raise), "seated", WAIST_NECK_LEFT),
    "Swig": (swig, "seated", WAIST_NECK_RIGHT),
    "SwigL": (mirrored_upper(swig), "seated", WAIST_NECK_LEFT),
    "FeedTablemate": (feed_tablemate, "seated", UPPER_BODY),
    "SpoonStew": (spoon_stew, "seated", UPPER_BODY),
}


def check_stride(frames):
    """WobblyWalk: between two keys where a foot stays planted, it slides straight back at WALK_STRIDE."""
    errs, worst = [], 0.0
    for a, b in zip(frames, frames[1:]):
        for side in ("Left", "Right"):
            fa, fb = a["feet"][side], b["feet"][side]
            if abs(fa[1] + LEG) > 1e-9 or abs(fb[1] + LEG) > 1e-9:
                continue
            speed = (fb[2] - fa[2]) / (b["t"] - a["t"])
            worst = max(worst, abs(speed - WALK_STRIDE), abs(fb[0] - fa[0]) / (b["t"] - a["t"]))
            if abs(speed - WALK_STRIDE) > STRIDE_TOL or abs(fb[0] - fa[0]) > 1e-9:
                errs.append(f"t={a['t']:g}->{b['t']:g}: the planted {side} foot slides {speed:.2f} studs/s"
                            f" (WALK_STRIDE {WALK_STRIDE:g})")
    return errs, f"stride error {worst:.3f} studs/s"


def build_dining():
    """Builds, checks and writes DINING_ANIMATIONS into DINING_DIR. Returns whether a check failed."""
    os.makedirs(DINING_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in DINING_ANIMATIONS.items():
        period, loop, frames = build()
        if body == "whole":
            errs, info = check(name, period, loop, frames)
            serrs, sinfo = check_stride(frames)
            errs, info = errs + serrs, info + ", " + sinfo
        else:
            errs, info = check_npc(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames, None if body == "whole" else set(keys)))
    return failed


# ---------------------------------------------------------------- brief 34: the features34 set
# Nine animations for brief 34's area features (docs/prompts/34-area-features.md, "Uploads"), written to
# out/features34 (Rojo: ServerStorage.DalbitAnims.features34; the user named the folder), each from its owner's
# motion spec: the seated poses a player picks at any seat (SeatLeanBack, SeatCrossLegs, SeatChinRest,
# SeatArmOverBack), the glowstick throw (OverarmThrow, with a "Release" KeyframeMarker the runtime spawns the
# glowstick on) and the street and griddle moves (UmbrellaWalk, HandOverHeadWalk, GuitarStrum, GriddleFlip). The
# upper-body ones are built like the 6a set (upper(): only their keys are keyed, so Roblox's sit, idle and walk keep
# every other joint) and pass check_npc; GuitarStrum keys the whole body (frame(), the club check). Held props (the
# umbrella, the guitar, the spatula) are welded by their owners' runtimes, not keyed.
#
# The seated poses are held loops with a slow breath, frame 0 already at the pose (the runtime fades into it). They
# sit in the 6a set's seated fit (SEATED_LEGS, from SEATED_CHIN and SEAT_HIP) with no furniture, so they read at any
# seat, at a table or not.
SEAT_LOOP = 4.0            # a seated pose's loop: one slow breath
SEAT_BREATH = 1.5          # the breath: the chest pitched back this far on the in-breath and forward on the out-breath
SEAT_BREATH_HEAD = -1.0    # the head's counter-pitch per degree of breath, so the gaze stays level
LAP_ARM = arm(15, 5, 0, 40)            # a hand relaxed on the lap or thigh (SeatLeanBack, SeatArmOverBack's right)
LEAN_BACK_WAIST = (15, 0, 0)           # SeatLeanBack: the slouch, the waist pitched back
LEAN_BACK_NECK = (-8, 0, 0)            # the head forward, the gaze kept level
CROSS_HIP_FLEX = 110       # SeatCrossLegs: the right hip's flexion (the sit's 90 and 20 more)
CROSS_HIP_IN = 20          # the right thigh turned in toward the midline, over the left knee
CROSS_HIP_TURN = -20       # the right thigh's roll about its own length, swinging the shin across toward the left
CROSS_KNEE = 50            # the right knee's bend: the shin angles forward and down across the left knee
CROSS_FOOT = -15           # the right foot relaxed, its toe pointed down (plantar)
CROSS_HANDS_HINT = arm(30, -10, -20, 60)   # both hands resting on the crossed right knee, side by side
CROSS_HANDS_AHEAD = -0.45  # their centres this far forward of the knee pivot: on the knee's top, at its front
CHIN_WAIST = (-10, 0, 0)               # SeatChinRest: leaning forward
CHIN_NECK = (-8, 0, -8)                # the head tilted forward and rolled toward the right hand
CHIN_FIST = (0.25, -0.3, -(HEAD_HALF[2] + ON_TOP))   # neck frame: the fist under the chin, in front of the chest
CHIN_HINT = arm(60, -10, 0, 140)       # the chin hand's arm: forward and up, the elbow bent tight
CHIN_TABLE_ARM = arm(40, 5, 0, 80)     # the left forearm lying forward, as on a table's edge
OVER_BACK_WAIST = (8, 15, 0)           # SeatArmOverBack: leaning back and twisted toward the left
OVER_BACK_ARM = arm(-60, 50, -90, 60)  # the left arm out to the side and back over the chair back (the spec's abduct ~70,
                                       # extend ~30, in arm()'s order), turned so the bent forearm hangs behind the back
# OverarmThrow (once, 0.9 s; keys the upper body, so it plays over a walk or a dance).
THROW_LENGTH = 0.9
THROW_WINDUP_T = 0.25
THROW_RELEASE_T = 0.45     # the "Release" marker: the glowstick leaves the hand
THROW_FOLLOW_T = 0.7
THROW_MARKER = "Release"
THROW_WINDUP_WAIST = (0, -20, 0)       # the torso twisted right
THROW_WINDUP_NECK = (0, 15, 0)         # the head kept toward the throw
THROW_WINDUP_RIGHT = arm(150, 15, -30, 90)   # the upper arm raised up and back, the hand by the ear
THROW_WINDUP_LEFT = arm(80, 10, 0, 20)       # the left arm forward at chest height
THROW_RELEASE_WAIST = (0, 15, 0)       # the torso twisted left
THROW_RELEASE_NECK = (0, -10, 0)
THROW_RELEASE_RIGHT = arm(130, 0, 0, 5)      # the arm straight, forward and 40 degrees above level
THROW_RELEASE_LEFT = arm(-30, 40, 0, 15)     # the left arm swept back to the side
THROW_FOLLOW_WAIST = (-10, 10, 0)      # the torso following through, forward
THROW_FOLLOW_NECK = (-5, -5, 0)
THROW_FOLLOW_RIGHT = Reach("root", (0.1, 0.45, -1.45), arm(35, -30, 0, 15))   # the arm swung down and across: the
                           # hand in front of the belly's middle, as far toward the left hip as the block arm goes
                           # past the torso (solved, then held as angles: the aim, not a contact)
THROW_FOLLOW_LEFT = arm(-15, 25, 0, 15)
THROW_INTO_RELEASE = ("Cubic", "In")   # the wind-up's easing into the release: slow off the cock, fast at the release
THROW_INTO_FOLLOW = ("Cubic", "Out")   # the release's easing into the follow-through (the spec's Quad Out:
                                       # Enum.PoseEasingStyle has no Quad, Cubic Out is its nearest)
# UmbrellaWalk (loop 2 s; keys the right arm and the UpperTorso over the default walk).
UMBRELLA_LOOP = 2.0
UMBRELLA_ARM = arm(50, -10, 0, 90)     # the upper arm forward and a little in, the forearm up: the fist in front of
                                       # the shoulder, at its height
UMBRELLA_WRIST = 45                    # the wrist turned so the fist's long axis (the pole) stands vertical
UMBRELLA_BOB = 3                       # the shoulder's bob, twice a loop
UMBRELLA_WAIST = (-3, 0, 0)            # a slight lean forward under the umbrella
# HandOverHeadWalk (loop 0.8 s; keys the left arm, the head and the UpperTorso over the default walk).
HEAD_COVER_LOOP = 0.8
HEAD_COVER_HAND = (0.0, 2 * HEAD_HALF[1] + ON_TOP, 0.0)   # neck frame: the aim, the palm over the crown's middle;
                           # the block arm reaches the crown's left side (solved, then held as angles)
HEAD_COVER_HINT = arm(150, -10, 0, 100)                  # the arm raised up and a little forward, the elbow bent
HEAD_COVER_POLE = (0.4, 0.6, -0.4)     # its elbow drawn up, out and forward of the shoulder
HEAD_COVER_WRIST = 60                  # the hand tipped in over the crown, palm down
HEAD_COVER_BOB = 4                     # the arm's bob in step with the walk, twice a loop
HEAD_COVER_NECK = (-10, 0, 0)          # the head ducked
HEAD_COVER_WAIST = (-8, 0, 0)          # the body leaning forward into the rain
# GuitarStrum (loop 2 s; whole body, standing; four strums, 0.5 s each).
STRUM_LOOP = 2.0
STRUM = 0.5                # one strum: down on its first half, up on its second
STRUM_KEY = STRUM / 2      # keys every half strum
STRUM_NECK_HAND = arm(40, 30, 0, 60)   # the left hand out at the guitar's neck
CHORD_WRIST = (-10, 5)     # the left wrist's two chords, changing every 1.0 s
STRUM_ARM = arm(25, 15, -60, 80)       # the right forearm across the body over the sound hole
STRUM_DEPTH = 20           # the right forearm and hand rock down this far on each strum
STRUM_NOD = -5             # the head's nod, once per strum pair
STRUM_SWAY = 2             # the hips' roll as the weight shifts foot to foot, once over the loop
# GriddleFlip (once, 1.6 s; standing at the griddle, upper body only).
FLIP_LENGTH = 1.6
FLIP_WINDUP_T = 0.4
FLIP_FLICK_T = 0.7
FLIP_HOLD_T = 1.1
FLIP_WATCH_T = (FLIP_FLICK_T + FLIP_HOLD_T) / 2   # the head up, watching the flip at the top of the hold
SPATULA_HOVER = 0.3        # the spatula's hand this far over the griddle: room for the wind-up's dip
GRIDDLE_SPATULA = (0.8, WORK_Y + SPATULA_HOVER, COUNTER_EDGE_Z - 0.85)   # the spatula's hand over Cook's spot
GRIDDLE_HINT = arm(40, 5, 0, 70)
GRIDDLE_WRIST = -10
GRIDDLE_WAIST = (-3, 0, 0)             # looking down at the griddle (Cook's)
GRIDDLE_NECK = (-25, 0, 0)
FLIP_WINDUP = (-15, -15)   # the wind-up: the elbow and the wrist lowered (degrees)
FLIP_FLICK = (30, 40)      # the flick: the elbow and the wrist raised from the rest
FLIP_WATCH = 10            # the head up from the griddle, watching


def solved(f, side, reach):
    """The arm() spec a Reach solves to on keyframe f's trunk (upper()'s solve), so a move can add angle deltas to it."""
    trunk = fk(f["pose"])
    Rf, pf = trunk[reach.frame]
    target = add(pf, app(Rf, reach.point))
    return solve_arm(side, target, f["pose"], reach.hint, reach.wrist, f["obstacles"], reach.pole)


def nudge(spec, flex=0.0, elbow=0.0, wrist=0.0):
    """An arm() spec with its shoulder flexion, elbow and wrist turned further by these degrees."""
    f, o, e, el, w = spec
    return arm(f + flex, o, e, el + elbow, w + wrist)


def seat_key(t, breath, waist, neck, **k):
    """A seated pose's keyframe at the breath's phase (-1..1): the chest and the head's counter."""
    return upper(t, SEATED_LEGS, (), waist=add(waist, (SEAT_BREATH * breath, 0.0, 0.0)),
                 neck=add(neck, (SEAT_BREATH * SEAT_BREATH_HEAD * breath, 0.0, 0.0)), **k)


def seat_loop(waist, neck, finish=None, **k):
    """A held seated pose breathing once over SEAT_LOOP: in, out, back. finish edits each key (SeatCrossLegs' legs)."""
    quarter = SEAT_LOOP / 4
    keys = [seat_key(i * quarter, b, waist, neck, **k) for i, b in enumerate((0, 1, 0, -1, 0))]
    return SEAT_LOOP, True, [finish(f) if finish is not None else f for f in keys]


def seat_lean_back():
    """Seated loop: a slouch, the waist pitched back, the head forward to keep the gaze level, both hands relaxed on
    the thighs."""
    return seat_loop(LEAN_BACK_WAIST, LEAN_BACK_NECK, left=LAP_ARM, right=LAP_ARM)


CROSS_HIP = mul(mul(ry(CROSS_HIP_IN), rx(CROSS_HIP_FLEX)), ry(CROSS_HIP_TURN))
CROSS_KNEE_AT = add((HIP_X, 0.0, 0.0), app(CROSS_HIP, (0.0, -THIGH, 0.0)))   # root frame: the crossed right knee


def crossed(f):
    """A seated key with the right leg crossed over the left knee (the left keeps the sit's turns)."""
    f["pose"]["RightUpperLeg"] = (CROSS_HIP, ZERO)
    f["pose"]["RightLowerLeg"] = (rx(-CROSS_KNEE), ZERO)
    f["pose"]["RightFoot"] = (rx(CROSS_FOOT), ZERO)
    return f


def seat_cross_legs():
    """Seated loop: the right leg crossed over the left knee, the torso upright, both hands resting on the right
    knee side by side."""
    on_knee = add(CROSS_KNEE_AT, (0.0, LIMB_HALF + ON_TOP, CROSS_HANDS_AHEAD))
    right = Reach("root", add(on_knee, (HANDS_SIDE_BY_SIDE / 2, 0.0, 0.0)), CROSS_HANDS_HINT)
    left = Reach("root", add(on_knee, (-HANDS_SIDE_BY_SIDE / 2, 0.0, 0.0)), CROSS_HANDS_HINT)
    return seat_loop(ZERO, ZERO, finish=crossed, lift="touch", left=left, right=right)


def seat_chin_rest():
    """Seated loop: leaning forward, the right fist under the chin, the head tipped onto it; the left forearm lying
    forward as on a table's edge."""
    return seat_loop(CHIN_WAIST, CHIN_NECK, lift="touch", left=CHIN_TABLE_ARM,
                     right=Reach("neck", CHIN_FIST, CHIN_HINT))


def seat_arm_over_back():
    """Seated loop: the left arm hooked over the chair back, the forearm hanging behind it, the torso turned toward
    it and leaning back; the right hand on the lap."""
    return seat_loop(OVER_BACK_WAIST, ZERO, left=OVER_BACK_ARM, right=LAP_ARM)


def overarm_throw():
    """Once-off, upper body: an overarm throw. From the standing rest, the arm cocks back by the ear with the torso
    twisted right, whips forward and up to the release (the "Release" marker) as the torso turns left, follows
    through down across the body, and settles back to rest."""
    return THROW_LENGTH, False, [
        stand(0.0),
        tag(stand(THROW_WINDUP_T, waist=THROW_WINDUP_WAIST, neck=THROW_WINDUP_NECK, left=THROW_WINDUP_LEFT,
                  right=THROW_WINDUP_RIGHT, lift="raised"), out_max=ELBOW_OUT_FREE, ease=THROW_INTO_RELEASE),
        tag(stand(THROW_RELEASE_T, waist=THROW_RELEASE_WAIST, neck=THROW_RELEASE_NECK, left=THROW_RELEASE_LEFT,
                  right=THROW_RELEASE_RIGHT, lift="raised"), out_max=ELBOW_OUT_FREE, ease=THROW_INTO_FOLLOW,
            markers=(THROW_MARKER,)),
        tag(stand(THROW_FOLLOW_T, waist=THROW_FOLLOW_WAIST, neck=THROW_FOLLOW_NECK, left=THROW_FOLLOW_LEFT,
                  right=solved(stand(THROW_FOLLOW_T, waist=THROW_FOLLOW_WAIST), 1, THROW_FOLLOW_RIGHT), lift="touch"),
            out_max=ELBOW_OUT_FREE),
        stand(THROW_LENGTH),
    ]


def umbrella_walk():
    """Walking loop, keys the right arm and the UpperTorso: an umbrella's pole held upright in the fist in front of the
    chest at shoulder height, a slight lean, the shoulder bobbing twice a loop with the steps."""
    def held(t, bob):
        return stand(t, waist=UMBRELLA_WAIST, right=nudge(UMBRELLA_ARM, flex=bob, wrist=UMBRELLA_WRIST - bob))
    quarter = UMBRELLA_LOOP / 4
    return UMBRELLA_LOOP, True, [held(i * quarter, b) for i, b in enumerate((0, UMBRELLA_BOB, 0, UMBRELLA_BOB, 0))]


def hand_over_head_walk():
    """Walking loop, keys the left arm, the head and the UpperTorso: ducking through the rain, the left palm flat over
    the crown, the arm bobbing in step (two steps a loop); the right arm swings with the walk."""
    base = stand(0.0, waist=HEAD_COVER_WAIST, neck=HEAD_COVER_NECK)
    cover = solved(base, -1, Reach("neck", HEAD_COVER_HAND, HEAD_COVER_HINT, wrist=HEAD_COVER_WRIST,
                                   pole=HEAD_COVER_POLE))

    def held(t, bob):
        return tag(stand(t, waist=HEAD_COVER_WAIST, neck=HEAD_COVER_NECK, left=nudge(cover, flex=bob), lift="raised"),
                   out_max=ELBOW_OUT_FREE)
    quarter = HEAD_COVER_LOOP / 4
    return HEAD_COVER_LOOP, True, [held(i * quarter, b)
                                   for i, b in enumerate((0, HEAD_COVER_BOB, 0, HEAD_COVER_BOB, 0))]


def guitar_strum():
    """Standing loop, whole body: strumming a guitar. Four strums, the right forearm and hand rocking down and up over
    the sound hole; the left hand on the neck, its wrist changing chord every 1.0 s; a nod every strum pair and the
    weight shifting slowly from foot to foot."""
    keys = []
    steps = round(STRUM_LOOP / STRUM_KEY)
    for i in range(steps + 1):
        t = i * STRUM_KEY
        down = i % 2
        pair = (t % (2 * STRUM)) / (2 * STRUM)                 # 0..1 through the strum pair
        chord = CHORD_WRIST[int(t // (2 * STRUM)) % len(CHORD_WRIST)]
        keys.append(frame(t, root_rot=(0.0, 0.0, STRUM_SWAY * math.sin(2 * math.pi * t / STRUM_LOOP)),
                          neck=(STRUM_NOD * math.sin(math.pi * pair), 0.0, 0.0),
                          left=nudge(STRUM_NECK_HAND, wrist=chord),
                          right=nudge(STRUM_ARM, elbow=-STRUM_DEPTH * down, wrist=-STRUM_DEPTH * down)))
    return STRUM_LOOP, True, keys


def griddle_rest(t, **k):
    """GriddleFlip's rest at the griddle: looking down at it, the spatula's hand on it and the left hand on its edge."""
    k.setdefault("left", COUNTER_REST)
    return work(t, waist=GRIDDLE_WAIST, **k)


def griddle_hand():
    """The spatula's arm at GriddleFlip's rest: the hand on the griddle (Cook's spot), solved on the rest's trunk."""
    return solved(griddle_rest(0.0, neck=GRIDDLE_NECK), 1, Reach("root", GRIDDLE_SPATULA, GRIDDLE_HINT,
                                                                  wrist=GRIDDLE_WRIST))


def griddle_flip():
    """Once-off at the griddle, upper body: the spatula's hand dips, flicks up to flip, holds as the head comes up to
    watch the piece and back down, then returns to the rest; the left hand stays on the griddle's edge."""
    rest = griddle_hand()
    windup = nudge(rest, elbow=FLIP_WINDUP[0], wrist=FLIP_WINDUP[1])
    flick = nudge(rest, elbow=FLIP_FLICK[0], wrist=FLIP_FLICK[1])
    watch = add(GRIDDLE_NECK, (FLIP_WATCH, 0.0, 0.0))
    return FLIP_LENGTH, False, [
        griddle_rest(0.0, neck=GRIDDLE_NECK, right=rest),
        griddle_rest(FLIP_WINDUP_T, neck=GRIDDLE_NECK, right=windup),
        griddle_rest(FLIP_FLICK_T, neck=GRIDDLE_NECK, right=flick, lift="raised"),
        griddle_rest(FLIP_WATCH_T, neck=watch, right=flick, lift="raised"),
        griddle_rest(FLIP_HOLD_T, neck=GRIDDLE_NECK, right=flick, lift="raised"),
        griddle_rest(FLIP_LENGTH, neck=GRIDDLE_NECK, right=rest),
    ]


LEGS = tuple(n + p for n, _ in SIDES for p in ("UpperLeg", "LowerLeg", "Foot"))

# Name -> (builder, body, keyed poses). body: "seated" or "standing" (upper(), check_npc; a once-off starts and ends
# at its rest), "griddle" (upper() at the work top, check_npc; its rest is griddle_rest) or "whole" (frame(), the club
# check; every pose keyed). Names are final: the owners' scripts key the uploaded ids by them.
FEATURES34_ANIMATIONS = {
    "SeatLeanBack": (seat_lean_back, "seated", UPPER_BODY),
    "SeatCrossLegs": (seat_cross_legs, "seated", UPPER_BODY + LEGS),
    "SeatChinRest": (seat_chin_rest, "seated", UPPER_BODY),
    "SeatArmOverBack": (seat_arm_over_back, "seated", UPPER_BODY),
    "OverarmThrow": (overarm_throw, "standing", UPPER_BODY),
    "UmbrellaWalk": (umbrella_walk, "standing", ("UpperTorso",) + RIGHT_ARM),
    "HandOverHeadWalk": (hand_over_head_walk, "standing", TORSO_HEAD + LEFT_ARM),
    "GuitarStrum": (guitar_strum, "whole", WHOLE_BODY),
    "GriddleFlip": (griddle_flip, "griddle", UPPER_BODY),
}


def build_features34():
    """Builds, checks and writes FEATURES34_ANIMATIONS into FEATURES34_DIR. Returns whether a check failed."""
    os.makedirs(FEATURES34_DIR, exist_ok=True)
    failed = False
    for name, (build, body, keys) in FEATURES34_ANIMATIONS.items():
        period, loop, frames = build()
        if body == "whole":
            errs, info = check(name, period, loop, frames)
        else:
            errs, info = check_npc(name, body, keys, period, loop, frames)
        marks = [f"{m} {f['t']:g}s" for f in frames for m in f.get("markers", ())]
        if marks:
            info += ", marker " + ", ".join(marks)
        status = "ok" if not errs else "FAIL"
        print(f"{name:16s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames, None if body == "whole" else set(keys)))
    return failed


# ---------------------------------------------------------------- rbxmx writer
def num(v):
    s = f"{v:.6f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


class Refs:
    def __init__(self, name):
        self.name, self.n = name, 0

    def next(self):
        self.n += 1
        return "RBX" + hashlib.md5(f"{self.name}/{self.n}".encode()).hexdigest().upper()


def subtree_keyed(name, children, keyed):
    return name in keyed or any(subtree_keyed(c, children, keyed) for c in children.get(name, ()))


def pose_xml(lines, refs, name, pose, children, depth, ease, keyed=None, limb_ease=("Cubic", "InOut")):
    """keyed=None writes every pose at Weight 1. Otherwise only the named poses are keyed
    (Weight 1); their ancestors are written as Weight 0 containers, which Roblox ignores at
    playback, and every other pose is left out, so a lower-priority track drives it."""
    ind = "  " * depth
    R, p = pose[name]
    style, direction = ease if name == "LowerTorso" else limb_ease
    lines.append(f'{ind}<Item class="Pose" referent="{refs.next()}">')
    lines.append(f"{ind}  <Properties>")
    lines.append(f'{ind}    <string name="Name">{name}</string>')
    cf = "".join(f"<{tag}>{num(v)}</{tag}>" for tag, v in
                 zip(("X", "Y", "Z"), p)) + "".join(
        f"<R{i}{j}>{num(R[i][j])}</R{i}{j}>" for i in range(3) for j in range(3))
    lines.append(f'{ind}    <CoordinateFrame name="CFrame">{cf}</CoordinateFrame>')
    lines.append(f'{ind}    <token name="EasingDirection">{DIRECTION[direction]}</token>')
    lines.append(f'{ind}    <token name="EasingStyle">{EASE[style]}</token>')
    weight = 1 if keyed is None or name in keyed else 0
    lines.append(f'{ind}    <float name="Weight">{weight}</float>')
    lines.append(f"{ind}  </Properties>")
    for child in children.get(name, ()):
        if keyed is None or subtree_keyed(child, children, keyed):
            pose_xml(lines, refs, child, pose, children, depth + 1, ease, keyed, limb_ease)
    lines.append(f"{ind}</Item>")


def to_rbxmx(name, loop, frames, keyed=None):
    """One KeyframeSequence. A keyframe's limbs ease into the next key by its "ease": "Linear", a (style, direction)
    pair (EASE, DIRECTION), else Cubic InOut; its "markers" are written as KeyframeMarkers (named, no value)."""
    children = {}
    for n, parent in TREE:
        if parent:
            children.setdefault(parent, []).append(n)
    refs = Refs(name)
    lines = ['<roblox version="4">',
             f'  <Item class="KeyframeSequence" referent="{refs.next()}">',
             "    <Properties>",
             f'      <string name="Name">{name}</string>',
             f'      <bool name="Loop">{"true" if loop else "false"}</bool>',
             f'      <token name="Priority">{PRIORITY_ACTION}</token>',
             "    </Properties>"]
    for f in frames:
        lines.append(f'    <Item class="Keyframe" referent="{refs.next()}">')
        lines.append("      <Properties>")
        lines.append('        <string name="Name">Keyframe</string>')
        lines.append(f'        <float name="Time">{num(f["t"])}</float>')
        lines.append("      </Properties>")
        ease = ("Linear", "InOut") if f["root_ease"] == "Linear" else ("Cubic", "InOut")
        if isinstance(f.get("ease"), tuple):
            limb = f["ease"]
        else:
            limb = ("Linear", "InOut") if f.get("ease") == "Linear" else ("Cubic", "InOut")
        pose_xml(lines, refs, "HumanoidRootPart", f["pose"], children, 3, ease, keyed, limb)
        for marker in f.get("markers", ()):
            lines.append(f'      <Item class="KeyframeMarker" referent="{refs.next()}">')
            lines.append("        <Properties>")
            lines.append(f'          <string name="Name">{marker}</string>')
            lines.append('          <string name="Value"></string>')
            lines.append("        </Properties>")
            lines.append("      </Item>")
        lines.append("    </Item>")
    lines += ["  </Item>", "</roblox>", ""]
    return "\n".join(lines)


DANCE_BEATS = os.path.join(REPO, "studio", "club", "client", "DanceBeats.luau")


def dance_beats_luau(periods):
    """DanceBeats.luau: each club animation's (and each DJ gear loop's) authored loop length, beats, phase and
    whether it is airborne."""
    lines = ["--!strict",
             "-- DanceBeats: generated by studio/anim/build_anims.py from its BEATS table; never edit by hand,",
             "-- change BEATS there and re-run it. For each club animation (ANIMATIONS there; DJ_BEATS, the DJ gear loops): period, the",
             "-- seconds of one loop as authored; beats, the beats in it; phase, the seconds into the loop where",
             "-- beat 0 (the move's hit) falls; airborne, whether it leaves the floor (AIRBORNE there). A move's",
             "-- base tempo is 60 * beats / period BPM.",
             "export type Beat = { period: number, beats: number, phase: number, airborne: boolean }",
             "local beats: { [string]: Beat } = {"]
    for name in list(ANIMATIONS) + list(DJ_BEATS):
        e = BEATS[name] if name in ANIMATIONS else DJ_BEATS[name]
        airborne = "true" if name in AIRBORNE else "false"
        lines.append(f"\t{name} = {{ period = {num(periods[name])}, beats = {e['beats']}, phase = {num(e['phase'])},"
                     f" airborne = {airborne} }},")
    return "\n".join(lines + ["}", "return table.freeze(beats) :: { [string]: Beat }", ""])


def self_test():
    """Sign conventions the pose data relies on."""
    down = (0.0, -1.0, 0.0)
    assert norm(sub(app(rx(90), down), (0, 0, -1))) < 1e-9, "+X flex must swing a hanging limb forward"
    s, _, _ = arm_rotations(arm(0, 90), 1)
    assert norm(sub(app(s, down), (1, 0, 0))) < 1e-9, "out must raise the right arm to +X"
    s, _, _ = arm_rotations(arm(0, 90), -1)
    assert norm(sub(app(s, down), (-1, 0, 0))) < 1e-9, "out must raise the left arm to -X"
    assert norm(sub(app(ry(90), (0, 0, -1)), (-1, 0, 0))) < 1e-9, "+yaw must turn to the left"
    f = frame(0.0, root=(0.1, -0.2, 0.05), root_rot=(5, 10, 3), waist=(-4, 7, 2), rfoot=(0.1, 0.3, -0.4),
              rpitch=20, left=arm(40, 20, 10, 60), right=arm(90, -10, 5, 30))
    twice = mirror_frame(mirror_frame(f))
    assert all(rot_angle(mul(tr(f["pose"][k][0]), twice["pose"][k][0])) < 1e-4 and
               norm(sub(f["pose"][k][1], twice["pose"][k][1])) < 1e-12 for k in f["pose"]), \
        "mirroring twice must give the keyframe back"
    once = mirror_frame(f)
    built = frame(0.0, root=(-0.1, -0.2, 0.05), root_rot=(5, -10, -3), waist=(-4, -7, -2), lfoot=(-0.1, 0.3, -0.4),
                  lpitch=20, right=arm(40, 20, 10, 60), left=arm(90, -10, 5, 30))
    assert all(rot_angle(mul(tr(once["pose"][k][0]), built["pose"][k][0])) < 1e-4 for k in f["pose"]), \
        "a mirrored keyframe must equal the one built with left and right swapped"


def file_name(name):
    """The name an animation's file and KeyframeSequence carry: its FILE_NAMES entry, else its own."""
    return FILE_NAMES.get(name, name)


def out_path(name):
    """The .rbxmx file an animation is written to: in HARDSTYLE_DIR if it is listed in HARDSTYLE, in
    DJ_DIR if it is one of DJ_ANIMATIONS, in FOOD_DIR if it is one of FOOD_ANIMATIONS, in CELEB_DIR if it is one
    of CELEB_ANIMATIONS, in SHOP_DIR if it is listed in SHOP, in DINING_DIR if it is one of DINING_ANIMATIONS, in
    FEATURES34_DIR if it is one of FEATURES34_ANIMATIONS."""
    folder = (HARDSTYLE_DIR if name in HARDSTYLE else DJ_DIR if name in DJ_ANIMATIONS
              else FOOD_DIR if name in FOOD_ANIMATIONS else CELEB_DIR if name in CELEB_ANIMATIONS
              else SHOP_DIR if name in SHOP else DINING_DIR if name in DINING_ANIMATIONS
              else FEATURES34_DIR if name in FEATURES34_ANIMATIONS else OUT_DIR)
    return os.path.join(folder, file_name(name) + ".rbxmx")


def build_dj(periods):
    """Builds, checks and writes DJ_ANIMATIONS and DjGearTimes.luau; their loops' periods go in periods for
    DanceBeats. Cross-checks Kit: the one-shots are Kit.ClubLife.GearOnce, the loops have HardCycle entries
    of their beats and are in BounceSkip. Returns whether a check failed."""
    os.makedirs(DJ_DIR, exist_ok=True)
    failed, meta = False, {}
    kit = GEAR["gear"]
    once = {n for n in DJ_ANIMATIONS if n not in DJ_BEATS}
    if once != set(kit["Once"]):
        print(f"Kit.ClubLife.GearOnce differs from the DJ one-shots: {sorted(once ^ set(kit['Once']))}  FAIL")
        failed = True
    for name, entry in DJ_BEATS.items():
        if kit["HardCycle"].get(name) != entry["beats"] or name not in kit["BounceSkip"]:
            print(f"{name}: Kit.ClubLife.HardCycle is not its {entry['beats']} beats, or it is not in BounceSkip  FAIL")
            failed = True
    worst = {}
    for name, (build, spot) in DJ_ANIMATIONS.items():
        period, loop, frames, hit = build()
        meta[name] = (period, loop, hit)
        errs, info = check(name, period, loop, frames)
        gerrs, ginfo, touch_err, stretch = check_gear(name, spot, frames, hit, loop)
        errs += gerrs
        info += ", " + ginfo
        worst[name] = (touch_err, stretch)
        if loop:
            periods[name] = period
            beat_errs, base = check_beats(name, period, loop, frames, DJ_BEATS)
            errs += beat_errs
            if base is not None:
                info += f", {DJ_BEATS[name]['beats']} beats at {base:g} BPM"
        else:
            info += f", hit {hit:g}" if hit is not None else ", no hit"
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {spot}, {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames))
    print(f"DJ set: worst fingertip miss {max(t for t, _ in worst.values()):.3f} studs (TouchTol {TOUCH_TOL}),"
          f" worst stretch {max(s for _, s in worst.values()):.2f} of the arm")
    with open(DJ_GEAR_TIMES, "w", encoding="utf-8") as fh:
        fh.write(dj_gear_times_luau(meta))
    return failed


def main():
    self_test()
    os.makedirs(HARDSTYLE_DIR, exist_ok=True)
    os.makedirs(FOOD_DIR, exist_ok=True)
    os.makedirs(SHOP_DIR, exist_ok=True)
    failed = False
    periods = {}
    for extra in sorted(set(HARDSTYLE) - set(ANIMATIONS) - set(RESTAURANT_ANIMATIONS)):
        print(f"HARDSTYLE has {extra}, which is in neither ANIMATIONS nor RESTAURANT_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(FILE_NAMES) - set(ANIMATIONS) - set(RESTAURANT_ANIMATIONS)):
        print(f"FILE_NAMES has {extra}, which is in neither ANIMATIONS nor RESTAURANT_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(BEATS) - set(ANIMATIONS)):
        print(f"BEATS has {extra}, which is not in ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(SHOP) - set(ANIMATIONS) - set(SHOP_EMOTES)):
        print(f"SHOP has {extra}, which is in neither ANIMATIONS nor SHOP_EMOTES  FAIL")
        failed = True
    for extra in sorted(set(SHOP_EMOTES) - set(SHOP)):
        print(f"SHOP_EMOTES has {extra}, which is not in SHOP  FAIL")
        failed = True
    for name, build in ANIMATIONS.items():
        period, loop, frames = build()
        periods[name] = period
        errs, info = check(name, period, loop, frames)
        beat_errs, base = check_beats(name, period, loop, frames)
        errs += beat_errs
        if base is not None:
            info += f", {BEATS[name]['beats']} beats at {base:g} BPM"
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames))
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
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames))
    failed |= build_dj(periods)
    if all(name in BEATS for name in ANIMATIONS):
        with open(DANCE_BEATS, "w", encoding="utf-8") as fh:
            fh.write(dance_beats_luau(periods))
    for name, (build, body, keys) in RESTAURANT_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check_npc(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(out_path(name), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(file_name(name), loop, frames, set(keys)))
    failed |= build_celeb()
    failed |= build_dining()
    failed |= build_features34()
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
