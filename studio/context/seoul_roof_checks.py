"""The stadium roof's whole-section checks (brief 42, answers 119 to 131 and 137 to 142; b1's section `Roof`), the last
of seoul_roof.MODULES: it writes no part and checks every Roof row, whichever of the other modules have built theirs,
after every section has run (ctx.tables holds Site, Stadium, Production, Towers, Below and Roof). With no Roof row each
line reports what it measured (0 rows) and passes; with rows, a violation FAILs. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes nothing.
    checks(ctx, tables, shell, dims) -> [(passed, message)], tables the Roof's own (encoded, with seoul_roof.section's
      MODULE_ROWS). The lines:
      clearance  every Roof row's least distance (exact, between the parts' convex solids) to the peers' rows:
                   Stadium (the drum's fin crown, cornice and end screens) at least dims.OPEN_BAND_MIN, but the wall's
                     fork family (brief 56 items 21 and 40, seoul_roof_fork_rules: WALL_FORKS' FAMILY, when that
                     module is written): a top shoe may touch the mouth edge beams' structural rows (MOUTH_BEAM),
                     overlapping at most JOINT_TOL, and keeps seoul_roof_edges.LINE_REVEAL (less FIT_TOL) off their
                     light line, fills and housings (MOUTH_TRIM); every other family row's least gap to a mouth's
                     rows exceeds JOINT_TOL; every family row at least the forks' measured tower-edge clearance from
                     the tower edges' rows and their measured rib clearance from every other Roof row (WALL_FORKS'
                     fork_clearances(ctx));
                   Towers by seoul_roof_tower_rules: every row at least the slot (seoul_roof.slot_w), but the
                     shoes, SKY GATE's tip beam, the kit's fin, pilaster and cap stone and, a Roof row meeting a
                     seat (seoul_roof_fit.seat_boxes: a spring's
                     shoe and member end), a Towers row within two slot widths of that seat may touch, overlapping at
                     most JOINT_TOL; the light line, fills and housings keep LINE_REVEAL off the tip beam;
                   Production: the rings at least dims.RING_CLEAR, the exposed members' rows (s3's rig_envelopes
                     carrying Exposed: the columns and beam at a tower's glass, beside the seats) at least
                     dims.BEAM_GAP, and every other row (fixtures, speakers, pylons, columns, cross members) at least
                     dims.FIXTURE_CLEAR, a Roof row at a seat at least dims.BEAM_GAP from any; the primary hangers
                     and their saddles (the spine-hanger contacts) may touch; the radial trusses (the spines replace them) and answer
                     137's dropped beams (dims.DROPPED_RIG) are left out (INFO); a housed column's rows
                     (seoul_roof_fit.housed_ranges: its steel stands in the stone the roof meets) are left out of the
                     rig's FIXTURE_CLEAR over its housed z ranges only (housed_pieces; an INFO line names them), and
                     keep every other rule;
                   and every Roof row over a terrace (its ledge outline, the Towers section's Terraces row) at least
                     dims.TERRACE_HEADROOM over its floor (the row's z)
      fins       no deck, skin, lattice, curb or edge row (FIN_OWNERS) inside a kit tower's fin
                 (seoul_roof_fin_holes.KitFins' stone, at dims.TOWER_SAMPLES heights through the row's z range) by
                 more than JOINT_TOL: the roof's hole round NEEDLE's drum-side fin and GUST's pilasters
      towers     no Roof row inside a tower's outline (the facade's stepped outline, seoul_roof.band_outlines through
                 the row's own z range: dims.TOWER_SAMPLES heights and either side of each recess step) by more than
                 JOINT_TOL, and every Roof row off the seats at least the slot outside it
      overlap    no coplanar overlap and no interpenetration past JOINT_TOL among all the Roof rows, whichever module
                 wrote them (seoul_stadium_checks.coplanar and solids), the offenders counted by module pair; the
                 module pairs of dims' accepted figures (brief 46 item 26) pass up to the figure, each pair of rows
                 within its reach of a mouth spring
      budget     the Roof's parts per module and in all; once every module builds, inside dims.BUDGET_MIN to
                 dims.BUDGET_MAX (answers 130 and 145)
      heights    the built top (the highest Roof row's height at the point, of the rows within HEIGHT_PROBE of it) over the stage's centre and each
                 mouth's crown between S's height there (the shell's params, seoul_roof.heights) and that plus
                 dims.skin_up(), HEIGHT_TOL either way; the section's Lowest the Roof rows' lowest z, at or over the
                 dry zone's top (seoul_roof.dry_zone_of's ZMax, the contract's lowest underside)
      flags      every structural member (a row at least dims.RIB_H deep and dims.NODE_W long whose top face's centre
                 lies on S within MEMBER_TOL) flagged structural ("s", Kit.structural) and not decor; every glow row
                 (dims.GLOW) decor and not structural; no brass row (dims.BRASS, the bolt caps) structural; no row
                 both; every row stamped with a Meta row
    The pure parts (rows, solids and values passed in, no ctx), for the suite: solid_of, convex_distance,
    housed_pieces, housed_line, clearance_lines, terrace_lines, fin_lines, tower_lines, overlap_lines, budget_lines,
    height_lines, lowest_lines, flag_lines.

The modules' rows are told apart by the section's MODULE_ROWS (each module's first and last Parts row, in MODULES'
order); when the tables carry none, or its counts don't add up to the section's rows, every row is named ROOF (an INFO
line).

The parts, each beside this module and re-exported by it: seoul_roof_checks_names (the shared names, tolerances and
labels), seoul_roof_checks_solids (the solids, their exact distance and the hash), seoul_roof_checks_clearance (the
clearance and terrace lines), seoul_roof_checks_outlines (the towers and fins lines), seoul_roof_checks_lines
(overlap, budget, heights, lowest and flags) and seoul_roof_checks_peers (the seat zones and the rows' classes);
this module keeps build, checks and their glue.
"""
from __future__ import annotations

