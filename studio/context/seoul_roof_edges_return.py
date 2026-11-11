"""The stadium roof's arrival run (brief 59 item 4, the user's roof interview; b1's section `Roof`): the arrival mouth's
edge beam and its level return to the next tower's edge, laid as one run so the beam and its warm line turn at E as at
the mouth's other stations. seoul_roof_edges calls it from plan() for the mouth with a return and emits its rows. Plan
studs, z above the street; the geometry is the Shell's (seoul_roof_geom: mouth(k), return_edge(k), the return landing
from seoul_roof_geom.landing), every shared value seoul_roof_dims', the names seoul_roof_edges'.
The suite: python3 studio/context/tests/seoul_roof_edges_test.py

What it lays, for mouth k with a return [E, J] (Shell.return_edge), A the mouth's first tower and B the one it lands on
- The mouth (seoul_roof_edges.Mouth, RoofMouth<A><B>) as seoul_roof_edges lays any mouth from its spring at A, on
  Shell.mouth's stations less the one next to E (the springer there takes most of that last gap, so the last oak length
  runs from the station before it to the springer); at E it meets the return on a level station: E's edge point offset
  EDGE_W / 2 inward, mitred between the mouth's last chord and the return's chord, at the return's axis height (B's
  deck_z less EDGE_H / 2). The turn there is in plan alone: the return stops pullback() short of it and so does the
  mouth's side, a level end square to the mouth's last chord, and a bronze core fills the reveal (seoul_roof_edges'
  station joint). On the mouth's side stands a springer (answer 127's two bronze wedges, as at the tower springs, with
  no end plate): the mouth's last oak length rises from the level end's top edge in its vertical plane and the wedges
  fill the triangle between that end and the length's end face (_springer), so the return stays exactly level. The
  mouth's far end is a meeting end (seoul_roof_edges.ROLE_MEET): its face the station, its plate collapsed onto it, its
  wedges the springer's. The light line runs on unbroken from the mouth under the springer (on its knee: along the
  wedges' underside, LINE_REVEAL clear of it so the two share no plane, then level to the station) and on under the
  return, each bend a corner closed by its glow wedges and pads (the joints gate's corner measure). Its Soffit lights,
  uplights and the wall's shoes are laid on the mouth's own run, from A's end face to the station.
- The return (Return, RoofReturn<B>): one level oak length on the chord E to J offset EDGE_W / 2 inward (its outer face
  on the roof's edge line), its top on S at B's deck_z, EDGE_W by EDGE_H; at J a bronze end plate END_PLATE_T thick,
  square to the chord, its end face's outer top edge at J: B's edge_r spring (seoul_roof.return_spring; the towers'
  shoe receives it), with no springer since the length is level; the station's core at E; the light line under it
  running on from the mouth's unbroken and stopping LINE_REVEAL short of the plate's length end, a Soffit light on its
  strips about every LIGHT_PITCH (seoul_roof_edges._nearest); uplight housings on its inner face, about
  dims.UPLIGHT_PITCH apart at (q + 1/2) L / n along the length.
- The return's light band (line_band): the line's centre line ends and underside height, its half-width and depth,
  each grown to hold its fills at E, the one value SKY GATE's bearers read to keep the line and its fills running
  through their channels.

API
    Return(k, name, tower, ends, lengths, joints, strips, fills, at, lit, uplights, length): the return's plan,
      fields as seoul_roof_edges.Mouth's (ends the plate at J alone, joints the station at E). The arrival Mouth's
      strips run past its lengths: the light line under its springer at E follows them.
    arrival(shell, k, dims, shoes) -> (Mouth, Return); LineBand(a, b, under, half_w, depth); line_band(ret, dims);
      wedge_points(wd) -> a glow wedge's or pad's six corners.
    runs(shell, dims, shoes) -> ([Mouth] per seat, [Return]): seoul_roof_edges' mouths, a mouth with a return laid
      with it (arrival).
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
    underside height, half its width and its depth (the strips' EDGE_LIGHT_T, each grown to hold the fills)."""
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


