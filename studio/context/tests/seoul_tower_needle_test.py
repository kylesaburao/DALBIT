#!/usr/bin/env python3
"""NEEDLE's spec, plan, composition and TowerSpec (studio/context/seoul_tower_needle.py, _spec.py, _plan.py),
offline: the kit's pieces (place_on_pad, which needs the archive, the skin, and the pieces that still raise or haven't
taken b2's rulings: the eave lines' returns, the collar's wraps and openings) are faked here by recorders (each records its piece and arguments), so add() runs on
a tiny fake ctx with no archive; the TowerSpec is read through the kit's real face query (face_section). Each check
names the failure it catches. Run from the repo root:
    python3 studio/context/tests/seoul_tower_needle_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from types import SimpleNamespace
from typing import Any

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_face_cuts as FCU  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_needle as N  # noqa: E402
import seoul_tower_needle_plan as P  # noqa: E402
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_crown as CRK  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_fin as FINK  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_stadium as STAD  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

REAL_TIER = CRK.tier          # the kit's own tier and roof stone, kept before install() swaps in recorders
REAL_ROOF_STONE = CRK.RS.roof_stone
REAL_FIN_TRIM = N.fin_trim    # the real trim, kept before install() swaps in the fake stadium's
EPS = 1e-6                    # float rounding only
BEARING = 0.0                 # NEEDLE's pad bearing (seoul_towers_loft: on the arrival axis, behind the drum)
WEST, NORTH, EAST, SOUTH = (-1.0, 0.0), (0.0, 1.0), (1.0, 0.0), (0.0, -1.0)
COMPASS = (WEST, NORTH, EAST, SOUTH)   # the settled fin order: drum side first, then clockwise seen from above
ROOT = SimpleNamespace(x=1700.0, y=-200.0)   # a fake drum centre: any point serves
DOOR = N.DoorSize(1.0, 1.0, 1.0)   # a fake door size: the composition doesn't read it
CENTRE = (ROOT.x + S.SHAFT_FOOT, ROOT.y)      # the fake place_on_pad's answer: any point on the bearing serves
SECTION_Z = (30.0, 100.0, 1600.0, 2900.0)     # the face query's heights: collar, drum fin, three fins, no fin
ROOF_TOPS = (750.0, 1500.0, 2250.0)           # brief 60 item 7's roof stone heights (the director: the stones' tops)
MASSING_WRAPS = ([0, 1, 2, 3], [0, 1], [])    # the fins whose wrap shows past each roof stone's ring in the massing
# the pieces in kit.md's composition order (form and place, skin, brackets, the ledges' caps, fins, roof stones,
# crown, collar, seal, show), each run of one piece's calls counted once
ORDER = ("place", "skin", "brackets", "cap", "fin", "roof_stone", "tier", "cap", "finial", "collar", "seal")
# a fake stadium trim for the drum-side fin (the real one reads the roof): a stub STUB_RUN out from the face up to
# STUB_TOP, and a foot rising from FOOT[0] at the face to FOOT[1] at the fin's projection at the street
STUB_RUN, STUB_TOP, FOOT = 20.0, 100.0, (120.0, 170.0)
TRIM_Z = (95.0, 110.0, 140.0)  # the face query's heights through the trim (over the collar's eave): the stub, the gap,
                               # over the foot
# a fake stadium for the real trim: a domed roof over a drum, the drum's line DRUM_IN in from the face at the collar's
# top and the roof's edge SLOT in from it, the roof's S DOME_TOP at the root falling as DOME_FALL r^2, its skin and
# depth SKIN and DEPTH, the housed columns' tops COLUMN_TOPS
DRUM_IN, SLOT, DOME_TOP, DOME_FALL, SKIN, DEPTH = 20.0, 2.0, 200.0, 0.0015, 1.3, 16.0
COLUMN_TOPS = [79.0, 78.5]
DRUM_FACETS = 120

results: list[tuple[bool, str]] = []


def check(ok: bool, msg: str) -> None:
    results.append((bool(ok), msg))


# ---------------------------------------------------------------------------------------------------- the recorders
calls: list[tuple[str, dict[str, Any]]] = []


def _recorder(name: str, returns: Any = None) -> Any:
    def rec(*args: Any, **kw: Any) -> Any:
        calls.append((name, dict(kw, args=args)))
        return returns(*args, **kw) if callable(returns) else []
    return rec


def _skin_out(sink: Any, face: F.Face, z0: float, z1: float, **_: Any) -> SKN.SkinOut:
    line = _ring((face.a0,), z0) if face.kind == F.FACE_CHAMFER else []
    return SKN.SkinOut([SKN.Pier((face.a1[0], face.a1[1], z1), 1.0, face.normal)], [], line)


def _ring(outline: F.Outline, z: float) -> list[tuple[F.Point3, F.Point3]]:
    return [((p[0], p[1], z), (0.0, 0.0, 0.0)) for p in outline]


def _collar_out(sink: Any, outline: F.Outline, z0: float, z1: float, **_: Any) -> COL.CollarOut:
    return COL.CollarOut([], outline, [_ring(outline, z1)])


def _fin_out(sink: Any, face: F.Face, z0: float, z1: float, thick: float, proj0: float, proj1: float,
             trim: Any = None) -> Any:
    return FINK.FinOut((), face, z0, z1, thick, proj0, proj1, trim)


def _origin() -> F.Point2:
    return P.face_point(CENTRE, BEARING, S.FIN_DRUM, S.COLLAR_TOP)


def _trim() -> FINK.Trim:
    return FINK.Trim(_origin(), ((0.0, FOOT[0]), (S.FIN_PROJ, FOOT[1])), STUB_RUN, STUB_TOP)


def _fin_trim(ctx: Any, fm: F.Form, bearing: float) -> FINK.Trim:
    return _trim()


def _eave_out(sink: Any, *args: Any, **_: Any) -> Any:
    return SimpleNamespace(eave_line=_ring(((0.0, 0.0),), args[-1]))


def _place_on_pad(ctx: Any, key: str, build: Any, meets: str) -> tuple[F.Point2, float]:
    calls.append(("place", dict(key=key, meets=meets, form=build(BEARING))))
    return CENTRE, BEARING


def _joint_quad(ctx: Any, fm: F.Form, centre: F.Point2, bearing: float) -> Any:
    """A fake joint opening on the drum-side face from the street to the collar's top (the real one needs the drum)."""
    n, half = S.fin_normal(S.FIN_DRUM, bearing), S.FIN_THICK   # any width but the fin's serves
    mid = P.face_point(centre, bearing, S.FIN_DRUM, S.COLLAR_Z0)
    a, b = (mid[0], mid[1] - half), (mid[0], mid[1] + half)
    out = (n[0] * KV.COLLAR_PROUD, n[1] * KV.COLLAR_PROUD)
    return SimpleNamespace(face_a=(a[0] + out[0], a[1] + out[1]), face_b=(b[0] + out[0], b[1] + out[1]),
                           shaft_a=a, shaft_b=b, z0=S.COLLAR_Z0, z1=S.COLLAR_TOP)


