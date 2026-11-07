"""The stadium roof lattice's oak wedges (brief 42 answer 121, brief 50 item 23; b1's section `Roof`): pure geometry for
seoul_roof_ribs_layout, values passed in, no rows and no ctx. seoul_roof_ribs' docstring is the lattice's design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it shapes
- A fill's wedge (wedge): between a piece's square end and the face it stops at, its right angle along the end's lagging
  edge, one leg across the end from it (the rib's width, or its depth), the other the Stop's fill along the rib, its
  thickness the end's other side (seoul_rows' wedge: local +Y leg, local -Z leg, local +X its thickness).
- A station's caps (caps): where the gate reads the turn as straight on (seoul_roof_ribs_corner.snaps, on the pieces as
  written) both ends stand the mitre's mean back from the station, so the two meet end to end on one line. Else each
  end standing through the gate's inner corner (seoul_roof_ribs_layout._bend_back, seoul_roof_ribs_corner.backs) that
  would poke past the other's outer face draws back by its poke over the turn's sine (seoul_roof_ribs_corner.caps,
  at least COPLANAR_SET), and a cap of the piece's section (C_CAP) fills the length drawn back: the rib reads
  unchanged, and the cap, short of a joint member, holds the end's shortfall probe. A cap moves its piece's rounded
  centre, and so a slight turn's crossing, so the layout lays the caps again on the pieces as built until none is
  added. An end with no room for its cap (the cap a member's length, or its piece left under COPLANAR_SET) keeps its
  end, counted.
- A station's mitre (mitre): the end standing further back gains a wedge out to the other's end plane in the gate's
  own frame (seoul_roof_ribs_corner.closers), shaped on the pieces at their full ends: it closes the outer corner, the
  turn reading as one mitred rib, and small pads hold the gate's corner points the wedge leaves off the pieces as built
  (after every station's caps), standing clear of the turn's pieces, caps and wedge (the resolve pass's test). A turn
  the gate reads as straight on takes none.

API
    wedge(f, sz, stop, high, sid, owner) -> Part: a fill wedge for Stop `stop` at a piece's high (+X) or low end.
    caps(p1, p2, sz, sid, owner) -> Capped(pieces, caps, no_room): the turn where piece p1's high end meets p2's low end
        at their shared station, its poking ends drawn back with their caps (or both at the mean back where it snaps).
    mitre(full, built, held, sz, sid, owner) -> [Part]: the wedge and pads closing that turn (full: the two pieces
        before any cap, built: after every station's, held: this turn's caps); none when either piece is left out or
        under COPLANAR_SET, or the gate reads no corner there.
"""
from __future__ import annotations

from typing import NamedTuple, Optional, Sequence

import seoul_roof_ribs_corner as corner   # the gate's corner measure and the joint block
import seoul_roof_ribs_layout as layout   # its records and stop search (it imports this module back for its fills)
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_plan_luau import DIGITS   # the plan's decimal places: the gate reads the rows rounded to them
from seoul_roof_ribs_follow import _at, _cross, _mul

JOINT_SECTION = sc.kit_detail("JOINT_SECTION")   # two bars one family when their sections match within this share
JOINT_ASPECT = sc.kit_detail("JOINT_ASPECT")     # a block this many times as long as its section is a joint member
FIT_SLIVER = sc.SLIVER_AREA / 2   # the resolve pass's coplanar area (seoul_roof_ribs_resolve.FIT_SLIVER)
PAD = sc.kit_detail("COPLANAR_SET")   # a turn's pad is this long along its piece and across it (seoul_roof_ribs_corner.pad)


def wedge(f: layout.Frame, sz: layout.Sizes, stop: layout.Stop, high: bool, sid: str, owner: layout.Owner
          ) -> layout.Part:
    """The fill wedge at stop.s on frame f (module docstring), its right angle along the lagging edge stop.far."""
    if stop.across:
        edge = _at(f.o, (f.t, stop.s), (f.b, stop.far), (f.up, -sz.h / 2))
        ey, leg, thick = _mul(f.b, -1.0 if stop.far > 0 else 1.0), sz.w, sz.h
    else:
        edge = _at(f.o, (f.t, stop.s), (f.up, -stop.far))
        ey, leg, thick = _mul(f.up, 1.0 if stop.far > 0 else -1.0), sz.h, sz.w
    along = f.t if high else _mul(f.t, -1.0)
    c = _at(edge, (ey, leg / 2), (along, stop.fill / 2))
    return layout._part(rows.SHAPE_WEDGE, c, (thick, stop.fill, leg), _cross(ey, _mul(along, -1.0)), ey, sz.oak,
                        layout.LOCKED, layout.C_FILL, sid, owner)


def _read(part: layout.Part) -> corner.Box:
    """A box part as the plan holds it (its row's numbers rounded), as the gate reads it."""
    return corner.read(layout.part_row(part), rows.corners, DIGITS)