def _springer(tower: str, at: Vec, back: Vec2, ref: Vec2, nxt: Vec, pull: float, dims: Any) -> tuple[EndFrame, Vec]:
    """The mouth's far end on the level station at: its level end square to back (into the mouth), pull along from
    the station, and behind it the springer, seoul_roof_edges._end's two wedges and rising length with no plate (_end
    is handed the face END_PLATE_T nearer the station, so its plate's inner face is this level end). Returns the
    meeting end (ROLE_MEET: its face the station, its plate collapsed onto it) and the station nxt moved into the
    springer's vertical plane."""
    w, h = dims.EDGE_W, dims.EDGE_H
    lf = edges._left(back)
    inward = lf if lf[0] * ref[0] + lf[1] * ref[1] > 0 else (back[1], -back[0])   # as _end reads it
    reach = pull - END_PLATE_T
    edge = (at[0] + back[0] * reach - inward[0] * w / 2, at[1] + back[1] * reach - inward[1] * w / 2, at[2] + h / 2)
    frame, station = edges._end(tower, ROLE_MEET, edge, back, ref, nxt, dims)
    return frame._replace(face=at, plate=(at, at)), station


def _knee(e: EndFrame, dims: Any) -> tuple[Vec, Vec]:
    """The light line's axis points under a springer (e's wedges: their underside runs from the level end's foot a to
    the rising length's end corner b): where the line's axis under the wedges, which stands LINE_REVEAL lower than
    EDGE_H / 2 over their underside so the strip hung from it shares no plane with them, meets the length's axis (at
    b) and the level end's (at a), each EDGE_H / 2 over its own underside (seoul_roof_edges._strips hangs the
    strips)."""
    a, b, top = e.wedges[0].f, e.wedges[1].f, e.wedges[0].u
    slope = edges._up_of(edges._unit(edges._sub(b, a)))
    rise = edges._unit(edges._sub(top, b))
    under = dims.EDGE_H / 2 - edges.LINE_REVEAL

    def meet(p: Vec, hp: float, q: Vec, hq: float, at: Vec) -> Vec:
        """The point hp off at along unit normal p and hq along unit normal q (two planes through at)."""
        c = edges._dot(p, q)
        return edges._add(at, edges._add(edges._mul(p, (hp - c * hq) / (1 - c * c)),
                                         edges._mul(q, (hq - c * hp) / (1 - c * c))))

    return meet(rise, dims.EDGE_H / 2, slope, under, b), meet(edges.UP, dims.EDGE_H / 2, slope, under, a)


class _Run(NamedTuple):
    axis: list[Vec]       # the mouth's axis: A's springing start, its stations, the springing start at E
    first: EndFrame       # A's spring
    meet: EndFrame        # the meeting end at E (_springer)
    root: EndFrame        # the return's end at J
    station: Vec          # the level station at E
    joint: Joint          # its core
    pull: float           # how far both sides stop short of it
    line: list[Vec]       # the light line's axis: the mouth's, its knee under the springer, the station, J's start