import os
from typing import Any, Mapping, Optional, Sequence

import seoul_roof as roof
import seoul_roof_edges as edges   # its house ids' roles: the mouth edge beams' and the tower edges' rows
import seoul_roof_fit as fit
import seoul_roof_fork_rules as fr
import seoul_roof_tower_rules as tr
import seoul_rows as sr
from seoul_roof_checks_names import (  # noqa: F401 (re-exported)
    CELL, CENTRE, COL, EPS, EXEMPT, EXEMPT_WHY, FIN_OWNERS, F_COMPONENT, F_CX, F_CY, F_CZ, F_FINISH, F_FLAGS, F_META,
    F_MODEL, F_NAME, F_PARENT, F_SHAPE, F_SOURCE, F_SX, F_SY, F_SZ, HEIGHT_PROBE, HEIGHT_TOL, HOUSED_TOL, ID, INFO,
    JOINT_TOL, LABELS, LBL_DRUM, LBL_EXPOSED, LBL_HANGER, LBL_RIG, LBL_RING, LBL_SEATS, MAX_LISTED, MEMBER_TOL,
    META_COL, META_COMPONENT, META_SOURCE, MODEL_COL, MODEL_NAME, MODEL_PARENT, MOUTH_BEAM, MOUTH_TRIM, ON_FACE,
    PEER_DROPPED, PEER_DRUM, PEER_EXPOSED, PEER_HANGER, PEER_HOUSED, PEER_RIG, PEER_RING, PEER_TRUSS, PLUMB_NZ,
    PROBE_SIZE, PRODUCTION, ROOF, ROOF_ROLES, SIZE, STADIUM, TOWERS, TOWER_TAGS, WALL_FORKS, YAW, Box3, Check, Range,
    Vec,
)
from seoul_roof_checks_solids import (  # noqa: F401 (re-exported)
    Cell, Face, Solid, _box3, box_gap, convex_distance, grid, housed_pieces, near, penetration, seats_met,
    segment_distance, solid_of,
)
from seoul_roof_checks_clearance import (  # noqa: F401 (re-exported)
    Rule, Tally, Terrace, Values, clearance_lines, housed_line, reach, rule_of, terrace_lines,
)
from seoul_roof_checks_outlines import (  # noqa: F401 (re-exported)
    GAP_SLACK, BandOutlines, BandStone, FinBand, OutlineAt, TowerBand, _held_outlines, fin_lines, plan_gap, tower_lines,
)
from seoul_roof_checks_lines import (  # noqa: F401 (re-exported)
    BAD, BRASS, GLOW, KINDS, MEMBER, UNLOCKED, UNSTAMPED, Figures, FlagValues, Leftovers, OwnerOf, OwnerPair, Probe,
    budget_lines, built_top, flag_lines, height_lines, is_member, leftovers_of, lowest_lines, overlap_lines, top_at,
    top_centre,
)
from seoul_roof_checks_peers import (  # noqa: F401 (re-exported)
    fork_family, grown_zones, peer_solids, production_tags, roof_tags, seat_zones,
)

