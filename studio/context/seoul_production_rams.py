#!/usr/bin/env python3
"""The PA carriers' linear rams (brief 46 item 81): the stadium's ring falls Kit.ShowVenues.hanmadang.Ripple.Travel, each
PA carrier slants, and a ram beside each carrier shows the speakers' mount joined at every height. Pure Python 3, stdlib
only. Studs and plan points (x, y, z) throughout.

API
    kit_travel() -> Ripple.Travel, read from Kit.luau: the most a ring falls.
    carrier_ring(carrier, rings) -> the ring row whose band holds the carrier row's inner end A; ValueError with none.
    layout(carrier, ring, travel) -> Ram: one ram's geometry at rest (the fields below); ValueError when no side of the
        carrier leaves its ring bracket RING_COLLAR_CLEAR off a joint collar, or the sleeve can't stop short of the
        ring bracket.
    span_at(ram, d) -> (unit vector from the fixed pin to the ring pin, their distance) with the ring fallen d.
    parts_at(ram, d) -> {rig's RAM_* component: its part's corners} with the ring fallen d (a round part by its bounding
        box, as seoul_rows.corners gives it).
    fit_at(ram, d) -> (how far the rod runs inside the sleeve, how far its inner end stands off the fixed pin).
    rows(rs, tables, report): writes every carrier's four parts into the chunk rig.CHUNK_PA of report (rig.rows' report),
        and refreshes report's chunks.
    sweep(prod, decoded, step) -> {(component, neighbour): (least gap, carrier id, d)}: every ram part against its
        neighbours over d in 0..travel at step, on the section's decoded rows. Each gap is the separating-axis gap, a
        lower bound on the distance. Neighbours: NEAR_MODULE (the hang's top module, its parts), NEAR_HANGER, NEAR_CARRIER
        (slanted at d), NEAR_BAND (every part of the ring but what NEAR_SEAT takes), NEAR_STRIP (the ring's LED strip
        parts, broken round the carrier), NEAR_CROSS (each near member, its ring end at d, its other end at each of
        CROSS_SHARES of travel).
        NEAR_SEAT: the ring bracket's band part and the fixed bracket's carrier, which it touches on purpose.
    problems(gaps) -> [text]: every non-seat gap at or under 0, and every seat overlapping past SEAT_TOL.

The Ram (fields): carrier_id, ring_id; fixed, the pin in the fixed bracket, on the carrier's still end; pin, the ring
pin in the ring bracket, at rest; along, the carrier's plan unit vector inner end to outer; across, the plan unit vector
from the carrier to the ram; yaw, the carrier's plan yaw; face_yaw, the plan yaw of the band piece's outward normal;
bracket_mid, the fixed bracket's centre; bracket_w, its size across; sleeve, rod, their lengths; least, most, the pins'
least and greatest distance over the ring's travel; rest, their distance at rest.

What it builds, for one carrier
- A fixed bracket, seated flat on the carrier's side at its still outer end, beside the PA hanger, holding a sleeve's end
  at the pin `fixed`. The carrier only pitches about that end, so its side stays in one plane and the bracket's seat holds
  at every drop. Not moved by the client.
- A ring bracket on the band's outer face, above the LED strip and off the joint collars, holding a rod's end at the pin
  `pin`. It rides with the ring.
- A sleeve from `fixed` and a rod from `pin`, on the line between the two pins and clear of the carrier's side by
  SIDE_CLEAR. As the ring falls, that line turns and lengthens: the sleeve turns about `fixed`, the rod turns and slides
  with `pin`. Neither changes size. The rod's length leaves ROD_STOP to the fixed pin at the pins' least distance, the
  sleeve's leaves ROD_OVERLAP of rod inside at their greatest.
Parts: rig's RAM_* components in one Meta each, source id the carrier's id, flags steel, all in chunk rig.CHUNK_PA. Finish:
the Finish table's MATERIAL_TECHNICAL (matte black) for the sleeve and brackets, rig.MATERIAL_STEEL_LIGHT (stainless) for
the rod. The sleeve and rod carry rig.RAM_ATTR_SPAN, the pins' rest distance (so the client finds the far pin from a part
alone), and they and the ring bracket rig.RAM_ATTR_RING, the ring's id.

The suite: python3 studio/context/tests/seoul_production_rams_test.py
"""
import math
import os
import re
import sys
from collections import namedtuple

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402
import seoul_production_fixtures as fx  # noqa: E402
import seoul_production_rig as rig  # noqa: E402