def _run(shell: geom.Shell, k: int, dims: Any) -> _Run:
    """The arrival run: the mouth's axis to its springer at E, the level station there and the return's root at J."""
    nxt = (k + 1) % len(shell.seats)
    a_key, b_key = shell.seats[k].key, shell.seats[nxt].key
    ends = shell.return_edge(k)
    if ends is None:
        raise ValueError("seoul_roof_edges_return: mouth %d has no return" % k)
    deck = shell.seats[nxt].deck_z
    pts = shell.mouth(k, dims.EDGE_SAMPLES)
    pts = pts[:-2] + pts[-1:]   # no station next to E: the springer takes most of that gap (_springer)
    n = len(pts) - 1
    line = [(p[0], p[1]) for p in pts] + [ends[1]]
    normals = [edges._left(geom.unit2((b[0] - a[0], b[1] - a[1]))) for a, b in zip(line, line[1:])]
    off = list(line)
    for s in range(1, n + 1):
        mt = edges._mitre(normals, s)
        off[s] = (line[s][0] + mt[0] * dims.EDGE_W / 2, line[s][1] + mt[1] * dims.EDGE_W / 2)
    at = edges._flat(off[n], deck - dims.EDGE_H / 2)
    root = _root(shell, k, b_key, deck, dims)
    back = geom.unit2((off[n - 1][0] - off[n][0], off[n - 1][1] - off[n][1]))
    pulls, joints = edges._joints([edges._add(at, edges._flat(back)), at, root.start], dims)   # the turn in plan
    level_end = edges._add(at, edges._mul(edges._flat(back), pulls[1]))
    da = shell.mouth_dir(k, geom.LEFT)
    first, _ = edges._end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], edges._flat(off[1], pts[1][2]), dims)
    z = edges._heights(pts, off[:n + 1], (first.face, level_end), dims.EDGE_H)
    first, s1 = edges._end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], edges._flat(off[1], z[1]), dims)
    meet, s2 = _springer(b_key, at, back, normals[n - 1], edges._flat(off[n - 1], z[n - 1]), pulls[1], dims)
    axis = [first.start, s1] + [edges._flat(off[s], z[s]) for s in range(2, n - 1)] + [s2, meet.start]
    light = axis[:-1] + list(_knee(meet, dims)) + [at, root.start]
    return _Run(axis, first, meet, root, at, joints[0], pulls[1], light)


def _ups(length: tuple[Vec, Vec], total: float, dims: Any) -> list[tuple[Vec, Vec]]:
    """The return's housings: n = total / UPLIGHT_PITCH rounded (at least one), at (q + 1/2) L / n along its length."""
    span = math.dist(length[0], length[1])
    n = max(1, round(total / dims.UPLIGHT_PITCH))
    return [edges._housing(length, dims, (q + 0.5) * span / n - span / 2) for q in range(n)]


def arrival(shell: geom.Shell, k: int, dims: Any, shoes: slides.Shoes) -> tuple[edges.Mouth, Return]:
    """Mouth k and its return, laid as one run (the module docstring)."""
    run = _run(shell, k, dims)
    pulls, joints = edges._joints(run.axis, dims)
    lengths = []
    for s in range(len(run.axis) - 1):
        u = edges._unit(edges._sub(run.axis[s + 1], run.axis[s]))
        lengths.append((edges._add(run.axis[s], edges._mul(u, pulls[s])),
                        edges._sub(run.axis[s + 1], edges._mul(u, pulls[s + 1]))))
    u = edges._unit(edges._sub(run.root.start, run.station))
    length = (edges._add(run.station, edges._mul(u, run.pull)), run.root.start)
    strips, fills = edges._strips(run.line, lengths + [length], dims)
    e = len(run.line) - 2               # the station at E: the line's strips and fills before it are the mouth's
    a_key, b_key = run.first.tower, run.root.tower
    mouth = _mouth_part(shell, k, (a_key, b_key), (run.axis, run.first, run.meet), (lengths, joints),
                        (strips[:e], [wd for j, wd in fills if j < e]), dims, shoes)
    span = math.dist(run.station[:2], run.root.face[:2])
    at = [math.dist(run.station, edges._mul(edges._add(*length), 0.5))]
    ret = Return(k, edges.MODEL_RETURN % b_key, b_key, (run.root,), [length], [run.joint], strips[e:],
                 [wd for j, wd in fills if j >= e], at, edges._nearest(at, span, LIGHT_PITCH, range(1)),
                 _ups(length, span, dims), span)
    return mouth, ret


