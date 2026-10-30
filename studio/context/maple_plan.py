"""The house's Korean maple: its shape generator, shared by the Sky Garden (skygarden_plan.py) and the ground
district's accents (district_plan.py), which load it with runpy. Context.maple draws a tree from the record maple()
returns. Studs; heights are plan levels (base included), so a record is drawn at a plan's height Z plus its levels.
"""
import math

MAPLE = dict(h=[16, 24], trunk_r=[0.45, 0.65], clusters=[8, 12], cluster=[3.5, 6], min_z=8, canopy=7, red=0.6,
             cluster_h=0.55, inner=0.7, twist=45)   # a cluster: a box this share as tall, a second this share as big, turned
FACE_GAP = 0.05                           # leaf boxes that overlap keep their flat faces at least this far apart


def r2(v):
    return round(v, 3)


def maple(rng, x, y, base, red):
    """A maple standing at (x, y) on level base, drawn from rng: its trunk to the fork and on to the top, the leaf
    clusters [x, y, z, size, yaw] round the fork, a branch from the fork to every second cluster, and its reach (the
    farthest leaf corner from the trunk)."""
    h = rng.uniform(*MAPLE["h"])
    tr = rng.uniform(*MAPLE["trunk_r"])
    fork = (x + rng.uniform(-0.6, 0.6), y + rng.uniform(-0.6, 0.6), base + h * 0.35)
    n = rng.randint(*MAPLE["clusters"])
    cl, br = [], []
    for i in range(n):
        ang = 2 * math.pi * i / n + rng.uniform(-0.3, 0.3)
        f = rng.uniform(0.15, 1.0)
        reach = MAPLE["canopy"] * (0.35 + 0.65 * math.sin(f * math.pi * 0.9)) * rng.uniform(0.5, 1)
        z = base + MAPLE["min_z"] + (h - MAPLE["min_z"]) * f
        cx, cy = fork[0] + math.cos(ang) * reach, fork[1] + math.sin(ang) * reach
        s = rng.uniform(*MAPLE["cluster"])
        cl.append([r2(cx), r2(cy), r2(z), r2(s), r2(rng.uniform(0, 90))])
        if i % 2 == 0:
            br.append([[r2(fork[0]), r2(fork[1]), r2(fork[2])], [r2(cx), r2(cy), r2(z - s * 0.3)]])
    top = (fork[0], fork[1], base + h * 0.8)
    return dict(x=x, y=y, base=base, r=r2(tr), fork=[r2(a) for a in fork], top=[r2(a) for a in top], clusters=cl,
                branches=br, red=red, reach=max(math.hypot(c[0] - x, c[1] - y) + c[3] * 0.71 for c in cl))


def leaf_faces(c):
    """A maple cluster's two boxes' bottom and top levels (Context.maple builds them so)."""
    x, y, z, sz, _ = c
    h, hi = sz * MAPLE["cluster_h"], sz * MAPLE["cluster_h"] * MAPLE["inner"]
    zi = z + h / 2
    return [z - h / 2, z + h / 2, zi - hi / 2, zi + hi / 2]


def part_leaves(maples):
    """Lift a maple cluster until no face of it lies within FACE_GAP of an overlapping cluster's face (no z-fight),
    over the clusters of every maple in the list, in order."""
    done = []
    for m in maples:
        for c in m["clusters"]:
            moved = True
            while moved:
                moved = False
                for d in done:
                    if math.hypot(c[0] - d[0], c[1] - d[1]) < (c[3] + d[3]) * 0.75 and any(
                            abs(a - b) < FACE_GAP for a in leaf_faces(c) for b in leaf_faces(d)):
                        c[2] = r2(c[2] + FACE_GAP)
                        moved = True
            done.append(c)


def export(m):
    """A maple's record as the plans export it (the drawing's fields)."""
    return dict(x=r2(m["x"]), y=r2(m["y"]), base=m["base"], r=m["r"], fork=m["fork"], top=m["top"],
                clusters=m["clusters"], branches=m["branches"], red=m["red"])


SHAPE = dict(cluster_h=MAPLE["cluster_h"], inner=MAPLE["inner"], twist=MAPLE["twist"])   # what the drawing reads
