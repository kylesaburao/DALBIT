#!/usr/bin/env python3
"""The blocking check towers.clear-stadium-envelope (studio/context/seoul_towers_stadium_checks.py), offline on a fake
stadium (a square drum and a flat-topped roof over it), a fake ring, rig envelope and fixture, and Towers rows written
through seoul_rows, and the lines judged against roof_accepted. Each check names the failure it catches. Run from
the repo root:
    python3 studio/context/tests/seoul_towers_stadium_checks_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_roof_dims as RD  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_stadium as STAD  # noqa: E402
import seoul_towers_stadium_checks as SC  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

# the fake stadium: a drum DRUM_HALF either side of the origin, a flat roof S at DECK over the square ROOF_HALF either
# side (skin SKIN, depth DEPTH), the drum's top DRUM_TOP; the seat band's top BAND
DRUM_HALF, ROOF_HALF, DECK, SKIN, DEPTH, DRUM_TOP, BAND = 100.0, 150.0, 120.0, 1.3, 16.0, 67.0, 105.0
# a ring (Production's Rig.Rings row) round the origin, under the roof; a rig envelope and a fixture outside the drum
RING = {"Id": "ring", "Centre": (0.0, 0.0), "InnerR": 60.0, "OuterR": 70.0, "ZMin": 90.0, "ZMax": 95.0,
        "Segments": 24}
ENVELOPE = (130.0, 0.0, 40.0, 10.0, 10.0, 80.0)   # centre x, y, z, size x, y, z
FIXTURE = ((-130.0, 0.0, 40.0), 2.0)              # centre, reach
SIZE = 4.0                                        # a probe row's side
OTHER = "probe"


def stadium():
    d, r = DRUM_HALF, ROOF_HALF
    return STAD.Stadium(((-d, -d), (d, -d), (d, d), (-d, d)), lambda x, y: abs(x) <= r and abs(y) <= r,
                        lambda x, y: DECK, SKIN, DEPTH, DRUM_TOP, 0.0, DECK + SKIN, (-r, -r, r, r))


def rig():
    x, y, z, sx, sy, sz = ENVELOPE
    pts = tuple((x + a * sx / 2, y + b * sy / 2, z + c * sz / 2) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1))
    env = SC.SOL.Solid(SR.SHAPE_BOX, SC.RIG_OWNER, 0, pts, SC.SOL._box3(pts))
    return SC.Rig(SC.ring_solids(RING, 0.0), [(env, RD.FIXTURE_CLEAR, lambda i: False)], [FIXTURE])


def run(rows_at):
    """The check's three lines on rows at (x, y, z, source, component), each a SIZE box."""
    rows = SR.RowWriter()
    model = rows.model(OTHER)
    for x, y, z, source, component in rows_at:
        rows.box(x, y, z, SIZE, SIZE, SIZE, finish=TV.FIN_FIN, meta=rows.meta(source, OTHER, component, OTHER),
                 model=model)
    return SC.check(LY.View(rows.tables()), stadium(), rig(), BAND, TV.SET)


def row(x, y, z, source=OTHER, component=OTHER):
    return (x, y, z, source, component)


def check_clear():
    """Catches a false FAIL: a row outside the drum under the roof's underside, clear of the ring, envelope and
    fixture, and one over the roof's top skin, pass every line."""
    under = DECK - DEPTH - SIZE
    got = run([row(120.0, 60.0, under), row(0.0, 0.0, DECK + SKIN + SIZE)])
    return all(ok for ok, _ in got), "rows clear of the stadium pass: %s" % [m for ok, m in got if not ok]


def check_volume():
    """Catches a row in the drum, or in the roof's slab outside the drum, passing; and a row whose every corner lies
    outside the drum but whose middle reaches in (a long row across the drum's corner) passing."""
    drum = run([row(0.0, 0.0, 20.0)])[0][0]
    slab = run([row(120.0, 60.0, DECK - DEPTH / 2)])[0][0]
    rows = SR.RowWriter()
    model = rows.model(OTHER)
    rows.box(DRUM_HALF + 0.5, DRUM_HALF + 0.5, 20.0, 40.0, 2.0, 2.0, -45.0, finish=TV.FIN_FIN,
             meta=rows.meta(OTHER, OTHER, OTHER, OTHER), model=model)
    view = LY.View(rows.tables())
    corners_out = all(STAD.depth_in(stadium(), p) <= 0 for p in view.corners(1))
    across = SC.check(view, stadium(), rig(), BAND, TV.SET)[0][0]
    return not drum and not slab and corners_out and not across, (
        "a row in the drum fails %s, in the roof's slab fails %s, across the drum's corner (its corners outside %s) "
        "fails %s" % (not drum, not slab, corners_out, not across))


