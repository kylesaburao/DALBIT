"""The roof clearance's exception for the stadium wall's fork family (brief 56 items 14, 21 and 40; section `Roof`):
the row classes and rules seoul_roof_checks applies between a Roof row and a Stadium row in the family, pure (values
passed in, no rows and no ctx) but for family(), which reads the forks module. Plan studs.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

The rules (brief 56 items 21 and 40, b2's review)
- The wall's fork family (seoul_stadium_wall_forks.FAMILY: every row in a model named with its MODEL_PREFIX, or under
  one: branches, fills, node and packed plates, bolts, tenons, seats, bases, uplights, top shoes and show strips) is
  left out of the drum's dims.OPEN_BAND_MIN band; every other Stadium row keeps it. A top shoe is a row of its
  TOP_SHOE component.
- A mouth edge beam's rows (seoul_roof_edges' mouth house id) are the beam (its structural components: the oak
  lengths, cores, end plates and springers) and its trim (the light line, its fills and the uplight housings).
- A top shoe may touch the beam's rows, overlapping at most JOINT_TOL, and keeps the line's reveal (seoul_roof_edges.
  LINE_REVEAL, less only the rows' rounding, seoul_roof_edges.FIT_TOL) off the trim's rows: the line runs on
  unbroken through each shoe's open slot (brief 56 item 41).
- Any other family row never touches a mouth's rows: its least gap exceeds JOINT_TOL.
- Every family row keeps at least the forks' measured tower-edge clearance (the end branches' least) from the tower
  edges' rows, and at least their measured rib clearance from every other Roof row.

API
    PEER_FORK, PEER_FORK_SHOE: a Stadium row's class in the family; FORK_TAGS both.
    ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM, ROOF_TOWER_EDGE: a Roof row's class; "" any other.
    Family(models, shoe, rib, tower_edge); family(forks, ctx) -> Family.
    RoofRoles(mouth, tower, beam, trim): the edges' house id roles and the mouth's beam and trim components.
    roof_class(role, component, roles) -> a Roof row's class from its house id's role and its Meta component.
    in_family(fam, names, component) -> the peer class of a row whose model chain is named names, or "".
    rule(roof_tag, peer_tag, values) -> ForkRule; ForkValues(rib, tower_edge, reveal, tol, fit); LABELS the lines
      it reports, in order.
"""
from __future__ import annotations

from typing import Any, NamedTuple, Sequence

PEER_FORK, PEER_FORK_SHOE = "fork", "fork_shoe"
FORK_TAGS = (PEER_FORK, PEER_FORK_SHOE)
ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM, ROOF_TOWER_EDGE = "mouth_beam", "mouth_trim", "tower_edge"
ROOF_MOUTH = (ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM)

LBL_SHOE = "the wall's top shoes at the mouth edge beams (touching allowed)"
LBL_SHOE_TRIM = "the wall's top shoes off the mouths' light lines and housings (the line's reveal)"
LBL_MOUTH = "the wall's forks off the mouth edge beams (no touch)"
LBL_TOWER_EDGE = "the wall's forks from the tower edges (the forks' measured clearance)"
LBL_RIB = "the wall's forks from the roof (the forks' measured rib clearance)"
LABELS = (LBL_SHOE, LBL_SHOE_TRIM, LBL_MOUTH, LBL_TOWER_EDGE, LBL_RIB)


class Family(NamedTuple):
    models: tuple[str, ...]      # model-name prefixes
    shoe: str                    # the top shoes' Meta component
    rib: float                   # the forks' measured clearance from the Roof rows but the mouths' and tower edges'
    tower_edge: float            # the forks' measured clearance from the tower edges (studs)


class RoofRoles(NamedTuple):
    mouth: str                   # a mouth edge beam's house id role
    tower: str                   # a tower edge's house id role
    beam: frozenset              # the mouth's structural components (the edge beam itself)
    trim: frozenset              # the mouth's light line, fills and housings


class ForkValues(NamedTuple):
    rib: float
    tower_edge: float
    reveal: float     # the light line's reveal (seoul_roof_edges.LINE_REVEAL)
    tol: float        # JOINT_TOL
    fit: float        # the rows' rounding (seoul_roof_edges.FIT_TOL): the reveal's only slack


class ForkRule(NamedTuple):
    label: str
    clear: float      # the least distance (0 for a contact rule)
    contact: bool     # touching allowed, overlapping at most allow
    allow: float      # a contact rule's deepest overlap allowed; a distance rule's slack under clear
    strict: bool      # a distance rule's least gap must exceed clear (no slack)


def family(forks: Any, ctx: Any) -> Family:
    """The family as the forks module names it (its FAMILY's MODEL_PREFIX and TOP_SHOE) with the clearances it
    measured (fork_clearances(ctx) at its RIB_CLEAR and TOWER_EDGE_CLEAR keys)."""
    fam = forks.FAMILY
    clear = forks.fork_clearances(ctx)
    return Family((fam.MODEL_PREFIX,), fam.TOP_SHOE, clear[forks.RIB_CLEAR], clear[forks.TOWER_EDGE_CLEAR])


def roof_class(role: str, component: str, roles: RoofRoles) -> str:
    """A Roof row's class from its house id's role and its Meta component."""
    if role == roles.mouth:
        if component in roles.beam:
            return ROOF_MOUTH_BEAM
        return ROOF_MOUTH_TRIM if component in roles.trim else ""
    return ROOF_TOWER_EDGE if role == roles.tower else ""


def in_family(fam: Family, names: Sequence[str], component: str) -> str:
    """A Stadium row's class: in the family when a model it is in (names, its own model's first, then each parent's)
    is named with one of the family's prefixes, a shoe by its component; "" otherwise."""
    if not any(n.startswith(fam.models) for n in names):
        return ""
    return PEER_FORK_SHOE if component == fam.shoe else PEER_FORK


def rule(roof_tag: str, peer_tag: str, v: ForkValues) -> ForkRule:
    """The rule between a Roof row of class roof_tag and a family row of class peer_tag (the module docstring)."""
    if roof_tag in ROOF_MOUTH:
        if peer_tag != PEER_FORK_SHOE:
            return ForkRule(LBL_MOUTH, v.tol, False, 0.0, True)
        if roof_tag == ROOF_MOUTH_BEAM:
            return ForkRule(LBL_SHOE, 0.0, True, v.tol, False)
        return ForkRule(LBL_SHOE_TRIM, v.reveal, False, v.fit, False)
    if roof_tag == ROOF_TOWER_EDGE:
        return ForkRule(LBL_TOWER_EDGE, v.tower_edge, False, v.tol, False)
    return ForkRule(LBL_RIB, v.rib, False, v.tol, False)
