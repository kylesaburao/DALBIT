#!/usr/bin/env python3
"""Offline check that s3's rig never reaches the towers' roof seat (brief 42): seoul_towers_roof_seat.face_band reads
seoul_production.rig_envelopes, so rig_envelopes and spine_lines (and everything they call) must never import or call
it. The archive's ctx from s1's plan core, a stub seoul_towers_roof_seat served by a finder that records every import
of it (its face_band raises if called), and four cases:
- no roof (seoul_roof hidden), the towers' loft as it is here (absent, or s4's real one);
- no roof and a stub seoul_towers_loft putting a square tower across each truss: every truss seats on the beam or on
  its tower's drum face (Source outline at the face's distance), at least one on the outline;
- a stub seoul_roof with roof_springs only: every spine seated on the roof's springs, the trusses boxed;
- a stub seoul_roof with spine_curves too: the curves are the spines, no truss envelope, and rig_envelopes calls
  nothing of the roof.
Each case: the roof seat never imported nor called, three spines of spine_lines' shape. Prints a FAIL line per failed
check and one DONE line; exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_cycle_test.py
"""
import importlib.abc
import importlib.machinery
import math
import runpy
import sys
import types
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import seoul_production as sp  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
from seoul_towers_values import TOWERS  # noqa: E402

GENERATOR = HERE.parent / "seoul_plan.py"
RT = runpy.run_path(str(HERE.parent / "seoul_production_rigtable.py"), run_name="notmain")
SPN = RT["SPN"]
ROOF, LOFT = SPN["ROOF"], SPN["LOFT"]
SEAT_STEM = "seoul_towers_roof_seat"   # the module that must stay out of the rig's reach
FACE_BAND = "face_band"                # its function reading rig_envelopes
SPINE_KEYS = {SPN[k] for k in ("SPINE_AZIMUTH", "SPINE_SOURCE", "SPINE_SEAT", "SPINE_LINE", "SPINE_HANG", "SPINE_W",
                               "SPINE_H")}
STUB_SPRING_SHARE = 0.8   # a stub spring or tower face this share of the truss's length out from its inner end
STUB_HALF = 30.0          # studs: a stub tower's half width across the truss's axis
STUB_TOP = 4000.0         # studs: a stub tower's loft top, far over the rig
STUB_SECTION = (2.0, 3.0)  # a stub spine curve's section (w, h)
SEAT_TOL = 1e-2           # studs: a seat this near the stub face lies on it (the spines are rounded to PRECISION)
FAILS = []
CALLS = []                # (module, function or event) per stub use


def expect(ok, message):
    if not ok:
        FAILS.append(message)
        print("FAIL " + message)


class SeatFinder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Serves the stub roof seat and records every import of it."""

    def find_spec(self, fullname, path=None, target=None):
        if fullname != SEAT_STEM:
            return None
        CALLS.append((SEAT_STEM, "import"))
        return importlib.machinery.ModuleSpec(fullname, self)

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        def face_band(*_):
            CALLS.append((SEAT_STEM, FACE_BAND))
            raise RuntimeError("seoul_production_cycle_test: %s.%s called from the rig" % (SEAT_STEM, FACE_BAND))

        setattr(module, FACE_BAND, face_band)


def stub(name, **attrs):
    mod = types.ModuleType(name)
    mod.__spec__ = importlib.machinery.ModuleSpec(name, None)
    for k, v in attrs.items():
        setattr(mod, k, v)
    return mod


def recorded(name, fn):
    def call(*args, **kwargs):
        CALLS.append((name, fn.__name__))
        return fn(*args, **kwargs)
    return call


def frame(ctx):
    """The archive's trusses (untrimmed), the rings' centre and each truss's axis."""
    trusses = RT["_trusses"](ctx)
    centre = RT["_rings"](ctx)[0]["Centre"]
    return trusses, centre, [SPN["axis"](t, centre) for t in trusses]


def out_at(ax, s, lateral=0.0):
    return (ax.inner[0] + s * ax.out[0] - lateral * ax.out[1], ax.inner[1] + s * ax.out[1] + lateral * ax.out[0])


def stub_roof(ctx, with_curves):
    trusses, _, axes = frame(ctx)
    role = "spine"
    mids = [SPN["depth"](t)[3] for t in trusses]
    seats = [out_at(ax, STUB_SPRING_SHARE * ax.length) + (z,) for ax, z in zip(axes, mids)]

    def roof_springs(_ctx):
        return [{ROOF["Role"]: role, ROOF["Point"]: p} for p in seats]

    def spine_curves(_ctx):
        return [{ROOF["Points"]: [p, out_at(ax, 0.0) + (p[2],)], ROOF["Section"]: STUB_SECTION}
                for p, ax in zip(seats, axes)]

    attrs = {ROOF["RoleSpine"]: role, ROOF["Springs"]: recorded(ROOF["Stem"], roof_springs)}
    if with_curves:
        attrs[ROOF["Curves"]] = recorded(ROOF["Stem"], spine_curves)
    return stub(ROOF["Stem"], **attrs)


