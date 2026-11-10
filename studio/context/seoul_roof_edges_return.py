"""The stadium roof's arrival run (brief 59 item 4, the user's roof interview; b1's section `Roof`): the arrival mouth's
edge beam and its level return to the next tower's edge, laid as one run so the beam and its warm line turn at E as at
the mouth's other stations. seoul_roof_edges calls it from plan() for the mouth with a return and emits its rows. Plan
studs, z above the street; the geometry is the Shell's (seoul_roof_geom: mouth(k), return_edge(k), the return landing
from seoul_roof_geom.landing), every shared value seoul_roof_dims', the names seoul_roof_edges'.
The suite: python3 studio/context/tests/seoul_roof_edges_test.py

What it lays, for mouth k with a return [E, J] (Shell.return_edge), A the mouth's first tower and B the one it lands on
- The mouth (seoul_roof_edges.Mouth, RoofMouth<A><B>) as seoul_roof_edges lays any mouth from its spring at A; at E its
  last oak length meets the return's on a station: E's edge point offset EDGE_W / 2 inward, mitred between the mouth's
  last chord and the return's chord, at the return's axis height (B's deck_z less EDGE_H / 2). Both lengths stop
  pullback() short of it and a bronze core fills the reveal (seoul_roof_edges' station joint); the light line turns
  there as at every station, a corner bend closed by its glow wedges and pads (the joints gate's corner measure). The
  mouth's far end is a meeting end (seoul_roof_edges.ROLE_MEET): its face the station, no end plate and no springer.
  Its Soffit lights, uplights and the wall's shoes are laid on the mouth's own run, from A's end face to the station.
- The return (Return, RoofReturn<B>): one level oak length on the chord E to J offset EDGE_W / 2 inward (its outer face
  on the roof's edge line), its top on S at B's deck_z, EDGE_W by EDGE_H; at J a bronze end plate END_PLATE_T thick,
  square to the chord, its end face's outer top edge at J: B's edge_r spring (seoul_roof.return_spring; the towers'
  shoe receives it), with no springer since the length is level; the station's core at E; the light line under it
  running on from the mouth's unbroken and stopping LINE_REVEAL short of the plate's length end, a Soffit light on its
  strips about every LIGHT_PITCH (seoul_roof_edges._nearest); uplight housings on its inner face, about
  dims.UPLIGHT_PITCH apart at (q + 1/2) L / n along the length.
- The return's light band (line_band): the line's centre line ends and underside height, its half-width and depth,
  the one value SKY GATE's bearers read to keep the line running through their channels.

API
    Return(k, name, tower, ends, lengths, joints, strips, fills, at, lit, uplights, length): the return's plan,
      fields as seoul_roof_edges.Mouth's (ends the plate at J alone, joints the station at E).
    arrival(shell, k, dims, shoes) -> (Mouth, Return); LineBand(a, b, under, half_w, depth); line_band(ret, dims).
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple

import seoul_roof_edge_slides as slides
import seoul_roof_edges as edges
import seoul_roof_geom as geom
from seoul_roof_edges import END_PLATE_T, LIGHT_PITCH, ROLE_EDGE_L, ROLE_EDGE_R, ROLE_MEET, EndFrame, Joint, Vec, Wedge

Vec2 = tuple[float, float]
C_CUT_FILL = "end_fill"   # the oak filling a skew-cut end between its plate and the length's square end


class Return(NamedTuple):
    k: int                            # the mouth it closes
    name: str                         # seoul_roof_edges.MODEL_RETURN of its tower
    tower: str                        # the key of the tower it lands on
    ends: tuple[EndFrame]             # the end plate at J (the tower's edge_r spring)
    lengths: list[tuple[Vec, Vec]]    # its oak length's axis ends, from E
    joints: list[Joint]               # the station at E, where it meets the mouth's last length
    strips: list[tuple[Vec, Vec]]     # the light line under it
    fills: list[Wedge]                # the glow wedges and pads closing the line's bend at E
    at: list[float]                   # each length's middle along the axis from the station at E
    lit: list[int]                    # the lengths whose strip carries a line light
    uplights: list[tuple[Vec, Vec]]   # the housings' axis ends
    length: float                     # along the axis, the station at E to the plate's end face


class LineBand(NamedTuple):
    """The return's light line as one band: its centre line's two ends (at its underside, on the strip's middle), its
    underside height, half its width and its depth under the beam (EDGE_LIGHT_T)."""
    a: Vec
    b: Vec
    under: float
    half_w: float
    depth: float


def _root(shell: geom.Shell, k: int, tower: str, deck: float, dims: Any) -> EndFrame:
    """The return's end at J, cut parallel to the member face it lands on (Shell.return_cut, return_face; square to
    the return without one): the end face's centre the cut's middle at the deck line less half EDGE_H, dir the cut's
    normal into the beam, the bronze plate END_PLATE_T thick along it between the beam's two side lines, and the oak
    fill from the plate's inner face to the length's square end, where the length starts (EndFrame.cut)."""
    e, j = shell.return_edge(k)
    outer, inner = shell.return_cut(k, dims.EDGE_W)
    d = geom.unit2((e[0] - j[0], e[1] - j[1]))
    inward = geom.stage_side(j, d, shell.root)
    face = shell.return_face(k)
    n = d if face is None else face[1]
    reach = END_PLATE_T / (d[0] * n[0] + d[1] * n[1])     # along the beam from the cut to the plate's inner face
    o2, i2 = ((p[0] + d[0] * reach, p[1] + d[1] * reach) for p in (outer, inner))
    at = [0.0, (inner[0] - outer[0]) * d[0] + (inner[1] - outer[1]) * d[1]]
    near, far = (o2, i2) if at[0] <= at[1] else (i2, o2)
    step = abs(at[1] - at[0])
    square = (near[0] + d[0] * step, near[1] + d[1] * step)
    fill = () if step < edges.COPLANAR_SET else (near, square, far)
    z = deck - dims.EDGE_H / 2
    mid = ((outer[0] + inner[0]) / 2, (outer[1] + inner[1]) / 2)
    ahead = max(at) - (at[0] + at[1]) / 2 + reach        # from the cut's middle to the square end, along the beam
    start = (mid[0] + d[0] * ahead, mid[1] + d[1] * ahead, z)
    face3 = (mid[0], mid[1], z)
    plate = (face3, (mid[0] + n[0] * END_PLATE_T, mid[1] + n[1] * END_PLATE_T, z))
    return EndFrame(tower, ROLE_EDGE_R, face3, n, inward, plate, (), start, ((outer, inner, i2, o2), fill))


def _ccw(poly: tuple[Vec2, ...]) -> tuple[Vec2, ...]:
    return poly if geom.polygon_area(poly) > 0 else tuple(reversed(poly))


def cut_rows(w: Any, rec: edges.Record, at: tuple[str, str], e: EndFrame, finishes: tuple[str, str],
             h: float) -> None:
    """A skew-cut end's rows (EndFrame.cut): the bronze plate and the oak fill (C_CUT_FILL), each its plan polygon over
    the beam's depth about the face's centre height (seoul_roof_edges' exact strip fill)."""
    name, sid = at
    z0, z1 = e.face[2] - h / 2, e.face[2] + h / 2
    for poly, component, finish in ((e.cut[0], edges.C_END, finishes[0]), (e.cut[1], C_CUT_FILL, finishes[1])):
        if len(poly) == 0:
            continue
        kw = {"finish": finish, "meta": edges._style(w, rec, name, sid, component), "flags": edges.LOCKED,
              "model": rec.models[name]}
        rec.parts[name][component] += edges._piece_rows(w, _ccw(poly), z0, z1, kw)


def cut_width(e: EndFrame) -> float:
    """A skew-cut end's plate width along its cut (from the beam's outer side to its inner side)."""
    return math.dist(e.cut[0][0], e.cut[0][1])


def _meeting(tower: str, at: Vec, before: Vec, inward: Vec2, h: float) -> EndFrame:
    """The mouth's far end where it meets its return: the station itself, dir back into the mouth, its plate
    collapsed onto it and its wedges onto the station's underside point (seoul_roof_edges.EndFrame)."""
    d = geom.unit2((before[0] - at[0], before[1] - at[1]))
    under = (at[0], at[1], at[2] - h / 2)
    flat = Wedge(under, under, under, 0.0)
    return EndFrame(tower, ROLE_MEET, at, d, inward, (at, at), (flat, flat), at)


def _run(shell: geom.Shell, k: int, dims: Any) -> tuple[list[Vec], EndFrame, EndFrame, EndFrame, list[Vec2]]:
    """The arrival run's axis (the mouth's stations, the station at E, the return's start at J), its first end at A,
    the meeting end, the root at J, and the chords' inward normals."""
    nxt = (k + 1) % len(shell.seats)
    a_key, b_key = shell.seats[k].key, shell.seats[nxt].key
    ends = shell.return_edge(k)
    if ends is None:
        raise ValueError("seoul_roof_edges_return: mouth %d has no return" % k)
    e, j = ends
    deck = shell.seats[nxt].deck_z
    pts = shell.mouth(k, dims.EDGE_SAMPLES)
    n = len(pts) - 1
    line = [(p[0], p[1]) for p in pts] + [j]
    normals = [edges._left(geom.unit2((b[0] - a[0], b[1] - a[1]))) for a, b in zip(line, line[1:])]
    off = list(line)
    for s in range(1, n + 1):
        mt = edges._mitre(normals, s)
        off[s] = (line[s][0] + mt[0] * dims.EDGE_W / 2, line[s][1] + mt[1] * dims.EDGE_W / 2)
    meet = edges._flat(off[n], deck - dims.EDGE_H / 2)
    da = shell.mouth_dir(k, geom.LEFT)
    first, _ = edges._end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], edges._flat(off[1], pts[1][2]), dims)
    z = edges._heights(pts, off[:n + 1], (first.face, meet), dims.EDGE_H)
    first, s1 = edges._end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], edges._flat(off[1], z[1]), dims)
    root = _root(shell, k, b_key, deck, dims)
    axis = [first.start, s1] + [edges._flat(off[s], z[s]) for s in range(2, n)] + [meet, root.start]
    return axis, first, _meeting(b_key, meet, axis[-3], normals[n - 1], dims.EDGE_H), root, normals


