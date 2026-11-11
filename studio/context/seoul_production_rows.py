#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's part rows, s3's. Wires the three row modules into one writer.

seoul_production.py's section(ctx) calls build() with its own table and puts what it returns into the Production table:
the encoded row tables (seoul_rows' keys and Strings, docs/detail-notes/seoul/rows.md) and Show.

API
    build(ctx, table, fascia, runs) -> (row tables, show)
        table the Production table's data (Compounds, Rig, Fixtures, Sensors, Monitors, Spots, Detail, Finish, Names);
        fascia s2's inner fascia as seoul_production.fascia(ctx) gives it; runs the LED strip runs [{Id, Ring, Pieces,
        BindingKey}]. On one writer (ctx.rows()) it runs the compounds (seoul_production_compounds), the rig's
        structure (seoul_production_rig) with the PA carriers' rams (seoul_production_rams) and the live laser sets'
        posts (seoul_production_rig.post_rows over seoul_production_laserrows.live), the fixtures
        (seoul_production_fixtures), handing them the surfaces of the mounts written before them, every Fixtures row
        but the strips' (STRIP_FAMILY) and the live StageSets (the lens-height rule's exempt sets), then the rings'
        Tower white underside lines (seoul_production_rig.underside_rows), broken round every part the fixtures
        wrote, then the LED strips (seoul_production_strips) last, under the fixtures' Rig. Each runs on its piece's
        seoul_production_locks.Writer over the one writer, which refuses a part without its lock flags (every part
        locked but the lights: seoul_production_locks).
        show is {Venue: Names.Venue, Rig: the fixtures' Rig Models index, Runs: [{Model, Run}] each LED strip run's
        Models index and id}.
    mount_surfaces(table, decoded, fascia) -> {mount id: surface}: the surface each built fixture's Mount offers,
        in seoul_production_fixtures' Mounts shape: a ring's band underside (its ZMin), the drum's fascia, or the box
        of the first part written for the mount's id (a member's own part comes before its detail), a top
        (MOUNT_TOP) when that part's Meta role is a laser post's (seoul_production_rig.LASER_POST). decoded is a
        writer's or reader's decoded() rows.
    COMPOUND_NAME, PART_CAP: the compounds' model names and the most parts in one model.
    STRIP_FAMILY: the Names.Family key of the rows seoul_production_strips builds, not seoul_production_fixtures.
"""
import os
import runpy
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402
import seoul_production_compounds as compounds  # noqa: E402
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_locks as locks  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
import seoul_production_rams as rams  # noqa: E402
import seoul_production_strips as strips  # noqa: E402

COMPOUND_NAME = compounds.COMPOUND_NAME
PART_CAP = fixtures.MODEL_PART_CAP  # rows.md: a model is a chunk of at most about 1,000 parts
STRIP_FAMILY = strips.FAMILY_KEY

_P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
_M = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_META])}
LASERROWS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "seoul_production_laserrows.py")


def _first_parts(decoded):
    """{source id: the first Parts row carrying it}."""
    meta = decoded[sr.KEY_META]
    out = {}
    for row in decoded[sr.KEY_PARTS]:
        m = row[_P["meta"]]
        if m > 0:
            out.setdefault(meta[m - 1][0], row)
    return out


def mount_surfaces(table, decoded, fascia):
    """The module docstring's mount_surfaces."""
    rings = {r["Id"]: r for r in table["Rig"]["Rings"]}
    first = _first_parts(decoded)
    skipped = table["Names"]["Group"][fixtures.GROUP_SKIPPED]
    out = {}
    for f in table["Fixtures"]:
        mount = f["Mount"]
        if f["Group"] == skipped or mount in out:
            continue
        if mount in rings:
            out[mount] = {"Kind": fixtures.MOUNT_UNDERSIDE, "Z": rings[mount]["ZMin"]}
        elif mount == fascia["Id"]:
            out[mount] = {"Kind": fixtures.MOUNT_FASCIA, "Centre": tuple(fascia["Centre"]), "R": fascia["R"],
                          "Facet": fascia["Facet"]}
        elif mount in first:
            part = first[mount]
            post = decoded[sr.KEY_META][part[_P["meta"]] - 1][_M["component"]] == rig.LASER_POST
            out[mount] = {"Kind": fixtures.MOUNT_TOP if post else fixtures.MOUNT_BOX, "Corners": sr.corners(part)}
        else:
            raise ValueError("seoul_production_rows: fixture %s's Mount %s is built by no row" % (f["Id"], mount))
    return out


def build(ctx, table, fascia, runs):
    """The module docstring's build."""
    rs = ctx.rows()
    piece = {p: locks.Writer(rs, p, table[rig.FINISH]) for p in locks.PIECES}
    compounds.rows(piece[locks.PIECE_COMPOUNDS], table)
    structure = rig.rows(piece[locks.PIECE_RIG], table)
    rams.rows(piece[locks.PIECE_RIG], table, structure)
    live = runpy.run_path(LASERROWS, run_name="notmain")["live"](ctx, table)
    rig.post_rows(structure, table, live["Posts"])
    strip = table["Names"]["Family"][STRIP_FAMILY]
    hung = dict(table, Fixtures=[f for f in table["Fixtures"] if f["Family"] != strip], StageSets=live["StageSets"])
    mounts = mount_surfaces(hung, rs.decoded(), fascia)
    before = rs.count()
    report = fixtures.rows(piece[locks.PIECE_FIXTURES], dict(hung, Mounts=mounts))
    rig.underside_rows(piece[locks.PIECE_RIG], table, structure,
                       [rs.corners(i) for i in range(before + 1, rs.count() + 1)])
    show_runs = strips.rows(piece[locks.PIECE_STRIPS], table, report["Rig"], runs)
    return rs.tables(), dict(Venue=table["Names"]["Venue"], Rig=report["Rig"], Runs=show_runs)
