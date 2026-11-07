"""The stadium roof lattice's oak wedges (brief 42 answer 121, brief 50 item 23; b1's section `Roof`): pure geometry for
seoul_roof_ribs_layout, values passed in, no rows and no ctx. seoul_roof_ribs' docstring is the lattice's design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it shapes
- A fill's wedge (wedge): between a piece's square end and the face it stops at, its right angle along the end's lagging
  edge, one leg across the end from it (the rib's width, or its depth), the other the Stop's fill along the rib, its
  thickness the end's other side (seoul_rows' wedge: local +Y leg, local -Z leg, local +X its thickness).
- A station's mitre (mitre): where a rib turns at a station both pieces draw back until their inner corners meet
  (seoul_roof_ribs_layout._bend_back), which leaves the outer corner open. The mitre plane bisects the turn: through the
  station's point on S (each end stands its draw-back short of it along its own piece, so it lies as far from both end
  faces), square to the sum of the two pieces' directions. Each piece's end gains a fill wedge out to that plane, so the
  two wedges meet face to face on it and close the outer corner, the turn reading as one mitred rib. A turn the joints
  gate reads as straight on (Kit.Joint's snap: the sine of the turn times the section's half reach across it within
  JOINT_TOL times one plus its cosine) is one run, its ends square on the point, and takes none; nor does an end whose
  outer corner stands open by JOINT_TOL or less.

API
    wedge(f, sz, stop, high, sid, owner) -> Part: a fill wedge for Stop `stop` at a piece's high (+X) or low end.
    mitre(p1, p2, sz, sid, owner) -> [Part]: the wedges closing the turn where piece p1's high end meets piece p2's low
        end at their shared station (p2's frame origin); none when either piece is left out or under COPLANAR_SET, or
        the turn is straight on. straight(f1, f2, sz) -> bool: that snap.
"""
from __future__ import annotations

import math
from typing import Optional

import seoul_roof_ribs_layout as layout   # its records and stop search (it imports this module back for its fills)
import seoul_rows as rows
from seoul_roof_ribs_follow import _add, _at, _cross, _dot, _mul, _unit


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


def _reach(f: layout.Frame, sz: layout.Sizes, d: layout.Vec) -> float:
    """How far a piece's section reaches from its centre line along the direction d (square to its run)."""
    return abs(_dot(d, f.up)) * sz.h / 2 + abs(_dot(d, f.b)) * sz.w / 2


def straight(f1: layout.Frame, f2: layout.Frame, sz: layout.Sizes) -> bool:
    """Whether the turn from f1 to f2 is straight on (Kit.Joint's snap, module docstring)."""
    n = _cross(f1.t, f2.t)
    sn = math.sqrt(_dot(n, n))
    if sn <= 0.0:
        return True
    n = _mul(n, 1.0 / sn)
    reach = max(_reach(f1, sz, _cross(n, f1.t)), _reach(f2, sz, _cross(n, f2.t)))
    return reach * sn <= layout.JOINT_TOL * (1.0 + abs(_dot(f1.t, f2.t)))


def mitre(p1: Optional[layout.Piece], p2: Optional[layout.Piece], sz: layout.Sizes, sid: str, owner: layout.Owner
          ) -> list[layout.Part]:
    """The wedges closing the outer corner of the turn from p1 to p2 (module docstring)."""
    if p1 is None or p2 is None or min(p1.hi - p1.lo, p2.hi - p2.lo) < layout.COPLANAR_SET or straight(p1.f, p2.f, sz):
        return []
    at = _at(p2.f.o, (p2.f.up, -sz.h / 2))   # the station's centre point, where both centre lines meet
    m = _unit(_add(p1.f.t, p2.f.t))
    out = []
    for pc, high, normal in ((p1, True, _mul(m, -1.0)), (p2, False, m)):
        stop = layout._stop_planes(pc.f, sz, (layout.Plane(at, normal),), high)
        if stop is None:
            continue
        sign = 1.0 if high else -1.0
        end = pc.hi if high else pc.lo
        fill = sign * (stop.s + sign * stop.fill - end)   # the lagging edge's nearer corner, past the piece's end
        if fill > layout.JOINT_TOL:
            out.append(wedge(pc.f, sz, stop._replace(s=end, fill=fill), high, sid, owner))
    return out
