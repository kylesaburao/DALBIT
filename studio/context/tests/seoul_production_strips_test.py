#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_strips.py on mock rings (the archive's three ring proportions in
plan studs, Segments 48, 41 and 36, so the runs come out even and uneven) and a six-sector split of plan angles:
every piece in one run, one run per ring per sector, each run one arc in clockwise order, a split arc refused, the run
models under the group model under the rig, each strip part's show attributes (the run's id, samples 1..n in order),
finish, flags, name and Meta, each strip on its band's outer face and clear of the joint collars, the run's mid point,
and a strip broken round a PA carrier (strip_runs: the cut, a remnant dropped, a piece left no part refused; the written
halves sharing one sample, clear of the carrier). Parts are read back through RowWriter.part, corners and decoded.
Prints a FAIL line per failed check and one DONE line, and exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_strips_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
import seoul_production_strips as strips  # noqa: E402
import seoul_production_fixtures as fx  # noqa: E402

TOL = 1e-6
SECTORS = 6
failures = []
P = sr.FINISH_PALETTE
LED = P + "LedWhite"
FAMILY = "LedStrip"
GROUP = "ring"
RUN_ID = "house.rigging.led_strip.%03d"
COL = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def mock_rings():
    return [{"Id": "rigging.%s_annulus.001" % role, "Role": role, "Material": rig.MATERIAL_STEEL_LIGHT,
             "Centre": [10, -20], "InnerR": ri, "OuterR": ro, "ZMin": z0, "ZMax": z1, "Segments": n}
            for role, ri, ro, z0, z1, n in (("production", 87.5, 93.3, 105.0, 109.3, 48),
                                             ("secondary", 65.3, 68.0, 105.7, 107.8, 41),
                                             ("tertiary", 50.3, 52.3, 106.7, 108.5, 36))]


def sector(plan_deg):
    """Six equal sectors numbered clockwise from plan 180 degrees (the section's turn of the archive's)."""
    u = (180 - plan_deg) % 360
    return math.ceil(u / (360 / SECTORS)) if u > 0 else SECTORS


def tables(rings, pa=()):
    return {"Rig": {"Rings": rings, rig.RIG_PA: list(pa)}, "Finish": {strips.FINISH_LED: LED},
            "Names": {"Family": {strips.FAMILY_KEY: FAMILY}, "Group": {strips.GROUP_KEY: GROUP}}}


def check_runs(rings, runs):
    check("one run per ring per sector", len(runs) == len(rings) * SECTORS, str(len(runs)))
    for ring in rings:
        mine = [r for r in runs if r["Ring"] == ring["Id"]]
        check("sectors 1..6 in order " + ring["Id"], [r["Sector"] for r in mine] == list(range(1, SECTORS + 1)))
        pieces = sorted(k for r in mine for k in r["Pieces"])
        check("every piece in one run " + ring["Id"], pieces == list(range(ring["Segments"])))
        step = 360 / ring["Segments"]
        for r in mine:
            angles = [strips.piece_angle(ring, k) for k in r["Pieces"]]
            clockwise = all(abs((a - b) % 360 - step) <= TOL for a, b in zip(angles, angles[1:]))
            check("run clockwise %s sector %d" % (ring["Id"], r["Sector"]), clockwise, repr(r["Pieces"]))
            check("run in its sector %s sector %d" % (ring["Id"], r["Sector"]),
                  all(sector(a) == r["Sector"] for a in angles))
            start = strips.piece_angle(ring, r["Pieces"][0]) + step
            check("run starts at its counter-clockwise end %s sector %d" % (ring["Id"], r["Sector"]),
                  sector(start) != r["Sector"])
    counts = sorted({len(r["Pieces"]) for r in runs})
    check("even and uneven runs", counts == [6, 7, 8], repr(counts))


