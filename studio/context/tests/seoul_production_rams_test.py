#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_rams.py on mock carriers and a mock ring with the real proportions:
Kit's travel read; each carrier's ring found, none refused; the ram beside its bar, its pin on the band's face and off the
strip's height; a side given up for one nearer a joint collar, none left refused; the line, fit and lengths over the
travel; a sleeve that can't stop short refused; the rows written (four parts per carrier in one chunk, Meta, finish, flags,
attributes, the existing chunk's name); and problems' verdicts. The real rows' sweep is
studio/context/tests/seoul_production_plan.py's. Prints a FAIL line per failed check and one DONE line, and exits nonzero on
a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_rams_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_rams as rams  # noqa: E402
import seoul_production_rig as rig  # noqa: E402

TOL = 1e-6
ROW_TOL = 1e-2
TRAVEL = 6.0       # a mock fall, the size the geometry here is drawn for
CARRIER_IN, CARRIER_OUT, CARRIER_Z, CARRIER_W, CARRIER_H = 66.667, 72.333, 106.333, 0.967, 1.133
RING = {"Id": "rigging.secondary_annulus.001", "Role": "secondary_annulus", "Material": rig.MATERIAL_STEEL_LIGHT,
        "Centre": (0.0, 0.0), "InnerR": 63.2, "OuterR": 68.0, "ZMin": 103.933, "ZMax": 107.833, "Segments": 41}
OTHER = dict(RING, Id="rigging.other_annulus.001", InnerR=87.5, OuterR=98.0)
STRIP_TOP = 106.48  # the LED strip's top on this ring
FINISH = {rig.MATERIAL_STEEL_LIGHT: "P:Stainless", rams.MATERIAL_TECHNICAL: "P:Hood"}
failures = []


def check(name, ok, detail=""):
    if not ok:
        failures.append(name)
        print("FAIL %s %s" % (name, detail))


def carrier(azimuth, n=1):
    t = math.radians(azimuth)
    u = (math.cos(t), math.sin(t))
    return {"Id": "rigging.central_pa_carrier.%03d" % n, "W": CARRIER_W, "H": CARRIER_H,
            "A": (CARRIER_IN * u[0], CARRIER_IN * u[1], CARRIER_Z), "B": (CARRIER_OUT * u[0], CARRIER_OUT * u[1], CARRIER_Z)}


def side_of(c, ram):
    a = c["A"]
    return ((ram.fixed[0] - a[0]) * ram.across[0] + (ram.fixed[1] - a[1]) * ram.across[1])


def test_basics():
    check("Kit's travel read", rams.kit_travel() > 0, repr(rams.kit_travel()))
    c = carrier(90)
    check("the carrier's ring", rams.carrier_ring(c, [OTHER, RING])["Id"] == RING["Id"])
    try:
        rams.carrier_ring(c, [OTHER])
        check("no ring refused", False)
    except ValueError:
        pass


def test_layout():
    for k in range(10):
        azimuth = 18 + 36 * k
        c = carrier(azimuth, k + 1)
        ram = rams.layout(c, RING, TRAVEL)
        expect_off = CARRIER_W / 2 + rams.SIDE_CLEAR + rams.SLEEVE_D / 2
        check("the ram beside its bar", abs(side_of(c, ram) - expect_off) <= TOL, repr(side_of(c, ram)))
        off_pin = (ram.pin[0] - c["A"][0]) * ram.across[0] + (ram.pin[1] - c["A"][1]) * ram.across[1]
        check("both pins on one plane beside the bar", abs(off_pin - expect_off) <= TOL, repr(off_pin))
        bottom = ram.pin[2] - rams.RING_H / 2
        check("the ring bracket over the strip", bottom > STRIP_TOP, repr(bottom))
        check("and under the band's top", ram.pin[2] + rams.RING_H / 2 < RING["ZMax"])
        for i in range(0, 61):
            d = TRAVEL * i / 60
            u, length = rams.span_at(ram, d)
            check("a unit line", abs(math.sqrt(sum(v * v for v in u)) - 1) <= TOL)
            pin = (ram.pin[0], ram.pin[1], ram.pin[2] - d)
            check("the line joins the pins", math.dist(rig._add(ram.fixed, u, length), pin) <= TOL)
            check("within least and most", ram.least - TOL <= length <= ram.most + TOL)
            inside, stop = rams.fit_at(ram, d)
            check("the rod in its sleeve", inside >= rams.ROD_OVERLAP - TOL, repr(inside))
            check("the rod short of the fixed pin", stop >= rams.ROD_STOP - TOL, repr(stop))
        parts = rams.parts_at(ram, TRAVEL)
        check("four parts", set(parts) == set(rig.RAM_COMPONENTS))
        still = rams.parts_at(ram, 0.0)
        check("the fixed bracket stays", parts[rig.RAM_FIXED_BRACKET] == still[rig.RAM_FIXED_BRACKET])
        check("the ring bracket falls", all(
            abs(p[2] - q[2] + TRAVEL) <= TOL for p, q in zip(parts[rig.RAM_RING_BRACKET], still[rig.RAM_RING_BRACKET])))


