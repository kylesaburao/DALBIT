#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's part rows, s3's. Wires the three row modules into one writer.

seoul_production.py's section(ctx) calls build() with its own table and puts what it returns into the Production table:
the encoded row tables (seoul_rows' keys and Strings, docs/detail-notes/seoul/rows.md) and Show.

API
    build(ctx, table, fascia) -> (row tables, show)
        table the Production table's data (Compounds, Rig, Fixtures, Sensors, Monitors, Spots, Detail, Finish, Names);
        fascia s2's inner fascia as seoul_production.fascia(ctx) gives it. On one writer (ctx.rows()) it runs the
        compounds (seoul_production_compounds), the rig's structure (seoul_production_rig), the DJ stands, then the
        fixtures (seoul_production_fixtures) last, handing them the surfaces of the mounts written before them.
        show is {Venue: Names.Venue, Rig: the fixtures' Rig Models index}.
    mount_surfaces(table, decoded, fascia) -> {mount id: surface}: the surface each built fixture's Mount offers,
        in seoul_production_fixtures' Mounts shape: a ring's band underside (its ZMin), the drum's fascia, or the box
        of the first part written for the mount's id (a member's own part comes before its detail). decoded is a
        writer's or reader's decoded() rows.
    stand_count(table) -> the DJ stands written (one per Spots.Counters row).
    COMPOUND_NAME, PART_CAP: the compounds' model names and the most parts in one model.

The DJ stands: experience.dj_location is a stand point on the deck (archive material bronze); each gets a thin bronze
plate at its Stand, decor (players stand on the deck beneath it), so every archive object of the section's roles is
built with its id.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_rows as sr  # noqa: E402
import seoul_production_compounds as compounds  # noqa: E402
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_rig as rig  # noqa: E402

COMPOUND_NAME = compounds.COMPOUND_NAME
PART_CAP = fixtures.MODEL_PART_CAP  # rows.md: a model is a chunk of at most about 1,000 parts

STANDS_MODEL = "Stands"
STAND_D = 3.0      # studs: a stand plate's diameter, a standing avatar's footprint with room round it
STAND_T = 0.1      # studs: its thickness on the deck
STAND_MATERIAL = "bronze"  # dj_location's archive material, a key of the Finish table
STAND_GROUP = "experience"
STAND_ROLE = "dj_location"
VERTICAL = 90      # a cyl's pitch with its axis (local x) up

_P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}


def _stands(rs, table):
    """One bronze plate per DJ stand point, its foot on the Stand (the deck's top)."""
    model = rs.model(STANDS_MODEL, stream=sr.STREAM_DEFAULT)
    finish = table["Finish"][STAND_MATERIAL]
    for c in table["Spots"]["Counters"]:
        x, y, z = c["Stand"]
        meta = rs.meta(c["Id"], STAND_GROUP, STAND_ROLE, STANDS_MODEL)
        rs.cyl(x, y, z + STAND_T / 2, STAND_T, STAND_D, STAND_D, 0.0, VERTICAL, finish=finish, meta=meta,
               flags=sr.FLAG_DECOR, model=model)
    return model


def stand_count(table):
    return len(table["Spots"]["Counters"])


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
            out[mount] = {"Kind": fixtures.MOUNT_BOX, "Corners": sr.corners(first[mount])}
        else:
            raise ValueError("seoul_production_rows: fixture %s's Mount %s is built by no row" % (f["Id"], mount))
    return out


def build(ctx, table, fascia):
    """The module docstring's build."""
    rs = ctx.rows()
    compounds.rows(rs, table)
    rig.rows(rs, table)
    _stands(rs, table)
    mounts = mount_surfaces(table, rs.decoded(), fascia)
    report = fixtures.rows(rs, dict(table, Mounts=mounts))
    return rs.tables(), dict(Venue=table["Names"]["Venue"], Rig=report["Rig"])
