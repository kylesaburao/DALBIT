"""Stage corn dogs (five mozzarella corn dogs) on the house plate: panko-crusted, sugar-dusted batter on birch sticks,
zigzagged with ketchup and mustard, stacked three below and two above. Five dogs over six portions: at a stage with
k portions left, 5k/6 dogs remain, so floor(5k/6) whole dogs (each its own mesh, shown until eaten, top ones first)
and, when there is a remainder, the next dog bitten down to that share, its mozzarella showing at the bite. Each stage
has its own leavings: the bare sticks of eaten dogs laid on the plate, ketchup and mustard smears and fallen crumbs.
A dog bitten from the top row is put down on the plate beside the stack; its bite shows the crust, the batter and the
mozzarella core. Once the top row is gone the bottom dogs shift a little at each stage as they are picked at. p0 is the
five sticks and the smears."""
import math

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID, roblox_matrix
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
BOTTOM = 3  # dogs in the stack's bottom row (slots 0..2); the rest lie on top
CORE = 0.62  # the mozzarella core's radius at a bite, a share of the dog's
CRUST = 0.9  # where the crust starts at a bite, a share of the dog's radius
PUT_DOWN = (0.15, -2.0, 0.2)  # a bitten top dog put on the plate: (studs along the stack, neighbour spacings across,
# radians turned): beside the bottom row on the side away from the bare sticks
SLIDE = 0.008  # studs a bottom dog slides along its length per stage once picked at
SLIDE_TURN = 1.0  # degrees it turns per stage (kept under what the gap between dogs allows)
MOZZ_ROUGH = 0.35
STUB_MIN = 1.4  # the shortest bitten dog left, over its radius: the stick end's dome and a little batter past it
BULGE = 0.15  # the mozzarella's bulge out of a bite face, over the dog's radius
BITE_RAG = 0.005  # studs of raggedness in a bite face
MORSEL_LONG = 2.6  # a cut length over the dog's radius
DETAILS = (("whole dish", [0, 0.17, 0], 0.8, 35, 30), ("from above", [0, 0.17, 0], 0.8, 0, 85),
           ("crust and sauce", [0.0, 0.3, 0], 0.3, 25, 35))


def _mats(ctx):
    crust = pf.food_material("CornDogCrust", pf.mix(pf.look(ctx, "Food"), pf.ACCENT["Caramel"], 0.25), CRUST_ROUGH)
    pf.surface(crust, 45.0, 0.16, bump=1.0, depth=0.003, sat=0.2)
    pf.cup.bump(crust, pf.cup.noise(crust, 1.0, 260.0, detail=3.0), 0.8, 0.0015, 1.0)
    pf.cup.speckle(crust, 1.0, 220.0, 0.1, value=0.9, sat=-0.7)  # the sugar
    pf.cup.speckle(crust, 1.0, 90.0, 0.08, value=-0.35, sat=0.2)  # darker fried crumbs
    # MASK: 0 crust, 0.5 the batter inside a bite, 1 the mozzarella core
    m = pf.mask_socket(crust)
    pf.blend(crust, pf.ACCENT["Batter"], pf.cup.remap(crust, m, 0.2, 0.45, 0.0, 1.0))
    pf.blend(crust, pf.ACCENT["Mozzarella"], pf.cup.remap(crust, m, 0.7, 0.95, 0.0, 1.0))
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


def _bite_mask(rr, r):
    """MASK on a bite face at rr from the dog's axis: the mozzarella core, the batter round it, the crust's edge."""
    if rr < CORE * r:
        return 1.0
    return 0.5 if rr < CRUST * r else 0.0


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
    b = pf.capsule(name + "B", body, r, rings=44, segs=30, lump=LUMP, lump_freq=LUMP_FREQ, seed=seed)
    length = body
    if share < 1.0:
        # the whole dog cut at the bite: everything past it folds onto a ragged face (the cheese bulging a little),
        # never shorter than the stick end's dome and a little more
        length = max(body * share, r * STUB_MIN)
        for v in b.data.vertices:
            if v.co.x > length:
                rr = math.hypot(v.co.y, v.co.z) / r
                v.co.x = length + r * BULGE * max(0.0, 1 - rr * rr) + BITE_RAG * pf.n3(v.co.y * 70, v.co.z * 70, seed)
        on_face = [v.co for v in b.data.vertices if v.co.x > length - BITE_RAG]
        face_r = max(math.hypot(c.y, c.z) for c in on_face)  # the dog tapers: the face's own radius
        pf.mask(b, lambda co: _bite_mask(math.hypot(co.y, co.z), face_r) if co.x > length - BITE_RAG else 0.0)
    else:
        pf.mask(b, lambda co: 0.0)
    b.data.materials.append(mats["crust"])
    parts = [b, _stick(name + "S", -stick_l, stick_l + r, mats)]
    rnd = kit.rng(ctx, "sauce", name)
    span = length - 2 * r
    if span > r:
        parts.append(_zigzag(name + "K", r * 0.8, span, r, rnd.uniform(0, 3), mats["ketchup"]))
        parts.append(_zigzag(name + "M", r * 1.1, span * 0.92, r * 1.02, rnd.uniform(0, 3), mats["mustard"]))
    return parts


