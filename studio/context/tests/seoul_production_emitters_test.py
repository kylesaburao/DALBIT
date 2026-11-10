#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_emitters.py on made-up rings and members: a ring's spacing, facing
and numbering order, the masts' grid phase, group keys, member footprints, a footprint's azimuths inside a band, the free
windows of a turn (one crossing azimuth 0 cut there), the ring gaps' bands, windows and heights, the windows clear of
every member as an annular sector (exact: a member inside, across a window's radial side, across an arc, holding
the whole window, and windows past a quarter turn), the deck's free slots, a side of an axis and a rising lens's lowest
tilt (and, the lens moving with the tilt, the least on a grid, rounded up), a polygon's gap to a segment, the stage
point and the stands' band. Prints a FAIL line per failure and one DONE line, and exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_emitters_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_production_emitters as em  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

TOL = 1e-6
CENTRE = (100.0, -50.0)
failures = []


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def near(a, b, tol=TOL):
    return abs(a - b) <= tol


def test_ring():
    out = em.ring(CENTRE, 10.0, 3.0, 350.0, 4, em.OUTWARD, 35)
    check("ring: count", len(out) == 4)
    check("ring: counter-clockwise from the first, wrapped", [round(e["Azimuth"], 6) for e in out]
          == [350.0, 80.0, 170.0, 260.0])
    p = out[1]["Position"]
    check("ring: on its radius and height", near(math.hypot(p[0] - CENTRE[0], p[1] - CENTRE[1]), 10.0) and p[2] == 3.0)
    check("ring: outward yaw is the azimuth", near(out[1]["Yaw"], 80.0) and out[1]["Tilt"] == 35)
    inward = em.ring(CENTRE, 10.0, 0.0, 10.0, 2, em.INWARD, 0)
    check("ring: inward yaw is half a turn on", near(inward[0]["Yaw"], 190.0) and near(inward[1]["Yaw"], 10.0))


def test_grid():
    check("grid_phase: the grid's phase", near(em.grid_phase([15.0, 45.0, 75.0, 345.0], 12, 1e-3), 15.0))
    check("grid_phase: a point within tol stays on it", near(em.grid_phase([15.0, 45.0005], 12, 1e-3), 15.0))
    try:
        em.grid_phase([15.0, 50.0], 12, 1e-3)
        check("grid_phase: an off-grid azimuth raises", False)
    except ValueError:
        pass
    check("group_key: the set's name in lower case and the group's number", em.group_key("Edge", 4) == "edge.4")


def test_slots():
    out = em.at_azimuths(CENTRE, 10.0, 3.0, [370.0, 90.0], em.OUTWARD, 40)
    check("at_azimuths: one per azimuth, in order, wrapped", [round(e["Azimuth"], 6) for e in out] == [10.0, 90.0])
    p = out[1]["Position"]
    check("at_azimuths: on its radius, facing out", near(p[0], CENTRE[0]) and near(p[1], CENTRE[1] + 10.0)
          and near(out[1]["Yaw"], 90.0) and out[1]["Tilt"] == 40)
    free = em.free_slots(36.0, 180.0, [(180.0, 18.0), (0.0, 18.0)])
    check("free_slots: the grid through the phase less each span's slot", free == [36.0, 72.0, 108.0, 144.0, 216.0,
                                                                                  252.0, 288.0, 324.0], "%r" % free)
    for half in (21.0, 24.0):
        wide = em.free_slots(36.0, 180.0, [(180.0, half), (0.0, half)])
        check("free_slots: a wider span (half %g) that reaches no other slot's centre takes no more" % half,
              wide == free, "%r" % wide)
    edge = em.free_slots(36.0, 180.0, [(180.0, 36.0)])
    check("free_slots: a slot on a span's end is in the span", 144.0 not in edge and 216.0 not in edge, "%r" % edge)
    try:
        em.free_slots(35.0, 0.0, [])
        check("free_slots: a step that doesn't divide the turn raises", False)
    except ValueError:
        pass
    check("side: counter-clockwise from a0 to a1 is 1, the rest 2", em.side(216.0, 180.0, 0.0) == 1
          and em.side(36.0, 180.0, 0.0) == 2 and em.side(180.0, 180.0, 0.0) == 1)
    check("lowest_tilt: the radial line to the plane at the edge", near(em.lowest_tilt(30.0, 13.0, 35.0, 18.0), 45.0))
    try:
        em.lowest_tilt(35.0, 13.0, 30.0, 18.0)
        check("lowest_tilt: an edge inside the lens raises", False)
    except ValueError:
        pass


