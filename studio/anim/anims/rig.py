"""The R15 rig every animation is authored on: its segment lengths, body boxes and joint limits, the pose tree, the
3x3 rotation math, the pose builders (arm(), frame() with the legs' two-bone IK), the authoring tempo, mirroring, forward
kinematics, the arm IK (Reach, solve_arm) and the whole-body checks (check), plus self_test for the sign conventions.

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
import math
import operator

from .clearance import BoxTests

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


# Each helper adds its terms left to right from 0, as the builtin sum over a generator does, so every float is the
# same bit for bit as that sum's; matrices are 3x3, and a vector of another length takes the general path.
def mul(a, b):
    (a00, a01, a02), (a10, a11, a12), (a20, a21, a22) = a
    (b00, b01, b02), (b10, b11, b12), (b20, b21, b22) = b
    return ((0 + a00 * b00 + a01 * b10 + a02 * b20, 0 + a00 * b01 + a01 * b11 + a02 * b21,
             0 + a00 * b02 + a01 * b12 + a02 * b22),
            (0 + a10 * b00 + a11 * b10 + a12 * b20, 0 + a10 * b01 + a11 * b11 + a12 * b21,
             0 + a10 * b02 + a11 * b12 + a12 * b22),
            (0 + a20 * b00 + a21 * b10 + a22 * b20, 0 + a20 * b01 + a21 * b11 + a22 * b21,
             0 + a20 * b02 + a21 * b12 + a22 * b22))


def tr(m):
    return ((m[0][0], m[1][0], m[2][0]), (m[0][1], m[1][1], m[2][1]), (m[0][2], m[1][2], m[2][2]))


def app(m, v):
    v0, v1, v2 = v[0], v[1], v[2]
    m0, m1, m2 = m[0], m[1], m[2]
    return (0 + m0[0] * v0 + m0[1] * v1 + m0[2] * v2,
            0 + m1[0] * v0 + m1[1] * v1 + m1[2] * v2,
            0 + m2[0] * v0 + m2[1] * v1 + m2[2] * v2)


def add(a, b):
    if len(a) == 3 and len(b) == 3:
        return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    if len(a) == 3 and len(b) == 3:
        return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
    return tuple(x - y for x, y in zip(a, b))


def scale(a, s):
    if len(a) == 3:
        return (a[0] * s, a[1] * s, a[2] * s)
    return tuple(x * s for x in a)


def dot(a, b):
    if len(a) == 3 and len(b) == 3:
        return 0 + a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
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


# ---------------------------------------------------------------- authoring tempo and mirroring
# The club moves are authored at NOMINAL_BPM, each hit (the dip, the landing, the stomp) on a beat from t = 0; the
# club plays them at the track's tempo (DanceBeats).
NOMINAL_BPM = 120     # every club animation is authored at this tempo (Bounce: two dips in 1.0 s);
                      # the club's tempo fold carries them to a track's 125 to 150 BPM
BEAT = 60 / NOMINAL_BPM
EIGHTH = BEAT / 2
MIRROR_X = ((-1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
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
    return box_distance_in(point, tr(R), p, centre, half)


def box_distance_in(point, Rt, p, centre, half):
    """box_distance with the frame's rotation already transposed (Rt = tr(R)), for a box tested against many points:
    the signed distance from point to the box (negative inside, by the depth to its nearest face)."""
    d0, d1, d2 = point[0] - p[0], point[1] - p[1], point[2] - p[2]
    r0, r1, r2 = Rt
    l0 = (0 + r0[0] * d0 + r0[1] * d1 + r0[2] * d2) - centre[0]
    l1 = (0 + r1[0] * d0 + r1[1] * d1 + r1[2] * d2) - centre[1]
    l2 = (0 + r2[0] * d0 + r2[1] * d1 + r2[2] * d2) - centre[2]
    a0, a1, a2 = abs(l0), abs(l1), abs(l2)
    h0, h1, h2 = half[0], half[1], half[2]
    o0, o1, o2 = a0 - h0, a1 - h1, a2 - h2
    # max(0.0, o): o where it is above 0, else 0.0 (as max keeps its first argument on a tie)
    o0 = o0 if o0 > 0.0 else 0.0
    o1 = o1 if o1 > 0.0 else 0.0
    o2 = o2 if o2 > 0.0 else 0.0
    if o0 or o1 or o2:
        return math.sqrt(0 + o0 * o0 + o1 * o1 + o2 * o2)
    return -min(h0 - a0, h1 - a1, h2 - a2)


def interpolate(a, b, u):
    return {k: (slerp(a[k][0], b[k][0], u), add(a[k][1], scale(sub(b[k][1], a[k][1]), u))) for k in a}


def sole(world, side):
    """The ankle and the foot's toe and heel ends (FOOT_HALF either side, along the foot)."""
    _, pa, Rf = world[side + "Leg"]
    return [pa] + [add(pa, app(Rf, (0.0, 0.0, d))) for d in (-FOOT_HALF, FOOT_HALF)]