OWN_MODULE = os.path.splitext(os.path.basename(__file__))[0]   # this module's name in seoul_roof.MODULES


# --------------------------------------------------------------------------------------------- the runtime glue
def build(w: Any, shell: Any, dims: Any, curves: Any = None) -> None:
    return None


def _parts(tables: dict[str, Any]) -> list[list[Any]]:
    if sr.KEY_PARTS not in tables:
        return []
    return sr.reader(tables).decoded()[sr.KEY_PARTS]


def module_rows(tables: dict[str, Any]) -> Optional[list[tuple[str, Optional[int]]]]:
    """Each roof module's Parts rows from the section's MODULE_ROWS, in MODULES' order (None: not written), or None
    when the tables carry no MODULE_ROWS."""
    ranges = tables.get(roof.MODULE_ROWS)
    if ranges is None:
        return None
    out: list[tuple[str, Optional[int]]] = []
    for name in roof.MODULES:
        r = ranges.get(name)
        out.append((name, None if r is None else r[1] - r[0] + 1))
    return out


def owner_fn(counts: Sequence[tuple[str, Optional[int]]], total: int) -> tuple[OwnerOf, bool]:
    """Row index -> the module that wrote it, and whether the rebuilt counts add up to the section's rows."""
    ends, run = [], 0
    for name, n in counts:
        run += 0 if n is None else n
        ends.append((run, name))
    if run != total:
        return (lambda i: ROOF), False

    def owner(i: int) -> str:
        return next(name for end, name in ends if i <= end)

    return owner, True


def _terraces(tables: dict[str, Any], ins: Any) -> list[Terrace]:
    out = []
    for t in ins.towers:
        terrace = fit.terrace_outline_of(tables, t.key)
        if terrace is not None:
            out.append(Terrace(t.key, terrace[0], terrace[1]))
    return out


def _probes(shell: Any) -> list[Probe]:
    out = [Probe("the stage's centre", shell.root, shell.params.centre_z)]
    n = len(shell.seats)
    for k in range(len(shell.edges)):
        c = shell.mouth_crown(k)
        out.append(Probe("mouth %s-%s's crown" % (shell.seats[k].key, shell.seats[(k + 1) % n].key), (c[0], c[1]),
                         shell.params.mouth_crown_z))
    return out


