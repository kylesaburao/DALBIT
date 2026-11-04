"""The stadium roof's edges module (brief 42; b1's section `Roof`), run by seoul_roof.section in seoul_roof.MODULES'
order. Not yet built: build writes nothing and checks returns no line.

It will own the mouths' deep oak-clad edge beams with their warm light line underneath (answers 119, 125), on
Shell.mouth, and the oak tower edges along each tower's face across b3's lit slot (answer 127), on Shell.tower_edge;
the uplights along the edge beams (answer 126).

API (seoul_roof's module contract)
    build(w, shell, dims) -> None: writes its rows through w (the section's seoul_rows.RowWriter), reading the geometry
        from shell (a seoul_roof_geom.Shell) and every value from dims (seoul_roof_dims).
    checks(ctx, tables, shell, dims) -> [(passed, message)]: its own checks, run by seoul_roof.checks.
"""
from typing import Any


def build(w: Any, shell: Any, dims: Any) -> None:
    return None


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list:
    return []