def test_sides():
    """Corners of the 41-gon lie at 8.78 degrees a piece: 17.56 is 0.44 degrees clockwise of a carrier at 18, so it keeps
    its first side, and 342.44 is as far the other way, so that carrier gives it up."""
    first = rams.layout(carrier(18), RING, TRAVEL)
    other = rams.layout(carrier(342), RING, TRAVEL)
    t18, t342 = math.radians(18), math.radians(342)
    check("a collar behind keeps the first side",
          first.across[0] * -math.sin(t18) + first.across[1] * math.cos(t18) > 0)
    check("a collar ahead takes the other side",
          other.across[0] * -math.sin(t342) + other.across[1] * math.cos(t342) < 0)
    wide = dict(RING, Segments=200)
    try:
        rams.layout(carrier(0), wide, TRAVEL)
        check("no side left refused", False)
    except ValueError:
        pass


def test_too_far():
    try:
        rams.layout(carrier(90), RING, 3 * TRAVEL)
        check("a sleeve that can't stop short refused", False)
    except ValueError:
        pass


def test_rows():
    rs = sr.RowWriter()
    frame = rs.model(rig.PLACEMENT, stream=sr.STREAM_DEFAULT)
    chunks = rig._Chunks(rs, frame)
    carriers = [carrier(18 + 36 * k, k + 1) for k in range(10)]
    report = {"writer": chunks, "frame": frame}
    tables = {rig.FINISH: FINISH, rig.RIG: {rig.RIG_RINGS: [RING], rig.RIG_PA: [{rig.PA_CARRIER: c} for c in carriers]}}
    rams.rows(rs, tables, report)
    t = rs.decoded()
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    check("one chunk, its name the PA chunk's", [name for _, name, _ in report["chunks"]] == [rig.CHUNK_PA],
          repr(report["chunks"]))
    check("every part in it", report["chunks"][0][2] == 4 * len(carriers) == len(t[sr.KEY_PARTS]))
    attrs = {}
    for part, name, value in t[sr.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    seen = {}
    for i, row in enumerate(t[sr.KEY_PARTS], 1):
        source, group, component, placement = t[sr.KEY_META][row[col["meta"]] - 1]
        seen.setdefault(source, []).append(component)
        check("Meta's group and placement", group == "rigging" and placement == rig.PLACEMENT)
        check("flags steel", row[col["flags"]] == rig.FLAGS_STEEL)
        want = FINISH[rig.MATERIAL_STEEL_LIGHT] if component == rig.RAM_ROD else FINISH[rams.MATERIAL_TECHNICAL]
        check("%s's finish" % component, row[col["finish"]] == want, repr(row[col["finish"]]))
        shape = sr.SHAPE_CYL if component in (rig.RAM_SLEEVE, rig.RAM_ROD) else sr.SHAPE_BOX
        check("%s's shape" % component, row[col["shape"]] == shape)
        have = attrs.get(i, {})
        if component in (rig.RAM_SLEEVE, rig.RAM_ROD):
            check("span and ring", have.get(rig.RAM_ATTR_RING) == RING["Id"] and have.get(rig.RAM_ATTR_SPAN, 0) > 0)
        elif component == rig.RAM_RING_BRACKET:
            check("ring only", have == {rig.RAM_ATTR_RING: RING["Id"]}, repr(have))
        else:
            check("no attributes", have == {}, repr(have))
        ram = rams.layout(next(c for c in carriers if c["Id"] == source), RING, TRAVEL)
        corners = sr.corners(row)
        built = rams.parts_at(ram, 0.0)[component]
        for k in range(3):
            check("%s's row as parts_at says" % component,
                  abs(min(p[k] for p in corners) - min(p[k] for p in built)) <= ROW_TOL
                  and abs(max(p[k] for p in corners) - max(p[k] for p in built)) <= ROW_TOL)
    check("each carrier's four", all(sorted(v) == sorted(rig.RAM_COMPONENTS) for v in seen.values())
          and sorted(seen) == sorted(c["Id"] for c in carriers))


def test_problems():
    fine = {(rig.RAM_ROD, rams.NEAR_BAND): (0.1, "a", 1.0), (rig.RAM_RING_BRACKET, rams.NEAR_SEAT): (-rams.SEAT_TOL, "a", 1.0)}
    check("clear and seated passes", rams.problems(fine) == [])
    check("touching fails", len(rams.problems({(rig.RAM_ROD, rams.NEAR_BAND): (0.0, "a", 1.0)})) == 1)
    deep = {(rig.RAM_RING_BRACKET, rams.NEAR_SEAT): (-2 * rams.SEAT_TOL, "a", 1.0)}
    check("a seat overlapping fails", len(rams.problems(deep)) == 1)


def main():
    test_basics()
    test_layout()
    test_sides()
    test_too_far()
    test_rows()
    test_problems()
    print("DONE seoul_production_rams: %d failed" % len(failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
