#!/usr/bin/env python3
"""Offline test for seoul_below_clear (s5's placement clearances): gap, axis_entry, towers_clear, on_plaza, clear and
frame_rect, exit_band, exit_bands and exit_gap on synthetic shapes and a minimal Layout stand-in.

Run from the repo root: python3 studio/context/tests/seoul_below_clear_test.py
"""
import math
import sys
import types
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import seoul_below_clear as C  # noqa: E402
from seoul_below_base import rect_poly  # noqa: E402

TOL = 1e-6


def square(cx, cy, side):
    return rect_poly((cx, cy), 0, side, side)


def layout_stub(towers, plaza_r):
    """The fields seoul_below_clear reads from a Layout: O's towers and plaza radius."""
    return types.SimpleNamespace(O=dict(towers={k: dict(name=k, poly=p, galleries=[]) for k, p in towers.items()},
                                        plaza_r=plaza_r))


def main():
    a, b = square(0, 0, 2), square(5, 0, 2)
    assert abs(C.gap(a, b) - 3.0) < TOL, C.gap(a, b)
    assert C.gap(a, square(1, 0, 2)) == 0.0
    assert abs(C.gap(a, square(4, 4, 2)) - math.hypot(2, 2)) < TOL

    tower = square(100, 0, 40)
    assert abs(C.axis_entry(tower, (0, 0), 0.0) - 80.0) < TOL
    assert C.axis_entry(tower, (0, 0), 90.0) is None

    L = layout_stub(dict(T=tower), plaza_r=50.0)
    assert C.towers_clear(L, square(40, 0, 10), 30.0)        # its face 45, the tower's 80: 35 apart
    assert not C.towers_clear(L, square(55, 0, 10), 30.0)    # 20 apart
    assert not C.towers_clear(L, square(80, 0, 10), 0.0)     # inside
    assert C.on_plaza(L, square(60, 0, 4)) and not C.on_plaza(L, square(45, 0, 4))

    blks = [("one", C.Block(square(0, 0, 4))), ("two", square(20, 0, 4))]
    assert C.clear(square(1, 1, 2), blks) == ["one"]
    assert C.clear(square(10, 0, 2), blks) == []

    g = dict(o=(0.0, 0.0), yaw=90.0)
    r = C.frame_rect(g, 10, 20, -3, 5)      # s along +y, t to its left (-x)
    xs, ys = sorted(q[0] for q in r), sorted(q[1] for q in r)
    assert abs(xs[0] + 5) < TOL and abs(xs[-1] - 3) < TOL and abs(ys[0] - 10) < TOL and abs(ys[-1] - 20) < TOL
    # an exit band: from the route's first point out along it to the reach radius, 2 * half wide
    route = dict(id="exit", a=(10.0, 0.0), b=(20.0, 0.0), half=3.0)
    band = C.exit_band(route, 50.0)
    xs, ys = sorted(q[0] for q in band), sorted(q[1] for q in band)
    assert abs(xs[0] - 10) < TOL and abs(xs[-1] - 50) < TOL and abs(ys[0] + 3) < TOL and abs(ys[-1] - 3) < TOL, band
    try:
        C.exit_band(dict(route, a=(60.0, 0.0), b=(70.0, 0.0)), 50.0)
        raise AssertionError("a route starting past the reach radius has no band")
    except ValueError:
        pass
    L.O["exits"] = [route]
    bands = C.exit_bands(L, 50.0)
    assert abs(C.exit_gap(bands, square(30, 10, 2))[0] - 6.0) < TOL     # its edge y 9, the band's 3
    assert C.exit_gap(bands, square(30, 0, 2)) == (0.0, "exit")
    assert abs(C.exit_gap(bands, square(55, 0, 2))[0] - 4.0) < TOL      # past the band's end at x 50
    assert C.exit_gap([], square(0, 0, 2)) == (math.inf, None)
    print("PASS seoul_below_clear: gap, axis_entry, towers_clear, on_plaza, clear, frame_rect, exit_band, exit_gap")


if __name__ == "__main__":
    main()
