#!/usr/bin/env python3
"""Dalbit animations: the one source of truth for the 23 club animations (phase 6e and
brief 18 item 16) and the 11 restaurant NPC animations (phase 6a, "the 6a set" below).

Run:  python3 studio/anim/build_anims.py
It checks every animation (see `check`) and writes studio/anim/out/<Name>.rbxmx (the brief 18
item 16 dances, HARDSTYLE, in out/Hardstyle: Rojo maps that folder to ServerStorage.DalbitAnims.Hardstyle;
a FILE_NAMES animation under its uploaded name), each file one KeyframeSequence for an R15 rig, and studio/club/client/DanceBeats.luau,
each club animation's loop length, beats and beat phase (see BEATS). Generated files are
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
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "out")
HARDSTYLE_DIR = os.path.join(OUT_DIR, "Hardstyle")   # the brief 18 item 16 dances (HARDSTYLE)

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
          lturn=0.0, rturn=0.0, ease="Cubic"):
    """One keyframe. root is the body offset in studs (default: knees just soft). lpitch and
    rpitch tip each foot about its ankle from flat (degrees): + lifts the toe (a heel strike),
    - points it down (a toe tap); lturn and rturn turn each foot and its knee (leg_ik's
    turn). An arm is an arm() spec or a Reach (its hand placed by IK, kept clear of the
    body). ease is the limbs' easing into the next keyframe ("Cubic" eases in and out of
    every key; "Linear" keeps a flowing path moving through them); root_ease the Root's."""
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
    for name, side in SIDES:
        spec = right if side > 0 else left
        if isinstance(spec, Reach):
            Rf, pf = trunk[spec.frame]
            spec = solve_arm(side, add(pf, app(Rf, spec.point)), pose, spec.hint, spec.wrist, (), spec.pole)
            s, e, w = arm_rotations(spec, side)
            pose[name + "UpperArm"], pose[name + "LowerArm"], pose[name + "Hand"] = (s, ZERO), (e, ZERO), (w, ZERO)
    targets = {"Left": app(ry(feet_yaw), add((-HIP_X, -LEG, 0.0), lfoot)),
               "Right": app(ry(feet_yaw), add((HIP_X, -LEG, 0.0), rfoot))}
    return {"t": t, "pose": pose, "root_ease": root_ease, "ease": ease, "feet": targets}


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
}
# The brief 18 item 16 dances (the hard, club and arm moves), written to HARDSTYLE_DIR.
HARDSTYLE = ["Hakken", "Jumpstyle", "JumpstyleMirror", "RunningMan", "TStep", "Stomp", "Jacking",
             "CuttingShapes", "BerlinSway", "Liquid"]
# Name -> the file and KeyframeSequence name it is written under, where they differ: the uploaded file and its
# KeyframeSequence keep the name they were uploaded under (a file under studio/anim/out is never renamed or removed:
# Rojo watches the folder).
FILE_NAMES = {"Liquid": "Glowsticks"}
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
}
# Hina's DjHandsUp and DjPoint pulse 0.6 s apart, a little slower than NOMINAL_BPM's beat: their
# phase puts the first pulse's run-up on a beat, and the beat-check of their dips is waived.
LOOSE_HITS = {"DjHandsUp", "DjPoint"}
TEMPO_FOLD = 2     # a base tempo may sit at NOMINAL_BPM, half it or double it (a move counted
                   # in half or double time)

# ---------------------------------------------------------------- forward kinematics
def fk(pose):
    """World (rig-rest frame) rotation and pivot position of every joint."""
    world = {"root": (pose["LowerTorso"][0], pose["LowerTorso"][1])}
    R0, p0 = world["root"]
    Rw = mul(R0, pose["UpperTorso"][0])
    pw = add(p0, app(R0, WAIST))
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