EXPORTS: list[str] = []   # the exporter modules asked for their face cuts, in order


def _tie_cut() -> tuple[F.Point2, F.Point2, float, float]:
    """A fake exported cut, as a plain (a, b, z0, z1): on the drum-side face above the collar, clear of its fin."""
    mid = P.face_point(CENTRE, BEARING, S.FIN_DRUM, S.COLLAR_TOP)
    y = mid[1] + S.FIN_THICK
    return ((mid[0], y), (mid[0], y + S.FIN_THICK / 2), S.COLLAR_TOP, S.COLLAR_TOP + S.FIN_THICK)


def _exporter(stem: str) -> Any:
    def face_cuts(ctx: Any) -> dict[str, list[Any]]:
        EXPORTS.append(stem)
        return {S.TOWER_KEY: [_tie_cut()]}
    return face_cuts


def install() -> None:
    N.SKN.skin = _recorder("skin", _skin_out)
    N.BR.brackets = _recorder("brackets")
    N.FIN.fin = _recorder("fin", _fin_out)
    N.RS.roof_stone = _recorder("roof_stone", _eave_out)
    N.CR.tier = _recorder("tier", _eave_out)
    N.CR.finial = _recorder("finial")
    N.CAP.cap = _recorder("cap")
    N.COL.collar = _recorder("collar", _collar_out)
    N.SEAL.seal = _recorder("seal")
    N.F.place_on_pad = _place_on_pad
    N.joint_quad = _joint_quad
    N._exporter = _exporter
    N.fin_trim = _fin_trim


def of(name: str) -> list[dict[str, Any]]:
    return [kw for n, kw in calls if n == name]


def near(a: float, b: float) -> bool:
    return abs(a - b) <= EPS


# ---------------------------------------------------------------------------------------------------- the checks
def _item7(z: float) -> tuple[float, float]:
    """Item 7's straight taper and chamfer at z, written out here so the spec's laws are checked against the brief."""
    t = z / S.TOP_Z
    return (S.SHAFT_FOOT + (S.SHAFT_TOP - S.SHAFT_FOOT) * t, S.CHAMFER_FOOT + (S.CHAMFER_TOP - S.CHAMFER_FOOT) * t)


def check_shaft() -> None:
    """Catches a wrong taper or chamfer law at the street and the top, and a course table that has drifted from item
    7 (each massing course is item 7's width and chamfer at its mid-height, within the export's rounding)."""
    for z in (0.0, S.TOP_Z):
        w, c = _item7(z)
        check(near(S.taper_at(z), w), "the straight taper at z %g: %.3f (expected %.3f)" % (z, S.taper_at(z), w))
    check(near(_item7(S.TOP_Z)[1], F.CHAMFER_OCTAGON), "item 7's chamfer reaches a regular octagon at the top")
    for i, (z0, z1, w, c) in enumerate(S.COURSES):
        w7, c7 = _item7((z0 + z1) / 2)
        check(abs(w - w7) <= S.MASSING_W_TOL and abs(c - c7) <= S.MASSING_CHAMFER_TOL
              and near(S.width_at(z0), w7) and near(S.chamfer_at(z0), c7),
              "course %d (%g to %g): the massing's %.2f, %.5f is item 7's %.3f, %.5f at its middle, and the spec's"
              % (i, z0, z1, w, c, w7, c7))


