#!/usr/bin/env python3
"""SKY GATE's tip bearer under the roof's return (studio/context/seoul_towers_roof_brace.py): the channel over the warm
line's rows (one span, LINE_REVEAL clear, rows above the top or beside the beam left out), the beam's boxes with and
without a channel (a short stretch past it left open, a channel to the beam's bottom raising), the knee brace's cut
ends (each wedge square at its corner, its far points on the beam's underside and on the plate), the plates' four caps
one diameter in, bearer_of without a return, on another tower and without the line's rows (a NOTE), tip_line's band
row, and on the plan
core's real ctx a bearer on SKY GATE's nose facet with a line crossing it short of the tip: its geometry, plates and
channel
checks pass and build() lays part_count rows. Run from the repo root:
    python3 studio/context/tests/seoul_towers_roof_brace_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path
from types import SimpleNamespace

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_roof_dims as RD  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_brace as RB  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

FAILS = []
EPS = 1e-9
TIP_TOWER, TIP_FACET = "SkyGate", 1    # the user's: the bearer stands on SKY GATE's nose facet
TIP_DECK, TIP_OUT = 105.0, 29.0        # the stub return's deck line and its tip's distance out from the facet
TIP_SECTION = (RD.EDGE_W, RD.EDGE_H)
LINE_BACK = 1.5                        # the stub line crosses the beam this far short of the tip, at LINE_DEG to it
LINE_DEG, LINE_LEN = 45.0, 6.0


def report(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def strip(c, deg, length, w, z0, z1):
    """A line row: a plan rectangle centred on c, length along deg, w across, z0..z1."""
    a = math.radians(deg)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    return ([(c[0] + u[0] * i * length / 2 + v[0] * j * w / 2, c[1] + u[1] * i * length / 2 + v[1] * j * w / 2)
             for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], z0, z1)


def check_channel():
    foot, out, half, top = (0.0, 0.0), (1.0, 0.0), 1.5, 10.0
    across = strip((10.0, 0.0), 90.0, 6.0, RD.EDGE_LIGHT_W, top - RD.EDGE_LIGHT_T, top)
    above = strip((20.0, 0.0), 90.0, 6.0, RD.EDGE_LIGHT_W, top + 1.0, top + 2.0)
    beside = strip((5.0, 5.0), 0.0, 6.0, RD.EDGE_LIGHT_W, top - RD.EDGE_LIGHT_T, top)
    span, bottom = RB.channel_of(foot, out, half, top, [across, above, beside])
    want = (10.0 - RD.EDGE_LIGHT_W / 2 - RB.LINE_REVEAL, 10.0 + RD.EDGE_LIGHT_W / 2 + RB.LINE_REVEAL)
    report(span is not None and abs(span[0] - want[0]) < EPS and abs(span[1] - want[1]) < EPS
           and abs(bottom - (top - RD.EDGE_LIGHT_T - RB.LINE_REVEAL)) < EPS
           and RB.channel_of(foot, out, half, top, [above, beside]) == (None, None),
           f"channel_of: one span {span} LINE_REVEAL past a crossing row, its bottom {bottom}; rows above the top or "
           f"beside the beam left out")


def check_beam():
    foot, out = (0.0, 0.0), (1.0, 0.0)
    whole = RB._beam(foot, out, 0.0, 30.0, 3.0, 0.0, 8.0, None, None)
    mid = RB._beam(foot, out, 0.0, 30.0, 3.0, 0.0, 8.0, (10.0, 12.0), 7.5)
    late = RB._beam(foot, out, 0.0, 30.0, 3.0, 0.0, 8.0, (26.0, 28.0), 7.5)
    tops = sorted((round(RB._s(SimpleNamespace(foot=foot, out=out), b[RS.ENV_C]), 3), b[RS.ENV_S][0]) for b in mid[1:])
    report(len(whole) == 1 and len(mid) == 3 and len(late) == 2 and tops == [(5.0, 10.0), (21.0, 18.0)]
           and RS.box_z(mid[0]) == (0.0, 7.5) and all(RS.box_z(b) == (7.5, 8.0) for b in mid[1:])
           and raises(lambda: RB._beam(foot, out, 0.0, 30.0, 3.0, 0.0, 8.0, (10.0, 12.0), 0.0)),
           f"_beam: whole without a channel; a body and a cheek each side ({tops}); a stretch past the channel shorter "
           f"than the width left open; a channel to the bottom raises")


def check_brace():
    w = RD.TOWER_EDGE_W
    p0, p1, wedges, contact = RB._brace((0.0, 0.0), (1.0, 0.0), 0.0, 0.0, w)
    (top_k, top_a, top_b), (foot_k, foot_a, foot_b) = wedges
    square = all(abs(TR.dot(TR.sub(a, k), TR.sub(k, b))) < EPS for k, a, b in wedges)
    slope = math.degrees(math.atan2(p1[2] - p0[2], p1[0] - p0[0]))
    half = w / 2 / math.cos(math.radians(RB.BRACE_DEG))
    report(square and abs(top_a[2]) < EPS and abs(top_b[2]) < EPS and abs(foot_a[0]) < EPS and abs(foot_b[0]) < EPS
           and abs(slope - RB.BRACE_DEG) < EPS and top_k[2] < 0.0 and foot_k[0] > 0.0
           and abs(contact[1] - contact[0] - 2 * half) < EPS,
           f"_brace: each end wedge square at its corner, its far points on the underside and on the plate; the axis "
           f"{slope:.3f} degrees; its bearing {contact} on the plate")


def check_caps():
    d = RB._dims(RD)
    plate = {RS.ENV_C: (0.0, 0.0, 0.0), RS.ENV_S: (1.0, 5.0, 10.0), RS.ENV_YAW: 0.0}
    caps = RB._caps(plate, (1.0, 0.0), d)
    ys = sorted({round(c[1], 6) for c, _ in caps})
    zs = sorted({round(c[2], 6) for c, _ in caps})
    report(len(caps) == RD.NODE_BOLTS and ys == [-2.5 + RD.BOLT_CAP_D, 2.5 - RD.BOLT_CAP_D]
           and zs == [-5.0 + RD.BOLT_CAP_D, 5.0 - RD.BOLT_CAP_D]
           and all(abs(c[0] - (0.5 + RD.BOLT_CAP_H / 2)) < EPS for c, _ in caps),
           f"_caps: {len(caps)} caps one diameter in from the plate's sides, on its front face")


class Roof:
    """A stand-in roof: a return on SKY GATE's nose facet, the line crossing just past its tip."""
    dims = RD

    def __init__(self, tower, tip, key=TIP_TOWER):
        self.tower, self.tip, self.key = tower, tip, key

    def roof_return(self, ctx):
        return {RB.RET_TOWER: self.key, RB.RET_POINTS: [self.tip, self.tip], RB.RET_SECTION: TIP_SECTION}

    def roof_tip_line(self, ctx):
        under = TIP_DECK - TIP_SECTION[1]
        k, _, _, out = RB._facet(self.tower, self.tip, under)
        c = (self.tip[0] - out[0] * LINE_BACK, self.tip[1] - out[1] * LINE_BACK)
        deg = math.degrees(math.atan2(out[1], out[0])) + LINE_DEG
        return [strip(c, deg, LINE_LEN, RD.EDGE_LIGHT_W, under - RD.EDGE_LIGHT_T, under)]


