"""The stadium roof lattice's oak wedges (brief 42 answer 121, brief 50 item 23; b1's section `Roof`): pure geometry for
seoul_roof_ribs_layout, values passed in, no rows and no ctx. seoul_roof_ribs' docstring is the lattice's design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it shapes
- A fill's wedge (wedge): between a piece's square end and the face it stops at, its right angle along the end's lagging
  edge, one leg across the end from it (the rib's width, or its depth), the other the Stop's fill along the rib, its
  thickness the end's other side (seoul_rows' wedge: local +Y leg, local -Z leg, local +X its thickness).
- A station's mitre (mitre): where a rib turns at a station each piece draws back until its end plane passes through
  the joints gate's inner corner (seoul_roof_ribs_layout._bend_back, seoul_roof_ribs_corner.backs), which leaves the
  outer corner open. The end standing further back gains a wedge out to the other's end plane in the gate's own frame
  (seoul_roof_ribs_corner.wedge): it closes the outer corner and holds both the gate's corner points, the turn reading
  as one mitred rib. A turn the gate reads as straight on (Kit.Joint's snap) is one
  run, its ends square on the point, and takes none.

API
    wedge(f, sz, stop, high, sid, owner) -> Part: a fill wedge for Stop `stop` at a piece's high (+X) or low end.
    mitre(p1, p2, sz, sid, owner) -> [Part]: the wedge closing the turn where piece p1's high end
        meets piece p2's low end at their shared station; none when either piece is left out or under COPLANAR_SET, or
        the gate reads no corner there (straight on).
"""
from __future__ import annotations

from typing import Optional

import seoul_roof_ribs_corner as corner   # the gate's corner measure and the joint block
import seoul_roof_ribs_layout as layout   # its records and stop search (it imports this module back for its fills)
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_plan_luau import DIGITS   # the plan's decimal places: the gate reads the rows rounded to them
from seoul_roof_ribs_follow import _at, _cross, _mul

JOINT_SECTION = sc.kit_detail("JOINT_SECTION")   # two bars one family when their sections match within this share
ROW_NUMBERS = 10      # a Parts row's shape then its nine numbers (centre, sizes, angles: seoul_rows FIELDS)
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


def _piece_box(pc: layout.Piece, sz: layout.Sizes) -> tuple[corner.Box, corner.Box]:
    """A piece as Builder.emit writes it, as the gate reads it: exact, and as the plan holds it (its row's numbers
    rounded)."""
    f = pc.f
    c = _at(f.o, (f.t, (pc.lo + pc.hi) / 2), (f.up, -sz.h / 2))
    row = layout.part_row(layout._part(rows.SHAPE_BOX, c, (pc.hi - pc.lo, sz.w, sz.h), f.t, f.up, sz.oak, layout.LOCKED,
                                       layout.C_RIB, "", ("", 0, 0)))
    written = row[:1] + [round(v, DIGITS) for v in row[1:ROW_NUMBERS]] + row[ROW_NUMBERS:]
    return (corner.box(c, f.t, f.up, pc.hi - pc.lo, sz.w, sz.h),
            corner.from_corners(rows.corners(written), written[4], written[5], written[6]))


def mitre(p1: Optional[layout.Piece], p2: Optional[layout.Piece], sz: layout.Sizes, sid: str, owner: layout.Owner
          ) -> list[layout.Part]:
    """The mitre wedges closing the turn from p1 to p2 (module docstring)."""
    if p1 is None or p2 is None or min(p1.hi - p1.lo, p2.hi - p2.lo) < layout.COPLANAR_SET:
        return []
    (M, Mw), (N, Nw) = _piece_box(p1, sz), _piece_box(p2, sz)
    out = corner.closers(M, N, layout.JOINT_TOL, JOINT_SECTION, PAD, (Mw, Nw))
    return [layout._part(rows.SHAPE_WEDGE, c, size, ex, ey, sz.oak, layout.LOCKED, layout.C_FILL, sid, owner)
            for c, ex, ey, size in out]