def check_courses() -> None:
    """Catches the form off the massing's course table: per course a prism at exactly its heights whose outline is the
    table's chamfered square, stepping in from the course below with a larger chamfer; the roof stones filling the
    gaps between the blocks, each ROOF_STONE_T tall, their tops at item 7's heights."""
    fm = P.form((0.0, 0.0), BEARING)
    passes = all(ok for ok, _ in F.checks(fm))
    check(len(fm.blocks) == len(S.COURSES) == len(S.SPANS) and fm.top == S.TOP_Z and passes,
          "the form has one block per course (%d), rises to %g and passes the kit's form checks"
          % (len(fm.blocks), S.TOP_Z))
    for i, (blk, (z0, z1, w, c)) in enumerate(zip(fm.blocks, S.COURSES)):
        want = F.chamfered((0.0, 0.0), w, w, c, BEARING).points
        off = max(math.dist(a, b) for a, b in zip(blk.bottom.points, want))
        check(blk.bottom == blk.top and (blk.z0, blk.z1) == (z0, z1) and off <= S.MASSING_W_TOL,
              "course %d: a prism from %g to %g, its outline the table's within %.3f" % (i, blk.z0, blk.z1, off))
        if i > 0:
            below = S.COURSES[i - 1]
            gap = z0 - below[1]
            check(gap == 0.0 or (gap == KV.ROOF_STONE_T and below[1] in S.ROOF_STONE_Z),
                  "course %d stands on course %d or on the roof stone filling the gap (%g) under it" % (i, i - 1, gap))
            check(w < below[2] and c > below[3], "course %d steps in %.2f a side and its chamfer grows %.5f"
                  % (i, (below[2] - w) / 2, c - below[3]))
    tops = tuple(z + KV.ROOF_STONE_T for z in S.ROOF_STONE_Z)
    check(tops == ROOF_TOPS, "the roof stones fill the massing's course gaps %s, their tops at item 7's %s"
          % (S.ROOF_STONE_Z, ROOF_TOPS))


def check_ledges(out: N.NeedleOut) -> None:
    """Catches a course step left open: a STONE cap on every step where a course stands on the one below (the gaps
    between the blocks hold the roof stones), round the course above on the course below's top."""
    caps = {kw["args"][3]: kw for kw in of("cap") if kw["args"][3] in S.LEDGE_Z}
    steps = [z1 for _, z1 in S.SPANS[:-1]]
    check(sorted(set(steps) - set(S.ROOF_STONE_Z)) == list(S.LEDGE_Z) and len(S.LEDGE_Z) > 0
          and len(steps) == len(S.LEDGE_Z) + len(S.ROOF_STONE_Z),
          "a ledge at every course step, a roof stone in every gap: %s" % (S.LEDGE_Z,))
    for z in S.LEDGE_Z:
        i = S.course_at(z, below=True)
        kw = caps.get(z)
        ok = kw is not None and kw["args"][1] == out.form.blocks[i].top.points
        ok = ok and kw["args"][2] == out.form.blocks[i + 1].bottom.points and kw.get("finish") == KV.STONE
        check(ok and not kw.get("soffit", False),
              "the ledge at %g: a STONE cap round course %d on course %d" % (z, i + 1, i))


def check_skin_courses() -> None:
    """Catches a skin span running past a ledge or a roof stone: every skin call lies inside one course's span."""
    for kw in of("skin"):
        z0, z1 = kw["args"][2], kw["args"][3]
        inside = [i for i, (a, b) in enumerate(S.SPANS) if a <= z0 and z1 <= b]
        crossed = [z for z in S.LEDGE_Z + S.ROOF_STONE_Z if z0 < z < z1]
        if len(inside) != 1 or len(crossed) > 0:
            check(False, "the skin from %g to %g crosses %s" % (z0, z1, crossed))
            return
    check(True, "no skin span crosses a ledge or a roof stone (%d calls)" % len(of("skin")))


def check_fin_taper() -> None:
    """Catches a fin law that doesn't start at FIN_PROJ past the straight taper at the street or doesn't reach 0 at
    its top, and fins that don't step per course: one piece per course from the fin's foot, each from its course's
    face out to the one straight outer line (so the projection jumps by the course's setback at each step), ending at
    FIN_TOPS or where that line meets the course's face."""
    for k, top in enumerate(S.FIN_TOPS):
        check(near(S.fin_proj(top, 0.0), S.FIN_PROJ) and S.fin_proj(top, top) == 0.0,
              "fin %d: projection %g at the street, 0 at its top %g" % (k, S.fin_proj(top, 0.0), top))
        pieces = S.fin_pieces(k)
        ok = pieces[0].z0 == S.fin_start(k) and pieces[-1].z1 <= top
        ok = ok and (pieces[-1].z1 == top or pieces[-1].proj1 == 0.0)
        for a, b in zip(pieces, pieces[1:]):
            ha, hb = S.COURSES[a.i][2] / 2, S.COURSES[b.i][2] / 2
            met = a.proj1 == 0.0 and b.z0 == S.SPANS[b.i][0]   # the line met a's face; b's narrower course shows it
            line = abs((a.proj1 + ha) - (b.proj0 + hb)) <= S.MASSING_W_TOL
            stepped = ((a.z1 == b.z0 and line) or met) and b.proj0 > a.proj1
            stone = a.z1 in S.ROOF_STONE_Z and b.z0 == a.z1 + KV.ROOF_STONE_T   # on through a roof stone's gap
            ok = ok and b.i == a.i + 1 and (stepped or stone)
        for pc in pieces:
            half = S.width_at(pc.z0) / 2
            ok = ok and near(pc.proj0 + half, S.fin_tip(k, pc.z0)) and pc.proj0 > 0.0 and pc.proj1 >= 0.0
        check(ok, "fin %d steps per course: %d pieces from %.2f to %.2f, its outer line one straight line"
              % (k, len(pieces), pieces[0].z0, pieces[-1].z1))


