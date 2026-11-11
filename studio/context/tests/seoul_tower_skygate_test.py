#!/usr/bin/env python3
"""하늘문 SKY GATE's spec (studio/context/seoul_tower_skygate.py) on the plan core's real ctx: the form's sections (one
block at 500, two legs at 2,000, the lintel at 2,600), the opening's width and its axis on the drum's centre measured
from the legs' facing edges, the legs' outer faces flush with the slab's, the collar meeting the drum on today's pad
bearing, the bands on the block tops, the seal's face on the arrival side and its cut. add() isn't run: the kit's
pieces are stubs until the kit lands. Run from the repo root:
    python3 studio/context/tests/seoul_tower_skygate_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_skygate as SG  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

ONE_BLOCK_Z, LEGS_Z, LINTEL_Z = 500.0, 2000.0, 2600.0   # the brief's sample heights: block 0, the legs, the lintel
FACING_DEG = 0.5        # degrees: the opening's axis against the drum's centre (the brief's tolerance)
ON_LINE = 1e-6          # studs: a leg's vertex on the slab's edge line, a width against the brief's (float only)
PARALLEL = 1e-9         # the sine of the angle between two edges taken as parallel (float only)
TOUCH = 2 * 10 ** -TV.FACADE_DIGITS   # studs: the collar's clearance off the drum against SET, after the centre's
                                      # rounding to FACADE_DIGITS (seoul_towers' TOUCH_TOL)
BEARING_DEG = 1e-3      # degrees: the centre on its pad's bearing, after rounding (seoul_towers_loft_test's)

RESULTS = []


def check(ok, msg):
    RESULTS.append(ok)
    print(("PASS " if ok else "FAIL ") + msg)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def _cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def _edges(outline):
    n = len(outline)
    return [(outline[i], outline[(i + 1) % n]) for i in range(n)]


def _on_line(p, a, b):
    """The distance from p to the line through a and b."""
    d = _sub(b, a)
    return abs(_cross(d, _sub(p, a))) / math.hypot(*d)


def _facing_edges(leg_a, leg_b):
    """Each leg's edge facing the other leg: its outward normal points most toward the other leg's vertex mean."""
    out = []
    for mine, other in ((leg_a, leg_b), (leg_b, leg_a)):
        mid = (sum(p[0] for p in other) / len(other), sum(p[1] for p in other) / len(other))
        out.append(max(_edges(mine), key=lambda e: _dot(F.edge_normal(*e), _sub(mid, e[0]))))
    return out


def test_sections(ts):
    """Catches a form whose blocks overlap or leave a gap at the brief's heights (a lost leg, a lintel too low)."""
    for z, want in ((ONE_BLOCK_Z, 1), (LEGS_Z, 2), (LINTEL_Z, 1)):
        got = len(ts.form.outlines_at(z))
        check(got == want, "%d outline(s) at %.0f (%d)" % (want, z, got))
    bad = [m for ok, m in F.checks(ts.form) if not ok]
    check(len(bad) == 0, "the kit's form checks pass %s" % bad)


def test_opening(ctx, ts):
    """Catches an opening of the wrong width, legs that aren't parallel, or an opening that misses the drum's centre
    (measured from the legs' facing edges, not the module's own numbers)."""
    a, b = (tuple(o) for o in ts.form.outlines_at(LEGS_Z))
    ea, eb = _facing_edges(a, b)
    da, db = _sub(ea[1], ea[0]), _sub(eb[1], eb[0])
    sin = abs(_cross(da, db)) / (math.hypot(*da) * math.hypot(*db))
    check(sin <= PARALLEL, "the legs' facing edges are parallel (sine %.2e)" % sin)
    width = _on_line(eb[0], *ea)
    check(abs(width - SG.OPENING_W) <= ON_LINE, "the opening is %.4f wide (brief %.1f)" % (width, SG.OPENING_W))
    mid = ((ea[0][0] + ea[1][0] + eb[0][0] + eb[1][0]) / 4, (ea[0][1] + ea[1][1] + eb[0][1] + eb[1][1]) / 4)
    to_root = _sub((ctx.root.x, ctx.root.y), mid)
    off = math.degrees(math.asin(min(1.0, abs(_cross(da, to_root)) / (math.hypot(*da) * math.hypot(*to_root)))))
    check(off <= FACING_DEG, "the opening's axis is %.4f deg off the drum's centre (at most %.1f)" % (off, FACING_DEG))


