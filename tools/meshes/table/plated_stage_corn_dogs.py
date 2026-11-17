"""Stage corn dogs (five mozzarella corn dogs) on the house plate: panko-crusted, sugar-dusted batter on birch sticks,
zigzagged with ketchup and mustard, stacked three below and two above. Five dogs over six portions: at a stage with
k portions left, 5k/6 dogs remain, so floor(5k/6) whole dogs (each its own mesh, shown until eaten, top ones first)
and, when there is a remainder, the next dog bitten down to that share, its mozzarella showing at the bite. Each stage
has its own leavings: the bare sticks of eaten dogs laid on the plate, ketchup and mustard smears and fallen crumbs.
p0 is the five sticks and the smears."""
import math

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "CornDog"
DOGS = 5
HIGH = 0.95  # the stack's height over the full stage's food height above the well
BODY = 0.95  # a dog's batter length over the well's flat radius
STICK = 0.32  # the stick's bare length over the well's flat radius
STICK_R = 0.0075
GAP = 0.006  # studs between neighbouring dogs
TURN = 0.55  # radians the stack is turned on the plate
STAGGER = 0.025  # studs the dogs sit along their length out of line
LUMP = 0.0025  # studs of crumb relief in the geometry
LUMP_FREQ = 95.0  # per stud: panko-sized crumbs
SAUCE_R = 0.0065
ZIGS = 7
CRUST_ROUGH = 0.55
LEAVINGS_ROUGH = 0.3
CRUMB = 0.012
DETAILS = (("whole dish", [0, 0.17, 0], 0.8, 35, 30), ("from above", [0, 0.17, 0], 0.8, 0, 85),
           ("crust and sauce", [0.0, 0.3, 0], 0.3, 25, 35))


def _mats(ctx):
    crust = pf.food_material("CornDogCrust", pf.mix(pf.look(ctx, "Food"), pf.ACCENT["Caramel"], 0.25), CRUST_ROUGH)
    pf.surface(crust, 45.0, 0.16, bump=1.0, depth=0.003, sat=0.2)
    pf.cup.bump(crust, pf.cup.noise(crust, 1.0, 260.0, detail=3.0), 0.8, 0.0015, 1.0)
    pf.cup.speckle(crust, 1.0, 220.0, 0.1, value=0.9, sat=-0.7)  # the sugar
    pf.cup.speckle(crust, 1.0, 90.0, 0.08, value=-0.35, sat=0.2)  # darker fried crumbs
    pf.blend(crust, pf.ACCENT["Mozzarella"], pf.mask_socket(crust))
    ketchup = pf.food_material("Ketchup", pf.ACCENT["Ketchup"], 0.2)
    pf.surface(ketchup, 60.0, 0.08)
    mustard = pf.food_material("Mustard", pf.ACCENT["Mustard"], 0.25)
    pf.surface(mustard, 60.0, 0.08)
    stick = pf.food_material("Stick", pf.ACCENT["Stick"], 0.7)
    pf.surface(stick, 30.0, 0.12, stretch=(1.0, 25.0, 25.0), bump=0.3, depth=0.001)
    pf.by_mask(stick, value=-0.25, sat=0.2)
    return {"crust": crust, "ketchup": ketchup, "mustard": mustard, "stick": stick}


def _dims(ctx, well):
    h = (pf.stage_top(ctx, ctx.stages[0]) - well["top"]) * HIGH
    r = h / (2 + math.sqrt(3))
    return r, well["r"] * BODY, well["r"] * STICK


def _slots(ctx, well):
    """Each dog's (x0, y, z) in the stack before the turn: its batter starts at x0, its axis at (y, z)."""
    r, body, _ = _dims(ctx, well)
    d = 2 * r + GAP
    lift = math.sqrt(max(0.0, 4 * r * r - d * d / 4))
    z0 = well["top"] + r
    rnd = kit.rng(ctx, "slots")
    out = []
    for i in range(3):
        out.append((-body / 2 + rnd.uniform(-STAGGER, STAGGER) - 0.04, (i - 1) * d, z0))
    for j in range(2):
        out.append((-body / 2 + rnd.uniform(-STAGGER, STAGGER) - 0.04, (j - 0.5) * d, z0 + lift))
    return out


