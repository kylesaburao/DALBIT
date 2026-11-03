#!/usr/bin/env python3
"""The stadium rig's LED white strips as Seoul part rows (brief 42, answer 63): show-driven strips on the outer face of
the three rings, steadily lit by their Neon finish until the stadium's show runs. Pure Python 3, stdlib only; s3's
seoul_production.py partitions the runs and seoul_production_rows.py writes them after the fixtures.

A run is one ring's arc within one rig sector: the ring pieces whose mid azimuth falls in that sector, one strip part
per piece, in clockwise plan order from the run's counter-clockwise end (sample 1). Each run is the stadium Room
module's architecture domain: its strip parts carry the domain id and their sample number as attributes.

API
    piece_angle(ring, k) -> plan degrees of ring piece k's mid about the ring's centre (the pieces are
        seoul_production_rig.ring_pieces', k rising counter-clockwise).
    runs(rings, sector_of_angle) -> [{Ring, Sector, Pieces}] in ring order, then by sector: Ring the ring's id, Sector
        what sector_of_angle(piece_angle) gives its pieces, Pieces the piece indices clockwise from the run's start.
        Raises ValueError when a sector's pieces on a ring aren't one contiguous arc.
    strip_size(ring) -> (length along the piece, thickness out from the band's face, height): one strip part's size.
    strip_centre(ring, k) -> ((x, y, z), yaw): strip k's centre on the band's outer face and its plan yaw (the piece's).
    run_point(ring, pieces) -> ((x, y, z), plan degrees): the run's mid point on the strips' centre line (the middle
        strip's centre, or for an even count the corner where the middle two strips' lines meet) and its plan angle
        about the ring's centre.
    rows(rs, tables, rig_model, runs) -> [{Model, Run}]
        rs a seoul_rows.RowWriter; tables the section's Production tables (reads Rig.Rings, Finish and Names.Family and
        Names.Group); rig_model the show rig's Models index; runs [{Id, Ring, Pieces, BindingKey}]. Writes the group
        model GROUP_MODEL under the rig and one model per run named by its BindingKey, holding one strip part per
        piece with PartAttrs ATTR_SHOW_DOMAIN = the run's Id and ATTR_SHOW_SAMPLE = the piece's 1-based place in
        Pieces. Returns each run's Models index and id, in runs' order (Production.Show.Runs).

What it builds: a box per piece, STRIP_T thick, STRIP_H tall at the band's mid height, its inner face on the band's
outer face, stopping STRIP_END_GAP short of the joint collar at each end (seoul_production_rig.collar_reach). Finish
the Finish table's FINISH_LED key, flags "d" and "n"; no Light instances. Meta: the run's id, the LedStrip family, the
part's role PART_STRIP and the Ring group, as the fixtures' units.

The suite: python3 studio/context/tests/seoul_production_strips_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402
import seoul_production_rig as rig  # noqa: E402

GROUP_MODEL = "led"            # the runs' group model under the show rig
PART_STRIP = "Strip"           # every strip part's name and Meta component
FINISH_LED = "led_strip"       # the Finish table's key for the LED white strips
FAMILY_KEY = "LedStrip"        # Names.Family's key of the strips' family
GROUP_KEY = "Ring"             # Names.Group's key of the strips' group

STRIP_T = 0.2                  # studs: the strip's thickness out from the band's outer face
STRIP_H = 0.4                  # studs: its height, centred on the band's mid height
STRIP_END_GAP = 0.2            # studs: the clear gap between a strip's end and the joint collar

FLAGS_STRIP = sr.FLAG_DECOR + sr.FLAG_NO_SHADOW
FULL_TURN = 360.0
QUARTER_TURN = 90.0


def _ring(ring):
    """A ring row -> (id, (cx, cy), inner r, outer r, z min, z max, segments)."""
    c = ring["Centre"]
    return ring["Id"], (c[0], c[1]), ring["InnerR"], ring["OuterR"], ring["ZMin"], ring["ZMax"], ring["Segments"]


def piece_angle(ring, k):
    """Plan degrees of piece k's mid about the ring's centre."""
    n = _ring(ring)[6]
    return rig.RING_PHASE + (k + 0.5) * FULL_TURN / n


def _arc(ks, n):
    """The pieces ks of an n-piece ring, clockwise from their counter-clockwise end; ValueError unless contiguous."""
    have = set(ks)
    starts = [k for k in ks if (k + 1) % n not in have]
    if len(starts) != 1:
        raise ValueError("seoul_production_strips: pieces %s aren't one arc of %d" % (sorted(ks), n))
    order = [starts[0]]
    while len(order) < len(ks):
        order.append((order[-1] - 1) % n)
    if set(order) != have:
        raise ValueError("seoul_production_strips: pieces %s aren't one arc of %d" % (sorted(ks), n))
    return order


def runs(rings, sector_of_angle):
    """The module docstring's runs."""
    out = []
    for ring in rings:
        rid, _, _, _, _, _, n = _ring(ring)
        by_sector = {}
        for k in range(n):
            by_sector.setdefault(sector_of_angle(piece_angle(ring, k)), []).append(k)
        for sector in sorted(by_sector):
            out.append(dict(Ring=rid, Sector=sector, Pieces=_arc(by_sector[sector], n)))
    return out