def test_flush(ts):
    """Catches legs built narrower, wider or re-chamfered: every leg edge but its facing edge lies on one of the
    540x375 slab's edges, and each leg's width across the opening's direction is the slab's less the opening, halved."""
    slab = ts.form.blocks[SG.BLOCK_SLAB].bottom.points
    legs = [tuple(o) for o in ts.form.outlines_at(LEGS_Z)]
    facing = _facing_edges(*legs)
    for k, leg in enumerate(legs):
        outer = [e for e in _edges(leg) if e != facing[k]]
        worst = max(min(max(_on_line(p, *s) for p in e) for s in _edges(slab)
                        if abs(_cross(_sub(e[1], e[0]), _sub(s[1], s[0]))) <= PARALLEL * math.dist(*e) * math.dist(*s))
                    for e in outer)
        check(worst <= ON_LINE, "leg %d's outer faces lie on the slab's faces (worst %.2e)" % (k, worst))
        d = _sub(facing[k][1], facing[k][0])
        across = (-d[1] / math.hypot(*d), d[0] / math.hypot(*d))
        span = [_dot(p, across) for p in leg]
        want = (SG.SLAB_W - SG.OPENING_W) / 2
        check(abs(max(span) - min(span) - want) <= ON_LINE,
              "leg %d is %.4f across (the slab less the opening, halved: %.2f)" % (k, max(span) - min(span), want))


def test_placement(ctx, ts):
    """Catches a tower off its pad's bearing, standing clear of the drum or cutting into it, or a collar not to the
    drum's top."""
    c = SG.centre(ctx)
    pad = TL.pad_centre(ctx, SG.KEY)
    root = (ctx.root.x, ctx.root.y)
    turn = math.degrees(math.atan2(_cross(_sub(pad, root), _sub(c, root)), _dot(_sub(pad, root), _sub(c, root))))
    check(abs(turn) <= BEARING_DEG, "the centre (%.3f, %.3f) is on the pad's bearing (%.2e deg)" % (c[0], c[1], turn))
    collar = [p for p in ts.proud if p.kind == V.EDGE_COLLAR]
    check(len(collar) == 1 and ts.collar == (collar[0].z0, collar[0].z1),
          "one collar proud solid, on the spec's collar")
    check(ts.collar[1] == ctx.studs(SDIM.DRUM_TOP), "the collar's top is the drum's (%.2f)" % ts.collar[1])
    gap = DL.clearance(list(collar[0].outlines[0]), DL.outer_line(ctx))
    check(abs(gap - TV.SET) <= TOUCH, "the collar meets the drum: %.4f off its outer line (SET %.2f)" % (gap, TV.SET))


def test_bands(ts):
    """Catches a band off a block top or ringing the wrong block (both legs under the lintel, the roof band on top)."""
    tops = sorted({b.z1 for b in ts.form.blocks})
    check(list(ts.bands) == tops, "a band on every block top %s" % [round(z, 3) for z in ts.bands])
    legs = SG.rings(ts.form, SG.LINTEL_FOOT)
    check(len(legs) == 2, "the band under the lintel rings both legs (%d rings)" % len(legs))
    bands = [p for p in ts.proud if p.kind == V.EDGE_BAND]
    check([p.z1 for p in bands] == list(ts.bands) and all(p.z1 - p.z0 == V.BAND_H for p in bands),
          "each band's proud solid is BAND_H tall under its top")


def test_seal(ctx, ts):
    """Catches the seal on the far leg, on a face turned from the arrival, too narrow for it, or off its height."""
    face = SG.seal_face(ctx, ts.form)
    toward = SG.arrival(ctx)
    lean = math.degrees(math.acos(_dot(face.normal, toward)))
    check(_dot(face.normal, toward) > 0, "the seal's face leans %.1f deg from the arrival" % lean)
    far = ts.form.blocks[SG.BLOCK_LEG_FAR].bottom.points
    near = ts.form.blocks[SG.BLOCK_LEG_ARRIVAL].bottom.points
    mean = [sum(_dot(p, toward) for p in leg) / len(leg) for leg in (near, far)]
    check(mean[0] > mean[1], "the seal's leg is the arrival-side one")
    check(math.dist(face.a0, face.b0) >= V.SEAL_SIZE, "the seal's face holds SEAL_SIZE")
    cuts = [c for c in ts.cuts if c.block == SG.BLOCK_LEG_ARRIVAL and c.face == face.index]
    half = V.SEAL_SIZE / 2
    check(len(cuts) == 1 and cuts[0].z0 < SG.SEAL_Z - half and SG.SEAL_Z + half < cuts[0].z1,
          "the skin's cut surrounds the seal at %.0f" % SG.SEAL_Z)


def main():
    ctx = make_ctx()
    ts = SG.spec(ctx)
    print("INFO centre %s top %.3f" % (SG.centre(ctx), SG.top(ctx)))
    test_sections(ts)
    test_opening(ctx, ts)
    test_flush(ts)
    test_placement(ctx, ts)
    test_bands(ts)
    test_seal(ctx, ts)
    failed = RESULTS.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