def _zigzag(name, x0, length, r, phase, mat):
    """A sauce zigzag along the dog's top (dog frame: axis along +X at y 0, z 0)."""
    path = []
    steps = ZIGS * 6
    for k in range(steps + 1):
        t = k / steps
        y = 0.5 * r * math.sin(t * ZIGS * math.pi + phase)
        z = math.sqrt(max(0.0, r * r - y * y)) + SAUCE_R * 0.2
        path.append((x0 + t * length, y, z))
    prof = [(SAUCE_R * math.cos(2 * math.pi * k / 8), SAUCE_R * 0.55 * math.sin(2 * math.pi * k / 8)) for k in range(8)]
    obj = geometry.sweep(name, prof, path)
    obj.data.materials.append(mat)
    return obj


def _stick(name, x0, length, mats):
    obj = geometry.cylinder(name, STICK_R, length, segments=10, axis="X")
    pf.place(obj, x0 + length / 2)
    pf.mask(obj, lambda co: 0.0)
    obj.data.materials.append(mats["stick"])
    return obj


def _dog(name, ctx, well, mats, seed, share=1.0):
    """A dog in its own frame (batter from x 0 along +X, stick toward -X), `share` of its batter left: a bitten dog
    ends in a ragged bite with the mozzarella showing (MASK 1)."""
    r, body, stick_l = _dims(ctx, well)
    length = body * share
    if share >= 1.0:
        b = pf.capsule(name + "B", length, r, rings=44, segs=30, lump=LUMP, lump_freq=LUMP_FREQ, seed=seed)
    else:
        b = pf.capsule(name + "B", length, r, rings=max(10, int(44 * share)), segs=30, lump=LUMP, lump_freq=LUMP_FREQ, seed=seed, taper=0.0)
        end = length - r * 0.9
        for v in b.data.vertices:
            if v.co.x > end:
                # flatten the far dome into a ragged bite face, the cheese bulging a little
                t = (v.co.x - end) / (r * 0.9)
                v.co.x = end + r * 0.18 * t + 0.006 * pf.n3(v.co.y * 70, v.co.z * 70, seed)
        pf.mask(b, lambda co: 1.0 if co.x > end + r * 0.05 else 0.0)
    if share >= 1.0:
        pf.mask(b, lambda co: 0.0)
    b.data.materials.append(mats["crust"])
    parts = [b, _stick(name + "S", -stick_l, stick_l + r, mats)]
    rnd = kit.rng(ctx, "sauce", name)
    span = length - 2 * r
    if span > r:
        parts.append(_zigzag(name + "K", r * 0.8, span, r, rnd.uniform(0, 3), mats["ketchup"]))
        parts.append(_zigzag(name + "M", r * 1.1, span * 0.92, r * 1.02, rnd.uniform(0, 3), mats["mustard"]))
    return parts


def _placed(parts, slot, turn):
    x0, y, z = slot
    for p in parts:
        geometry.apply_modifiers(p)
        pf.place(p, x0, y, z)
        pf.place(p, turn=turn)
    return parts


def _counts(ctx, stage):
    """(whole dogs left, the share of the next dog left or 0) at a stage."""
    n = pf.portions_left(ctx, ctx.stages[0])
    left = DOGS * pf.portions_left(ctx, stage) / n
    whole = int(math.floor(left + 1e-9))
    return whole, left - whole if left - whole > 1e-6 else 0.0