def _ups(length: tuple[Vec, Vec], total: float, dims: Any) -> list[tuple[Vec, Vec]]:
    """The return's housings: n = total / UPLIGHT_PITCH rounded (at least one), at (q + 1/2) L / n along its length."""
    span = math.dist(length[0], length[1])
    n = max(1, round(total / dims.UPLIGHT_PITCH))
    return [edges._housing(length, dims, (q + 0.5) * span / n - span / 2) for q in range(n)]


def arrival(shell: geom.Shell, k: int, dims: Any, shoes: slides.Shoes) -> tuple[edges.Mouth, Return]:
    """Mouth k and its return, laid as one run (the module docstring)."""
    axis, first, meet, root, _ = _run(shell, k, dims)
    n = len(axis) - 2                 # the mouth's lengths; the last length is the return's
    pulls, joints = edges._joints(axis, dims)
    lengths = []
    for s in range(len(axis) - 1):
        u = edges._unit(edges._sub(axis[s + 1], axis[s]))
        lengths.append((edges._add(axis[s], edges._mul(u, pulls[s])),
                        edges._sub(axis[s + 1], edges._mul(u, pulls[s + 1]))))
    strips, fills = edges._strips(axis, lengths, dims)
    a_key, b_key = first.tower, root.tower
    mouth = _mouth_part(shell, k, (a_key, b_key), (axis[:n + 1], first, meet), (lengths[:n], joints[:n - 1]),
                        (strips[:n], [wd for s, wd in fills if s < n]), dims, shoes)
    run = math.dist(axis[n][:2], root.face[:2])
    at = [math.dist(axis[n], edges._mul(edges._add(*lengths[n]), 0.5))]
    ret = Return(k, edges.MODEL_RETURN % b_key, b_key, (root,), lengths[n:], joints[n - 1:], strips[n:],
                 [wd for s, wd in fills if s >= n], at, edges._nearest(at, run, LIGHT_PITCH, range(1)),
                 _ups(lengths[n], run, dims), run)
    return mouth, ret


