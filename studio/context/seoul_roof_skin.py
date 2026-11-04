"""The stadium roof's skin module (brief 42; b1's section `Roof`), run by seoul_roof.section in seoul_roof.MODULES'
order. Not yet built: build writes nothing and checks returns no line.

It will own the top skin (answers 122, 128, 138): the deck boards on the ribs, the Stainless shingle courses on
seoul_roof_geom.courses (seams over the ribs, each course lapping the one below) and the raised tiles chosen by
seoul_roof_geom.raised.

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes its rows through w (the section's seoul_rows.RowWriter), reading the geometry
        from shell (a seoul_roof_geom.Shell), the spines from curves (seoul_roof.spine_curves_of' records) and
        every value from dims (seoul_roof_dims).
    checks(ctx, tables, shell, dims) -> [(passed, message)]: its own checks, run by seoul_roof.checks.
"""
from typing import Any


def build(w: Any, shell: Any, dims: Any, curves: Any = None) -> None:
    return None


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list:
    return []
