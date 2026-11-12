"""The oracle for seoul-roof's joint module (package P6): the Python joint geometry on sampled bars, inputs and
outputs, for the Rust parity test (tools/rs/seoul-roof/tests/joint_oracle.rs).

It imports seoul_roof_ribs_corner and seoul_roof_ribs_wedge only (the wedge module's layout and rows records through
its own imports) and calls their pure functions: no ctx, no rows written, no archive.

Run: python3 -I tools/rs/seoul-roof/oracle/dump_joint.py <repo> <out.json>
Then: SEOUL_ORACLE_JOINT=<out.json> cargo test -p seoul-roof --test joint_oracle
(without the variable the test reads tests/fixtures/joint.json, the subset sample_joint.py keeps of this output)

Every float is written as a string holding its repr, so the reader parses the exact double. A call that raises is
written as the string "raise".

After a new dump, copy (or sample) it into tests/fixtures/joint.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test joint_oracle
(rewrites tests/fixtures/joint.inputs; until then the test prints STALE ORACLE joint and skips whenever the repo
inputs it names have moved since the last record).
"""
from __future__ import annotations

import json
import math
import random
import sys
from pathlib import Path

SEED = 62006        # the samples' seed: a fixed draw, so the dump is the same on every run
PAIRS = 480         # bar pairs for corner, snaps, caps and closers
TURNS = 240         # piece pairs for backs and straight
PADS = 160          # (bar, point) pairs for pad and dist_to
FILLS = 120         # fill wedges
STATIONS = 200      # station turns for the lattice's caps and mitres
RAISE = "raise"
KINDS = ("plan", "rolled", "space", "parallel", "near-snap", "depth")


def f(x):
    return repr(float(x))


def v3(v):
    return [f(x) for x in v]


def unit(v):
    n = math.sqrt(sum(x * x for x in v))
    return tuple(x / n for x in v)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def add(a, b, k=1.0):
    return tuple(x + y * k for x, y in zip(a, b))


def rot(v, k, a):
    """v turned by a radians about unit axis k (Rodrigues)."""
    c, s = math.cos(a), math.sin(a)
    kv = cross(k, v)
    d = sum(x * y for x, y in zip(k, v))
    return tuple(v[i] * c + kv[i] * s + k[i] * d * (1 - c) for i in range(3))


def perp(t):
    """The unit vector square to t nearest plan up (t is never near plumb here)."""
    up = (0.0, 0.0, 1.0)
    return unit(add(up, t, -sum(x * y for x, y in zip(up, t))))


def call(fn, *args, **kw):
    try:
        return fn(*args, **kw)
    except (ZeroDivisionError, ValueError):
        return RAISE


def box_json(b):
    return {"c": v3(b.c), "axes": [v3(a) for a in b.axes], "size": [f(s) for s in b.size]}


def shape_json(s):
    if s is None or s == RAISE:
        return s
    c, ex, ey, size = s
    return {"c": v3(c), "ex": v3(ex), "ey": v3(ey), "size": [f(x) for x in size]}


def corner_json(corner, g):
    if g is None or g == RAISE:
        return g
    t = call(corner.thick, g)
    return {
        "p": v3(g.P), "o": v3(g.O), "i": v3(g.I),
        "ends": [{"point": v3(e), "run": v3(u), "short": f(s)} for e, u, s in g.ends],
        "u": v3(g.u), "i_m": v3(g.i_m), "hw_m": f(g.hw_m), "n": v3(g.n),
        "points": [v3(p) for p in g.points], "gap": f(g.gap()),
        "pokes": RAISE if (pk := call(corner.pokes, g)) == RAISE else [f(x) for x in pk],
        "thick": RAISE if t == RAISE else f(t), "back": f(corner.back(g)),
        "wedge": RAISE if t == RAISE else shape_json(call(corner.wedge, g, t)),
    }


def pair(rng, corner, tol):
    """Two bars meeting near M's end, of one of KINDS."""
    kind = rng.choice(KINDS)
    w = rng.uniform(0.8, 4.0)
    h = w * rng.uniform(1.0, 3.0)
    t1 = unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 0.3) if kind == "space" else 0.0))
    up1 = perp(t1)
    turn = rng.uniform(1.0, 150.0) if rng.random() < 0.6 else rng.uniform(0.05, 1.0)
    if kind == "near-snap":
        turn = math.degrees(2 * math.atan(tol / (w / 2))) * rng.choice((0.999, 1.001, 1.0))
    axis = up1 if kind != "space" else unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
    t2 = t1 if kind == "parallel" else unit(rot(t1, axis, math.radians(turn) * rng.choice((-1.0, 1.0))))
    up2 = perp(t2)
    if kind in ("rolled", "space"):
        up1 = rot(up1, t1, math.radians(rng.uniform(-60, 60)))
        up2 = rot(up2, t2, math.radians(rng.uniform(-60, 60)))
    h2 = h * (rng.uniform(1.3, 2.0) if kind == "depth" else 1.0)
    end = (rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-5, 5))
    l1, l2 = rng.uniform(0.5, 20.0), rng.uniform(0.5, 20.0)
    gap1, gap2 = rng.uniform(-1.0, 1.5), rng.uniform(-1.0, 1.5)
    e1 = add(end, t1, -gap1)
    s2 = add(end, t2, gap2)
    m = corner.box(add(e1, t1, -l1 / 2), t1, up1, l1, w, h)
    n = corner.box(add(s2, t2, l2 / 2), t2, up2, l2, w, h2)
    return kind, m, n