def _apothem(ring):
    """The strips' centre line's distance from the ring's centre: the band's outer face plus half a strip."""
    _, _, ri, ro, _, _, n = _ring(ring)
    return (ri + ro) / 2 * math.cos(math.pi / n) + (ro - ri) / 2 + STRIP_T / 2


def strip_size(ring):
    """The module docstring's strip_size."""
    a, b = rig.ring_pieces(ring)[0]
    length = math.dist(a[:2], b[:2]) - 2 * (rig.collar_reach(ring) + STRIP_END_GAP)
    if length <= 0:
        raise ValueError("seoul_production_strips: ring %s's pieces leave no room for a strip" % ring["Id"])
    return length, STRIP_T, STRIP_H


def _at(ring, angle, r):
    _, (cx, cy), _, _, z0, z1, _ = _ring(ring)
    t = math.radians(angle)
    return cx + r * math.cos(t), cy + r * math.sin(t), (z0 + z1) / 2


def strip_centre(ring, k):
    """The module docstring's strip_centre: the piece's yaw is its mid angle plus a quarter turn (corner k to k + 1)."""
    angle = piece_angle(ring, k)
    return _at(ring, angle, _apothem(ring)), angle + QUARTER_TURN


def run_point(ring, pieces):
    """The module docstring's run_point."""
    m = len(pieces)
    if m % 2 == 1:
        angle = piece_angle(ring, pieces[m // 2])
        return _at(ring, angle, _apothem(ring)), angle
    n = _ring(ring)[6]
    corner = pieces[m // 2 - 1]  # clockwise order: pieces k and k - 1 share corner k
    angle = rig.RING_PHASE + corner * FULL_TURN / n
    return _at(ring, angle, _apothem(ring) / math.cos(math.pi / n)), angle


def rows(rs, tables, rig_model, runs_):
    """The module docstring's rows."""
    rings = {r["Id"]: r for r in tables["Rig"]["Rings"]}
    finish = tables["Finish"][FINISH_LED]
    family = tables["Names"]["Family"][FAMILY_KEY]
    group = tables["Names"]["Group"][GROUP_KEY]
    led = rs.model(GROUP_MODEL, parent=rig_model, stream=sr.STREAM_DEFAULT)
    out = []
    for run in runs_:
        ring = rings[run["Ring"]]
        size = strip_size(ring)
        model = rs.model(run["BindingKey"], parent=led, stream=sr.STREAM_DEFAULT)
        meta = rs.meta(run["Id"], family, PART_STRIP, group)
        for sample, k in enumerate(run["Pieces"], 1):
            (x, y, z), yaw = strip_centre(ring, k)
            part = rs.box(x, y, z, size[0], size[1], size[2], yaw, finish=finish, meta=meta, flags=FLAGS_STRIP,
                          model=model)
            rs.name(part, PART_STRIP)
            rs.attr(part, sr.ATTR_SHOW_DOMAIN, run["Id"])
            rs.attr(part, sr.ATTR_SHOW_SAMPLE, sample)
        out.append(dict(Model=model, Run=run["Id"]))
    return out