def on_frame(t):
    return abs(t * FPS - round(t * FPS)) < 1e-6


def check(name, period, loop, frames, airborne=False):
    """The whole-body checks: keyframe times on frames from 0 to period, a loop's ends equal, the body not above the
    spot unless airborne (a move allowed to lift both feet), the feet on their targets and above the floor, the
    joints in range, the arms clear of the body and the knees of the midline on the way between keys."""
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
    if not airborne:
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


REST_MARGIN = 0.05         # a resting hand's centreline sits this much beyond ARM_RADIUS of a surface,
                           # so the cubic path between keys keeps clear of it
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
GEAR_CLEAR = 0.1           # arm IK: rig studs the forearm and hand keep out of the desk and gear boxes
                           # (the DJ set's; the checks allow 0: a hand that touches a control stands just above it)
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


ARM_POINT_STEPS = tuple(k / 4 for k in range(5))   # the forearm points' fractions from elbow to wrist


def arm_points(pe, pwr, ph):
    """The forearm's centreline from elbow to wrist (at ARM_POINT_STEPS), and the hand centre: the points the
    clearance checks hold off the body and the furniture."""
    return [add(pe, scale(sub(pwr, pe), u)) for u in ARM_POINT_STEPS] + [ph]


def fingertip(pwr, ph):
    """The block hand's end: the wrist plus twice HAND (the hand centre is HAND from the wrist)."""
    return add(ph, sub(ph, pwr))


# solve_arm's results by their inputs' repr (which tells -0.0 from 0.0 and 1 from 1.0): a solve depends only on the
# arguments in its key, so a repeated one (a mirrored or rebuilt clip, a shared rest pose) reuses the first's result.
SOLVED_ARMS = {}


def solve_arm(side, target, pose, hint, wrist, obstacles, pole, tip=False, weight=1.0, gear=(), pull=None):
    """Shoulder and elbow angles (arm() order) that put this hand's centre (with tip, its
    fingertip) on target, with the forearm and hand held REST_MARGIN beyond ARM_RADIUS of the
    body and the furniture and GEAR_CLEAR out of the gear boxes, the elbow as near its pole as
    the reach allows, and the angles near the hint (damped least squares). The solve reads only
    the pose's trunk (LowerTorso, UpperTorso, Head): the arm's own entries are its unknowns."""
    key = repr((side, target, pose["LowerTorso"], pose["UpperTorso"], pose["Head"], hint, wrist, obstacles, pole,
                tip, weight, gear, pull))
    solved = SOLVED_ARMS.get(key)
    if solved is None:
        solved = SOLVED_ARMS[key] = solve_arm_once(side, target, pose, hint, wrist, obstacles, pole, tip, weight,
                                                   gear, pull)
    return solved