def _leavings(ctx, stage, well, mats):
    """Bare sticks of the eaten dogs laid at the plate's edge, sauce smears and crumbs."""
    whole, part = _counts(ctx, stage)
    eaten = DOGS - whole - (1 if part else 0)
    rnd = kit.rng(ctx, "leave", stage)
    _, _, stick_l = _dims(ctx, well)
    parts = []
    for k in range(eaten):
        a = TURN + math.pi * 0.62 + k * 0.32
        at = well["r"] * 0.78
        s = _stick("Bare%s%d" % (stage, k), -stick_l * 0.9, stick_l * 1.8, mats)
        pf.place(s, z=well["top"] + STICK_R)
        pf.place(s, at * math.cos(a), at * math.sin(a), turn=a + math.pi / 2 + rnd.uniform(-0.25, 0.25))
        pf.mask(s, lambda co: 0.6 if rnd.random() < 0.3 else 0.0)
        parts.append(s)
    used = DOGS - whole
    for k in range(used):
        a = rnd.uniform(0, pf.TAU)
        at = rnd.uniform(0.2, 0.75) * well["r"]
        mat = mats["ketchup"] if k % 2 == 0 else mats["mustard"]
        sm = pf.blob("Smear%s%d" % (stage, k), (at * math.cos(a), at * math.sin(a)), well["r"] * 0.09, 0.0025,
                     seed=k * 1.3 + 0.2, z0=well["top"] - 0.0008, wobble=0.35, squash=(1.0, 0.4), turn=a)
        sm.data.materials.append(mat)
        parts.append(sm)
    if used:
        pts = [(rnd.uniform(-0.8, 0.8) * well["r"], rnd.uniform(-0.8, 0.8) * well["r"]) for _ in range(4 * used)]
        c = pf.crumbs("Crumb%s" % stage, pts, CRUMB, seed=used, z0=well["top"])
        pf.mask(c, lambda co: 0.0)
        c.data.materials.append(mats["crust"])
        parts.append(c)
    return parts


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    slots = _slots(ctx, well)
    # the top dogs go first: dog i is eaten after dogs i+1..
    for i in range(DOGS):
        name = ctx.mesh_name("Whole", i + 1)
        dog = pf.finish(_placed(_dog(name, ctx, well, mats, seed=i * 2.7), slots[i], TURN), name)
        shown = [s for s in ctx.stages if _counts(ctx, s)[0] > i]
        out.append(ctx.tag(dog, ROLE_SOLID, stages=shown, maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: CRUST_ROUGH}))
    for s in ctx.stages[1:]:
        whole, part = _counts(ctx, s)
        parts = _leavings(ctx, s, well, mats)
        if part:
            parts += _placed(_dog("Bit%s" % s, ctx, well, mats, seed=whole * 2.7, share=part), slots[whole], TURN)
        rest = pf.finish(parts, ctx.mesh_name("Rest", s))
        out.append(ctx.tag(rest, ROLE_SOLID, stages=[s], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: LEAVINGS_ROUGH}))
    return out


def morsel_inside(dish):
    return pf.food_material("CornDogCheese", pf.ACCENT["Mozzarella"], 0.35, sss=0.2)


def morsel(dish, ctx, name):
    """A cut length of corn dog (pf.morsel_piece): the panko crust round, mozzarella at both cut ends, a ketchup and
    mustard zigzag over it, lying on z 0 in its own frame."""
    mats = _mats(dish)
    r = pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]
    length = 2 * r
    body = pf.capsule(name + "Body", length, r, rings=16, segs=26, lump=LUMP, lump_freq=LUMP_FREQ, seed=1.3,
                      taper=0.0)
    for v in body.data.vertices:
        # square off both domed ends into cut faces of cheese
        v.co.x = min(max(v.co.x, r * 0.25), length - r * 0.25)
    pf.mask(body, lambda co: 1.0 if (co.x <= r * 0.26 or co.x >= length - r * 0.26) else 0.0)
    body.data.materials.append(mats["crust"])
    parts = [body, _zigzag(name + "K", r * 0.3, length - r * 0.6, r, 0.4, mats["ketchup"])]
    for p in parts:
        pf.place(p, -length / 2, 0.0, r)
    return pf.finish(parts, name)