def written(corner, b, digits):
    return corner.Box(tuple(round(x, digits) for x in b.c), b.axes, b.size)


def pairs(rng, corner, rules, digits):
    out = []
    tol, section, pad = rules["tol"], rules["section"], rules["pad"]
    for _ in range(PAIRS):
        kind, m, n = pair(rng, corner, tol)
        mw, nw = written(corner, m, digits), written(corner, n, digits)
        out.append({
            "kind": kind, "m": box_json(m), "n": box_json(n), "mw": box_json(mw), "nw": box_json(nw),
            "snaps": corner.snaps(m, n, tol),
            "mn": corner_json(corner, call(corner.corner, m, n, tol, section)),
            "nm": corner_json(corner, call(corner.corner, n, m, tol, section)),
            "caps": RAISE if (c := call(corner.caps, m, n, tol, section)) == RAISE else [f(x) for x in c],
            "closers": closers_json(call(corner.closers, m, n, tol, section, pad)),
            "closers_written": closers_json(call(corner.closers, m, n, tol, section, pad, (mw, nw))),
        })
    return out


def closers_json(got):
    return got if got == RAISE else [shape_json(s) for s in got]


def turns(rng, corner, tol):
    out = []
    for _ in range(TURNS):
        w = rng.uniform(0.8, 4.0)
        h = w * rng.uniform(1.0, 3.0)
        t1 = unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 0.3)))
        t2 = t1 if rng.random() < 0.05 else unit(rot(t1, unit((rng.uniform(-1, 1), rng.uniform(-1, 1), 1.0)),
                                                       math.radians(rng.uniform(0.05, 120.0))))
        axes = []
        for t in (t1, t2):
            up = rot(perp(t), t, math.radians(rng.uniform(-60, 60)))
            axes.append((cross(t, up), up))
        l1, l2 = (rng.uniform(0.2, 3.0), rng.uniform(0.2, 3.0)) if rng.random() < 0.4 else (rng.uniform(3, 20), rng.uniform(3, 20))
        rb = call(corner.reach_backs, t1, axes[0], t2, axes[1], w, h)
        bk = call(corner.backs, t1, axes[0], l1, t2, axes[1], l2, w, h)
        out.append({
            "t1": v3(t1), "axes1": [v3(a) for a in axes[0]], "len1": f(l1),
            "t2": v3(t2), "axes2": [v3(a) for a in axes[1]], "len2": f(l2), "w": f(w), "h": f(h),
            "reach_backs": rb if rb is None or rb == RAISE else [f(x) for x in rb],
            "backs": bk if bk == RAISE else [f(x) for x in bk],
            "straight": corner.straight(t1, axes[0], t2, axes[1], w, h, tol),
        })
    return out


def pads(rng, corner, rules):
    out = []
    for _ in range(PADS):
        t = unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.5, 0.5)))
        up = rot(perp(t), t, math.radians(rng.uniform(-60, 60)))
        b = corner.box((rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)), t, up,
                       rng.uniform(1, 12), rng.uniform(0.5, 3), rng.uniform(0.5, 4))
        reach = max(b.size) * 0.7
        p = add(b.c, (rng.uniform(-reach, reach), rng.uniform(-reach, reach), rng.uniform(-reach, reach)))
        out.append({
            "bar": box_json(b), "p": v3(p),
            "dist": f(corner.dist_to(b, p)), "dist_wedge": f(corner.dist_to(b, p, True)),
            "ways": [shape_json(corner.pad(b, p, rules["pad"], rules["tol"], way)) for way in range(corner.PAD_WAYS)],
        })
    return out


def frame(rng, layout, o, t, length):
    up = rot(perp(t), t, math.radians(rng.uniform(-40, 40)))
    return layout.Frame(o, t, up, cross(t, up), length)


def frame_json(fr):
    return {"o": v3(fr.o), "t": v3(fr.t), "up": v3(fr.up), "b": v3(fr.b), "length": f(fr.length)}


def part_shape(p):
    return {"c": v3(p.c), "ex": v3(p.ex), "ey": v3(p.ey), "size": [f(p.sx), f(p.sy), f(p.sz)]}