def check_compass() -> None:
    """Catches fins spiralling the wrong way or starting on the wrong face: fin 0 faces the drum (the arrival's face),
    each next fin a quarter turn clockwise seen from above (a negative plan cross product), in the settled compass
    order west, north, east, south."""
    for k in range(len(S.FIN_TOPS)):
        n = S.fin_normal(k, BEARING)
        check(math.dist(n, COMPASS[k]) <= EPS, "fin %d (top %g) faces %s" % (k, S.FIN_TOPS[k], COMPASS[k]))
        m = S.fin_normal((k + 1) % len(S.FIN_TOPS), BEARING)
        check(n[0] * m[1] - n[1] * m[0] < 0, "fin %d to fin %d turns clockwise seen from above" % (k, (k + 1) % len(S.FIN_TOPS)))
    centre = (ROOT.x + S.SHAFT_FOOT, ROOT.y)
    to_root = (ROOT.x - centre[0], ROOT.y - centre[1])
    n0 = S.fin_normal(S.FIN_DRUM, BEARING)
    check(n0[0] * to_root[0] + n0[1] * to_root[1] > 0, "the drum-side fin's face points at the drum's centre")


def check_built(out: N.NeedleOut) -> None:
    """Catches a fin built from the wrong height, the roof stones wrapping fins that have ended (or missing one), and
    a fin piece off its face."""
    fins = of("fin")
    for k in range(len(S.FIN_TOPS)):
        mine = [f for f in out.fins if f.k == k]
        low, high = min(f.z0 for f in mine), max(f.z1 for f in mine)
        check(near(low, S.fin_start(k)) and near(high, S.fin_end(k)) and high <= S.FIN_TOPS[k],
              "fin %d built from %g to %g (expected %g to %g, its top %g)"
              % (k, low, high, S.fin_start(k), S.fin_end(k), S.FIN_TOPS[k]))
        check(all(math.dist(f.face.normal, S.fin_normal(k, BEARING)) <= EPS for f in mine),
              "fin %d stands on the face it faces" % k)
    check(near(S.fin_start(S.FIN_DRUM), SDIM.DRUM_TOP / S.M_PER_STUD) and len(fins) == len(out.fins),
          "the drum-side fin springs from the collar's top %.2f" % S.fin_start(S.FIN_DRUM))
    for k in range(len(S.FIN_TOPS)):
        mine = [kw["args"] for kw in fins if math.dist(kw["args"][1].normal, S.fin_normal(k, BEARING)) <= EPS]
        trim = _trim() if k == S.FIN_DRUM else None   # only the drum-side fin meets the stadium
        want = [(p.z0, p.z1, S.FIN_THICK, p.proj0, p.proj1, trim) for p in S.fin_pieces(k)]
        on_course = all(a[1].z0 == S.SPANS[p.i][0] for a, p in zip(mine, S.fin_pieces(k)))
        check([tuple(a[2:]) for a in mine] == want and on_course,
              "fin %d is built as its %d course pieces, each on its course's face, %s" % (
                  k, len(want), "cut to the stadium's trim" if trim else "whole"))
    rows = [(kw["args"][2], {p.centre[2] for p in kw["args"][1]}) for kw in of("brackets")]
    check(rows == [(z, {z}) for z in S.ROOF_STONE_Z],
          "each roof stone's brackets hang over the piers of the course under it: %s" % rows)
    stones = of("roof_stone")
    check(len(stones) == len(S.ROOF_STONE_Z), "%d roof stones built (%d in the spec)" % (len(stones), len(S.ROOF_STONE_Z)))
    for kw, z in zip(stones, S.ROOF_STONE_Z):
        present = S.roof_wraps(z)
        wraps = kw["wraps"]
        facing = sorted(_facing(w) for w in wraps)
        shape = kw["args"][1]
        check(isinstance(shape, F.Shape) and F.FACE_CHAMFER in shape.kinds,
              "the roof stone at %g gets the shaft's chamfered Shape, so its eave reads the chamfers" % z)
        over = S.course_at(z + KV.ROOF_STONE_T)
        check(shape == out.form.blocks[over].bottom and out.form.blocks[over].z0 == z + KV.ROOF_STONE_T,
              "the roof stone at %g goes round course %d, which stands on its top" % (z, over))
        check(kw["args"][2] == z and facing == present,
              "the roof stone at %g wraps fins %s (spec.roof_wraps: %s)" % (z, facing, present))
        fronts = sorted((_facing(w), round(max(math.dist(p, CENTRE) for p in w[:2]) ** 2 - (S.FIN_THICK / 2) ** 2, 6))
                        for w in wraps)
        want = [(k, round(S.fin_tip(k, z) ** 2, 6)) for k in present]
        check(fronts == want, "the roof stone at %g wraps each fin at its outer line at the underside" % z)


def check_wrap_rule() -> None:
    """Catches a roof stone wrapping a fin whose wrap would sit inside its ring, or leaving out one whose wrap passes
    it: a fin standing on a roof stone's top is wrapped exactly when its line at the underside plus ROOF_WRAP_PROJ
    passes the stone's own projection, which gives the massing's set."""
    for z, seen in zip(S.ROOF_STONE_Z, MASSING_WRAPS):
        top = z + KV.ROOF_STONE_T
        projs = {k: S.wrap_reach(k, z) for k in S.fins_at(top)}
        want = [k for k, p in projs.items() if p + KV.ROOF_WRAP_PROJ > KV.ROOF_STONE_PROJ]
        check(S.roof_wraps(z) == want == seen, "the roof stone at %g (projecting %g, wraps %g) wraps fins %s of %s "
              "(the massing's %s)" % (z, KV.ROOF_STONE_PROJ, KV.ROOF_WRAP_PROJ, S.roof_wraps(z),
                                      {k: round(p, 1) for k, p in projs.items()}, seen))