KIT_TRAVEL = "Travel"              # Kit.ShowVenues.hanmadang.Ripple's key of the ring's fall
MATERIAL_TECHNICAL = "technical"   # the Finish table's matte black

SLEEVE_D = 0.4                     # the sleeve's diameter
ROD_D = 0.22                       # the rod's diameter
SIDE_CLEAR = 0.1                   # the clear gap between the carrier's side and the sleeve and ring bracket
FIXED_BACK = 0.35                  # the fixed pin's reach in from the carrier's still end
FIXED_DROP = 0.13                  # and below its centre line
FIXED_RUN = 0.6                    # the fixed bracket's size along the carrier
FIXED_H = 0.6                      # and up
FIXED_PROUD = 0.06                 # its reach past the sleeve's far side
RING_REACH = 0.5                   # the ring bracket's reach out from the band's face
RING_W = SLEEVE_D                  # its width along the face
RING_H = 0.5                       # its height
RING_TOP_INSET = 0.2               # its top's drop below the band's top
RING_COLLAR_CLEAR = 0.1            # the least gap along the face from the ring bracket to a joint collar
ROD_OVERLAP = 0.4                  # the least run of rod left inside the sleeve
ROD_STOP = 0.25                    # the least the rod's inner end stands off the fixed pin
SLEEVE_END_CLEAR = 0.1             # the least gap from the sleeve's end to the ring bracket's bounding circle
SIDES = (1, -1)                    # the carrier's sides, tried in this order (+1: counter-clockwise round the ring)

NEAR_MODULE, NEAR_HANGER, NEAR_CARRIER, NEAR_BAND, NEAR_STRIP, NEAR_CROSS, NEAR_SEAT = (
    "top module", "PA hanger", "carrier", "band", "strip", "cross member", "seat")
NEAR_DEGREES = 12.0                # plan degrees either side of a carrier that sweep looks at
CROSS_SHARES = (0.0, 0.5, 1.0)     # the shares of the travel a cross member's other end is taken at
SEAT_TOL = 0.01                    # how far a seat may overlap or stand off: the rows' rounding
FACE_TOL = 0.01                    # how far past a ring's outer radius a cross member's trimmed end still counts as on it

Ram = namedtuple("Ram", ("carrier_id", "ring_id", "fixed", "pin", "along", "across", "yaw", "face_yaw", "bracket_mid",
                         "bracket_w", "sleeve", "rod", "least", "most", "rest"))


def kit_travel():
    """The module docstring's kit_travel: exactly one assignment in Kit.luau."""
    found = re.findall(r"^\s*%s = (-?[0-9.]+)," % KIT_TRAVEL, fx._kit_text(), re.M)
    if len(found) != 1:
        raise ValueError("seoul_production_rams: Kit.luau assigns %s %d times, expected once" % (KIT_TRAVEL, len(found)))
    return float(found[0])


def carrier_ring(carrier, rings):
    """The module docstring's carrier_ring."""
    a = carrier["A"]
    for ring in rings:
        c = ring["Centre"]
        if ring["InnerR"] <= math.hypot(a[0] - c[0], a[1] - c[1]) <= ring["OuterR"]:
            return ring
    raise ValueError("seoul_production_rams: no ring's band holds carrier %s's inner end" % carrier["Id"])


def _face_hit(ring, start, along):
    """Where the plan line from start along `along` meets the ring's outer faces: (distance along it, the piece's outward
    plan normal angle in degrees, the point's offset along the piece from its middle, the piece's half length)."""
    c, n = ring["Centre"], ring["Segments"]
    mid = (ring["InnerR"] + ring["OuterR"]) / 2
    apothem = mid * math.cos(math.pi / n) + (ring["OuterR"] - ring["InnerR"]) / 2
    half = mid * math.sin(math.pi / n)
    for k in range(n):
        angle = rig.RING_PHASE + (k + 0.5) * rig.FULL_TURN / n
        t = math.radians(angle)
        nx, ny = math.cos(t), math.sin(t)
        facing = along[0] * nx + along[1] * ny
        if facing <= 0:
            continue
        run = (apothem - (start[0] - c[0]) * nx - (start[1] - c[1]) * ny) / facing
        x, y = start[0] + run * along[0] - c[0], start[1] + run * along[1] - c[1]
        offset = -x * ny + y * nx
        if abs(offset) <= apothem * math.tan(math.pi / n):
            return run, angle, offset, half
    raise ValueError("seoul_production_rams: the line from %r meets no face of ring %s" % (start, ring["Id"]))


