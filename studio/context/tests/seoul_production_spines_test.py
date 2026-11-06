#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_spines.py on a mock truss and rings (the archive's proportions,
plan studs): the axis from the inner end, a seat point's distance and offset, the beam seat (a beam's drum-facing
face within its z band), the outline seat (the truss's section meets a square tower's face; no seat when the face
lies past the truss's end), the trim (the outer face at the seat, the end vertical inside it by the reach, the inner
end, ids, counts and z kept, every point's offset kept), the level spine (Line at mid height, Hang on the lower
chord, its seat), the ring hangers under a level spine (the production ring's plumb from the inner end with the
archive id and reach, the inner rings' raking from it, each ending in its ring's band) and under a rising curve (all
plumb, each top on the curve), three curves meeting at one crown (each production hanger its own bearing's archive id),
and inside / on_line. Prints a FAIL line per failed check and one DONE line; exits
nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_spines_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_spines as sp  # noqa: E402

TOL = 1e-6
failures = []
CENTRE = (0.0, 0.0)
LO, HI = 117.7, 129.7          # the mock truss's chords' z
INNER_R, OUTER_R = 93.3, 270.0  # its inner and outer ends' plan radius, along +x
PANELS = 3
HOUSE_ID = "house.rigging.ring_hanger.%03d"
PRODUCTION = "production_annulus"


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def beam(i, a, b, w, h):
    return {"Id": i, "A": a, "B": b, "W": w, "H": h}


def mock_truss():
    """A truss along plan +x from r INNER_R to OUTER_R, its outer end first as the archive's: PANELS panels."""
    step = (OUTER_R - INNER_R) / PANELS
    xs = [OUTER_R - k * step for k in range(PANELS + 1)]
    return {"Azimuth": 90,
            "Chords": [beam("c.001", (OUTER_R, 0, LO), (INNER_R, 0, LO), 2.8, 3.2),
                       beam("c.002", (OUTER_R, 0, HI), (INNER_R, 0, HI), 2.8, 3.2)],
            "Verticals": [beam("v.%03d" % k, (x, 0, LO), (x, 0, HI), 0.8, 0.8) for k, x in enumerate(xs)],
            "Diagonals": [beam("d.%03d" % k, (xs[k], 0, LO), (xs[k + 1], 0, HI), 0.6, 0.6) for k in range(PANELS)]}


def mock_rings():
    return [{"Id": "ring.%s" % role, "Role": role, "Centre": CENTRE, "InnerR": ri, "OuterR": ro, "ZMin": z0, "ZMax": z1}
            for role, ri, ro, z0, z1 in ((PRODUCTION, 87.5, INNER_R, 105.0, 109.3),
                                         ("secondary_annulus", 65.3, 68.0, 105.7, 107.8),
                                         ("tertiary_annulus", 50.3, 52.3, 106.7, 108.5))]


ENGAGE = 0.3
ARCHIVE = [beam("rigging.primary_hanger.001", (INNER_R, 0, LO), (INNER_R, 0, 109.3 - ENGAGE), 1.2, 1.2)]


def square(x0, half):
    """A square tower's outline, its drum-side face at plan x x0, CCW."""
    return [(x0, -half), (x0 + 2 * half, -half), (x0 + 2 * half, half), (x0, half)]


def check_axis_and_seats():
    t = mock_truss()
    ax = sp.axis(t, CENTRE)
    check("axis inner end", math.dist(ax.inner, (INNER_R, 0)) <= TOL, repr(ax.inner))
    check("axis out", math.dist(ax.out, (1, 0)) <= TOL and abs(ax.length - (OUTER_R - INNER_R)) <= TOL)
    s, off = sp.seat_along(t, CENTRE, (200.0, 3.0, 120.0))
    check("seat_along", abs(s - (200.0 - INNER_R)) <= TOL and abs(off - 3.0) <= TOL, "%r %r" % (s, off))
    face = 250.0
    s = sp.outline_seat(t, CENTRE, lambda z: [square(face, 50.0)], (LO, HI))
    check("no seat inside its own outer face's reach past the chords", sp.outline_seat(
        t, CENTRE, lambda z: [square(OUTER_R + 2 * sp.reach(t, CENTRE), 50.0)], (LO,)) is None)
    check("outline seat at the face", s is not None and abs(s - (face - INNER_R)) <= TOL, repr(s))
    # a face turned against the axis: the section's near side meets it first
    tilted = [(face, -50.0), (face + 100, -50.0), (face + 100, 50.0), (face + 10, 50.0)]
    half = sp.depth(t)[4]
    s = sp.outline_seat(t, CENTRE, lambda z: [tilted], (LO,))
    x_hit = face + 10 * (-half + 50.0) / 100.0
    check("outline seat where the section first meets a slanted face", s is not None
          and abs(s - (x_hit - INNER_R)) <= 1e-6, "%r vs %r" % (s, x_hit - INNER_R))
    check("no seat past the truss's end", sp.outline_seat(t, CENTRE, lambda z: [square(OUTER_R + 10, 50.0)], (LO,))
          is None)


def check_beam_seat():
    """A beam across the truss whose z band holds its mid height seats it on the beam's drum-facing face (its envelope's
    near side, flanges included); one above the truss doesn't."""
    t = mock_truss()
    x, w, h = 250.0, 8.3, 9.3
    mid = (LO + HI) / 2
    across = beam("b.001", (x, -50.0, mid), (x, 50.0, mid), w, h)
    face = x - (w / 2 + sp.rig.FLANGE_OUT)
    s = sp.beam_seat(t, CENTRE, [across])
    check("beam seat on its drum-facing face", s is not None and abs(s - (face - INNER_R)) <= 1e-6, repr(s))
    high = beam("b.002", (x, -50.0, HI + h), (x, 50.0, HI + h), w, h)
    check("no beam seat when the beam's band misses the truss's mid height", sp.beam_seat(t, CENTRE, [high]) is None)


def check_trim():
    t = mock_truss()
    s = 140.0
    cut = sp.trim(t, CENTRE, s)
    check("trim leaves the row", t == mock_truss())
    ax = sp.axis(cut, CENTRE)
    check("trimmed inner end kept", math.dist(ax.inner, (INNER_R, 0)) <= TOL)
    check("trimmed outer face at s", abs(sp.outer_face(cut, CENTRE) - s) <= TOL, repr(sp.outer_face(cut, CENTRE)))
    half_vertical = t["Verticals"][0]["W"] / 2
    check("the reach is the end vertical's half width", abs(sp.reach(t, CENTRE) - half_vertical) <= TOL,
          repr(sp.reach(t, CENTRE)))
    for key in sp.TRUSS_KEYS:
        check("trim keeps ids and counts " + key, [m["Id"] for m in cut[key]] == [m["Id"] for m in t[key]])
        check("trim keeps z " + key, all(m["A"][2] == o["A"][2] and m["B"][2] == o["B"][2]
                                         for m, o in zip(cut[key], t[key])))
    outer = max(v["A"][0] for v in cut["Verticals"])
    check("the end vertical inside the face by the reach", abs(outer - (INNER_R + s - half_vertical)) <= TOL,
          repr(outer))


def check_hangers_level():
    t = sp.trim(mock_truss(), CENTRE, 140.0)
    seat = (INNER_R + 140.0, 0.0, (LO + HI) / 2)
    check("level spine Line from the seat", math.dist(sp.level_spine(t, CENTRE, sp.SEAT_END, seat)[sp.SPINE_LINE][0],
                                                      seat) <= TOL)
    spine = sp.level_spine(t, CENTRE, sp.SEAT_END, seat)
    check("level spine seat", spine[sp.SPINE_SEAT] == seat)
    check("level spine Line at mid height", all(abs(p[2] - (LO + HI) / 2) <= TOL for p in spine[sp.SPINE_LINE]))
    check("level spine Hang on the lower chord, outer end first",
          all(abs(p[2] - LO) <= TOL for p in spine[sp.SPINE_HANG]) and spine[sp.SPINE_HANG][0][0] > INNER_R)
    rings = mock_rings()
    hangers = sp.ring_hangers(rings, [spine], ARCHIVE, PRODUCTION, HOUSE_ID)
    check("a hanger per ring per spine", len(hangers) == len(rings), str(len(hangers)))
    prod = hangers[0]
    check("the production hanger reproduces the archive's", prod["Id"] == ARCHIVE[0]["Id"]
          and math.dist(prod["A"], ARCHIVE[0]["A"]) <= TOL and math.dist(prod["B"], ARCHIVE[0]["B"]) <= TOL,
          repr(prod))
    check("house ids for the inner rings", [h["Id"] for h in hangers[1:]] == [HOUSE_ID % 1, HOUSE_ID % 2])
    for h, ring in zip(hangers, rings):
        r = math.hypot(h["B"][0], h["B"][1])
        check("hanger ends in its ring's band " + ring["Id"], ring["InnerR"] - TOL <= r <= ring["OuterR"] + TOL
              and ring["ZMin"] <= h["B"][2] <= ring["ZMax"], repr(h["B"]))
        check("hanger top on the spine " + ring["Id"], sp.on_line(h["A"], spine[sp.SPINE_HANG]) <= TOL)
    check("inner rings' hangers rake from the inner end", all(math.dist(h["A"], (INNER_R, 0, LO)) <= TOL
                                                              for h in hangers[1:]))


CURVE_DEPTH = 6.0    # check_hangers_curve's spine section's depth


def check_hangers_curve():
    # a rising curve from a seat at r 250, z 120 to the crown over the centre at z 220
    pts = [(250.0 - k * 25.0, 0.0, 120.0 + 100.0 * k / 10) for k in range(11)]
    spine = sp.curve_spine(90, pts, (4.0, CURVE_DEPTH), sp.SEAT_ROOF)
    hangers = sp.ring_hangers(mock_rings(), [spine], ARCHIVE, PRODUCTION, HOUSE_ID)
    for h, ring in zip(hangers, mock_rings()):
        mid = (ring["InnerR"] + ring["OuterR"]) / 2
        check("curve hanger plumb over the band's mid radius " + ring["Id"],
              abs(h["A"][0] - h["B"][0]) <= TOL and abs(h["A"][0] - mid) <= 1e-6, repr(h))
        saddle = h[sp.HANGER_SADDLE]
        soffit = [(p[0], p[1], p[2] - CURVE_DEPTH / 2) for p in pts]
        check("curve hanger's saddle seated on the soffit " + ring["Id"], sp.on_line(saddle[sp.SADDLE_SEAT], soffit) <= 1e-6)
        check("curve hanger's saddle under the soffit, flat on the hanger's top, upright uphill " + ring["Id"],
              _saddle_fits(saddle, h, soffit), repr(saddle))
        check("curve hanger foot in the ring " + ring["Id"], abs(h["B"][2] - (ring["ZMax"] - ENGAGE)) <= TOL)


def check_hangers_crown():
    """Three curves meeting at one crown, as the roof's do: each production hanger takes the archive id at its own
    spine's bearing, whichever order the archive lists them."""
    crown = (0.0, 0.0, 220.0)
    bearings = (90.0, 210.0, 330.0)
    mid = (mock_rings()[0]["InnerR"] + mock_rings()[0]["OuterR"]) / 2

    def at(bearing, r):
        t = math.radians(bearing)
        return r * math.cos(t), r * math.sin(t)

    spines = []
    for bearing in bearings:
        pts = [at(bearing, 250.0 - k * 25.0) + (120.0 + 100.0 * k / 10,) for k in range(10)] + [crown]
        spines.append(sp.curve_spine(bearing, pts, (4.0, 6.0), sp.SEAT_ROOF))
    listed = list(reversed(bearings))
    foot = 109.3 - ENGAGE
    archive = [beam("rigging.primary_hanger.%03d" % (n + 1), at(b, mid) + (LO,), at(b, mid) + (foot,), 1.2, 1.2)
               for n, b in enumerate(listed)]
    want = {b: a["Id"] for b, a in zip(listed, archive)}
    hangers = sp.ring_hangers(mock_rings(), spines, archive, PRODUCTION, HOUSE_ID)
    got = [h["Id"] for h in hangers[:len(spines)]]
    check("the production hangers take their own bearing's archive id", got == [want[b] for b in bearings], repr(got))
    check("the others are house ids, none repeated", [h["Id"] for h in hangers[len(spines):]]
          == [HOUSE_ID % n for n in range(1, 2 * len(spines) + 1)])


def _saddle_fits(saddle, h, soffit):
    """The wedge's corners: its lowest flat on the hanger's top, its sloped top on the soffit's line within tolerance."""
    corners = sr.corners([sr.SHAPE_WEDGE, *saddle[sp.SADDLE_C], *saddle[sp.SADDLE_SIZE], *saddle[sp.SADDLE_ANGLES], "", 0,
                          "", 0])
    low = min(c[2] for c in corners)
    flat = sorted(c[2] for c in corners)[:4]
    on_top = abs(low - h["A"][2]) <= 1e-9 and max(flat) - low <= 1e-9
    top = [c for c in corners if c[2] > low + 1e-9]
    under = all(_soffit_at(soffit, c) - c[2] >= -1e-9 and _soffit_at(soffit, c) - c[2] <= 2 * sp.SADDLE_SET for c in top)
    return len(top) == 2 and on_top and under


def _soffit_at(soffit, c):
    """A rising straight soffit's z at a point's radius (check_hangers_curve's curve runs along x)."""
    a, b = soffit[0], soffit[-1]
    return a[2] + (b[2] - a[2]) * (c[0] - a[0]) / (b[0] - a[0])


def check_geometry():
    sq = square(0.0, 1.0)
    check("inside a square", sp.inside((1.0, 0.0), sq))
    check("on the edge isn't inside", not sp.inside((0.0, 0.0), sq))
    check("outside a square", not sp.inside((-1.0, 0.0), sq))
    check("on_line", abs(sp.on_line((1.0, 1.0, 0.0), [(0, 0, 0), (2, 0, 0)]) - 1.0) <= TOL)


def main():
    check_axis_and_seats()
    check_beam_seat()
    check_trim()
    check_hangers_level()
    check_hangers_curve()
    check_hangers_crown()
    check_geometry()
    print("DONE seoul_production_spines: %d failed" % len(failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