def _placed(parts, slot, turn, own_turn=0.0):
    """Moves a dog's parts (its own frame) to a slot of the stack, turned `own_turn` about its batter's start first."""
    x0, y, z = slot
    for p in parts:
        geometry.apply_modifiers(p)
        pf.place(p, turn=own_turn)
        pf.place(p, x0, y, z)
        pf.place(p, turn=turn)
    return parts


def _put_down(ctx, well, slot):
    """Where a bitten top-row dog lies once put down on the plate: (slot, own turn)."""
    r, _, _ = _dims(ctx, well)
    along, across, turn = PUT_DOWN
    return (slot[0] + along, across * (2 * r + GAP), well["top"] + r), turn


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
    _, body, _ = _dims(ctx, well)
    rnd = kit.rng(ctx, "slide")
    for i in range(DOGS):
        name = ctx.mesh_name("Whole", i + 1)
        dog = pf.finish(_placed(_dog(name, ctx, well, mats, seed=i * 2.7), slots[i], TURN), name)
        shown = [s for s in ctx.stages if _counts(ctx, s)[0] > i]
        # in the stack while the top row lasts; then each stage slides and turns it a little about its middle
        still = [s for s in shown if _counts(ctx, s)[0] > BOTTOM] or shown[:1]
        out.append(ctx.tag(dog, ROLE_SOLID, stages=still, maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: CRUST_ROUGH}))
        x0, y, _ = slots[i]
        c, sn = math.cos(TURN), math.sin(TURN)
        mx, my = (x0 + body / 2) * c - y * sn, (x0 + body / 2) * sn + y * c
        slide = turn = 0.0
        for s in shown[len(still):]:
            slide += rnd.uniform(-SLIDE, SLIDE)
            turn += rnd.uniform(-SLIDE_TURN, SLIDE_TURN)
            # Roblox item frame: Blender (x, y) is Roblox (x, -z)
            ctx.copy(dog, roblox_matrix(offset=(slide * c, 0.0, -slide * sn), yaw_deg=turn, about=(mx, 0.0, -my)),
                     stages=[s])
    for s in ctx.stages[1:]:
        whole, part = _counts(ctx, s)
        parts = _leavings(ctx, s, well, mats)
        if part:
            bit = _dog("Bit%s" % s, ctx, well, mats, seed=whole * 2.7, share=part)
            slot, own_turn = _put_down(ctx, well, slots[whole]) if whole >= BOTTOM else (slots[whole], 0.0)
            parts += _placed(bit, slot, TURN, own_turn)
        rest = pf.finish(parts, ctx.mesh_name("Rest", s))
        out.append(ctx.tag(rest, ROLE_SOLID, stages=[s], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: LEAVINGS_ROUGH}))
    return out


def morsel_inside(dish):
    return pf.food_material("CornDogCheese", pf.ACCENT["Mozzarella"], MOZZ_ROUGH, sss=0.2)


def morsel(dish, ctx, name):
    """A cut length of corn dog (pf.morsel_piece): the panko crust round, both cut ends showing the batter round a
    mozzarella core, a ketchup zigzag over it, lying on z 0 in its own frame with its length along X (MORSEL_LONG
    keeps it longer than thick, so its long axis is its length)."""
    mats = _mats(dish)
    r = pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]
    length = MORSEL_LONG * r
    body = pf.capsule(name + "Body", length, r, rings=16, segs=26, lump=LUMP, lump_freq=LUMP_FREQ, seed=1.3,
                      taper=0.0)
    for v in body.data.vertices:
        # square off both domed ends into cut faces
        v.co.x = min(max(v.co.x, r * 0.25), length - r * 0.25)
    pf.mask(body, lambda co: _bite_mask(math.hypot(co.y, co.z), r)
            if (co.x <= r * 0.26 or co.x >= length - r * 0.26) else 0.0)
    body.data.materials.append(mats["crust"])
    parts = [body, _zigzag(name + "K", r * 0.3, length - r * 0.6, r, 0.4, mats["ketchup"])]
    for p in parts:
        pf.place(p, -length / 2, 0.0, r)
    return pf.finish(parts, name)