def _facing(outline: F.Outline) -> int:
    """The fin an outline belongs to: the compass direction from the tower's centre to its middle."""
    m = (sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline))
    d = (m[0] - CENTRE[0], m[1] - CENTRE[1])
    return max(range(len(COMPASS)), key=lambda k: d[0] * COMPASS[k][0] + d[1] * COMPASS[k][1])


def check_skin(out: N.NeedleOut) -> None:
    """Catches a face or span left unskinned or skinned twice, the wrong pattern, and a fin's stone surround off the
    fin (each fin face's cut centred on that face at the cut's middle height)."""
    skins = of("skin")
    spans = S.skin_spans()
    want = [(i, f.index) for i in range(len(spans)) for f in out.form.faces(i)]
    got = [(spans.index((kw["args"][2], kw["args"][3])), kw["args"][1].index) for kw in skins]
    check(got == want and all(kw["pattern"] == S.PATTERN for kw in skins),
          "one %s skin per face per span: %d calls (%d wanted)" % (S.PATTERN, len(got), len(want)))
    for f in out.fins:
        i = next(j for j, (z0, z1) in enumerate(spans) if z0 < f.z1 and z1 > f.z0)
        kw = next(kw for kw in skins if kw["args"][1].index == f.face.index and kw["args"][2] == spans[i][0])
        zm = (max(f.z0, spans[i][0]) + min(f.z1, spans[i][1])) / 2
        ea, eb = kw["args"][1].edge_at(zm)
        half = math.dist(ea, eb) / 2
        spans_on = [F.edge_span(ea, eb, c.a, c.b) for c in kw["cuts"]]
        centred = [c for c in spans_on if near((c[0] + c[1]) / 2, half) and near(c[1] - c[0], S.FIN_THICK)]
        check(len(centred) == 1, "fin %d's cut is centred on its face in span %d (half length %.2f)" % (f.k, i, half))


def check_skin_foot() -> None:
    """Catches skin built behind the solid collar (or none above it), or a skin cut below the collar's top (the street
    door and the joint passage are the collar's openings, not the skin's)."""
    spans = S.skin_spans()
    lows = [c.z0 for kw in of("skin") for c in kw["cuts"]]
    check(spans[0][0] == S.COLLAR_TOP and min(z0 for z0, _ in spans) == S.COLLAR_TOP
          and all(z >= S.COLLAR_TOP for z in lows),
          "the skin starts at the collar's top %.2f and no skin cut reaches below it (lowest %.2f)"
          % (spans[0][0], min(lows)))


def check_crown() -> None:
    """Catches a gap or overlap in the crown's stack, or a finial top other than 1,000 m."""
    stack = [S.TOP_Z] + [z for _, z0, z1 in S.TIERS for z in (z0, z1)] + [S.FINIAL_Z0]
    pairs = list(zip(stack[::2], stack[1::2]))
    check(all(near(a, b) for a, b in pairs), "tiers and finial stack with no gap: %s" % pairs)
    tiers = [(kw["args"][3], kw["args"][4]) for kw in of("tier")]
    fin = of("finial")[0]["args"]
    check(tiers == [(z0, z1) for _, z0, z1 in S.TIERS] and fin[3] == S.FINIAL_Z0,
          "the built tiers %s and the finial from %g follow the spec" % (tiers, fin[3]))
    check(near(fin[4], S.HEIGHT_M / S.M_PER_STUD) and near(S.FINIAL_TOP * S.M_PER_STUD, S.HEIGHT_M),
          "the finial's top is %.2f (%g m)" % (fin[4], S.HEIGHT_M))


def check_crown_stack() -> None:
    """Catches the crown burying its finial: each real kit tier (seoul_towerkit_crown.tier) tops out at its own z1, the
    next tier starts there, and the finial stands its full height from the top tier's top to 1,000 m."""
    sink = SK.Sink(SR.RowWriter(), TR.HouseIds(), 0, S.TOWER_KEY, SR.STREAM_PERSISTENT)
    recorder, CRK.RS.roof_stone = CRK.RS.roof_stone, REAL_ROOF_STONE
    try:
        tops = [REAL_TIER(sink, CENTRE, w, z0, z1, accent=S.ACCENT, turn_deg=BEARING).top for w, z0, z1 in S.TIERS]
    finally:
        CRK.RS.roof_stone = recorder
    starts = [z0 for _, z0, _ in S.TIERS[1:]] + [S.FINIAL_Z0]
    check(tops == [z1 for _, _, z1 in S.TIERS] and tops == starts and near(S.FINIAL_TOP - tops[-1],
                                                                          S.FINIAL_TOP - S.FINIAL_Z0),
          "each tier tops out at its z1 %s, the next piece starts there, the finial stands %.2f clear"
          % (tops, S.FINIAL_TOP - tops[-1]))