def arm_residual(side, target, pose, hint, wrist, obstacles, pole, tip, weight, gear, pull):
    """solve_arm's residual, as a function of a list of trial arms (each the four angles flex, out, ext, elbow)
    giving each trial's list of weighted misses the solve drives down, in this order: the hand (or fingertip) from
    its target, the angles from the hint, the elbow from its pole, the upper arm's top above the shoulder, then for
    each forearm and hand point its intrusion into each body and furniture box and each gear box (BoxTests). The
    trunk is fixed, so only the arm's chain is computed per trial."""
    name = "Right" if side > 0 else "Left"
    s_fk = 1 if side > 0 else -1          # fk's SIDES sign for this arm
    world = fk(pose)
    Rw, pw = world["waist"]
    top_rest = add(pw, app(Rw, (side * SHOULDER_TOP[0],) + SHOULDER_TOP[1:]))
    elbow_goal = add(top_rest, app(Rw, (side * pole[0],) + pole[1:]))
    ps = add(pw, app(Rw, (s_fk * SHOULDER[0], SHOULDER[1], SHOULDER[2])))
    pivot = add(pw, app(Rw, (side * SHOULDER[0], SHOULDER[1], SHOULDER[2])))
    elbow_off = (s_fk * ELBOW[0], ELBOW[1], ELBOW[2])
    top_off = (side * ELBOW[0], 0.0, 0.0)
    up = app(Rw, (0.0, 1.0, 0.0))
    hand_rot = rx(wrist)
    elbow_pull = ELBOW_PULL if pull is None else pull
    clear = ARM_RADIUS + REST_MARGIN
    boxes = BoxTests([(clear, tr(world[fr][0]), world[fr][1], c, h)
                      for fr, c, h in list(BODY_BOXES) + [o[1:] for o in obstacles]] +
                     [(GEAR_CLEAR, tr(world[fr][0]), world[fr][1], c, h) for fr, c, h in gear], CLEAR_WEIGHT)
    scaled = tip or weight != 1.0
    points_per_arm = len(ARM_POINT_STEPS) + 1

    def head(q):
        """One trial's misses before the clearance terms, and its forearm and hand points."""
        flex, out, ext, elbow = q
        Rs = mul(Rw, mul(mul(rx(flex), rz(side * out)), ry(-side * ext)))
        Re = mul(Rs, rx(elbow))
        pe = add(ps, app(Rs, elbow_off))
        pwr = add(pe, app(Re, WRIST))
        ph = add(pwr, app(mul(Re, hand_rot), HAND))
        if scaled:
            r = list(scale(sub(fingertip(pwr, ph) if tip else ph, target), weight))
        else:
            r = list(sub(ph, target))
        r += [REACH_REG * (a - b) for a, b in zip(q, hint)]
        r += [elbow_pull * x for x in sub(pe, elbow_goal)]
        r.append(TOP_PULL * max(0.0, dot(sub(add(pivot, app(Rs, top_off)), top_rest), up)))
        return r, arm_points(pe, pwr, ph)

    def residuals(qs):
        heads = [head(q) for q in qs]
        rows = boxes.intrusions([pt for _, pts in heads for pt in pts])
        rows = rows.reshape(len(qs), points_per_arm * boxes.count).tolist()
        return [r + row for (r, _), row in zip(heads, rows)]

    return residuals


def cost(r):
    """A residual's squared length, summed in order."""
    return sum(map(operator.mul, r, r))


def solve_arm_once(side, target, pose, hint, wrist, obstacles, pole, tip, weight, gear, pull):
    """solve_arm's damped least squares, uncached. Each step solves the normal equations of the residual's
    finite-difference Jacobian (its four columns evaluated as one batch); the matrix is symmetric, so each
    off-diagonal sum is taken once."""
    residuals = arm_residual(side, target, pose, hint, wrist, obstacles, pole, tip, weight, gear, pull)
    q = list(hint[:4])
    r = residuals([q])[0]
    cr = cost(r)
    damping = 1e-4
    for _ in range(150):
        steps = []
        for k in range(4):
            qk = list(q)
            qk[k] += 1e-4
            steps.append(qk)
        jac = [[(a - b) * 1e4 for a, b in zip(rk, r)] for rk in residuals(steps)]   # d r / d q[k], per degree
        dots = {(i, j): sum(map(operator.mul, jac[i], jac[j])) for i in range(4) for j in range(i, 4)}
        a = [[dots[min(i, j), max(i, j)] + (damping if i == j else 0.0) for j in range(4)] for i in range(4)]
        b = [-sum(map(operator.mul, jac[i], r)) for i in range(4)]
        dq = solve_linear(a, b)
        big = max(abs(x) for x in dq)
        if big > 20:
            dq = [x * 20 / big for x in dq]
        trial = [x + d for x, d in zip(q, dq)]
        trial[3] = max(0.0, min(JOINT_LIMIT["LowerArm"], trial[3]))
        rt = residuals([trial])[0]
        ct = cost(rt)
        if ct < cr:
            q, r, cr, damping = trial, rt, ct, damping / 3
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


def mirror_x(p):
    return (-p[0], p[1], p[2])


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
