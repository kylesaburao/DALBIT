"""The stadium roof's ribs module (brief 42; b1's section `Roof`), run by seoul_roof.section in seoul_roof.MODULES'
order. Not yet built: build writes nothing and checks returns no line.

It will own the oak lattice (answer 121): both rib families (seoul_roof_geom.ribs) lifted onto S, cut between their
crossings, the dark bronze nodes at every crossing (crossings) with their brass bolt caps, and the through-tenon
ends where a rib meets a spine, an edge beam or a tower edge.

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