def test_footprints():
    level = em.member_footprint(dict(A=(0.0, 0.0, 5.0), B=(10.0, 0.0, 5.0), W=1.0, H=2.0))
    xs, ys = [p[0] for p in level], [p[1] for p in level]
    check("member_footprint: a level member A to B, W wide", near(min(xs), 0) and near(max(xs), 10)
          and near(min(ys), -0.5) and near(max(ys), 0.5))
    hung = em.member_footprint(dict(A=(3.0, 4.0, 9.0), B=(3.0, 4.0, 1.0), W=1.0, H=1.0))
    half = math.hypot(1.0, 1.0) / 2
    check("member_footprint: a hanging member's square holds its section turned", near(max(p[0] for p in hung), 3 + half))
    unit = em.unit_footprint(dict(Position=(0.0, 0.0, 0.0), Yaw=90.0), (4.0, 2.0, 1.0))
    check("unit_footprint: x along the yaw", near(max(p[1] for p in unit), 2.0) and near(max(p[0] for p in unit), 1.0))


def test_extent_and_windows():
    box = geom.rect(CENTRE[0] + 15.0, CENTRE[1], 2.0, 2.0, 0.0)
    lo, hi = em.angular_extent(box, CENTRE, 10.0, 20.0)
    want = math.degrees(math.atan2(1.0, 14.0))
    check("angular_extent: across zero, widest at the band's inner side", near(lo, 360 - want, 1e-6)
          and near(hi - lo, 2 * want, 1e-6), "%r" % ((lo, hi),))
    check("angular_extent: outside the band", em.angular_extent(box, CENTRE, 30.0, 40.0) is None)
    crossing = geom.rect(CENTRE[0], CENTRE[1] + 15.0, 1.0, 40.0, 0.0)
    lo, hi = em.angular_extent(crossing, CENTRE, 10.0, 12.0)
    check("angular_extent: a member through the band, no vertex in it", near((lo + hi) / 2, 90.0, 1e-6)
          and near(hi - lo, 2 * math.degrees(math.asin(0.5 / 10.0)), 1e-6))
    windows = em.free_windows([(350.0, 370.0), (90.0, 100.0)])
    check("free_windows: a block across 0 cut there", windows == [(10.0, 90.0), (100.0, 350.0)], "%r" % windows)
    check("free_windows: none blocked is the whole turn", em.free_windows([]) == [(0.0, 360.0)])


def _rings():
    def ring_row(inner, outer, zmin, zmax):
        return dict(Centre=CENTRE, InnerR=inner, OuterR=outer, ZMin=zmin, ZMax=zmax)
    return [ring_row(40.0, 50.0, 100.0, 108.0), ring_row(20.0, 25.0, 101.0, 106.0), ring_row(25.0, 30.0, 99.0, 107.0)]


def test_gaps():
    rings = _rings()
    a = math.radians(45.0)
    member = dict(Id="m", A=(CENTRE[0] + 30 * math.cos(a), CENTRE[1] + 30 * math.sin(a), 105.0),
                  B=(CENTRE[0] + 40 * math.cos(a), CENTRE[1] + 40 * math.sin(a), 105.0), W=1.0, H=1.0)
    hanger = dict(Id="h", A=(CENTRE[0] + 45.0, CENTRE[1], 150.0), B=(CENTRE[0] + 45.0, CENTRE[1], 108.0), W=1.0,
                  H=1.0)
    gaps = em.ring_gaps(rings, [member, hanger], 6.0)
    check("ring_gaps: only the band between two rings (touching rings leave none)",
          {(g["InnerR"], g["OuterR"]) for g in gaps} == {(30.0, 40.0)}, "%r" % gaps)
    check("ring_gaps: the member cuts the band in two windows", len(gaps) == 2)
    check("ring_gaps: Built the higher top, Lowest the travel under it",
          all(g["Z"]["Built"] == 108.0 and g["Z"]["Lowest"] == 102.0 for g in gaps))
    check("ring_gaps: windows inside one turn", all(0 <= g["From"] < g["To"] <= 360 for g in gaps))
    feet = [em.member_footprint(member), em.member_footprint(hanger)]
    for g in gaps:
        hit = [f for f in feet if em.sector_overlaps(CENTRE, g["InnerR"], g["OuterR"], g["From"], g["To"], f)]
        check("ring_gaps: window %.2f..%.2f clear of every member" % (g["From"], g["To"]), not hit)
    check("sector_overlaps: a window over the member overlaps it",
          em.sector_overlaps(CENTRE, 30.0, 40.0, 40.0, 50.0, feet[0]))


def _box_at(r, deg, w, h):
    """A w x h box (w along the radius) centred at radius r and azimuth deg about CENTRE."""
    a = math.radians(deg)
    return geom.rect(CENTRE[0] + r * math.cos(a), CENTRE[1] + r * math.sin(a), w, h, deg)