def check_collar(out: N.NeedleOut) -> None:
    """Catches a collar that doesn't run from the street to the drum's top, that wraps the drum-side fin (it starts at
    the collar's top) or misses an outer one, or has no opening for the east door."""
    kw = of("collar")[0]
    z0, z1 = kw["args"][2], kw["args"][3]
    check(z0 == 0.0 and near(z1, SDIM.DRUM_TOP / S.M_PER_STUD), "the collar runs from %g to %.2f" % (z0, z1))
    wrapped = sorted(_facing(w) for w in kw["wraps"])
    outer = [k for k in range(len(S.FIN_TOPS)) if S.fin_start(k) < z1]
    check(wrapped == outer, "the collar wraps fins %s (the fins standing in it: %s)" % (wrapped, outer))
    door = out.door
    side = (door.a[1] - CENTRE[1]) * S.DOOR_TOWARD[1] + (door.a[0] - CENTRE[0]) * S.DOOR_TOWARD[0]
    opening = kw["openings"][0]
    out_n = S.fin_normal(S.DOOR_FIN, BEARING)
    pushed = all(near((o[0] - c[0]) * out_n[0] + (o[1] - c[1]) * out_n[1], KV.COLLAR_PROUD)
                 for o, c in ((opening[0], door.a), (opening[1], door.b)))
    check(pushed and opening[2:] == (door.z0, door.z1) and door.z0 == 0.0 and side > S.FIN_THICK / 2,
          "the east door is a collar opening on its outer face (COLLAR_PROUD out) from the street, on the fin's "
          "DOOR_TOWARD side (%.1f past the centre)"
          % side)
    joint = kw["openings"][1]
    quad = _joint_quad(None, out.form, CENTRE, BEARING)
    check(joint == quad and kw.get("accent") == S.ACCENT,
          "the joint's opening reaches the collar as the joint block's Quad, the collar in NEEDLE's accent metal")


def check_place() -> None:
    """Catches NEEDLE placed under another key, with the shaft meeting the drum, or by a form not its own."""
    kw = of("place")[0]
    form = kw["form"]
    check(kw["key"] == S.TOWER_KEY and kw["meets"] == F.MEETS_COLLAR and form.blocks == N.build_form(BEARING).blocks,
          "place_on_pad: NEEDLE's key, the collar meeting the drum, its form about the origin")


def check_caps() -> None:
    """Catches a crown step left without its cap both ways (the top where the upper piece steps in, the soffit where it
    overhangs)."""
    steps = [S.TOP_Z] + [z1 for _, _, z1 in S.TIERS]
    caps = [(kw["args"][3], kw.get("soffit", False)) for kw in of("cap") if kw["args"][3] not in S.LEDGE_Z]
    check(all("finish" in kw for kw in of("cap")), "no cap call omits its finish")
    roles = {kw.get("soffit", False): kw.get("finish") for kw in of("cap")}
    check(roles == {False: KV.STONE, True: KV.SOFFIT}, "the caps' finishes by role: tops STONE, soffits SOFFIT")
    want = [(z, soffit) for z in steps for soffit in (False, True)]
    check(caps == want, "caps both ways at each crown step: %s" % caps)


def check_show(out: N.NeedleOut) -> None:
    """Catches a chamfer or eave line left out of what build() returns for the show (one chamfer line per chamfer face
    per course, one eave line per roof stone, tier and the collar), or RUN_COUNTS saying otherwise."""
    chamfers = sum(1 for i in range(len(S.SPANS)) for f in out.form.faces(i) if f.kind == F.FACE_CHAMFER)
    eaves = len(S.ROOF_STONE_Z) + len(S.TIERS) + 1
    got = {KV.SHOW_EAVE: len(out.eave_lines), KV.SHOW_CHAMFER: len(out.chamfer_lines)}
    check(got == {KV.SHOW_EAVE: eaves, KV.SHOW_CHAMFER: chamfers} and got == N.RUN_COUNTS,
          "show lines returned %s (RUN_COUNTS %s)" % (got, N.RUN_COUNTS))


def check_add() -> None:
    """Catches add() off the Towers core's contract: on the core's writer it returns AddOut with the parts per piece
    and as many lines per role as RUN_COUNTS."""
    got = N.add(SimpleNamespace(root=ROOT), SR.RowWriter(), TR.HouseIds(), 0, SR.STREAM_PERSISTENT)
    lines = {KV.SHOW_EAVE: len(got.eave_lines), KV.SHOW_CHAMFER: len(got.chamfer_lines)}
    check(isinstance(got, N.AddOut) and isinstance(got.counts, dict) and lines == N.RUN_COUNTS,
          "add(ctx, rows, ids, parent_model, stream) -> AddOut with %s lines" % lines)


def _reach(section: FQ.FaceSection, n: F.Point2) -> float:
    return max((p[0] - CENTRE[0]) * n[0] + (p[1] - CENTRE[1]) * n[1] for o in section.outlines for p in o)


