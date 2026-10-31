"""The house's Korean maple: its shape generator, shared by the Sky Garden (skygarden_plan.py) and the ground
district's accents (district_plan.py), which load it with runpy. Context.maple draws a tree from the record maple()
returns. Studs; heights are plan levels (base included), so a record is drawn at a plan's height Z plus its levels.
"""
import math
import random

HALF_DIAG = math.sqrt(2) / 2   # a turned square's reach from its centre, per unit of side

MAPLE = dict(h=[16, 24], trunk_r=[0.45, 0.65], clusters=[8, 12], cluster=[3.5, 6], min_z=8, canopy=7, red=0.6,
             cluster_h=0.55,      # a pad's plates keep within this share of its size above and below its centre
             taper=0.55,          # a pad's reach shrinks by this share of the square of its height in the crown: the
                                  # low tiers spread widest, the top closes (the Korean maple's spreading dome)
             tiers=3,             # the crown's layers: each pad's height drawn toward the nearest of these levels
             soft=0.6,            # how far a pad stays off its tier's level, as a share of the tier's step
             limbs=[4, 6],        # limbs from the fork, each carrying the pads nearest its heading
             elbow=0.55,          # a limb bends this share of the way from the fork to its pads' middle
             limb_r=0.6,          # a limb's radius over the trunk's
             twig_r=0.3,          # a twig's (from the limb's bend to a pad) over the trunk's
             leaves=[6, 8],       # leaf plates per pad
             leaf=[0.3, 0.5],     # a plate's side over its pad's size
             leaf_h=0.35,         # a plate's thickness over its side
             tilt=25)             # degrees: a plate's pitch and roll each way (layered, near level); its yaw is free


def r2(v):
    return round(v, 3)