def stub_loft(ctx):
    """A square tower per truss (TOWERS order), its drum face square to the truss at STUB_SPRING_SHARE of its length."""
    _, _, axes = frame(ctx)
    faces = [STUB_SPRING_SHARE * ax.length for ax in axes]
    rings = {}
    for row, ax, s in zip(TOWERS, axes, faces):
        sq = [out_at(ax, s, -STUB_HALF), out_at(ax, s + 2 * STUB_HALF, -STUB_HALF),
              out_at(ax, s + 2 * STUB_HALF, STUB_HALF), out_at(ax, s, STUB_HALF)]
        rings[row[LOFT["KeyCol"]]] = [(0.0, sq), (STUB_TOP, sq)]

    def loft(_ctx, key, source=None):
        return None, rings[key]

    return stub(LOFT["Stem"], **{LOFT["Loft"]: recorded(LOFT["Stem"], loft)}), faces


def run_case(label, ctx, modules):
    """rig_envelopes and spine_lines with modules (name -> stub, or None to hide it) in sys.modules; their results."""
    saved = {name: sys.modules.get(name) for name in list(modules) + [SEAT_STEM]}
    sys.modules.pop(SEAT_STEM, None)
    sys.modules.update(modules)
    del CALLS[:]
    try:
        boxes = sp.rig_envelopes(ctx)
        env_calls = list(CALLS)
        lines = sp.spine_lines(ctx)
    finally:
        for name, mod in saved.items():
            if mod is None:
                sys.modules.pop(name, None)
            else:
                sys.modules[name] = mod
    seat = [c for c in CALLS if c[0] == SEAT_STEM]
    expect(not seat, "%s: rig_envelopes and spine_lines never import or call %s (%s)" % (label, SEAT_STEM, seat))
    expect(len(lines) == 3, "%s: three spines, got %d" % (label, len(lines)))
    expect(all(set(s) == SPINE_KEYS for s in lines), "%s: every spine has spine_lines' keys" % label)
    return boxes, env_calls, lines


def truss_boxes(boxes):
    return [b for b in boxes if b["Role"] == rig.ENVELOPE_TRUSS]


def main():
    plan = runpy.run_path(str(GENERATOR), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    sys.meta_path.insert(0, SeatFinder())
    source = SPN["SPINE_SOURCE"]

    boxes, _, lines = run_case("no roof", ctx, {ROOF["Stem"]: None})
    expect(len(truss_boxes(boxes)) == 3, "no roof: the three trusses are boxed")
    expect(all(s[source] != SPN["SEAT_ROOF"] for s in lines), "no roof: no spine seated on the roof")

    loft, faces = stub_loft(ctx)
    _, _, lines = run_case("stub loft", ctx, {ROOF["Stem"]: None, LOFT["Stem"]: loft})
    trusses, centre, _ = frame(ctx)
    got = [s[source] for s in lines]
    expect(all(g in (SPN["SEAT_BEAM"], SPN["SEAT_OUTLINE"]) for g in got) and SPN["SEAT_OUTLINE"] in got,
           "stub loft: every truss seats on the beam or its tower's face, one at least on the face (%s)" % got)
    for truss, spine, face in zip(trusses, lines, faces):
        if spine[source] == SPN["SEAT_OUTLINE"]:
            s = SPN["seat_along"](truss, centre, spine[SPN["SPINE_SEAT"]])[0]
            expect(abs(s - face) <= SEAT_TOL, "stub loft: azimuth %s seats on its tower's face at %.3f, got %.3f"
                   % (truss["Azimuth"], face, s))
    expect((LOFT["Stem"], LOFT["Loft"]) in CALLS, "stub loft: the seats read the loft")

    boxes, _, lines = run_case("stub roof, springs", ctx, {ROOF["Stem"]: stub_roof(ctx, False)})
    expect(all(s[source] == SPN["SEAT_ROOF"] for s in lines), "stub roof, springs: every spine on the roof's springs")
    expect(len(truss_boxes(boxes)) == 3, "stub roof, springs: the three trimmed trusses are boxed")

    boxes, env_calls, lines = run_case("stub roof, curves", ctx, {ROOF["Stem"]: stub_roof(ctx, True)})
    expect(all(s[source] == SPN["SEAT_ROOF"] for s in lines), "stub roof, curves: the curves are the spines")
    expect(not truss_boxes(boxes), "stub roof, curves: no truss envelope (answer 123)")
    expect(not env_calls, "stub roof, curves: rig_envelopes calls nothing of the roof (%s)" % env_calls)
    expect(any(math.isclose(s[SPN["SPINE_W"]], STUB_SECTION[0]) for s in lines), "stub roof, curves: the curves' section")

    print("DONE seoul_production_cycle: %d failed" % len(FAILS))
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