def runs(shell: geom.Shell, dims: Any, shoes: slides.Shoes) -> tuple[list[edges.Mouth], list[Return]]:
    """Every mouth (seoul_roof_edges' plan of each) and the returns, a mouth with a return laid with it (arrival)."""
    mouths, returns = [], []
    for k in range(len(shell.seats)):
        if shell.return_edge(k) is None:
            mouths.append(edges._mouth(shell, k, dims, shoes))
            continue
        m, r = arrival(shell, k, dims, shoes)
        mouths.append(m)
        returns.append(r)
    return mouths, returns


def _mouth_part(shell: geom.Shell, k: int, keys: tuple[str, str], run: tuple[list[Vec], EndFrame, EndFrame],
                parts: tuple[list[tuple[Vec, Vec]], list[Joint]], line: tuple[list[tuple[Vec, Vec]], list[Wedge]],
                dims: Any, shoes: slides.Shoes) -> edges.Mouth:
    """The run's mouth part as a Mouth: its lights, uplights and the wall's shoes on its own run, from A's end face to
    the station at E (seoul_roof_edges._mouth's rules)."""
    axis, first, meet = run
    lengths, joints = parts
    marks = slides.marks(axis + [meet.face])
    total = marks[-1] + END_PLATE_T
    at = [END_PLATE_T + (marks[j] + marks[j + 1]) / 2 for j in range(len(lengths))]
    lit = edges._nearest(at, total, LIGHT_PITCH, range(len(lengths)))
    beam = [first.face] + axis + [meet.face]
    beam_marks = slides.marks(beam)
    shoe_at = slides.crossings(shell.root, beam, beam_marks, shoes.angles)
    gaps = slides.shoe_spans(shoe_at, shoes, edges.LINE_REVEAL)
    name = edges.MODEL_MOUTH % keys
    ups, wins = edges._uplights(name, (beam, beam_marks), lengths,
                                edges._nearest(at, total, dims.UPLIGHT_PITCH, range(1, len(lengths) - 1)), gaps, dims)
    return edges.Mouth(k, name, (first, meet), lengths, joints, line[0], line[1], at, lit, ups, total, shoe_at, wins)


def wedge_points(wd: Wedge) -> list[Vec]:
    """A glow wedge's or pad's six corners: its triangle r, u, f on either face, thick apart."""
    across = edges._unit(edges._cross(edges._sub(wd.u, wd.r), edges._sub(wd.f, wd.r)))
    return [edges._add(q, edges._mul(across, s * wd.thick / 2)) for q in (wd.r, wd.u, wd.f) for s in (-1.0, 1.0)]


def line_band(ret: Return, dims: Any) -> LineBand:
    """The return's light line as one band (LineBand): from its first strip's start to its last strip's end, run on
    past either end, widened and lowered as far as its fills (the glow wedges and pads closing its bend at E) reach,
    so the bearer's channel clears them as it clears the strips."""
    a, b = ret.strips[0][0], ret.strips[-1][1]
    half = dims.EDGE_LIGHT_T / 2
    u = edges._unit((b[0] - a[0], b[1] - a[1], 0.0))
    left = (-u[1], u[0], 0.0)
    pts = [edges._sub(q, a) for wd in ret.fills for q in wedge_points(wd)]
    along = [edges._dot(q, u) for q in pts]
    s0, s1 = min([0.0] + along), max([math.dist(a[:2], b[:2])] + along)
    half_w = max([dims.EDGE_LIGHT_W / 2] + [abs(edges._dot(q, left)) for q in pts])
    under = min([min(a[2], b[2]) - half] + [a[2] + q[2] for q in pts])
    top = max([max(a[2], b[2]) + half] + [a[2] + q[2] for q in pts])
    return LineBand((a[0] + u[0] * s0, a[1] + u[1] * s0, a[2] - half),
                    (a[0] + u[0] * s1, a[1] + u[1] * s1, b[2] - half), under, half_w, top - under)
