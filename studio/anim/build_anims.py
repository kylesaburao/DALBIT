#!/usr/bin/env python3
"""Dalbit ECLIPSE animations: the one source of truth for the 13 club animations.

Run:  python3 studio/anim/build_anims.py
It checks every animation (see `check`) and writes studio/anim/out/<Name>.rbxmx,
each file one KeyframeSequence for an R15 rig. Generated files are never hand-edited;
change the pose data here and re-run.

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
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "out")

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


def leg_ik(side, root_pos, root_rot, foot, feet_yaw):
    """Hip, knee and ankle rotations that put this ankle at its target with the foot flat.

    foot = (dx, dy, dz) offset of the ankle from its rest spot, in the ground frame turned
    by feet_yaw (degrees, about the vertical through the Root pivot)."""
    ground = ry(feet_yaw)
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
    face = mul(tr(root_rot), ground)
    rest_leg = app(face, add((0.0, -THIGH, 0.0), app(knee, (0.0, -SHIN, 0.0))))
    hip_rot = mul(align(rest_leg, v), face)
    ankle = mul(tr(mul(mul(root_rot, hip_rot), knee)), ground)
    return hip_rot, knee, ankle


def frame(t, *, root=(0.0, -0.1, 0.0), root_rot=(0.0, 0.0, 0.0), waist=(0.0, 0.0, 0.0),
          neck=(0.0, 0.0, 0.0), left=None, right=None, lfoot=(0.0, 0.0, 0.0),
          rfoot=(0.0, 0.0, 0.0), feet_yaw=0.0, root_ease="Cubic"):
    """One keyframe. root is the body offset in studs (default: knees just soft)."""
    relax = arm(5, 8, 0, 15)
    left = left if left is not None else relax
    right = right if right is not None else relax
    rr = angles(*root_rot)
    pose = {"HumanoidRootPart": (I3, (0.0, 0.0, 0.0)),
            "LowerTorso": (rr, tuple(root)),
            "UpperTorso": (angles(*waist), (0.0, 0.0, 0.0)),
            "Head": (angles(*neck), (0.0, 0.0, 0.0))}
    for name, side in SIDES:
        s, e, w = arm_rotations(right if side > 0 else left, side)
        pose[name + "UpperArm"] = (s, (0.0, 0.0, 0.0))
        pose[name + "LowerArm"] = (e, (0.0, 0.0, 0.0))
        pose[name + "Hand"] = (w, (0.0, 0.0, 0.0))
        h, k, a = leg_ik(side, root, rr, rfoot if side > 0 else lfoot, feet_yaw)
        pose[name + "UpperLeg"] = (h, (0.0, 0.0, 0.0))
        pose[name + "LowerLeg"] = (k, (0.0, 0.0, 0.0))
        pose[name + "Foot"] = (a, (0.0, 0.0, 0.0))
    targets = {"Left": app(ry(feet_yaw), add((-HIP_X, -LEG, 0.0), lfoot)),
               "Right": app(ry(feet_yaw), add((HIP_X, -LEG, 0.0), rfoot))}
    return {"t": t, "pose": pose, "root_ease": root_ease, "feet": targets}


# Shared arm poses
RELAX = arm(5, 8, 0, 15)                       # loose, hanging, slight bend
DECKS = arm(40, 4, 0, 45, wrist=-10)           # forearms level over the decks, hands flat
EARCUP = arm(0, 70, 45, 150)                   # upper arm out to the side, hand on the ear cup
UP_V = arm(165, 25, 0, 10)                     # straight up in a V


def mirror_feet(f):
    return (-f[0], f[1], f[2])


# ---------------------------------------------------------------- the 13 animations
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


# Name -> builder. Names are final: the club keys its Kit ids as Anim_<Name>.
ANIMATIONS = {
    "Bounce": bounce, "TwoStep": two_step, "ArmSway": arm_sway,
    "FistPump": fist_pump, "Shuffle": shuffle, "Jump": jump,
    "Spin": spin, "HandsUpWave": hands_up_wave,
    "DjDecks": dj_decks, "DjHeadphone": dj_headphone, "DjHandsUp": dj_hands_up,
    "DjPoint": dj_point, "DjWave": dj_wave,
}
# Moves allowed to lift both feet / rise above the spot.
AIRBORNE = {"Jump"}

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
            if pa[1] < -LEG - 1e-6:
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


def pose_xml(lines, refs, name, pose, children, depth, ease):
    ind = "  " * depth
    R, p = pose[name]
    style, direction = ease if name == "LowerTorso" else ("Cubic", "InOut")
    lines.append(f'{ind}<Item class="Pose" referent="{refs.next()}">')
    lines.append(f"{ind}  <Properties>")
    lines.append(f'{ind}    <string name="Name">{name}</string>')
    cf = "".join(f"<{tag}>{num(v)}</{tag}>" for tag, v in
                 zip(("X", "Y", "Z"), p)) + "".join(
        f"<R{i}{j}>{num(R[i][j])}</R{i}{j}>" for i in range(3) for j in range(3))
    lines.append(f'{ind}    <CoordinateFrame name="CFrame">{cf}</CoordinateFrame>')
    lines.append(f'{ind}    <token name="EasingDirection">{DIRECTION[direction]}</token>')
    lines.append(f'{ind}    <token name="EasingStyle">{EASE[style]}</token>')
    lines.append(f'{ind}    <float name="Weight">1</float>')
    lines.append(f"{ind}  </Properties>")
    for child in children.get(name, ()):
        pose_xml(lines, refs, child, pose, children, depth + 1, ease)
    lines.append(f"{ind}</Item>")


def to_rbxmx(name, loop, frames):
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
        pose_xml(lines, refs, "HumanoidRootPart", f["pose"], children, 3, ease)
        lines.append("    </Item>")
    lines += ["  </Item>", "</roblox>", ""]
    return "\n".join(lines)


def self_test():
    """Sign conventions the pose data relies on."""
    down = (0.0, -1.0, 0.0)
    assert norm(sub(app(rx(90), down), (0, 0, -1))) < 1e-9, "+X flex must swing a hanging limb forward"
    s, _, _ = arm_rotations(arm(0, 90), 1)
    assert norm(sub(app(s, down), (1, 0, 0))) < 1e-9, "out must raise the right arm to +X"
    s, _, _ = arm_rotations(arm(0, 90), -1)
    assert norm(sub(app(s, down), (-1, 0, 0))) < 1e-9, "out must raise the left arm to -X"
    assert norm(sub(app(ry(90), (0, 0, -1)), (-1, 0, 0))) < 1e-9, "+yaw must turn to the left"


def main():
    self_test()
    os.makedirs(OUT_DIR, exist_ok=True)
    failed = False
    for name, build in ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check(name, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:12s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        with open(os.path.join(OUT_DIR, name + ".rbxmx"), "w", encoding="utf-8") as fh:
            fh.write(to_rbxmx(name, loop, frames))
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
