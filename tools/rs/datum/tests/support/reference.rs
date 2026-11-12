//! The parity test's Python reference, run as `python3 -I -c REFERENCE <context_plan.py>`.

/// The reference program. Its docstring is the protocol.
pub const REFERENCE: &str = r##""""The parity test's reference: runs studio/context/context_plan.py by path (runpy, run_name "notmain", from the
caller's temp cwd; no other context module is imported) and answers requests read from stdin, one per line, fields
tab-separated:

  names                             every top-level name that isn't a dunder or a module: "name<TAB><NAME>"
  value <ROOT>                      the value at ROOT (dotted: DESIGNS.hanji_lantern), as lines (below)
  keys <ROOT>                       only the map line of the dict at ROOT
  rect <tower>                      rect(BY[tower])                          under "rect.<tower>"
  extents <tower>                   extents(BY[tower])                       under "extents.<tower>"
  rect_dist <id> <x> <y> <tower>    rect_dist(x, y, rect(BY[tower]))        under "rect_dist.<id>"
  turned_reach <id> <h> <yaw> <c>   turned_reach(h, yaw, c)                  under "turned_reach.<id>"
  catmull <route> <i> <s>           TAXI_ROUTES[route]'s spline point i, s as seoul_plan samples it
                                                                             under "catmull.<route>.<i>.<s>"

Value lines are "<path><TAB><kind><TAB><value>": bool (True or False), int (decimal), float (the IEEE bits as an
unsigned decimal), str (the text), none, list (its length; items follow at <path>.<index>) and map (its keys sorted
and joined by ","; entries follow at <path>.<key>). Numbers in requests are Python float literals.
"""
import runpy
import struct
import sys
import types


def emit(path, v):
    if isinstance(v, bool):
        print(f"{path}\tbool\t{v}")
    elif isinstance(v, int):
        print(f"{path}\tint\t{v}")
    elif isinstance(v, float):
        print(f"{path}\tfloat\t{struct.unpack('<Q', struct.pack('<d', v))[0]}")
    elif isinstance(v, str):
        assert "\t" not in v and "\n" not in v, path
        print(f"{path}\tstr\t{v}")
    elif v is None:
        print(f"{path}\tnone\t")
    elif isinstance(v, (list, tuple)):
        print(f"{path}\tlist\t{len(v)}")
        for i, x in enumerate(v):
            emit(f"{path}.{i}", x)
    elif isinstance(v, dict):
        keys = sorted(v)
        print(f"{path}\tmap\t{','.join(keys)}")
        for k in keys:
            emit(f"{path}.{k}", v[k])
    else:
        raise TypeError(f"{path}: {type(v).__name__}")


def resolve(ns, root):
    v = ns
    for part in root.split("."):
        v = v[part]
    return v


def main():
    ns = runpy.run_path(sys.argv[1], run_name="notmain")
    by = ns["BY"]
    for line in sys.stdin.read().splitlines():
        f = line.split("\t")
        op = f[0]
        if op == "names":
            for name, v in ns.items():
                if not (name.startswith("__") and name.endswith("__")) and not isinstance(v, types.ModuleType):
                    print(f"name\t{name}")
        elif op == "value":
            emit(f[1], resolve(ns, f[1]))
        elif op == "keys":
            print(f"{f[1]}\tmap\t{','.join(sorted(resolve(ns, f[1])))}")
        elif op == "rect":
            emit(f"rect.{f[1]}", ns["rect"](by[f[1]]))
        elif op == "extents":
            emit(f"extents.{f[1]}", ns["extents"](by[f[1]]))
        elif op == "rect_dist":
            emit(f"rect_dist.{f[1]}", ns["rect_dist"](float(f[2]), float(f[3]), ns["rect"](by[f[4]])))
        elif op == "turned_reach":
            emit(f"turned_reach.{f[1]}", ns["turned_reach"](float(f[2]), float(f[3]), float(f[4])))
        elif op == "catmull":
            r, i, s = int(f[1]), int(f[2]), int(f[3])
            pts, samples = ns["TAXI_ROUTES"][r]["pts"], ns["TAXI_SAMPLES"]
            n = len(pts)
            emit(f"catmull.{r}.{i}.{s}", ns["catmull"](pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n],
                                                         s / samples))
        else:
            raise ValueError(f"unknown request {line!r}")


main()
"##;