def _place_side(carrier, ring, along, sign):
    """One side's ring pin: (pin, face yaw, the gap along the face to the nearer joint collar)."""
    a = carrier["A"]
    off = carrier["W"] / 2 + SIDE_CLEAR + SLEEVE_D / 2
    start = (a[0] - along[1] * sign * off, a[1] + along[0] * sign * off)
    run, angle, offset, half = _face_hit(ring, start, along)
    t = math.radians(angle)
    reach = RING_REACH / 2 / (along[0] * math.cos(t) + along[1] * math.sin(t))
    z = ring["ZMax"] - RING_TOP_INSET - RING_H / 2
    pin = (start[0] + (run + reach) * along[0], start[1] + (run + reach) * along[1], z)
    return pin, angle, half - abs(offset) - RING_W / 2 - rig.collar_reach(ring)


def layout(carrier, ring, travel):
    """The module docstring's layout."""
    a, b = carrier["A"], carrier["B"]
    run = math.hypot(b[0] - a[0], b[1] - a[1])
    along = ((b[0] - a[0]) / run, (b[1] - a[1]) / run)
    for sign in SIDES:
        pin, face_yaw, collar_gap = _place_side(carrier, ring, along, sign)
        if collar_gap >= RING_COLLAR_CLEAR:
            break
    else:
        raise ValueError("seoul_production_rams: carrier %s's ring bracket meets a collar on either side" % carrier["Id"])
    across = (-along[1] * sign, along[0] * sign)
    off = carrier["W"] / 2 + SIDE_CLEAR + SLEEVE_D / 2
    fixed = (b[0] - along[0] * FIXED_BACK + across[0] * off, b[1] - along[1] * FIXED_BACK + across[1] * off,
             b[2] - FIXED_DROP)
    plan = math.hypot(pin[0] - fixed[0], pin[1] - fixed[1])
    rise = pin[2] - fixed[2]
    rest = math.hypot(plan, rise)
    most = max(rest, math.hypot(plan, rise - travel))
    least = plan if 0 <= rise <= travel else min(rest, math.hypot(plan, rise - travel))
    rod = least - ROD_STOP
    sleeve = most + ROD_OVERLAP - rod
    if sleeve > least - math.hypot(RING_REACH, RING_H) / 2 - SLEEVE_END_CLEAR:
        raise ValueError("seoul_production_rams: carrier %s's sleeve of %.3f can't stop short of its ring bracket at "
                         "%.3f" % (carrier["Id"], sleeve, least))
    inner = carrier["W"] / 2
    outer = off + SLEEVE_D / 2 + FIXED_PROUD
    width = outer - inner
    mid = (inner + outer) / 2 - off
    bracket_mid = (fixed[0] + across[0] * mid, fixed[1] + across[1] * mid, fixed[2])
    return Ram(carrier["Id"], ring["Id"], fixed, pin, along, across, math.degrees(math.atan2(along[1], along[0])),
               face_yaw, bracket_mid, width, sleeve, rod, least, most, rest)