class NoLine(Roof):
    roof_tip_line = None


def tip_on(ctx, tower):
    """The stub tip: TIP_OUT out from the middle of the nose facet's plain stretch at the beam's mid height."""
    z = TIP_DECK - TIP_SECTION[1] - RD.TOWER_EDGE_H / 2
    fb = RS.face_band(ctx, TIP_TOWER, ST.LOBBY_TOP, tower["top"])
    outline, edges = fb[RS.FB_OUTLINE_AT](z), fb[RS.FB_EDGES_AT](z)
    i = max((i for i, (k, d) in enumerate(edges) if k == TIP_FACET and d is not None and d <= 0.0),
            key=lambda i: math.dist(outline[i], outline[(i + 1) % len(outline)]))
    a, b = outline[i], outline[(i + 1) % len(outline)]
    nrm = RS.facet_normals(ST.envelope(tower, z))[TIP_FACET]
    return ((a[0] + b[0]) / 2 + nrm[0] * TIP_OUT, (a[1] + b[1]) / 2 + nrm[1] * TIP_OUT, TIP_DECK)


def check_bearer(ctx):
    tower = next(t for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in RS.TOWER_KEYS})
                 if t["key"] == TIP_TOWER)
    tip = tip_on(ctx, tower)
    ids = TR.HouseIds()
    none = RB.bearer_of(ctx, SimpleNamespace(), tower, ids)
    other = RB.bearer_of(ctx, Roof(tower, tip, key="Gust"), tower, ids)
    b, why = RB.bearer_of(ctx, NoLine(tower, tip), tower, ids)
    report(none == (None, None) and other == (None, None) and b is None and why is not None and "NOTE" in why,
           f"bearer_of: none without a return or on another tower; without the line's rows none, with a note ({why})")
    roof = Roof(tower, tip)
    b, why = RB.bearer_of(ctx, roof, tower, ids)
    report(b is not None and why is None and b.facet == TIP_FACET and b.channel is not None,
           f"bearer_of: SKY GATE's bearer {None if b is None else b.id} on facet {None if b is None else b.facet}, "
           f"its channel {None if b is None else b.channel}")
    if b is None:
        return
    ret = roof.roof_return(ctx)
    for ok, msg in (RB.check_geometry(b, ret), RB.check_plates(ctx, tower, b),
                    RB.check_channel(b, roof.roof_tip_line(ctx))):
        report(ok, msg)
    rows = ctx.rows()
    RB.build(rows, b, 0, rows.model("Probe"))
    report(rows.count() == RB.part_count(b), f"build: {rows.count()} rows (part_count {RB.part_count(b)})")
    floor = next(z for _, z in ST.floor_lines(tower) if z > ST.LOBBY_TOP + RD.TOWER_EDGE_H)
    report(raises(lambda: RB.bearer(tower, (tip[0], tip[1], floor + TIP_SECTION[1] + RD.TOWER_EDGE_H / 2),
                                    TIP_SECTION, [], RD)),
           f"bearer: a beam plate on the floor line at {floor} raises")
    band = SimpleNamespace(a=(0.0, 0.0, 5.0), b=(10.0, 0.0, 5.0), under=4.9, half_w=0.3, depth=0.2)
    poly, z0, z1 = RB._band_row(band)
    report(sorted(poly) == [(0.0, -0.3), (0.0, 0.3), (10.0, -0.3), (10.0, 0.3)] and (z0, z1) == (4.9, 4.9 + 0.2)
           and RB.tip_line(ctx, SimpleNamespace(), TIP_TOWER) is None,
           "tip_line: a line band as one row, half_w each side, its underside up its depth; none from a roof giving "
           "neither roof_tip_line nor an edge plan")


def main():
    check_channel()
    check_beam()
    check_brace()
    check_caps()
    check_bearer(PLAN["Ctx"](*PLAN["load_archive"]()[:2]))
    print("ALL PASS" if not FAILS else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