def check_split_refused(rings):
    try:
        strips.runs(rings[:1], lambda a: 1 if int(a // 30) % 2 == 0 else 2)
    except ValueError:
        return
    check("a split arc raises", False)


def written(rings, runs, pa=()):
    rs = sr.RowWriter()
    rig_model = rs.model("Rig")
    named = [dict(r, Id=RUN_ID % n, BindingKey="LedStrip%03d" % n) for n, r in enumerate(runs, 1)]
    show = strips.rows(rs, tables(rings, pa), rig_model, named)
    return rs, rig_model, named, show


def check_rows(rs, rig_model, named, show):
    models = rs.decoded()[sr.KEY_MODELS]
    led = [i for i, m in enumerate(models, 1) if m[0] == strips.GROUP_MODEL]
    check("one group model under the rig", len(led) == 1 and models[led[0] - 1][1] == rig_model)
    check("Show.Runs: Model and Run per run, in order",
          [set(s) for s in show] == [{"Model", "Run"}] * len(named) and [s["Run"] for s in show] ==
          [r["Id"] for r in named])
    check("run models under the group, named by BindingKey",
          all(models[s["Model"] - 1][0] == r["BindingKey"] and models[s["Model"] - 1][1] == led[0]
              for s, r in zip(show, named)))
    attrs = {}
    for part, name, value in rs.decoded()[sr.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    names = dict(rs.decoded()[sr.KEY_PART_NAMES])
    meta = rs.decoded()[sr.KEY_META]
    for s, r in zip(show, named):
        mine = [i for i in range(1, rs.count() + 1) if rs.part(i)[COL["model"]] == s["Model"]]
        check("a part per piece " + r["Id"], len(mine) == len(r["Pieces"]))
        check("ShowDomain is the run id " + r["Id"],
              all(attrs[i][sr.ATTR_SHOW_DOMAIN] == r["Id"] for i in mine))
        check("ShowSample 1..n in piece order " + r["Id"],
              [attrs[i][sr.ATTR_SHOW_SAMPLE] for i in mine] == list(range(1, len(r["Pieces"]) + 1)))
        check("finish, flags and name " + r["Id"],
              all(rs.part(i)[COL["finish"]] == LED and rs.part(i)[COL["flags"]] == strips.FLAGS_STRIP
                  and names[i] == strips.PART_STRIP for i in mine))
        check("Meta the run's " + r["Id"],
              all(meta[rs.part(i)[COL["meta"]] - 1] == [r["Id"], FAMILY, strips.PART_STRIP, GROUP] for i in mine))


def check_geometry(rs, rings, named, show):
    """Each strip touches its band (inner face on the band's outer face, centred on its mid height) and clears both
    joint collars by STRIP_END_GAP; the parts it is checked against are the rig's own."""
    by_id = {r["Id"]: r for r in rings}
    for s, r in zip(show, named):
        ring = by_id[r["Ring"]]
        pieces = rig.ring_pieces(ring)
        n = ring["Segments"]
        mine = [i for i in range(1, rs.count() + 1) if rs.part(i)[COL["model"]] == s["Model"]]
        ref = sr.RowWriter()
        for i, k in zip(mine, r["Pieces"]):
            frame = rig.ring_piece_parts(ring, pieces, k, P + "Fin")
            nxt = rig.ring_piece_parts(ring, pieces, (k + 1) % n, P + "Fin")
            band, collar_a, collar_b = (_write(ref, frame[0]), _write(ref, frame[1]), _write(ref, nxt[1]))
            strip = rs.part(i)
            gap = fx.mount_gap(strip, {"Kind": fx.MOUNT_BOX, "Corners": ref.corners(band)})
            check("strip touches its band %s piece %d" % (r["Id"], k), gap <= TOL, "%.4f" % gap)
            centre = [sum(q[j] for q in rs.corners(i)) / 8 for j in range(3)]
            inner = math.hypot(centre[0] - ring["Centre"][0], centre[1] - ring["Centre"][1]) - strips.STRIP_T / 2
            face = (ring["InnerR"] + ring["OuterR"]) / 2 * math.cos(math.pi / n) + (ring["OuterR"] - ring["InnerR"]) / 2
            check("strip's inner face on the band's outer face %s piece %d" % (r["Id"], k), abs(inner - face) <= TOL,
                  "%.4f vs %.4f" % (inner, face))
            check("strip at the band's mid height %s" % r["Id"],
                  abs(centre[2] - (ring["ZMin"] + ring["ZMax"]) / 2) <= TOL)
            for c in (collar_a, collar_b):
                clear = fx.mount_gap(strip, {"Kind": fx.MOUNT_BOX, "Corners": ref.corners(c)})
                check("strip clears the collar %s piece %d" % (r["Id"], k), clear >= strips.STRIP_END_GAP - TOL,
                      "%.4f" % clear)


def _write(rs, spec):
    """One of the rig's part specs into rs; its Parts index."""
    if spec[0] == rig.SPEC_MEMBER:
        _, shape, a, b, w, h, finish, flags = spec
        return rs.member(a[0], a[1], a[2], b[0], b[1], b[2], w, h, shape=shape, finish=finish, flags=flags, model=0)
    _, shape, c, s, yaw, pitch, finish, flags = spec
    return rs.box(c[0], c[1], c[2], s[0], s[1], s[2], yaw, pitch, finish=finish, flags=flags, model=0)


def check_run_point(rings, runs):
    by_id = {r["Id"]: r for r in rings}
    for r in runs:
        ring = by_id[r["Ring"]]
        point, angle = strips.run_point(ring, r["Pieces"])
        m = len(r["Pieces"])
        if m % 2 == 1:
            want, _ = strips.strip_centre(ring, r["Pieces"][m // 2])
            check("odd run's point is its middle strip's centre", math.dist(point, want) <= TOL)
        else:
            a = strips.piece_angle(ring, r["Pieces"][m // 2 - 1])
            b = strips.piece_angle(ring, r["Pieces"][m // 2])
            mid = b + ((a - b) % 360) / 2
            check("even run's point between its middle two strips", abs((angle - mid + 180) % 360 - 180) <= TOL,
                  "%.4f vs %.4f" % (angle, mid))
        r_point = math.hypot(point[0] - ring["Centre"][0], point[1] - ring["Centre"][1])
        t = math.radians(angle)
        along = (point[0] - ring["Centre"][0]) * math.cos(t) + (point[1] - ring["Centre"][1]) * math.sin(t)
        check("run point at its angle", abs(along - r_point) <= TOL)


CARRIER_W = 1.0   # a mock PA carrier's width and height, studs
CARRIER_H = 1.1


def carrier_row(ring, k, off=0.0, width=CARRIER_W, rise=0.0, r0=None, r1=None):
    """A Rig.Pa row whose Carrier runs radially through piece k's strip, off along the piece from its centre, rise above
    the strip's height, from radius r0 to r1 (by default from inside the band to past the strip)."""
    (cx, cy, z), _ = strips.strip_centre(ring, k)
    t = math.radians(strips.piece_angle(ring, k))
    o, u, v = ring["Centre"], (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
    r_mid = math.hypot(cx - o[0], cy - o[1])
    r0 = r_mid - 2 if r0 is None else r0
    r1 = r_mid + 3 if r1 is None else r1
    at = lambda r: [o[0] + r * u[0] + off * v[0], o[1] + r * u[1] + off * v[1], z + rise]
    return {rig.PA_CARRIER: {"Id": "rigging.central_pa_carrier.001", "A": at(r0), "B": at(r1), "W": width,
                             "H": CARRIER_H}}


def corners_of(row):
    return rig.carrier_corners(row[rig.PA_CARRIER])


def check_strip_runs(ring):
    k = 3
    length = strips.strip_size(ring)[0]
    whole = [strips.strip_centre(ring, k)[0], length]
    got = strips.strip_runs(ring, k, [])
    check("no carrier: strip_centre and strip_size's one part", got == [tuple(whole)], repr(got))
    crossed = [corners_of(carrier_row(ring, k))]
    got = strips.strip_runs(ring, k, crossed)
    check("a carrier splits the strip in two", len(got) == 2, repr(got))
    gap = length - sum(n for _, n in got)
    want = CARRIER_W + 2 * strips.STRIP_BREAK_CLEAR
    check("the gap is the carrier's span plus STRIP_BREAK_CLEAR each side", abs(gap - want) <= TOL, "%.4f" % gap)
    check("the halves on the strip's line and height",
          all(abs(c[2] - whole[0][2]) <= TOL
              and abs(math.dist(c, whole[0]) - (length - n) / 2) <= TOL for c, n in got), repr(got))
    check("another piece keeps its one part", strips.strip_runs(ring, k + 1, crossed)
          == [(strips.strip_centre(ring, k + 1)[0], length)])
    over = [corners_of(carrier_row(ring, k, rise=strips.STRIP_H / 2 + CARRIER_H / 2 + TOL))]
    check("a carrier over the strip leaves it whole", len(strips.strip_runs(ring, k, over)) == 1)
    r_mid = math.hypot(whole[0][0] - ring["Centre"][0], whole[0][1] - ring["Centre"][1])
    short = [corners_of(carrier_row(ring, k, r0=r_mid - 3, r1=r_mid - strips.STRIP_T / 2 - TOL))]
    check("a carrier stopping short of the strip leaves it whole", len(strips.strip_runs(ring, k, short)) == 1)
    end = length / 2 - CARRIER_W / 2 - strips.STRIP_BREAK_CLEAR - strips.STRIP_MIN_RUN / 2
    got = strips.strip_runs(ring, k, [corners_of(carrier_row(ring, k, off=end))])
    check("a remnant under STRIP_MIN_RUN is dropped", len(got) == 1, repr(got))
    try:
        strips.strip_runs(ring, k, [corners_of(carrier_row(ring, k, width=2 * length))])
    except ValueError:
        return
    check("a piece left no part raises", False)


def check_broken_rows(rings, runs):
    """A broken piece's parts are in one run model with one sample; the other samples keep one part; nothing touches
    the carrier; and what the fixture rows read doesn't change."""
    ring = rings[1]
    target = next(r for r in runs if r["Ring"] == ring["Id"] and len(r["Pieces"]) % 2 == 1)
    place = len(target["Pieces"]) // 2 + 1
    k = target["Pieces"][place - 1]
    before = (strips.strip_size(ring), strips.run_point(ring, target["Pieces"]))
    pa = [carrier_row(ring, k)]
    rs, _, named, show = written(rings, runs, pa)
    run = next(r for r in named if r["Ring"] == target["Ring"] and r["Sector"] == target["Sector"])
    model = show[named.index(run)]["Model"]
    mine = [i for i in range(1, rs.count() + 1) if rs.part(i)[COL["model"]] == model]
    attrs = {}
    for part, name, value in rs.decoded()[sr.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    samples = [attrs[i][sr.ATTR_SHOW_SAMPLE] for i in mine]
    want = sorted(list(range(1, len(target["Pieces"]) + 1)) + [place])
    check("the broken sample has two parts, the rest one", sorted(samples) == want, repr(samples))
    check("both halves carry the run's domain", all(attrs[i][sr.ATTR_SHOW_DOMAIN] == run["Id"] for i in mine))
    check("one more part in all", rs.count() == sum(r["Segments"] for r in rings) + 1, str(rs.count()))
    corners = corners_of(pa[0])
    gaps = [fx.mount_gap(rs.part(i), {"Kind": fx.MOUNT_BOX, "Corners": corners}) for i in mine]
    check("no strip part touches the carrier", min(gaps) > 0, "%.4f" % min(gaps))
    check("the halves stand STRIP_BREAK_CLEAR off the carrier",
          abs(min(gaps) - strips.STRIP_BREAK_CLEAR) <= 2 * TOL + 2 * 10 ** -3, "%.4f" % min(gaps))
    check("strip_size and run_point don't read the carriers",
          before == (strips.strip_size(ring), strips.run_point(ring, target["Pieces"])))


def main():
    rings = mock_rings()
    runs = strips.runs(rings, sector)
    check_runs(rings, runs)
    check_split_refused(rings)
    rs, rig_model, named, show = written(rings, runs)
    check_rows(rs, rig_model, named, show)
    check_geometry(rs, rings, named, show)
    check_run_point(rings, runs)
    check_strip_runs(rings[1])
    check_broken_rows(rings, runs)
    print("DONE seoul_production_strips: %d failed; %d runs, %d strip parts" % (len(failures), len(runs), rs.count()))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
