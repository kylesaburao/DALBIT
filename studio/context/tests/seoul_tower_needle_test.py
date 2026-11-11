#!/usr/bin/env python3
"""NEEDLE's spec, plan and composition (studio/context/seoul_tower_needle.py, _spec.py, _plan.py), offline: the kit's
pieces that still raise are faked here by recorders (each records its piece and arguments), so add() runs on a tiny
fake ctx with no archive. Each check names the failure it catches. Run from the repo root:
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
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_tower_needle as N  # noqa: E402
import seoul_tower_needle_plan as P  # noqa: E402
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402

EPS = 1e-6                    # float rounding only
BEARING = 0.0                 # NEEDLE's pad bearing (seoul_towers_loft: on the arrival axis, behind the drum)
WEST, NORTH, EAST, SOUTH = (-1.0, 0.0), (0.0, 1.0), (1.0, 0.0), (0.0, -1.0)
COMPASS = (WEST, NORTH, EAST, SOUTH)   # the settled fin order: drum side first, then clockwise seen from above
ROOT = SimpleNamespace(x=1700.0, y=-200.0)   # a fake drum centre: any point serves
DOOR = N.DoorSize(1.0, 1.0)   # a fake door: the composition doesn't read its size
# the pieces in kit.md's composition order (form and place, skin, brackets, fins, roof stones, crown, collar, seal,
# show), each run of one piece's calls counted once
ORDER = ("place", "skin", "brackets", "fin", "roof_stone", "tier", "cap", "finial", "collar", "seal", "show_line")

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
    return SKN.SkinOut([SKN.Pier((face.a1[0], face.a1[1], z1), 1.0, face.normal)], [])


def _collar_out(sink: Any, outline: F.Outline, z0: float, z1: float, **_: Any) -> COL.CollarOut:
    return COL.CollarOut([], outline, [(p[0], p[1], z1) for p in outline])


def _place(ctx: Any, form: F.Form, bearing: float, meets: str) -> F.Point2:
    calls.append(("place", dict(meets=meets)))
    return (ctx.root.x + S.SHAFT_FOOT, ctx.root.y)


def install() -> None:
    N.SKN.skin = _recorder("skin", _skin_out)
    N.BR.brackets = _recorder("brackets")
    N.FIN.fin = _recorder("fin")
    N.RS.roof_stone = _recorder("roof_stone")
    N.CR.tier = _recorder("tier")
    N.CR.finial = _recorder("finial")
    N.CAP.cap = _recorder("cap")
    N.COL.collar = _recorder("collar", _collar_out)
    N.SEAL.seal = _recorder("seal")
    N.SHOW.show_line = _recorder("show_line")
    N.F.place = _place


def of(name: str) -> list[dict[str, Any]]:
    return [kw for n, kw in calls if n == name]


def near(a: float, b: float) -> bool:
    return abs(a - b) <= EPS


# ---------------------------------------------------------------------------------------------------- the checks
def check_shaft() -> None:
    """Catches a wrong taper or chamfer law: width and chamfer at the foot, the first roof stone and the top, and a
    shaft top that isn't a regular octagon."""
    for z in (0.0, S.ROOF_STONE_Z[0], S.TOP_Z):
        t = z / S.TOP_Z
        w = S.SHAFT_FOOT + (S.SHAFT_TOP - S.SHAFT_FOOT) * t
        c = S.CHAMFER_FOOT + (S.CHAMFER_TOP - S.CHAMFER_FOOT) * t
        check(near(S.width_at(z), w) and near(S.chamfer_at(z), c),
              "shaft at z %g: width %.3f, chamfer %.4f (expected %.3f, %.4f)" % (z, S.width_at(z), S.chamfer_at(z), w, c))
    top = P.shaft((0.0, 0.0), BEARING, S.TOP_Z).points
    sides = [math.dist(top[i], top[(i + 1) % len(top)]) for i in range(len(top))]
    check(max(sides) - min(sides) <= EPS and near(S.width_at(S.TOP_Z), S.SHAFT_TOP),
          "the shaft's top is a regular octagon %g across (sides %.4f..%.4f)" % (S.SHAFT_TOP, min(sides), max(sides)))
    fm = P.form((0.0, 0.0), BEARING)
    joined = all(fm.blocks[i].top == fm.blocks[i + 1].bottom for i in range(len(fm.blocks) - 1))
    check(joined and fm.top == S.TOP_Z and all(ok for ok, _ in F.checks(fm)),
          "the form's %d blocks touch at the roof stones, rise to %g and pass the kit's form checks"
          % (len(fm.blocks), S.TOP_Z))


