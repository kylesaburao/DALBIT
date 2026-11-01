"""The upper-body fit shared by the 6a set and the sets built like it (food, Celeb, Dining, features34): the furniture
and hand targets from the place's plan and Kit, upper() with its seated, standing and work-top bodies (sit, stand,
work), the keyed-pose groups, the rest keyframes (REST), check_npc and build_upper_set, which builds, checks and writes
a set of them.
"""
from .emit import write_animation
from .rig import (
    add, angles, app, arm, arm_points, ARM_RADIUS, arm_rotations, BODY_BOXES, box_distance, elbow_place, fk, FPS,
    HAND, HIP_X, I3, interpolate, JOINT_LIMIT, mirror_x, mul, NECK, norm, Reach, REACH_TOLERANCE, RELAX,
    REST_MARGIN, rot_angle, rx, SHOULDER, SIDES, solve_arm, sub, THIGH, tr, UPPER_ARM, WAIST, WRIST, ZERO,
)
from .sources import kit_constant, plan_value

# ---------------------------------------------------------------- the 6a set: restaurant NPCs
# Eleven animations for phase 6a's customers (seated at a grill table) and staff
# (standing). Each keys only the joints in its `keys`; its other poses are left out, and the
# parents of keyed poses are written as Weight 0 containers (see pose_xml). They play at
# Action priority over Roblox's default walk, idle and sit, which keep driving everything
# not keyed: seated legs stay seated, a server's legs keep walking.
#
# Heights and reaches come from the place's plan (plans/render_plan.py) and the NPC scale
# (Kit.NpcScale, read through sources.kit_constant). The pose data works in the unscaled rig's studs, like the
# rest of the generator: NPCs are scaled NPC_SCALE whole and their animations with them, so a world
# length divides by NPC_SCALE. The frame is the Root pivot's: the hip line, +X right, +Y up,
# the character facing -Z.
NPC_SCALE = kit_constant("NpcScale")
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


# Seated rest: hands resting on the knees (the once-off customer animations
# start and end here). Standing rest: RELAX.
LAP_HAND = (HIP_X + LIMB_HALF, LAP_TOP_Y + ON_TOP, LAP_FRONT_Z + 0.15)   # just behind the knees' front
LAP_RIGHT = Reach("root", LAP_HAND, arm(35, 5, 0, 55))
LAP_LEFT = Reach("root", mirror_x(LAP_HAND), arm(35, 5, 0, 55))


ARM_POSES = tuple(n + p for n, _ in SIDES for p in ("UpperArm", "LowerArm", "Hand"))
UPPER_BODY = ("UpperTorso", "Head") + ARM_POSES          # waist, neck, shoulders, elbows, wrists
HEAD_AND_ARMS = ("Head",) + ARM_POSES
LEFT_ARM = ("LeftUpperArm", "LeftLowerArm", "LeftHand")

REST = {"seated": lambda: sit(0.0), "standing": lambda: stand(0.0)}   # body -> its rest keyframe


def box_corners(frame_rt, centre, half):
    R, p = frame_rt
    return [add(p, app(R, add(centre, (sx * half[0], sy * half[1], sz * half[2]))))
            for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]


def check_npc(name, body, keys, period, loop, frames, rests=REST):
    """The upper-body checks: times on frames, a loop's keyed poses equal at its ends and a once-off's at its body's
    rest (rests[body], REST unless a set adds its own bodies), the joints in range, the hands on their targets, the
    arms clear of the body and the furniture, the elbows low and in, the body out of the furniture."""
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
        rest = rests[body]()["pose"]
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


def build_upper_set(animations, folder):
    """Builds, checks (check_npc) and writes an upper-body set, name -> (builder, body, keyed poses), into folder, each
    keying only its keyed poses. Returns whether a check failed."""
    failed = False
    for name, (build, body, keys) in animations.items():
        period, loop, frames = build()
        errs, info = check_npc(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(folder, name, loop, frames, set(keys))
    return failed