def check_beats(name, period, loop, frames):
    """BEATS: a whole number of beats per loop, its base tempo NOMINAL_BPM or a TEMPO_FOLD
    fold of it, each beat on a 60 fps frame, the phase on a frame in [0, period), and every
    dip of the body (a keyframe lower than both its neighbours) on a beat."""
    entry = BEATS.get(name)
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
    mirrored for the left)."""

    def __init__(self, frame, point, hint, wrist=0.0, pole=None):
        self.frame, self.point, self.hint, self.wrist = frame, point, hint, wrist
        self.pole = pole if pole is not None else ELBOW_POLE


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


def solve_arm(side, target, pose, hint, wrist, obstacles, pole):
    """Shoulder and elbow angles (arm() order) that put this hand's centre on target, with
    the forearm and hand held REST_MARGIN beyond ARM_RADIUS of the body and the furniture,
    the elbow as near its pole as the reach allows, and the angles near the hint (damped
    least squares)."""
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
        r = list(sub(ph, target)) + [REACH_REG * (a - b) for a, b in zip(q, hint)]
        r += [ELBOW_PULL * x for x in sub(pe, elbow_goal)]
        r.append(TOP_PULL * max(0.0, dot(sub(arm_top(world, p, name, side), top_rest), app(Rw, (0.0, 1.0, 0.0)))))
        for pt in arm_points(pe, pwr, ph):
            for fr, c, h in boxes:
                r.append(CLEAR_WEIGHT * max(0.0, ARM_RADIUS + REST_MARGIN - box_distance(pt, world[fr], c, h)))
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


def upper(t, legs, furniture, waist=ZERO, neck=ZERO, left=RELAX, right=RELAX, lift=None):
    """One keyframe of the 6a set. The Root stays at rest (the default track owns it); legs
    are the modelled base pose (hip and knee turns, and the boxes the arms keep off: the
    lap); each arm is an arm() spec or a Reach, whose arm keeps clear of the body, the legs'
    boxes and the furniture boxes. lift marks a key whose arm must rise: "touch" (a hand at
    the lips or on the chest) or "raised" (a toast, a shake); it sets the elbow-height
    check's limit (ELBOW_DROP)."""
    obstacles = legs[2] + furniture
    pose = {"HumanoidRootPart": (I3, ZERO), "LowerTorso": (I3, ZERO),
            "UpperTorso": (angles(*waist), ZERO), "Head": (angles(*neck), ZERO)}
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
REST = {"seated": lambda: sit(0.0), "standing": lambda: stand(0.0)}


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
                if out > ELBOW_OUT_MAX + 1e-6:
                    errs.append(f"{span}: {side} elbow {out:.2f} out from the shoulder (> {ELBOW_OUT_MAX})")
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
        limb = ("Linear", "InOut") if f.get("ease") == "Linear" else ("Cubic", "InOut")
        pose_xml(lines, refs, "HumanoidRootPart", f["pose"], children, 3, ease, keyed, limb)
        lines.append("    </Item>")
    lines += ["  </Item>", "</roblox>", ""]
    return "\n".join(lines)


DANCE_BEATS = os.path.join(REPO, "studio", "club", "client", "DanceBeats.luau")


def dance_beats_luau(periods):
    """DanceBeats.luau: each club animation's authored loop length, beats, phase and whether it is airborne."""
    lines = ["-- DanceBeats: generated by studio/anim/build_anims.py from its BEATS table; never edit by hand,",
             "-- change BEATS there and re-run it. For each club animation (ANIMATIONS there): period, the",
             "-- seconds of one loop as authored; beats, the beats in it; phase, the seconds into the loop where",
             "-- beat 0 (the move's hit) falls; airborne, whether it leaves the floor (AIRBORNE there). A move's",
             "-- base tempo is 60 * beats / period BPM.",
             "return {"]
    for name in ANIMATIONS:
        e = BEATS[name]
        airborne = "true" if name in AIRBORNE else "false"
        lines.append(f"\t{name} = {{ period = {num(periods[name])}, beats = {e['beats']}, phase = {num(e['phase'])},"
                     f" airborne = {airborne} }},")
    return "\n".join(lines + ["}", ""])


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
    """The .rbxmx file an animation is written to: in HARDSTYLE_DIR if it is listed in HARDSTYLE."""
    return os.path.join(HARDSTYLE_DIR if name in HARDSTYLE else OUT_DIR, file_name(name) + ".rbxmx")


def main():
    self_test()
    os.makedirs(HARDSTYLE_DIR, exist_ok=True)
    failed = False
    periods = {}
    for extra in sorted(set(HARDSTYLE) - set(ANIMATIONS) - set(NPC_ANIMATIONS)):
        print(f"HARDSTYLE has {extra}, which is in neither ANIMATIONS nor NPC_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(FILE_NAMES) - set(ANIMATIONS) - set(NPC_ANIMATIONS)):
        print(f"FILE_NAMES has {extra}, which is in neither ANIMATIONS nor NPC_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(BEATS) - set(ANIMATIONS)):
        print(f"BEATS has {extra}, which is not in ANIMATIONS  FAIL")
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
    if all(name in BEATS for name in ANIMATIONS):
        with open(DANCE_BEATS, "w", encoding="utf-8") as fh:
            fh.write(dance_beats_luau(periods))
    for name, (build, body, keys) in NPC_ANIMATIONS.items():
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
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