def check_fin_taper() -> None:
    """Catches a fin law that doesn't start at FIN_PROJ at the street or doesn't reach 0 at its top."""
    for k, top in enumerate(S.FIN_TOPS):
        check(near(S.fin_proj(top, 0.0), S.FIN_PROJ) and S.fin_proj(top, top) == 0.0,
              "fin %d: projection %g at the street, 0 at its top %g" % (k, S.fin_proj(top, 0.0), top))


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
        check(near(low, S.fin_start(k)) and near(high, S.FIN_TOPS[k]),
              "fin %d built from %g to %g (expected %g to %g)" % (k, low, high, S.fin_start(k), S.FIN_TOPS[k]))
        check(all(math.dist(f.face.normal, S.fin_normal(k, BEARING)) <= EPS for f in mine),
              "fin %d stands on the face it faces" % k)
    check(near(S.fin_start(S.FIN_DRUM), SDIM.DRUM_TOP / S.M_PER_STUD) and len(fins) == len(out.fins),
          "the drum-side fin springs from the collar's top %.2f" % S.fin_start(S.FIN_DRUM))
    for k, top in enumerate(S.FIN_TOPS):
        mine = [kw["args"] for kw in fins if math.dist(kw["args"][1].normal, S.fin_normal(k, BEARING)) <= EPS]
        joined = all(near(mine[j][3], mine[j + 1][2]) for j in range(len(mine) - 1))
        check(joined and near(mine[0][5], S.fin_proj(top, S.fin_start(k))) and mine[-1][6] == 0.0,
              "fin %d's pieces are contiguous, projecting %.2f at its foot and 0 at its top"
              % (k, mine[0][5]))
    stones = of("roof_stone")
    check(len(stones) == len(S.ROOF_STONE_Z), "%d roof stones built (%d in the spec)" % (len(stones), len(S.ROOF_STONE_Z)))
    for kw, z in zip(stones, S.ROOF_STONE_Z):
        present = [k for k, top in enumerate(S.FIN_TOPS) if S.fin_start(k) <= z < top]
        wraps = kw["wraps"]
        facing = sorted(_facing(w) for w in wraps)
        check(kw["args"][2] == z and facing == present,
              "the roof stone at %g wraps fins %s (the fins standing there: %s)" % (z, facing, present))


def _facing(outline: F.Outline) -> int:
    """The fin an outline belongs to: the compass direction from its inner end to its tip."""
    d = (outline[1][0] - outline[0][0], outline[1][1] - outline[0][1])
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
        pts = out.form.blocks[i].outline_at(zm)
        half = math.dist(pts[f.face.index], pts[(f.face.index + 1) % len(pts)]) / 2
        centred = [c for c in kw["cuts"] if near((c[0] + c[1]) / 2, half) and near(c[1] - c[0], S.FIN_THICK)]
        check(len(centred) == 1, "fin %d's cut is centred on its face in span %d (half length %.2f)" % (f.k, i, half))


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


def check_collar() -> None:
    """Catches a collar that doesn't run from the street to the drum's top."""
    kw = of("collar")[0]
    z0, z1 = kw["args"][2], kw["args"][3]
    check(z0 == 0.0 and near(z1, SDIM.DRUM_TOP / S.M_PER_STUD), "the collar runs from %g to %.2f" % (z0, z1))


def check_seal() -> None:
    """Catches a seal off the arrival's face, or low enough to meet that face's fin."""
    kw = of("seal")[0]
    centre, normal, key = kw["args"][1], kw["args"][2], kw["args"][3]
    on_face = [top for k, top in enumerate(S.FIN_TOPS) if math.dist(S.fin_normal(k, BEARING), normal) <= EPS]
    check(math.dist(normal, COMPASS[S.FIN_DRUM]) <= EPS and key == S.NAME_KEY,
          "the seal faces the arrival (%s) with NEEDLE's name" % (normal,))
    check(len(on_face) > 0 and centre[2] - KV.SEAL_SIZE / 2 > max(on_face),
          "the seal's foot %.1f stands above its face's fin top %s" % (centre[2] - KV.SEAL_SIZE / 2, on_face))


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
    out = N.add(ctx, sink=SimpleNamespace(), runs=object(), bearing=BEARING, door=DOOR)
    check_shaft()
    check_fin_taper()
    check_compass()
    check_built(out)
    check_skin(out)
    check_crown()
    check_collar()
    check_seal()
    check_order()
    failed = 0
    for ok, msg in results:
        print(("PASS " if ok else "FAIL ") + msg)
        failed += 0 if ok else 1
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