def rot(rx, ry, rz):
    """The rotation CFrame.Angles(rx, ry, rz) makes (degrees; Rx Ry Rz) as rows, in world axes (y up)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = [[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]
    Y = [[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]]
    Z = [[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]]
    mul = lambda A, B: [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    return mul(mul(X, Y), Z)


def plate_extent(side, thick, rx, ry, rz):
    """A leaf plate's half extents across plan x and y (horizontal, as one radius) and up, turned by (rx, ry, rz):
    the plate is side x thick x side in world axes (thick upright before it turns)."""
    R = rot(rx, ry, rz)
    h = (side / 2, thick / 2, side / 2)
    e = [sum(abs(R[i][j]) * h[j] for j in range(3)) for i in range(3)]
    return math.hypot(e[0], e[2]), e[1]


def maple(rng, x, y, base, red, scale=1):
    """A maple standing at (x, y) on level base, drawn from rng (every size times scale): its trunk to the fork and
    on to the top; the leaf pads [x, y, z, size, yaw] round the fork in the crown's tiers; limbs from the fork, each
    bending toward the pads nearest its heading and a twig on to each ([from, to, radius]); each pad's leaf plates
    [x, y, z, side, thick, rx, ry, rz] (turned by CFrame.Angles, degrees), every plate inside its pad's box (size
    across, size * cluster_h tall); and its reach (the farthest pad corner from the trunk). The pads' draws come from
    rng; the limbs' and the plates' from a generator seeded by the tree's place and height, so rng's sequence does not
    depend on them."""
    M = MAPLE
    h = rng.uniform(*M["h"]) * scale
    tr = rng.uniform(*M["trunk_r"]) * scale
    fork = (x + rng.uniform(-0.6, 0.6) * scale, y + rng.uniform(-0.6, 0.6) * scale, base + h * 0.35)
    n = rng.randint(*M["clusters"])
    low = M["min_z"] * scale
    step = 1 / (M["tiers"] - 1)
    cl = []
    for i in range(n):
        ang = 2 * math.pi * i / n + rng.uniform(-0.3, 0.3)
        f = rng.uniform(0.15, 1.0)
        reach = M["canopy"] * scale * (1 - M["taper"] * f * f) * rng.uniform(0.5, 1)
        tier = round(f / step) * step
        z = base + low + (h - low) * (tier + (f - tier) * M["soft"])
        cx, cy = fork[0] + math.cos(ang) * reach, fork[1] + math.sin(ang) * reach
        s = rng.uniform(*M["cluster"]) * scale
        cl.append([r2(cx), r2(cy), r2(z), r2(s), r2(rng.uniform(0, 90))])
    sub = random.Random(f"{x:.3f} {y:.3f} {base} {h:.6f}")
    # limbs: headings round the fork; each pad goes to the limb nearest its bearing
    nl = sub.randint(*M["limbs"])
    a0 = sub.uniform(0, 2 * math.pi)
    heads = [a0 + 2 * math.pi * k / nl for k in range(nl)]
    groups = [[] for _ in heads]
    for c in cl:
        b = math.atan2(c[1] - fork[1], c[0] - fork[0])
        k = min(range(nl), key=lambda k: abs(math.remainder(b - heads[k], 2 * math.pi)))
        groups[k].append(c)
    br = []
    fk = [r2(v) for v in fork]
    for g in groups:
        if not g:
            continue
        mid = [sum(c[j] for c in g) / len(g) for j in range(3)]
        bend = [r2(fork[j] + (mid[j] - fork[j]) * M["elbow"]) for j in range(3)]
        br.append([fk, bend, r2(tr * M["limb_r"])])
        for c in g:
            br.append([bend, [c[0], c[1], r2(c[2] - c[3] * M["cluster_h"] / 2)], r2(tr * M["twig_r"])])
    leaves = []
    for c in cl:
        s = c[3]
        rh, rv = s * HALF_DIAG, s * M["cluster_h"] / 2      # the pad's box: its corner's reach and its half height
        for _ in range(sub.randint(*M["leaves"])):
            side = s * sub.uniform(*M["leaf"])
            thick = side * M["leaf_h"]
            t = M["tilt"]
            rx, ry, rz = sub.uniform(-t, t), sub.uniform(0, 180), sub.uniform(-t, t)
            eh, ev = plate_extent(side, thick, rx, ry, rz)
            k = min(1, rh / eh, rv / ev)              # a plate too big for its pad shrinks to fit
            side, thick, eh, ev = side * k, thick * k, eh * k, ev * k
            q = sub.uniform(0, 2 * math.pi)
            d = sub.uniform(0, 1) * (rh - eh)
            dz = sub.uniform(-1, 1) * (rv - ev)
            leaves.append([r2(c[0] + math.cos(q) * d), r2(c[1] + math.sin(q) * d), r2(c[2] + dz), r2(side),
                           r2(thick), r2(rx), r2(ry), r2(rz)])
    top = (fork[0], fork[1], base + h * 0.8)
    return dict(x=x, y=y, base=base, r=r2(tr), fork=fk, top=[r2(a) for a in top], clusters=cl,
                branches=br, leaves=leaves, red=red,
                reach=max(math.hypot(c[0] - x, c[1] - y) + c[3] * HALF_DIAG for c in cl))


def contained(m, tol=0.01):
    """Every leaf plate of maple m inside one of its pads' boxes (horizontal corner reach and half height)."""
    for lf in m["leaves"]:
        eh, ev = plate_extent(lf[3], lf[4], lf[5], lf[6], lf[7])
        if not any(math.hypot(lf[0] - c[0], lf[1] - c[1]) + eh <= c[3] * HALF_DIAG + tol
                   and abs(lf[2] - c[2]) + ev <= c[3] * MAPLE["cluster_h"] / 2 + tol for c in m["clusters"]):
            return False
    return True


def export(m):
    """A maple's record as the plans export it (the drawing's fields)."""
    return dict(x=r2(m["x"]), y=r2(m["y"]), base=m["base"], r=m["r"], fork=m["fork"], top=m["top"],
                branches=m["branches"], leaves=m["leaves"], red=m["red"])