def sizes(layout, w, h):
    return layout.Sizes(w, h, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0.0, 0.0, "", "", "")


def fills(rng, wedge, layout):
    out = []
    for _ in range(FILLS):
        w = rng.uniform(0.8, 4.0)
        h = w * rng.uniform(1.0, 3.0)
        t = unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 0.4)))
        fr = frame(rng, layout, (rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)), t, rng.uniform(2, 20))
        across = rng.random() < 0.5
        far = rng.choice((-w / 2, w / 2)) if across else rng.choice((0.0, h))
        stop = layout.Stop(rng.uniform(0, fr.length), across, far, rng.uniform(0.01, 2.0), layout.Plane(fr.o, fr.t))
        high = rng.random() < 0.5
        part = wedge.wedge(fr, sizes(layout, w, h), stop, high, "", ("", 0, 0))
        out.append({"frame": frame_json(fr), "w": f(w), "h": f(h), "s": f(stop.s), "across": across,
                    "far": f(stop.far), "fill": f(stop.fill), "high": high, "wedge": part_shape(part)})
    return out


def piece_json(pc):
    return None if pc is None else {"frame": frame_json(pc.f), "lo": f(pc.lo), "hi": f(pc.hi)}


def stations(rng, corner, wedge, layout, rules):
    out = []
    owner = ("", 0, 0)
    for _ in range(STATIONS):
        w = rng.uniform(0.8, 3.0)
        h = w * rng.uniform(1.0, 3.0)
        sz = sizes(layout, w, h)
        t1 = unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 0.3)))
        turn = rng.uniform(0.02, 60.0)
        t2 = unit(rot(t1, unit((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 1.0)), math.radians(turn)))
        l1, l2 = rng.uniform(1, 15), rng.uniform(1, 15)
        f1 = frame(rng, layout, (rng.uniform(-20, 20), rng.uniform(-20, 20), rng.uniform(-5, 5)), t1, l1)
        f2 = frame(rng, layout, add(f1.o, t1, l1), t2, l2)
        b1, b2 = corner.backs(t1, (f1.b, f1.up), l1, t2, (f2.b, f2.up), l2, w, h)
        p1 = layout.Piece(f1, 0.0, l1 - b1 * rng.choice((1.0, 0.0, 1.2)))
        p2 = layout.Piece(f2, b2 * rng.choice((1.0, 0.0, 0.8)), l2)
        capped = wedge.caps(p1, p2, sz, "", owner)
        q1, q2 = capped.pieces
        reads = []
        for pc in (p1, p2, q1, q2):
            if pc is not None and pc.hi > pc.lo:
                part = wedge._piece_part(pc, sz, layout.C_RIB, "", owner)
                reads.append({"shape": part_shape(part), "read": box_json(wedge._read(part))})
        for cap in capped.caps:
            reads.append({"shape": part_shape(cap), "read": box_json(wedge._read(cap))})
        mitre = []
        if wedge._live(p1, p2) and wedge._live(q1, q2):
            mitre = closers_json(call(corner.closers, wedge._exact(p1, sz), wedge._exact(p2, sz), rules["tol"],
                                      rules["section"], rules["pad"],
                                      (wedge._read(wedge._piece_part(q1, sz, layout.C_RIB, "", owner)),
                                       wedge._read(wedge._piece_part(q2, sz, layout.C_RIB, "", owner))),
                                      [wedge._read(c) for c in capped.caps], None))
        out.append({"w": f(w), "h": f(h), "p1": piece_json(p1), "p2": piece_json(p2), "reads": reads,
                    "pieces": [piece_json(q1), piece_json(q2)], "caps": [part_shape(c) for c in capped.caps],
                    "no_room": capped.no_room, "mitre": mitre})
    return out


def main():
    repo, out = Path(sys.argv[1]), Path(sys.argv[2])
    sys.path.insert(0, str(repo / "studio" / "context"))
    import seoul_roof_ribs_corner as corner
    import seoul_roof_ribs_wedge as wedge
    layout = wedge.layout
    rules = {"tol": layout.JOINT_TOL, "section": wedge.JOINT_SECTION, "coplanar_set": layout.COPLANAR_SET,
             "joint_aspect": wedge.JOINT_ASPECT, "pad": wedge.PAD, "pad_reach": corner.PAD_REACH,
             "back_share": corner.BACK_SHARE, "pad_ways": corner.PAD_WAYS}
    rng = random.Random(SEED)
    dump = {
        "rules": {k: (v if k == "pad_ways" else f(v)) for k, v in rules.items()},
        "pairs": pairs(rng, corner, rules, wedge.DIGITS),
        "turns": turns(rng, corner, rules["tol"]),
        "pads": pads(rng, corner, rules),
        "fills": fills(rng, wedge, layout),
        "stations": stations(rng, corner, wedge, layout, rules),
    }
    out.write_text(json.dumps(dump, indent=None, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