def span_at(ram, d):
    """The module docstring's span_at."""
    dx, dy = ram.pin[0] - ram.fixed[0], ram.pin[1] - ram.fixed[1]
    dz = ram.pin[2] - d - ram.fixed[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    return (dx / length, dy / length, dz / length), length


def _along_box(centre, unit, length, w, h):
    return rig._member_corners(rig._add(centre, unit, -length / 2), rig._add(centre, unit, length / 2), w, h)


def _unit_of(yaw):
    t = math.radians(yaw)
    return (math.cos(t), math.sin(t), 0.0)


def parts_at(ram, d):
    """The module docstring's parts_at."""
    u, _ = span_at(ram, d)
    pin = (ram.pin[0], ram.pin[1], ram.pin[2] - d)
    return {
        rig.RAM_FIXED_BRACKET: _along_box(ram.bracket_mid, _unit_of(ram.yaw), FIXED_RUN, ram.bracket_w, FIXED_H),
        rig.RAM_SLEEVE: rig._member_corners(ram.fixed, rig._add(ram.fixed, u, ram.sleeve), SLEEVE_D, SLEEVE_D),
        rig.RAM_ROD: rig._member_corners(rig._add(pin, u, -ram.rod), pin, ROD_D, ROD_D),
        rig.RAM_RING_BRACKET: _along_box(pin, _unit_of(ram.face_yaw), RING_REACH, RING_W, RING_H),
    }


def fit_at(ram, d):
    """The module docstring's fit_at."""
    _, length = span_at(ram, d)
    return ram.sleeve - (length - ram.rod), length - ram.rod


def _write_ram(chunks, ram, fins):
    """One ram's four parts in one chunk."""
    body, polished = fins
    u, _ = span_at(ram, 0.0)
    chunks.room(rig.CHUNK_PA, len(rig.RAM_COMPONENTS))
    specs = {
        rig.RAM_FIXED_BRACKET: rig._spec(sr.SHAPE_BOX, ram.bracket_mid, (FIXED_RUN, ram.bracket_w, FIXED_H), ram.yaw,
                                         finish=body, flags=rig.FLAGS_STEEL),
        rig.RAM_SLEEVE: rig._member_spec(ram.fixed, rig._add(ram.fixed, u, ram.sleeve), SLEEVE_D, SLEEVE_D, finish=body,
                                         shape=sr.SHAPE_CYL),
        rig.RAM_ROD: rig._member_spec(rig._add(ram.pin, u, -ram.rod), ram.pin, ROD_D, ROD_D, finish=polished,
                                      shape=sr.SHAPE_CYL),
        rig.RAM_RING_BRACKET: rig._spec(sr.SHAPE_BOX, ram.pin, (RING_REACH, RING_W, RING_H), ram.face_yaw, finish=body,
                                        flags=rig.FLAGS_STEEL),
    }
    written = {}
    for component in rig.RAM_COMPONENTS:
        written[component] = chunks.write(rig.CHUNK_PA, ram.carrier_id, [specs[component]], component=component)[0]
    return written


def rows(rs, tables, report):
    """The module docstring's rows."""
    finish = tables[rig.FINISH]
    fins = finish[MATERIAL_TECHNICAL], finish[rig.MATERIAL_STEEL_LIGHT]
    travel = kit_travel()
    chunks = report["writer"]
    for hang in tables[rig.RIG][rig.RIG_PA]:
        carrier = hang[rig.PA_CARRIER]
        ring = carrier_ring(carrier, tables[rig.RIG][rig.RIG_RINGS])
        ram = layout(carrier, ring, travel)
        written = _write_ram(chunks, ram, fins)
        for component in (rig.RAM_SLEEVE, rig.RAM_ROD):
            rs.attr(written[component], rig.RAM_ATTR_SPAN, ram.rest)
            rs.attr(written[component], rig.RAM_ATTR_RING, ram.ring_id)
        rs.attr(written[rig.RAM_RING_BRACKET], rig.RAM_ATTR_RING, ram.ring_id)
    report["chunks"] = [(m, name, rs.parts_in(m)) for m, name in chunks.listed]


# ------------------------------------------------------------------------------------------------ the sweep
def _aabb(corners):
    return (min(p[0] for p in corners), min(p[1] for p in corners), min(p[2] for p in corners),
            max(p[0] for p in corners), max(p[1] for p in corners), max(p[2] for p in corners))


def _aabb_gap(a, b):
    gx = max(a[0] - b[3], b[0] - a[3])
    gy = max(a[1] - b[4], b[1] - a[4])
    gz = max(a[2] - b[5], b[2] - a[5])
    return math.sqrt(max(gx, 0.0) ** 2 + max(gy, 0.0) ** 2 + max(gz, 0.0) ** 2)


def _lowered(corners, d):
    return [(p[0], p[1], p[2] - d) for p in corners]


def _near(corners, centre, ram):
    """Whether a part's middle lies within NEAR_DEGREES of the carrier about the ring's centre."""
    x = sum(p[0] for p in corners) / len(corners) - centre[0]
    y = sum(p[1] for p in corners) / len(corners) - centre[1]
    want = math.atan2(ram.along[1], ram.along[0])
    off = abs((math.atan2(y, x) - want + math.pi) % (2 * math.pi) - math.pi)
    return math.degrees(off) <= NEAR_DEGREES


def _by_source(decoded):
    """{Meta source id: [each of its parts' corners]}, the rams' own parts left out."""
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    meta = decoded[sr.KEY_META]
    out = {}
    for row in decoded[sr.KEY_PARTS]:
        m = row[col["meta"]]
        if m > 0 and meta[m - 1][2] not in rig.RAM_COMPONENTS:
            out.setdefault(meta[m - 1][0], []).append(sr.corners(row))
    return out


def _strips_of(prod, decoded, ring_id):
    """Every LED strip part's corners on the ring."""
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    mounts = {f["Id"]: f["Mount"] for f in prod["Fixtures"]}
    models = {r["Model"] for r in prod["Show"]["Runs"] if mounts[r["Run"]] == ring_id}
    return [sr.corners(row) for row in decoded[sr.KEY_PARTS] if row[col["model"]] in models]


def _still(by_source, hang):
    """[(neighbour, corners)] that never move: the hang's hanger and its top module's parts."""
    out = [(NEAR_HANGER, c) for c in by_source[hang[rig.PA_HANGER]["Id"]]]
    out += [(NEAR_MODULE, c) for c in by_source[hang["Modules"][0]["Id"]]]
    return [(label, c, _aabb(c)) for label, c in out]


def _cross_near(prod, ring, ram):
    """The cross members near the carrier, ring end first: [(ring end, other end, w, h)]."""
    centre, out = ring["Centre"], []
    for row in prod["Rig"][rig.RIG_CROSS]:
        a, b = tuple(row["A"]), tuple(row["B"])
        if math.hypot(b[0] - centre[0], b[1] - centre[1]) < math.hypot(a[0] - centre[0], a[1] - centre[1]):
            a, b = b, a
        if math.hypot(a[0] - centre[0], a[1] - centre[1]) <= ring["OuterR"] + FACE_TOL and _near([a], centre, ram):
            out.append((a, b, row["W"], row["H"]))
    return out


def _movers(d, travel, carrier, bands, strips, crosses):
    """[(neighbour, corners)] at the drop d."""
    a, b = carrier["A"], carrier["B"]
    fallen = (a[0], a[1], a[2] - d)
    out = [(NEAR_CARRIER, rig._member_corners(fallen, b, carrier["W"], carrier["H"]))]
    out += [(NEAR_BAND, _lowered(c, d)) for c in bands]
    out += [(NEAR_STRIP, _lowered(c, d)) for c in strips]
    for end, other, w, h in crosses:
        low = (end[0], end[1], end[2] - d)
        for share in CROSS_SHARES:
            far = (other[0], other[1], other[2] - share * travel)
            out.append((NEAR_CROSS, rig._member_corners(low, far, w, h)))
    return out


def _is_seat(component, label):
    return (component, label) in ((rig.RAM_FIXED_BRACKET, NEAR_CARRIER), (rig.RAM_RING_BRACKET, NEAR_BAND))


def _measure(gaps, component, corners, box, label, other, other_box, where):
    """The gap of one pair into gaps; a seat band part touching goes under NEAR_SEAT."""
    key = (component, label)
    found = gaps.get(key)
    if not _is_seat(component, label) and found is not None and _aabb_gap(box, other_box) >= found[0]:
        return
    gap = fx._separation(corners, other)
    if _is_seat(component, label) and gap <= SEAT_TOL:
        key = (component, NEAR_SEAT)
        found = gaps.get(key)
    if found is None or gap < found[0]:
        gaps[key] = (gap, where[0], where[1])


def sweep(prod, decoded, step):
    """The module docstring's sweep."""
    travel = kit_travel()
    by_source = _by_source(decoded)
    gaps = {}
    count = int(round(travel / step))
    for hang in prod["Rig"][rig.RIG_PA]:
        carrier = hang[rig.PA_CARRIER]
        ring = carrier_ring(carrier, prod["Rig"][rig.RIG_RINGS])
        ram = layout(carrier, ring, travel)
        bands = [c for c in by_source[ring["Id"]] if _near(c, ring["Centre"], ram)]
        strips = [c for c in _strips_of(prod, decoded, ring["Id"]) if _near(c, ring["Centre"], ram)]
        crosses = _cross_near(prod, ring, ram)
        still = _still(by_source, hang)
        for i in range(count + 1):
            d = travel * i / count
            moved = [(label, c, _aabb(c)) for label, c in _movers(d, travel, carrier, bands, strips, crosses)]
            for component, corners in parts_at(ram, d).items():
                box = _aabb(corners)
                for label, other, other_box in still + moved:
                    _measure(gaps, component, corners, box, label, other, other_box, (ram.carrier_id, d))
    return gaps


def problems(gaps):
    """The module docstring's problems."""
    out = []
    for (component, label), (gap, carrier_id, d) in sorted(gaps.items()):
        bad = gap < -SEAT_TOL if label == NEAR_SEAT else gap <= 0
        if bad:
            out.append("%s against %s: %.4f at carrier %s, d %.2f" % (component, label, gap, carrier_id, d))
    return out