def check_sections(out: N.NeedleOut) -> None:
    """Catches the TowerSpec reading NEEDLE wrongly through the kit's face query: at each SECTION_Z the section reaches
    out on each compass face exactly as far as the stone there (the collar's COLLAR_PROUD round the shaft and its fins
    below its top; above it the shaft and each fin standing there; no fin where none stands), with the matching edge
    kinds."""
    sp = N.spec_of(N.site(SimpleNamespace(root=ROOT), door=DOOR))
    trim = _trim()
    for z in SECTION_Z + TRIM_Z:
        section = FQ.face_section(sp, z)
        kinds = {e.kind for e in section.edges}
        collar = KV.COLLAR_PROUD if z < S.COLLAR_TOP else 0.0
        reaches = []
        for k in range(len(S.FIN_TOPS)):
            fin_z = S.COLLAR_Z0 if collar > 0 else z
            fin = S.fin_reach(k, fin_z) if k in S.fins_at(fin_z) else 0.0
            if k == S.FIN_DRUM and collar == 0.0 and fin > 0.0:   # the trim keeps the stub and what stands on the foot
                qb = P.face_run(CENTRE, BEARING, k, z, trim.origin)
                fin = max([q1 - qb for _, q1 in trim.runs(qb, qb + fin, z)], default=0.0)
            reaches.append(fin)
            want = S.width_at(S.COLLAR_Z0 if collar > 0 else z) / 2 + fin + collar
            got = _reach(section, S.fin_normal(k, BEARING))
            check(near(got, want), "face_section at z %g reaches %.2f toward fin %d's face (%.2f wanted)"
                  % (z, got, k, want))
        has_fin = max(reaches) > 0.0 and collar == 0.0
        check((KV.EDGE_COLLAR in kinds) == (collar > 0) and (KV.EDGE_FIN in kinds) == has_fin,
              "face_section at z %g: edge kinds %s" % (z, sorted(kinds)))


def check_seal() -> None:
    """Catches a seal off the arrival's face, or low enough to meet that face's fin."""
    kw = of("seal")[0]
    centre, normal, key = kw["args"][1], kw["args"][2], kw["args"][3]
    on_face = [top for k, top in enumerate(S.FIN_TOPS) if math.dist(S.fin_normal(k, BEARING), normal) <= EPS]
    check(math.dist(normal, COMPASS[S.FIN_DRUM]) <= EPS and key == S.NAME_KEY,
          "the seal faces the arrival (%s) with NEEDLE's name" % (normal,))
    check(len(on_face) > 0 and centre[2] - KV.SEAL_SIZE / 2 > max(on_face),
          "the seal's foot %.1f stands above its face's fin top %s" % (centre[2] - KV.SEAL_SIZE / 2, on_face))


def check_palette() -> None:
    """Catches the layered palette's inputs missed: NEEDLE's accent metal on every roof stone, tier and the finial;
    one joint pitch for the whole skin (seoul_towerkit_values.joint_pitch of its joint count); grading on the spans
    from GRADE_Z up and on no other."""
    accents = [kw.get("accent") for name in ("roof_stone", "tier", "finial") for kw in of(name)]
    check(len(accents) > 0 and all(a == S.ACCENT for a in accents), "accent %s on %d roof stones, tiers and the finial"
          % (S.ACCENT, len(accents)))
    skins = of("skin")
    pitch = KV.joint_pitch(P.joints_at_base(P.form(CENTRE, BEARING), S.skin_spans()))
    check(all(kw["joint_pitch"] == pitch for kw in skins), "every skin call at the tower's joint pitch %g" % pitch)
    graded = sorted({kw["args"][2] for kw in skins if kw["graded"]})
    want = sorted({z0 for z0, _ in S.skin_spans() if z0 >= S.GRADE_Z})
    check(graded == want and len(want) > 0, "graded skin spans from %s (GRADE_Z %g)" % (graded, S.GRADE_Z))


def check_terrace() -> None:
    """Catches the terrace door off the east face, on the street door's side of the fin, inside the fin's collar wrap,
    or missing from the cuts, and the lift's side read the wrong way."""
    st = N.site(SimpleNamespace(root=ROOT), door=DOOR)
    door = st.terrace
    n = S.fin_normal(S.DOOR_FIN, BEARING)
    rel = (door.at[0] - CENTRE[0], door.at[1] - CENTRE[1])
    along = rel[0] * S.DOOR_TOWARD[0] + rel[1] * S.DOOR_TOWARD[1]
    on_face = near(rel[0] * n[0] + rel[1] * n[1], S.width_at(S.TERRACE_Z) / 2)
    clear = -along - door.width / 2 >= S.FIN_THICK / 2 + KV.COLLAR_PROUD - EPS
    cut = [c for c in st.cuts if c.z0 == S.TERRACE_Z and near(math.dist(c.a, c.b), door.width)]
    check(on_face and clear and len(cut) == 1, "the terrace door stands on the east face at the collar's top, past the "
                                               "fin's wrap away from the street door, and cuts the skin")
    skinned = [c for kw in of("skin") for c in kw["cuts"] if c.kind == KV.CUT_OPEN]
    check(len(cut) == 1 and cut[0].kind == KV.CUT_OPEN and len(skinned) == 1 and skinned[0].z0 == S.TERRACE_Z,
          "the terrace door is the skin's one open cut, at the foot of the lowest span (the rest are stone)")
    check(P.lift_side(SimpleNamespace(root=ROOT), CENTRE) == 1, "the lift hall opens toward +x (east of the drum)")


def check_exports() -> None:
    """Catches base_spec calling an exporter (the exporters read it: a cycle), or spec leaving their cuts out: spec is
    base_spec plus each exporter's face cuts for NEEDLE (the tie's as ties, the roof seat's as shoes)."""
    ctx = SimpleNamespace(root=ROOT)
    EXPORTS.clear()
    base = N.base_spec(ctx)
    check(EXPORTS == [], "base_spec asks no exporter for its cuts (asked %s)" % EXPORTS)
    full = N.spec(ctx)
    stems = [stem for stem, _ in N.EXPORTERS]
    extra = [c for c in full.cuts if c not in base.cuts]
    check(EXPORTS == stems and len(extra) == len(stems) and all((c.a, c.b, c.z0, c.z1) == _tie_cut() for c in extra),
          "spec adds each exporter's cut to base_spec's (asked %s, %d added)" % (EXPORTS, len(extra)))


