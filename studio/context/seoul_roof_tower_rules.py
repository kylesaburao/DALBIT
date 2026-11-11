"""The roof clearance's rules between a Roof row and a Towers row (answer 127, brief 46 item 15, brief 59 item 4;
section `Roof`): the row classes and rules seoul_roof_checks applies, pure (values passed in, no rows and no ctx) but
for tower_tag, which reads the towers' seat, bearer and kit stone modules' published names. Plan studs.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

The rules
- Every Towers row (terraces, end screens, glass, the facade, the bearer's plates, caps, brace and wedges) keeps at
  least the slot (seoul_roof.slot_w) off every Roof row.
- A roof shoe's rows (seoul_towers_roof_seat.SHOE_ROLE, their house id's role: answer 127, the members land in them)
  may touch any Roof row, overlapping at most JOINT_TOL; so may a Towers row within two slot widths of a seat that the
  Roof row meets (brief 46 item 15).
- The kit's proud stone (its fins and pilasters, seoul_towerkit_fin's components, and its cap stone,
  seoul_towerkit_cap's) passes through the roof, which stops COPLANAR_SET off it (seoul_roof_fin_holes; seoul_roof_checks'
  fin check measures it): a Roof row may touch it, overlapping at most JOINT_TOL.
- SKY GATE's tip beam (seoul_towers_roof_brace.BEARER_BEAM_ROLE, its rows' Meta component) carries the return at E as
  the shoes carry the springs: it may touch any Roof row the same way, but the light line, its fills and the uplight
  housings (a mouth's or the return's: seoul_roof_edges' trim components) keep seoul_roof_edges.LINE_REVEAL off it,
  less only the rows' rounding (seoul_roof_edges.FIT_TOL): the line runs on through the beam's channel.

API
    PEER_TOWER, PEER_SHOE, PEER_BEARER, PEER_STONE: a Towers row's class; ROOF_RETURN_TRIM a Roof row's class (the return's trim).
    ID_SEP; role_of(source) -> a house id's role ("" for none).
    tower_tag(source, component) -> a Towers row's class from its Meta source id and component.
    roof_class(role, component, return_role, trim) -> ROOF_RETURN_TRIM or "".
    rule(roof_tag, peer_tag, at_seat, values) -> TowerRule; TowerValues(slot, tol, reveal, fit); LINE_TAGS the Roof
      classes that keep the reveal off the beam; LABELS the lines it reports, in order.
"""
from __future__ import annotations

import importlib
from typing import NamedTuple

import seoul_roof_fit as fit
import seoul_roof_fork_rules as fr

ROOF_BRACE = "seoul_towers_roof_brace"   # the tip bearer's module: its BEARER_BEAM_ROLE
KIT_FIN, KIT_CAP = "seoul_towerkit_fin", "seoul_towerkit_cap"   # the kit's stone modules: their Meta components
ID_SEP = "."              # an archive or house id's separator: house.skyscrapers.<role>.<nnn>
PEER_TOWER, PEER_SHOE, PEER_BEARER, PEER_STONE = "tower", "shoe", "bearer_beam", "kit_stone"
ROOF_RETURN_TRIM = "return_trim"
LINE_TAGS = (fr.ROOF_MOUTH_TRIM, ROOF_RETURN_TRIM)   # the warm line, its fills and housings, a mouth's or the return's

LBL_TOWER = "the towers (Towers rows, the slot)"
LBL_TOWER_SEAT = "the towers at the seats (touching allowed)"
LBL_BEARER_LINE = "the tip beam off the light line (the line's reveal)"
LBL_STONE = "the kit's fin, pilaster and cap stone (touching allowed: the roof stops COPLANAR_SET off it)"
LABELS = (LBL_TOWER, LBL_TOWER_SEAT, LBL_BEARER_LINE, LBL_STONE)


class TowerValues(NamedTuple):
    slot: float       # seoul_roof.slot_w
    tol: float        # JOINT_TOL
    reveal: float     # seoul_roof_edges.LINE_REVEAL
    fit: float        # seoul_roof_edges.FIT_TOL: the reveal's only slack


class TowerRule(NamedTuple):
    label: str
    clear: float      # the least distance (0 for a contact rule)
    contact: bool     # touching allowed, overlapping at most allow
    allow: float      # a contact rule's deepest overlap allowed; a distance rule's slack under clear


def role_of(source: str) -> str:
    """A house id's role (its second-last part), "" for an id without one."""
    parts = source.split(ID_SEP)
    return parts[-2] if len(parts) > 1 else ""


def stone_components() -> frozenset:
    """The kit's proud stone's Meta components: its fins', pilasters' and cap stone's."""
    fin, cap = importlib.import_module(KIT_FIN), importlib.import_module(KIT_CAP)
    return frozenset((fin.COMPONENT, fin.COMPONENT_PILASTER, cap.COMPONENT_CAP))


def tower_tag(source: str, component: str) -> str:
    """A Towers row's class: a shoe by its house id's role, the kit's stone and the tip beam by their Meta components,
    else a tower row."""
    if role_of(source) == importlib.import_module(fit.ROOF_SEAT).SHOE_ROLE:
        return PEER_SHOE
    if component in stone_components():
        return PEER_STONE
    return PEER_BEARER if component == importlib.import_module(ROOF_BRACE).BEARER_BEAM_ROLE else PEER_TOWER


def roof_class(role: str, component: str, return_role: str, trim: frozenset) -> str:
    """A Roof row's class here: the return's light line, fills and housings (its house id's role and a trim
    component), else ""."""
    return ROOF_RETURN_TRIM if role == return_role and component in trim else ""


def rule(roof_tag: str, peer_tag: str, at_seat: bool, v: TowerValues) -> TowerRule:
    """The rule between a Roof row of class roof_tag and a Towers row of class peer_tag, at_seat when they share a seat
    (the module docstring)."""
    if peer_tag == PEER_STONE:
        return TowerRule(LBL_STONE, 0.0, True, v.tol)
    if peer_tag == PEER_BEARER and roof_tag in LINE_TAGS:
        return TowerRule(LBL_BEARER_LINE, v.reveal, False, v.fit)
    if peer_tag in (PEER_SHOE, PEER_BEARER) or at_seat:
        return TowerRule(LBL_TOWER_SEAT, 0.0, True, v.tol)
    return TowerRule(LBL_TOWER, v.slot, False, v.tol)