def test_sector_overlaps():
    over = em.sector_overlaps
    check("sector_overlaps: a box inside the window", over(CENTRE, 30.0, 40.0, 10.0, 50.0, _box_at(35.0, 30.0, 2, 2)))
    check("sector_overlaps: a box across the window's radial side", over(CENTRE, 30.0, 40.0, 30.0, 50.0,
                                                                          _box_at(35.0, 30.0, 2, 2)))
    check("sector_overlaps: a box across the outer arc, no vertex in the window",
          over(CENTRE, 30.0, 40.0, 0.0, 60.0, _box_at(40.0, 30.0, 0.5, 30.0)))
    check("sector_overlaps: a box holding the whole window", over(CENTRE, 30.0, 31.0, 29.0, 31.0,
                                                                  _box_at(30.5, 30.0, 10, 10)))
    check("sector_overlaps: a box outside the band", not over(CENTRE, 30.0, 40.0, 10.0, 50.0,
                                                              _box_at(45.0, 30.0, 2, 2)))
    check("sector_overlaps: a box outside the azimuths", not over(CENTRE, 30.0, 40.0, 10.0, 50.0,
                                                                  _box_at(35.0, 90.0, 2, 2)))
    check("sector_overlaps: a box in the band's corner beyond the arc's tangents",
          not over(CENTRE, 30.0, 40.0, 0.0, 90.0, _box_at(40.0 * math.sqrt(2), 45.0, 1, 1)))
    check("sector_overlaps: a box touching the outer arc from outside", not over(CENTRE, 30.0, 40.0, 10.0, 50.0,
                                                                                _box_at(41.0, 30.0, 2, 2)))
    check("sector_overlaps: a box touching the radial side from outside",
          not over(CENTRE, 30.0, 40.0, 0.0, 30.0, geom.rect(CENTRE[0] + 35.0, CENTRE[1] - 1.0, 2, 2, 0.0)))
    check("sector_overlaps: a window past a half turn", over(CENTRE, 30.0, 40.0, 10.0, 350.0,
                                                             _box_at(35.0, 200.0, 2, 2))
          and not over(CENTRE, 30.0, 40.0, 10.0, 350.0, _box_at(35.0, 0.0, 2, 2)))


def test_misc():
    box = geom.rect(0.0, 0.0, 2.0, 2.0, 0.0)
    check("segment_gap: apart", near(em.segment_gap(box, (3.0, -5.0), (3.0, 5.0)), 2.0))
    check("segment_gap: a segment through it, no end inside", em.segment_gap(box, (-5.0, 0.0), (5.0, 0.0)) == 0.0)
    check("segment_gap: an end inside", em.segment_gap(box, (0.0, 0.0), (5.0, 5.0)) == 0.0)
    check("stage_z: midway from the plane to the lowest underside at the trough",
          near(em.stage_z(16.0, _rings(), 6.0), (16.0 + 99.0 - 6.0) / 2))
    band = em.stands(220.0, 250.0, 30.0, 67.0)
    check("stands: the wall out to the glazing, the roof's top to the drum's", band == dict(
        InnerR=220.0, OuterR=250.0, ZMin=30.0, ZMax=67.0), "%r" % band)
    for args in ((250.0, 220.0, 30.0, 67.0), (220.0, 250.0, 67.0, 30.0)):
        try:
            em.stands(*args)
            refused = False
        except ValueError:
            refused = True
        check("stands: an inverted band %r is refused" % (args,), refused)
    check("share_between", near(em.share_between(10.0, 20.0, 0.25), 12.5))
    check("azimuth", near(em.azimuth(CENTRE, (CENTRE[0], CENTRE[1] - 1)), 270.0))


def test_lowest_on_grid():
    def falling(fixed, slope):  # a lens that rises as it tilts up: its tilt to the plane falls, through fixed
        return lambda t: fixed - slope * (t - fixed)
    off_grid = falling(10.00032, 0.25)  # nearest rounding gives 10.000, whose beam falls under the plane
    for start in (10.0, 0.0, 20.0):
        got = em.lowest_on_grid(off_grid, start, 3)
        check("lowest_on_grid: rounds up from start %g" % start, got == 10.001, repr(got))
    got = em.lowest_on_grid(falling(12.0, 0.5), 30.0, 3)
    check("lowest_on_grid: a tilt on the grid is itself", got == 12.0, repr(got))
    got = em.lowest_on_grid(falling(5.04, 0.25), 5.0, 1)
    check("lowest_on_grid: places", got == 5.1, repr(got))


test_ring()
test_grid()
test_slots()
test_footprints()
test_extent_and_windows()
test_gaps()
test_sector_overlaps()
test_misc()
test_lowest_on_grid()
print("DONE seoul_production_emitters: %d failed" % len(failures))
sys.exit(1 if failures else 0)