def _piece_part(pc: layout.Piece, sz: layout.Sizes, component: str, sid: str, owner: layout.Owner) -> layout.Part:
    """A piece's box as Builder.emit writes it (component C_RIB), or the same box over a stretch of its run (C_CAP)."""
    f = pc.f
    c = _at(f.o, (f.t, (pc.lo + pc.hi) / 2), (f.up, -sz.h / 2))
    return layout._part(rows.SHAPE_BOX, c, (pc.hi - pc.lo, sz.w, sz.h), f.t, f.up, sz.oak, layout.LOCKED, component,
                        sid, owner)


def _exact(pc: layout.Piece, sz: layout.Sizes) -> corner.Box:
    f = pc.f
    return corner.box(_at(f.o, (f.t, (pc.lo + pc.hi) / 2), (f.up, -sz.h / 2)), f.t, f.up, pc.hi - pc.lo, sz.w, sz.h)


def _live(p1: Optional[layout.Piece], p2: Optional[layout.Piece]) -> bool:
    return p1 is not None and p2 is not None and min(p1.hi - p1.lo, p2.hi - p2.lo) >= layout.COPLANAR_SET


class Capped(NamedTuple):
    """A turn's caps (caps): the two pieces, an end drawn back where it would poke, the caps refilling them, and how
    many poking ends had no room for one."""
    pieces: tuple[Optional[layout.Piece], Optional[layout.Piece]]
    caps: list[layout.Part]
    no_room: int


def _room(pc: layout.Piece, cut: float, sz: layout.Sizes) -> bool:
    """Whether a cap cut long fits: under a joint member's length (JOINT_ASPECT times the section), and the piece keeps
    COPLANAR_SET."""
    return cut < JOINT_ASPECT * max(sz.w, sz.h) and pc.hi - pc.lo - cut >= layout.COPLANAR_SET


def caps(p1: Optional[layout.Piece], p2: Optional[layout.Piece], sz: layout.Sizes, sid: str, owner: layout.Owner
         ) -> Capped:
    """Each end of the turn from p1 to p2 that would poke past the other's outer face (module docstring) drawn back,
    with its cap."""
    if p1 is None or p2 is None or not _live(p1, p2):
        return Capped((p1, p2), [], 0)
    M, N = _read(_piece_part(p1, sz, layout.C_RIB, "", ("", 0, 0))), _read(_piece_part(p2, sz, layout.C_RIB, "", ("", 0, 0)))
    if corner.snaps(M, N, layout.JOINT_TOL):
        mean = (p1.f.length - p1.hi + p2.lo) / 2   # one straight run to the gate: both ends stand the mitre's mean back
        return Capped((p1._replace(hi=p1.f.length - mean), p2._replace(lo=mean)), [], 0)
    cuts = corner.caps(M, N, layout.JOINT_TOL, JOINT_SECTION)
    pieces: list[layout.Piece] = [p1, p2]
    out: list[layout.Part] = []
    no_room = 0
    for k, cut in enumerate(cuts):
        if cut <= 0.0:
            continue
        cut = max(cut, layout.COPLANAR_SET)
        pc = pieces[k]
        if not _room(pc, cut, sz):
            no_room += 1
            continue
        high = k == 0
        stretch = pc._replace(lo=pc.hi - cut) if high else pc._replace(hi=pc.lo + cut)
        out.append(_piece_part(stretch, sz, layout.C_CAP, sid, owner))
        pieces[k] = pc._replace(hi=pc.hi - cut) if high else pc._replace(lo=pc.lo + cut)
    return Capped((pieces[0], pieces[1]), out, no_room)


def mitre(full: tuple[Optional[layout.Piece], Optional[layout.Piece]],
          built: tuple[Optional[layout.Piece], Optional[layout.Piece]], held: list[layout.Part], sz: layout.Sizes,
          sid: str, owner: layout.Owner) -> list[layout.Part]:
    """The mitre wedges closing the turn (module docstring): shaped on the two pieces at their full ends (full), its
    corner points found on them as built (built, after every station's caps) with the turn's caps (held) as solids."""
    if not _live(*full) or not _live(*built):
        return []
    p1, p2 = full
    b1, b2 = built
    assert p1 is not None and p2 is not None and b1 is not None and b2 is not None
    pieces = [_piece_part(b, sz, layout.C_RIB, sid, owner) for b in (b1, b2)]

    def fill(shape: corner.Shape) -> layout.Part:
        c, ex, ey, size = shape
        return layout._part(rows.SHAPE_WEDGE, c, size, ex, ey, sz.oak, layout.LOCKED, layout.C_FILL, sid, owner)

    def clear(shape: corner.Shape, laid: Sequence[corner.Shape]) -> bool:
        """Whether a pad meets none of the turn's pieces, caps and wedges (seoul_roof_ribs_resolve's test)."""
        rws = [layout.part_row(fill(shape))] + [layout.part_row(p) for p in pieces + held + [fill(x) for x in laid]]
        return not any(1 in pair[:2] for pair in sc.solids(rws, rows.corners)["offenders"] + 
                       sc.coplanar(rws, rows.corners, sliver=FIT_SLIVER)["offenders"])

    out = corner.closers(_exact(p1, sz), _exact(p2, sz), layout.JOINT_TOL, JOINT_SECTION, PAD,
                         (_read(pieces[0]), _read(pieces[1])), [_read(c) for c in held], clear)
    return [fill(x) for x in out]