def _clearance(ctx: Any, ins: Any, dims: Any, solids: list[Solid], zones: list[Box3],
               family: Optional[fr.Family]) -> list[Check]:
    v = Values(dims.OPEN_BAND_MIN, ins.slot_w, dims.RING_CLEAR, dims.FIXTURE_CLEAR, dims.BEAM_GAP, JOINT_TOL,
               reveal=edges.LINE_REVEAL)
    if family is not None:
        v = v._replace(rib=family.rib, tower_edge=family.tower_edge)
    peers: list[Solid] = []
    housed: Mapping[str, Sequence[Range]] = {}
    if len(solids) > 0:
        region = (min(s.box[0] for s in solids), min(s.box[1] for s in solids), min(s.box[2] for s in solids),
                  max(s.box[3] for s in solids), max(s.box[4] for s in solids), max(s.box[5] for s in solids))
        envelopes = roof.rig_envelopes(ctx)
        exposed = [e[ID] for e in envelopes if fit.EXPOSED in e]
        tags = production_tags(ctx.tables.get(PRODUCTION, {}), dims, exposed)
        housed = fit.housed_ranges(ctx, envelopes)
        near_seats = grown_zones(zones, 2 * v.slot)   # brief 46 item 15: Towers rows within two slot widths of a
                                                      # seat count as at that seat
        for key, tag_of, seats in ((STADIUM, lambda *_: PEER_DRUM, zones), (TOWERS, tr.tower_tag, near_seats),
                                   (PRODUCTION, lambda source, _: tags.get(source, PEER_RIG), zones)):
            peers += peer_solids(ctx.tables.get(key, {}), key, tag_of, region, reach(v), seats,
                                 family if key == STADIUM else None, housed if key == PRODUCTION else None)
    return (clearance_lines(solids, peers, v) + housed_line(housed, peers) +
            terrace_lines(solids, _terraces(ctx.tables, ins), dims.TERRACE_HEADROOM))


def checks(ctx: Any, tables: dict[str, Any], shell: Any, dims: Any) -> list[Check]:
    ins = roof.inputs(ctx)
    rows = _parts(tables)
    recorded = module_rows(tables)
    counts = [(name, None) for name in roof.MODULES] if recorded is None else recorded
    counts = [(name, n) for name, n in counts if name != OWN_MODULE]
    owner, attributed = owner_fn(counts, len(rows))
    zones = seat_zones(ctx, ins)
    family = fork_family(ctx)
    tags = roof_tags(tables)
    solids = [solid_of(row, owner(i), i, tags.get(i, ""), zones) for i, row in enumerate(rows, start=1)]
    bands = [TowerBand(t.key, t.outline_at, dims.TOWER_SAMPLES, _held_outlines(t)) for t in ins.towers]
    out = _clearance(ctx, ins, dims, solids, zones, family)
    out += tower_lines(solids, bands, ins.slot_w, JOINT_TOL)
    fins = [FinBand(t.key, t.fins.stone, dims.TOWER_SAMPLES) for t in ins.towers if t.fins is not None]
    out += (fin_lines(solids, fins, FIN_OWNERS, JOINT_TOL) if attributed else
            [(INFO, "roof out of the fins: the rows can't be told apart by module, so none is measured")])
    out += overlap_lines(rows, owner, JOINT_TOL, leftovers_of(shell, dims))
    if not attributed:
        why = ("the tables carry no %s" % roof.MODULE_ROWS if recorded is None else
               "its counts (%d) don't add up to the section's %d" % (sum(n or 0 for _, n in counts), len(rows)))
        out.append((INFO, "roof rows by module: %s, so every row is named %s" % (why, ROOF)))
    out += budget_lines(counts, len(rows), dims.BUDGET_MIN, dims.BUDGET_MAX)
    out += height_lines(solids, _probes(shell), dims.skin_up(), HEIGHT_TOL)
    out += lowest_lines(solids, tables.get(roof.LOWEST_KEY), roof.dry_zone_of(ins)[roof.DZ_ZMAX], JOINT_TOL)
    fv = FlagValues(dims.RIB_H, dims.NODE_W, sr.FINISH_PALETTE + dims.GLOW, sr.FINISH_PALETTE + dims.BRASS, MEMBER_TOL)
    return out + flag_lines(rows, shell.height, fv)