def _fake_stadium() -> STAD.Stadium:
    face = P.face_point(CENTRE, BEARING, S.FIN_DRUM, S.COLLAR_TOP)
    edge = math.dist(face, (ROOT.x, ROOT.y)) - SLOT
    r = math.dist(face, (ROOT.x, ROOT.y)) - DRUM_IN
    turn = [2 * math.pi * k / DRUM_FACETS for k in range(DRUM_FACETS)]
    drum = tuple((ROOT.x + r * math.cos(a), ROOT.y + r * math.sin(a)) for a in turn)

    def inside(x: float, y: float) -> bool:
        return math.hypot(x - ROOT.x, y - ROOT.y) <= edge

    def deck(x: float, y: float) -> float:
        return DOME_TOP - DOME_FALL * ((x - ROOT.x) ** 2 + (y - ROOT.y) ** 2)
    box = (ROOT.x - edge, ROOT.y - edge, ROOT.x + edge, ROOT.y + edge)
    return STAD.Stadium(drum, inside, deck, SKIN, DEPTH, S.COLLAR_TOP, 0.0, DOME_TOP + SKIN, box)


def check_fin_trim() -> None:
    """Catches the drum-side fin's trim off the stadium (seoul_tower_needle.fin_trim on a fake domed roof and drum): its
    foot under the roof's top skin anywhere across the fin by more than SET, or standing more than twice SET over it on
    the fin's middle line (the dome's highest across it); its stub reaching past the drum's outer line, or not up to the
    housed columns' tops plus PILASTER_COVER; and the trim worked out inside a placement (the roof's inputs, which read
    this spec)."""
    stad = _fake_stadium()
    real_of, real_tops = STAD.of, N._housed_tops
    STAD.of, N._housed_tops = (lambda ctx: stad), (lambda ctx: COLUMN_TOPS)
    try:
        fm = P.form(CENTRE, BEARING)
        trim = REAL_FIN_TRIM(SimpleNamespace(root=ROOT), fm, BEARING)
    finally:
        STAD.of, N._housed_tops = real_of, real_tops
    n = S.fin_normal(S.FIN_DRUM, BEARING)
    across = (-n[1], n[0])
    worst_under, worst_over = 0.0, 0.0
    for i in range(int(S.fin_pieces(S.FIN_DRUM)[0].proj0) + 1):   # the fin's longest run, at its foot
        for j in range(-6, 7):
            t = S.FIN_THICK / 2 * j / 6
            p = (trim.origin[0] + n[0] * i + across[0] * t, trim.origin[1] + n[1] * i + across[1] * t)
            top = STAD.top(stad, p)
            if top is not None:
                worst_under = max(worst_under, top - trim.foot_at(i))
                if j == 0:
                    worst_over = max(worst_over, trim.foot_at(i) - top)
    check(worst_under <= TV.SET and worst_over <= 2 * TV.SET + EPS,
          "the foot follows the top skin: at most %.4f under it (SET %g), at most %.4f over it on the middle line"
          % (worst_under, TV.SET, worst_over))
    check(near(trim.stub_run, DRUM_IN) and near(trim.stub_top, max(COLUMN_TOPS) + KV.PILASTER_COVER),
          "the stub runs %.3f out to the drum's outer line (%g) and stands to %.3f, the columns' top plus "
          "PILASTER_COVER" % (trim.stub_run, DRUM_IN, trim.stub_top))
    ctx = SimpleNamespace(root=ROOT)
    st = N.site(ctx, door=DOOR)
    inner = []
    real_trim = N.fin_trim
    N.fin_trim = lambda c, fm, b: (inner.append(st.trim()), _trim())[1]   # a read of the fin from inside the trim
    try:
        with FCU.placing(ctx):
            placed = st.trim()
    finally:
        N.fin_trim = real_trim
    check(placed is not None and inner == [None],
          "a placement reads the trimmed fin (placements and builds read one fin); a read from inside the trim's own "
          "working-out (the roof's inputs read this spec) sees the fin whole")


def check_order() -> None:
    """Catches add() calling the pieces out of kit.md's composition order."""
    seen: list[str] = []
    for name, _ in calls:
        if len(seen) == 0 or seen[-1] != name:
            seen.append(name)
    check(tuple(seen) == ORDER, "add() calls the pieces in order: %s" % seen)


def main() -> int:
    install()
    ctx = SimpleNamespace(root=ROOT)
    out = N.build(ctx, SimpleNamespace(), door=DOOR)
    check_shaft()
    check_courses()
    check_ledges(out)
    check_skin_courses()
    check_fin_taper()
    check_compass()
    check_built(out)
    check_wrap_rule()
    check_skin(out)
    check_skin_foot()
    check_crown()
    check_crown_stack()
    check_collar(out)
    check_place()
    check_caps()
    check_show(out)
    check_seal()
    check_palette()
    check_order()
    check_sections(out)
    check_fin_trim()
    check_terrace()
    check_exports()
    check_add()
    failed = 0
    for ok, msg in results:
        print(("PASS " if ok else "FAIL ") + msg)
        failed += 0 if ok else 1
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