def check_ring():
    """Catches a row nearer a ring than RING_CLEAR passing, and a row RING_CLEAR off it failing."""
    inner = run([row(65.0, 0.0, RING["ZMax"] + RD.RING_CLEAR / 2 + SIZE / 2)])[1][0]
    far = run([row(65.0, 0.0, RING["ZMax"] + RD.RING_CLEAR + SIZE / 2 + TV.SET)])[1][0]
    return not inner and far, (
        "a row half RING_CLEAR over the ring fails %s, one RING_CLEAR over passes %s" % (not inner, far))


def check_rig():
    """Catches a row nearer a rig envelope than its clearance, or nearer a fixture's sphere than FIXTURE_CLEAR,
    passing; an envelope's own skip ignored."""
    x, y, z, sx, _, _ = ENVELOPE
    near_env = run([row(x - sx / 2 - SIZE / 2 - RD.FIXTURE_CLEAR / 2, y, z)])[2][0]
    c, r = FIXTURE
    near_fx = run([row(c[0] + r + SIZE / 2 + RD.FIXTURE_CLEAR / 2, c[1], c[2])])[2][0]
    far = run([row(x - sx / 2 - SIZE / 2 - RD.FIXTURE_CLEAR - TV.SET, 0.0, z)])[2][0]
    return not near_env and not near_fx and far, (
        "a row half FIXTURE_CLEAR off the envelope fails %s, off the fixture fails %s, FIXTURE_CLEAR off passes %s"
        % (not near_env, not near_fx, far))


def check_seat_classes():
    """Catches the roof seat's classes (a shoe by its house role, a collar eave by its component) measured in the
    roof seat's band, or let off above it."""
    shoe = "house.skyscrapers.%s.001" % SEAT.SHOE_ROLE
    in_band = run([row(0.0, 0.0, BAND - SIZE, source=shoe), row(0.0, 0.0, BAND - SIZE, component=KCO.COMPONENT_EAVE)])
    above = run([row(0.0, 0.0, DECK - SIZE, source=shoe)])[0][0]
    return in_band[0][0] and not above and SC.seat_class(shoe, OTHER), (
        "a shoe and a collar eave in the drum within the seat band pass %s; a shoe above the band fails %s"
        % (in_band[0][0], not above))


def check_drum_passage():
    """Catches the drum passage (the lobby's joint roof and glazing, brief 64 item 21: it stays on the drum side)
    failing the volume line in the drum under the drum's top, or let off over it; another lobby role in the drum let
    off; the passage let off the rig line."""
    under = DRUM_TOP - SIZE
    passage = ["house.skyscrapers.%s.001" % role for role in SC.DRUM_PASSAGE_ROLES]
    in_drum = run([row(0.0, 0.0, under, source=src) for src in passage])[0][0]
    over = run([row(0.0, 0.0, DRUM_TOP + SIZE, source=passage[0])])[0][0]
    other = run([row(0.0, 0.0, under, source="house.skyscrapers.%s.001" % LY.ROLE["floor"])])[0][0]
    x, y, z, sx, _, _ = ENVELOPE
    rig_line = run([row(x - sx / 2 - SIZE / 2 - RD.FIXTURE_CLEAR / 2, y, z, source=passage[0])])[2][0]
    return in_drum and not over and not other and not rig_line, (
        "the drum passage in the drum under its top passes %s, over its top fails %s; a lobby floor there fails %s; "
        "the passage half FIXTURE_CLEAR off the envelope fails %s" % (in_drum, not over, not other, not rig_line))


def check_in_stadium():
    """Catches a rig envelope outside the stadium (beyond the drum's outer line and the roof's plan) measured, or one
    under the roof's plan outside the drum left out."""
    st = stadium()
    got = [SC.in_stadium(st, p) for p in ((0.0, 0.0), (ROOF_HALF - 1.0, 0.0), (ROOF_HALF + 1.0, 0.0))]
    return got == [True, True, False], "in the drum, under the roof's plan, past both: %s" % got


def check_judged():
    """Catches an accepted line (roof_accepted's SUITE_TOWERS entry, whole) still failing, or one with a changed figure
    or a passing line let through as ACCEPTED."""
    import roof_accepted as RA

    entry = next(e for e in RA.ENTRIES if RA.SUITE_TOWERS in e.suites)
    changed = entry.message.replace("-0.003", "-0.004")
    got = SC.judged([(False, entry.message), (False, changed), (True, OTHER)])
    want = [(True, "%s %s" % (RA.ACCEPTED_WORD, entry.message)), (False, changed), (True, OTHER)]
    return changed != entry.message and got == want, "the accepted line passes as ACCEPTED, a changed figure fails, " \
                                                      "a passing line is kept: %s" % (got == want)


def main():
    results = [check_clear(), check_volume(), check_ring(), check_rig(), check_seat_classes(), check_drum_passage(),
               check_in_stadium(), check_judged()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