def _mouth_part(shell: geom.Shell, k: int, keys: tuple[str, str], run: tuple[list[Vec], EndFrame, EndFrame],
                parts: tuple[list[tuple[Vec, Vec]], list[Joint]], line: tuple[list[tuple[Vec, Vec]], list[Wedge]],
                dims: Any, shoes: slides.Shoes) -> edges.Mouth:
    """The run's mouth part as a Mouth: its lights, uplights and the wall's shoes on its own run, from A's end face to
    the station at E (seoul_roof_edges._mouth's rules)."""
    axis, first, meet = run
    lengths, joints = parts
    marks = slides.marks(axis)
    total = marks[-1] + END_PLATE_T
    at = [END_PLATE_T + (marks[j] + marks[j + 1]) / 2 for j in range(len(lengths))]
    lit = edges._nearest(at, total, LIGHT_PITCH, range(len(lengths)))
    beam = [first.face] + axis
    beam_marks = slides.marks(beam)
    shoe_at = slides.crossings(shell.root, beam, beam_marks, shoes.angles)
    gaps = slides.shoe_spans(shoe_at, shoes, edges.LINE_REVEAL)
    name = edges.MODEL_MOUTH % keys
    ups, wins = edges._uplights(name, (beam, beam_marks), lengths,
                                edges._nearest(at, total, dims.UPLIGHT_PITCH, range(1, len(lengths) - 1)), gaps, dims)
    return edges.Mouth(k, name, (first, meet), lengths, joints, line[0], line[1], at, lit, ups, total, shoe_at, wins)


def line_band(ret: Return, dims: Any) -> LineBand:
    """The return's light line as one band (LineBand): from its first strip's start to its last strip's end."""
    a, b = ret.strips[0][0], ret.strips[-1][1]
    half = dims.EDGE_LIGHT_T / 2
    return LineBand(edges._sub(a, (0.0, 0.0, half)), edges._sub(b, (0.0, 0.0, half)), min(a[2], b[2]) - half,
                    dims.EDGE_LIGHT_W / 2, dims.EDGE_LIGHT_T)
