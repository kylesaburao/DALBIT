#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's checks, s3's.

checks(ctx, tables) -> list of (passed, message): one for one against the archive, the fixture counts, the
structure's rules (ring sag, ladder pitch, gates, the rig's clearances, the risers), the spots, the perimeter monitors
against s2's stair wells (seoul_production_monitors), and the part rows
(read back through seoul_rows.reader: the per-model part cap, every archive object's id in Meta, the part total, the
gates, every part locked but the lights (seoul_production_locks), every light, beam and emitter dark, the fixture
models' names, every fixture touching its mount, the LED strip runs with their show attributes and domains, and the
Tower white strips), and the LED strip runs against the venue's run
contract (seoul_show_runs.validate), and brief 51's new laser sets and the ring rig's gap windows
(seoul_production_rigchecks).
Loaded by seoul_production.py (its checks(ctx, tables) calls this file's), which it loads by path in turn for the
names it shares: the archive roles, the table names, the sentinels and the geometry helpers.
"""
import math
import re
import runpy
from pathlib import Path

SP = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production.py"), run_name="notmain")
# the section's shared names
(Role, PRODUCTION_ROLES, RIGGING_ROLES, EXPERIENCE_ROLES, FAMILY, FINISH, PALETTE, KIT, KIT_LUAU, KIT_PALETTE_LUAU,
 WASH_MOUNT_ID, ARRIVAL_AZIMUTH, SECTOR_COUNT, FIT_TOL, ANGLE_TOL, _tables, _stadium_value,
 _placeholders_in_use, _plinths, _unit, _local, _angle_gap) = (
    SP[k] for k in ("Role", "PRODUCTION_ROLES", "RIGGING_ROLES", "EXPERIENCE_ROLES", "FAMILY", "FINISH", "PALETTE",
                    "KIT", "KIT_LUAU", "KIT_PALETTE_LUAU", "WASH_MOUNT_ID", "ARRIVAL_AZIMUTH", "SECTOR_COUNT",
                    "FIT_TOL", "ANGLE_TOL", "_tables", "_stadium_value", "_placeholders_in_use", "_plinths", "_unit",
                    "_local", "_angle_gap"))
RT = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production_rigtable.py"), run_name="notmain")
DROPPED_BEAMS, EXPOSED, EXPOSED_KEY, SPN = RT["DROPPED_BEAMS"], RT["EXPOSED"], RT["EXPOSED_KEY"], RT["SPN"]
RINGS = RT["RINGS"]  # the rings' sections and the house rings (seoul_production_rings)
# s2's roof clearance for a show fixture or rig member (seoul_roof_dims.FIXTURE_CLEAR), which the rings and what hangs
# from them keep from the PA hangs and the compounds (brief 43 item 3)
FIXTURE_CLEAR = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_roof_dims.py"),
                               run_name="notmain")["FIXTURE_CLEAR"]
# Brief 43 answer 20 (the user, 2026-11-04: "Grow down, accept 2.6"): the secondary ring, grown downward, carries
# the PA hangs; their hangers and modules may come within FIXTURE_CLEAR of it, down to PA_ACCEPTED_CLEAR, and nothing
# else may. The carriers seated in its band are its attachments, as the ring hangers are, and aren't measured.
PA_EXEMPT_RING = Role.SECONDARY_RING
PA_ACCEPTED_CLEAR = 2.6
PA_ACCEPTED_DECIMALS = 1   # the precision the user accepted it at: a gap is held to it rounded to this many places
AVATAR_H = SP["AVATAR_H"]
SHOW_RUNS = SP["SHOW_RUNS"]  # the venue's run contract (seoul_show_runs.py)
QUARTER_TURN, PRECISION = SP["QUARTER_TURN"], SP["PRECISION"]
RW = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production_rows.py"), run_name="notmain")
sr, fx, rig, locks = RW["sr"], RW["fixtures"], RW["rig"], RW["locks"]
MON = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production_monitors.py"), run_name="notmain")
RC = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production_rigchecks.py"), run_name="notmain")
DS = SP["_part"](SP["DJSETS_MODULE"])   # s2's DJ sets: their records' field names
MONITOR_CLEAR, _pt = SP["MONITOR_CLEAR"], SP["_pt"]

# The acceptance counts: brief 42's (answers 22 and 24, the contract's Counts), with brief 46's kept ring heads
# (answer 1) and added lasers (answer 3); brief 51's new laser sets add their ring rows while Kit has them live.
FIXTURE_COUNTS = dict(Head=72, Laser=72, LedBar=24, Haze=8, Speaker=124, Wash=24, Reveal=2)  # Reveal: brief 53's sets
GROUP_COUNTS = dict(Head={"pylon": 24, "ring": 48}, Laser={"pylon": 48, "ring": 24},
                    Speaker={"pylon": 64, "ring": 60})
PYLON_COUNTS = dict(Columns=4, Horizontals=44, Diagonals=20, Stiles=2, Rungs=57, Platforms=2, Guards=2, Modules=8)
TRUSS_ROLES = dict(Chords=Role.CHORD, Verticals=Role.VERTICAL, Diagonals=Role.TRUSS_DIAGONAL)  # a truss row's keys
PA_MODULES = 6
GATE_COUNT = 8      # one working gate per compound
MOUNT_TOL = 0.01    # studs: a fixture's mount part this close to its mount's surface touches it
RAM_SWEEP_STEP = 0.25  # studs of a ring's fall between the PA rams' clash samples (the plan test's are finer)
ROUNDED_TOL = 10 ** -PRECISION   # studs: one point reached two ways, each rounded to PRECISION places, agrees this close
SOUND_POINT_COUNT = 18
# Fixture rows that name a member built elsewhere in the table (a haze cabinet, a speaker module): data references,
# not a second part.
REFERENCE_FAMILIES = ("Haze", "Speaker")
COLUMN_STRIPS = 4   # Tower white strips per megacolumn: one on each corner
SEAT_TOL = 2 * 10 ** -PRECISION   # studs: a truss end or hanger top this near its seat or spine meets it (the rows
#                                   hold PRECISION places, each end rounded)



SKIP_WALK = ("Fixtures", "SoundPoints", "Spots", "Detail", "Finish")


def _walk_ids(node, out):
    if isinstance(node, dict):
        if "Id" in node:
            out.append(node["Id"])
        for v in node.values():
            _walk_ids(v, out)
    elif isinstance(node, (list, tuple)):
        for v in node:
            _walk_ids(v, out)


def _built_ids(prod):
    """Every id the constructor builds a piece for: the members and the fixtures that are not references to a
    member."""
    out = []
    for k, v in prod.items():
        if k == "Compounds":
            for c in v:  # a compound's own Id is its plinth's, built once as its Plinth
                _walk_ids([w for kk, w in c.items() if kk != "Id"], out)
        elif k not in SKIP_WALK:
            _walk_ids(v, out)
    out += [f["Id"] for f in prod["Fixtures"] if f["Family"] not in REFERENCE_FAMILIES]
    return out


def _unbuilt(ctx, prod):
    """The archive ids the section builds no part for: answer 137's dropped beams, brief 46's dropped ring heads, the
    ten DJ stand points (brief 53: s2's two DJ sets' stands stand for them, Spots.Sets), and the trusses' members while
    the roof's spine curves stand for them (the Rig table then has no truss)."""
    out = set(DROPPED_BEAMS) | set(SP["dropped_ring_heads"](ctx)) | {o["id"] for o in ctx.role(Role.DJ)}
    if len(prod["Rig"]["Trusses"]) == 0:
        out |= {o["id"] for role in TRUSS_ROLES.values() for o in ctx.role(role)}
    return out


def _check_one_for_one(ctx, prod):
    built = _built_ids(prod)
    unbuilt = _unbuilt(ctx, prod)
    counts = {}
    for i in built:
        counts[i] = counts.get(i, 0) + 1
    out = []
    for role in PRODUCTION_ROLES + RIGGING_ROLES + EXPERIENCE_ROLES:
        ids = [o["id"] for o in ctx.role(role) if o["id"] not in unbuilt]
        once = all(counts.get(i, 0) == 1 for i in ids)
        out.append((once, "one for one: %s, %d archive objects, each built once" % (role, len(ids))))
    built = sorted(i for i in DROPPED_BEAMS if counts.get(i, 0) > 0)
    out.append((not built, "answer 137: %d collecting beams dropped, none built%s"
                % (len(DROPPED_BEAMS), ": built " + ", ".join(built) if built else "")))
    heads = SP["dropped_ring_heads"](ctx)
    built = sorted(i for i in heads if counts.get(i, 0) > 0)
    out.append((not built, "brief 46: %d ring heads dropped, none built%s"
                % (len(heads), ": built " + ", ".join(built) if built else "")))
    dup = sorted(i for i, n in counts.items() if n > 1)
    out.append((not dup, "every built id once%s" % (": duplicated " + ", ".join(dup[:5]) if dup else "")))
    return out


def _check_fixtures(ctx, prod):
    fx = prod["Fixtures"]
    kit_rig = RC["LR"]["KR"]["rig"]()
    added = RC["live_lasers"](kit_rig)
    laser, ring = FAMILY["Laser"], SP["GROUP"]["Ring"]
    counts = dict(FIXTURE_COUNTS, **{laser: FIXTURE_COUNTS[laser] + added})
    groups_by = dict(GROUP_COUNTS, **{laser: dict(GROUP_COUNTS[laser], **{ring: GROUP_COUNTS[laser][ring] + added})})
    out = []
    for fam, n in counts.items():
        got = sum(1 for f in fx if f["Family"] == fam)
        out.append((got == n, "fixtures: %d %s (expected %d)" % (got, fam, n)))
    for fam, groups in groups_by.items():
        for grp, n in groups.items():
            got = sum(1 for f in fx if f["Family"] == fam and f["Group"] == grp)
            out.append((got == n, "fixtures: %d %s %s (expected %d)" % (got, grp, fam, n)))
    ids = [f["Id"] for f in fx]
    out.append((len(ids) == len(set(ids)), "fixture ids unique (%d)" % len(ids)))
    out.append((all(1 <= f["Sector"] <= SECTOR_COUNT for f in fx), "every fixture's Sector in 1..%d" % SECTOR_COUNT))
    known = set(_built_ids(prod)) | {o["id"] for r in (Role.REVEAL,) for o in ctx.role(r)}
    known.add(WASH_MOUNT_ID)
    known |= {p["Id"] for p in RC["LR"]["live"](ctx, prod)["Posts"]}  # the live sets' posts: built rows, no table
    bad = sorted({f["Mount"] for f in fx if f["Mount"] not in known})
    out.append((not bad, "every fixture's Mount an existing member%s" % (": " + ", ".join(bad[:5]) if bad else "")))
    refs = [f["Id"] for f in fx if f["Family"] in REFERENCE_FAMILIES and f["Id"] not in known]
    out.append((not refs, "every haze and speaker row names a built member"))
    laser_min = prod["Detail"]["LaserMinZ"]
    low = [f["Id"] for f in fx if f["Family"] == FAMILY["Laser"] and f["Position"]["z"] < laser_min
           and not RC["stage_exempt"](f, kit_rig)]
    out.append((not low, "every laser lens at or above LaserMinZ %.2f but a stage set's (brief 51 item 70)%s"
                % (laser_min, ": " + ", ".join(low) if low else "")))
    return out + _check_added_lasers(prod)


def _check_added_lasers(prod):
    """Brief 46 item 4: each speaker lens names a Speaker row on another pylon, and no two of a pylon's aim at one
    pylon. Beams may reach heads: the aim's lowest is the first inner wall's top, not a head height (brief 46 item 65)."""
    rows = prod["Fixtures"]
    aims = prod["Names"]["LaserAim"]
    added = [f for f in rows if f["Family"] == FAMILY["Laser"] and f["Aim"] != aims["Out"]]
    out = []
    speakers = {f["Id"]: f for f in rows if f["Family"] == FAMILY["Speaker"]}
    aimed = [f for f in added if f["Aim"] == aims["Speaker"]]
    wrong = [f["Id"] for f in aimed if f["AimSpeaker"] not in speakers
             or speakers[f["AimSpeaker"]]["Pylon"] in (SP["NO_PYLON"], f["Pylon"])]
    out.append((not wrong, "added lasers: each of %d speaker lenses names a Speaker row on another pylon%s"
                % (len(aimed), _listed(wrong))))
    by_pylon = {}
    for f in aimed:
        if f["Id"] not in wrong:
            by_pylon.setdefault(f["Pylon"], []).append(speakers[f["AimSpeaker"]]["Pylon"])
    twice = sorted(str(p) for p, t in by_pylon.items() if len(t) != len(set(t)))
    out.append((not twice, "added lasers: no two of a pylon's lasers aim at one pylon%s" % _listed(twice)))
    return out


def _check_structure(ctx, prod):
    out = []
    sag = prod["Detail"]["RingSag"]
    for ring in prod["Rig"]["Rings"]:
        s = ring["OuterR"] * (1 - math.cos(math.pi / ring["Segments"]))
        out.append((s <= sag, "%s: %d segments sag %.3f (limit %.3f)" % (ring["Id"], ring["Segments"], s, sag)))
    pitch = prod["Detail"]["ClimbPitch"]
    comps = prod["Compounds"]

    def worst_pitch(c):
        zs = sorted(r["A"][2] for r in c["Pylon"]["Ladder"]["Rungs"])
        return max(b - a for a, b in zip(zs, zs[1:]))

    out.append(_every(comps, lambda c: worst_pitch(c) <= pitch, "every ladder's rung pitch (at most %.2f) within "
                      "ClimbPitch %.2f" % (max(worst_pitch(c) for c in comps), pitch)))
    fence_h = {p["metadata"]["tower_index"]: ctx.studs(p["metadata"]["fence_height_m"]) for p in _plinths(ctx)}
    out.append(_every(comps, lambda c: 0 < c["Gate"]["Width"] <= c["Gate"]["Gap"]
                      and 0 < c["Gate"]["Height"] <= fence_h[c["Index"]],
                      "every gate fits its gap (%.2f in %.2f)" % (comps[0]["Gate"]["Width"], comps[0]["Gate"]["Gap"])))
    for key, n in PYLON_COUNTS.items():
        out.append(_every(comps, lambda c, key=key, n=n: len(_pylon_list(c["Pylon"], key)) == n,
                          "every pylon has %d %s" % (n, key)))
    out += _check_rig(ctx, prod)
    out += _check_spines(ctx, prod)
    out += _check_risers(prod)
    return out


def _pylon_list(pylon, key):
    if key in ("Stiles", "Rungs"):
        return pylon["Ladder"][key]
    if key == "Modules":
        return pylon["Array"]["Modules"]
    return pylon[key]


def _check_rig(ctx, prod):
    out = []
    rig = prod["Rig"]
    top = _stadium_value(ctx, "drumTop")
    spines = RT["spine_lines"](ctx)
    low = min(p[2] - s[SPN["SPINE_H"]] / 2 for s in spines for p in s[SPN["SPINE_LINE"]])
    out.append((low > top, "the spines' lowest underside %.1f clears the drum top %.1f" % (low, top)))
    fc = prod["Spots"]["Floor"]["Centre"]
    fin = _stadium_value(ctx, "finR")
    inner = min(math.dist(c["C"][:2], fc[:2]) - c["S"][0] / 2 for c in rig["Columns"])
    out.append((inner > fin, "megacolumns' inner faces at r %.1f stand outside the drum's fins %.1f" % (inner, fin)))
    boundaries = {(ARRIVAL_AZIMUTH + k * 360 / SECTOR_COUNT) % 360 for k in range(SECTOR_COUNT)}
    on = all(any(_angle_gap(s[SPN["SPINE_AZIMUTH"]], b) < ANGLE_TOL for b in boundaries) for s in spines)
    out.append((on, "the spines (the radial trusses) lie on sector boundaries"))
    if len(rig["Trusses"]) == 0:
        out.append((len(spines) > 0, "the radial trusses are the roof's %d spines: none built (answer 123)"
                    % len(spines)))
    for key, role in TRUSS_ROLES.items():
        if len(rig["Trusses"]) > 0:
            n = len(ctx.role(role)) / len(rig["Trusses"])
            out.append((all(len(t[key]) == n for t in rig["Trusses"]), "every radial truss has the archive's %g %s "
                        "each" % (n, key)))
    out.append((len(rig["Pa"]) == len(ctx.role(Role.PA_HANGER))
                and all(len(h["Modules"]) == PA_MODULES for h in rig["Pa"]), "central PA: hangs of %d modules"
                % PA_MODULES))
    return out


def _seat_ends(prod, spines):
    """(passed, message) for each truss ending at its spine's seat: the trimmed truss's outer face (its envelope's)
    within SEAT_TOL of the seat along its axis, the seat on the axis within SEAT_TOL and its z within the truss's depth;
    with no trusses, each spine's line starting at its seat."""
    trusses = prod["Rig"]["Trusses"]
    if len(trusses) == 0:
        bad = [s[SPN["SPINE_AZIMUTH"]] for s in spines
               if math.dist(s[SPN["SPINE_LINE"]][0], s[SPN["SPINE_SEAT"]]) > SEAT_TOL]
        return [(not bad, "spines: the roof's %d spine curves start at their seats%s"
                 % (len(spines), ": not at azimuths %s" % bad if bad else ""))]
    centre = prod["Rig"]["Rings"][0]["Centre"]
    worst, off = 0.0, []
    for truss, spine in zip(trusses, spines):
        seat = spine[SPN["SPINE_SEAT"]]
        s, lateral = SPN["seat_along"](truss, centre, seat)
        gap = max(abs(SPN["outer_face"](truss, centre) - s), lateral)
        under, top = SPN["depth"](truss)[:2]
        worst = max(worst, gap)
        if gap > SEAT_TOL or not under <= seat[2] <= top:
            off.append(truss["Azimuth"])
    return [(len(trusses) == len(spines) and not off, "spines: every radial truss ends at its seat (within %g studs; "
             "the farthest %.4f)%s" % (SEAT_TOL, worst, ": not at azimuths %s" % off if off else ""))]


def _box_corners(e):
    """An envelope's 8 corners (x, y, z)."""
    t = math.radians(e["Yaw"])
    ux, uy = math.cos(t), math.sin(t)
    c, s = e["C"], e["S"]
    return [(c[0] + a * s[0] / 2 * ux - b * s[1] / 2 * uy, c[1] + a * s[0] / 2 * uy + b * s[1] / 2 * ux,
             c[2] + h * s[2] / 2) for a in (-1, 1) for b in (-1, 1) for h in (-1, 1)]


# The rig's members above the towers' lobbies that must stay out of every tower (answers 120, 137): the beams and the
# trusses. The columns (and their feet and footings) are the towers' to host (answer 90) or exposed (answers 117, 118).
CLEAR_ROLES = (rig.ENVELOPE_BEAM, rig.ENVELOPE_TRUSS)


def _seated_on_exposed(ctx, boxes):
    """The truss envelopes' ids whose spine's seat lies on an exposed beam's envelope (answer 142: SKY GATE's spine
    ends on beam 002's drum-facing face), which stand in front of the stepped glass with it."""
    exposed = [SPN["box_polygon"](e) for e in boxes if e["Role"] == rig.ENVELOPE_BEAM and EXPOSED_KEY in e]
    out = set()
    for n, spine in enumerate(RT["spine_lines"](ctx), 1):
        seat = spine[SPN["SPINE_SEAT"]]
        for poly in exposed:
            ring = [(x, y, seat[2]) for x, y in poly + poly[:1]]
            if SPN["on_line"](seat, ring) <= SEAT_TOL:
                out.add(rig.TRUSS_ENVELOPE_ID % n)
    return out


def _check_outside(ctx):
    """Nothing of the rig's beams and trusses inside a tower's loft outline at its height (as s4 builds it), but the
    exposed members (EXPOSED) and the trusses seated on them."""
    every = RT["envelopes"](ctx)
    engaged = _seated_on_exposed(ctx, every)
    boxes = [e for e in every if e["Role"] in CLEAR_ROLES and EXPOSED_KEY not in e and e["Id"] not in engaged]
    points = [p for e in boxes for p in _box_corners(e)]
    if len(points) == 0:
        return [(True, "spines: no beam or truss envelope to keep out of the towers")]
    outline_at = SPN["tower_outlines"](ctx)
    inside = [e["Id"] for e in boxes if any(SPN["inside"](p[:2], poly) for p in _box_corners(e)
                                            for poly in outline_at(p[2]))]
    return [(not inside, "spines: no beam or truss of the rig inside a tower's outline but the exposed members and "
             "the %d trusses seated on them (%d envelopes)%s" % (len(engaged), len(boxes), ": inside "
                                                                 + ", ".join(sorted(set(inside))) if inside else ""))]


def _check_hangers(prod, spines):
    """Every ring hanger's top (or its saddle's seat) on a spine's Hang line, its foot in its ring's band, and every ring hung from every
    spine."""
    rings = prod["Rig"]["Rings"]
    hung = {r["Id"]: 0 for r in rings}
    loose = []
    for h in prod["Rig"]["Hangers"]:
        top, foot = max(h["A"], h["B"], key=lambda p: p[2]), min(h["A"], h["B"], key=lambda p: p[2])
        saddle = h.get(SPN["HANGER_SADDLE"])
        seat = top if saddle is None else saddle[SPN["SADDLE_SEAT"]]
        on = min(SPN["on_line"](seat, s[SPN["SPINE_HANG"]]) for s in spines) <= SEAT_TOL
        ring = next((r for r in rings if r["InnerR"] - SEAT_TOL <= math.dist(foot[:2], r["Centre"][:2])
                     <= r["OuterR"] + SEAT_TOL and r["ZMin"] <= foot[2] <= r["ZMax"]), None)
        if not on or ring is None:
            loose.append(h["Id"])
        else:
            hung[ring["Id"]] += 1
    every = all(n == len(spines) for n in hung.values())
    return [(not loose, "spines: every ring hanger (%d) hangs from a spine into its ring's band%s"
             % (len(prod["Rig"]["Hangers"]), ": not " + ", ".join(loose[:5]) if loose else "")),
            (every, "spines: every ring hangs from every spine (%s)" % ", ".join("%s %d" % kv for kv in hung.items()))]


def _moved_rings(ctx, rings):
    """The rings whose top or underside isn't the archive's top and THICKEN times its depth under it (a house ring:
    the production ring's archive geometry's)."""
    production = ctx.objects[next(r["Id"] for r in rings if r["Role"] == Role.PRODUCTION_RING)]["geometry"]
    out = []
    for r in rings:
        g = ctx.objects[r["Id"]]["geometry"] if r["Id"] in ctx.objects else production
        top = ctx.z(g["z_max"])
        under = top - RINGS["THICKEN"] * (top - ctx.z(g["z_min"]))
        if abs(r["ZMax"] - top) > SEAT_TOL or abs(r["ZMin"] - under) > SEAT_TOL:
            out.append(r["Id"])
    return out


def _check_spines(ctx, prod):
    """The spines (seoul_production_spines): their seats' source (a note), each truss
    ending at its seat, nothing inside a tower but the exposed members, the rings at the archive's heights and the
    hangers between the spines and the rings."""
    source, spines, _ = RT["spines"](ctx)
    out = [(True, "spines: %d, seats from %s" % (len(spines), source))]
    out += _seat_ends(prod, spines)
    out += _check_outside(ctx)
    moved = _moved_rings(ctx, prod["Rig"]["Rings"])
    out.append((not moved, "spines: the rings' tops at the archive's heights, their depths %g times the archive's "
                "(the house rings the production ring's)%s" % (RINGS["THICKEN"], ": moved " + ", ".join(moved)
                                                               if moved else "")))
    return out + _check_hangers(prod, spines)


def _corners(box):
    """A box's plan corners."""
    c, s = box["C"], box["S"]
    ux, uy = _unit(box["Yaw"])
    return [(c[0] + a * s[0] / 2 * ux - b * s[1] / 2 * uy, c[1] + a * s[0] / 2 * uy + b * s[1] / 2 * ux)
            for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))]


def _inside(points, box, tol=FIT_TOL):
    return all(abs(a) <= box["S"][0] / 2 + tol and abs(b) <= box["S"][1] / 2 + tol
               for a, b in (_local(box["C"], box["Yaw"], p) for p in points))


def _overlap(a, b, tol=FIT_TOL):
    """Two plan boxes' footprints overlap (separating axes)."""
    for box in (a, b):
        for axis in (box["Yaw"], box["Yaw"] + 90):
            pa = [_local((0, 0), axis, p)[0] for p in _corners(a)]
            pb = [_local((0, 0), axis, p)[0] for p in _corners(b)]
            if max(pa) <= min(pb) + tol or max(pb) <= min(pa) + tol:
                return False
    return True


def _every(compounds, test, message):
    """One (passed, message) for a rule every compound keeps, naming the compounds that break it."""
    bad = [str(c["Index"]) for c in compounds if not test(c)]
    return not bad, message + (": compounds " + ", ".join(bad) if bad else "")


def _check_risers(prod):
    comps = prod["Compounds"]
    fences = prod["Spots"]["Floor"]["Exclusions"]
    return [
        _every(comps, lambda c: _square(c["Riser"]["Yaw"], c["Plinth"]["Yaw"]), "every riser square to its compound"),
        _every(comps, lambda c: _inside(_corners(c["Riser"]), c["Plinth"]),
               "every riser inside its plinth, in the compound's frame"),
        _every(comps, lambda c: _inside([f[k][:2] for f in c["Fences"] for k in ("A", "B")], c["Plinth"]),
               "every fence line stands on its plinth, within its edge"),
        _every(comps, lambda c: _inside(_corners(c["Riser"]), fences[c["Index"] - 1]),
               "every riser's hatch inside its fence"),
        _every(comps, lambda c: not any(_overlap(c["Riser"], cab) for cab in c["Cabinets"]),
               "every riser's hatch clear of its cabinets"),
        _every(comps, _access_faces_centre,
               "every riser's access wall, its own -u (s5's ladder), faces its pad's centre"),
        _every(comps, lambda c: all(_inside(_corners(cab), fences[c["Index"] - 1]) for cab in c["Cabinets"])
               and not any(_overlap(a, b) for i, a in enumerate(c["Cabinets"]) for b in c["Cabinets"][i + 1:]),
               "every cabinet inside its fence and clear of the others"),
    ]


def _square(a, b):
    """Two plan yaws a whole number of quarter turns apart, within the table's rounding (PRECISION)."""
    off = (a - b) % QUARTER_TURN
    return min(off, QUARTER_TURN - off) <= 10 ** -PRECISION


def _access_faces_centre(c):
    """The riser's -u (its Yaw turned a half turn) points toward its pad's centre."""
    r, pad = c["Riser"], c["Pad"]
    ux, uy = _unit(r["Yaw"])
    return -ux * (pad["C"][0] - r["C"][0]) - uy * (pad["C"][1] - r["C"][1]) > 0


def _check_spots(ctx, prod):
    """Spots against s2's podium: its DJ sets with their stands, one approach per stand ending at it, the walk band and
    the floor's inner edge s2's."""
    out = []
    spots = prod["Spots"]
    have = SP["_podium"](ctx)
    keys = SP["PODIUM_KEYS"]
    sets, walks = spots["Sets"], spots["Approach"]
    want = [len(r[DS["DJ_SET_STANDS"]]) for r in have[keys["Sets"]]]
    out.append(([len(s["Stands"]) for s in sets] == want, "spots: %d DJ sets with %s stands" % (len(sets), want)))
    ends = {(w["Set"], w["Stand"]): w["Points"][-1] for w in walks}
    missing = ["%d.%d" % (s["Set"], k) for s in sets for k, p in enumerate(s["Stands"], start=1)
               if (s["Set"], k) not in ends or math.dist(ends[(s["Set"], k)], p) > ROUNDED_TOL]
    out.append((len(walks) == sum(want) and not missing, "spots: one approach per stand, each ending at its stand "
                "(%d approaches%s)" % (len(walks), ": wrong " + ", ".join(missing[:5]) if missing else "")))
    out.append((spots["Walk"]["R0"] < spots["Walk"]["R1"] and spots["Floor"]["InnerR"] == SP["_r"](have[keys["StageR"]]),
                "spots: the walk band %.3f to %.3f and the floor's inner edge %.3f, s2's podium"
                % (spots["Walk"]["R0"], spots["Walk"]["R1"], spots["Floor"]["InnerR"])))
    out.append((len(prod["SoundPoints"]) == SOUND_POINT_COUNT, "sound points: %d" % len(prod["SoundPoints"])))
    return out


def _listed(ids):
    return ": " + ", ".join(ids[:5]) if ids else ""


def _check_monitors(ctx, prod):
    """The perimeter monitors against s2's stair wells (seoul_production_monitors' wells and keep): every mast's clear
    square at least keep from every well; the moved ones exactly those whose archive point is within it, each on its
    archive ring and height; every other monitor at its archive point; the floor's mast exclusions where the masts
    stand."""
    wells, keep = MON["wells"](ctx), MON["keep"](ctx)
    rows = prod["Monitors"]
    archive = {o["id"]: _pt(ctx, o["geometry"]["position_m"]) for o in ctx.role(Role.MONITOR)}
    centre = prod["Spots"]["Floor"]["Centre"]

    def blocked(p):
        return MON["blocked"](p, MONITOR_CLEAR, wells, keep)

    def ring(p):
        return math.hypot(p[0] - centre[0], p[1] - centre[1])

    close = [r["Id"] for r in rows if blocked(r["Position"])]
    should = sorted(i for i, p in archive.items() if blocked(p))
    moved = sorted(r["Id"] for r in rows if r["Moved"])
    recorded = [r["Id"] for r in rows if tuple(r["Archive"]) != archive.get(r["Id"])]
    stayed = [r["Id"] for r in rows if not r["Moved"] and tuple(r["Position"]) != tuple(r["Archive"])]
    off_ring = [r["Id"] for r in rows if r["Moved"] and (abs(ring(r["Position"]) - ring(r["Archive"])) > FIT_TOL
                                                         or r["Position"][2] != r["Archive"][2])]
    masts = {b["Id"]: b["C"] for b in prod["Spots"]["Floor"]["Exclusions"]}
    unexcluded = [r["Id"] for r in rows
                  if r["Id"] not in masts or tuple(masts[r["Id"]][:2]) != tuple(r["Position"][:2])]
    return [
        (not close, "monitors: every mast's %g-stud clear square at least %.3f studs (a well head's reach and one "
                    "walking lane) from each of %d stair wells%s" % (MONITOR_CLEAR, keep, len(wells), _listed(close))),
        (moved == should, "monitors: moved exactly the %d whose archive point is within that of a well (%s)"
         % (len(should), ", ".join(should) if moved == should else "moved %s" % ", ".join(moved))),
        (not recorded and not stayed, "monitors: every row's Archive the archive's point, every unmoved monitor at it%s"
         % _listed(recorded + stayed)),
        (not off_ring, "monitors: each moved monitor on its archive ring and height%s" % _listed(off_ring)),
        (not unexcluded, "monitors: the floor's mast exclusions where the masts stand%s" % _listed(unexcluded)),
    ]


def _subtrees(models):
    """{Models index: its top-level ancestor (parent 0)}, and {index: [children]}; a parent precedes its children."""
    parent = sr.FIELDS[sr.KEY_MODELS].index("parent")
    top, kids = {}, {}
    for i, m in enumerate(models, 1):
        p = m[parent]
        top[i] = i if p == 0 else top[p]
        kids.setdefault(p, []).append(i)
    return top, kids


def _under(kids, root):
    out, todo = set(), [root]
    while todo:
        m = todo.pop()
        out.add(m)
        todo += kids.get(m, [])
    return out


LOCK_LISTED = 5   # misflagged rows named by the lock check


def _check_locked(prod, t):
    """Every part locked but the lights (seoul_production_locks.misflagged): a part in a light finish or carrying a
    light, emitter, beam or show sample stays editable; every other part carries the structural flag."""
    bad = locks.misflagged(t, prod[rig.FINISH])
    parts = t[sr.KEY_PARTS]
    locked = sum(1 for row in parts if locks.LOCKED in row[sr.FIELDS[sr.KEY_PARTS].index("flags")])
    return [(len(bad) == 0, "structural lock: every part locked but the lights (%d rows, %d locked, %d misflagged%s)"
             % (len(parts), locked, len(bad), ": " + "; ".join("%d %s" % b for b in bad[:LOCK_LISTED]) if bad
                else ""))]


def _check_parts(ctx, prod, t):
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    models, parts = t[sr.KEY_MODELS], t[sr.KEY_PARTS]
    per_model = {}
    for row in parts:
        per_model[row[P["model"]]] = per_model.get(row[P["model"]], 0) + 1
    worst = max(per_model.values())
    out = [(worst <= RW["PART_CAP"], "rows: every model at or under %d parts (the most %d)" % (RW["PART_CAP"], worst))]
    sources = {t[sr.KEY_META][row[P["meta"]] - 1][0] for row in parts if row[P["meta"]] > 0}
    roles = PRODUCTION_ROLES + RIGGING_ROLES + EXPERIENCE_ROLES
    unbuilt = _unbuilt(ctx, prod)
    objs = [o for r in roles for o in ctx.role(r) if o["id"] not in unbuilt]
    missing = [o["id"] for o in objs if o["id"] not in sources]
    out.append((not missing, "rows: every archive object of the %d roles (%d, less %d unbuilt: answer 137's beams, "
                "the DJ stand points s2's sets stand for and any truss the roof's spines stand for) carries its id in "
                "Meta%s" % (len(roles), len(objs), len(unbuilt), ": missing " + ", ".join(missing[:5]) if missing
                            else "")))
    dropped = sorted(i for i in DROPPED_BEAMS if i in sources)
    out.append((not dropped, "rows: no part carries a dropped beam's id%s" % (": " + ", ".join(dropped) if dropped
                                                                               else "")))
    top, _ = _subtrees(models)
    compounds = {RW["COMPOUND_NAME"] % c["Index"] for c in prod["Compounds"]}
    groups = {}
    for row in parts:
        m = row[P["model"]]
        name = models[top[m] - 1][0] if m > 0 else "section"
        key = "Compounds" if name in compounds else name
        groups[key] = groups.get(key, 0) + 1
    total = ", ".join("%s %d" % kv for kv in groups.items())
    out.append((True, "rows: %d Production parts (%s)" % (len(parts), total)))
    return out


def _check_dark(t):
    out = []
    gates = len(t[sr.KEY_GATES])
    out.append((gates == GATE_COUNT, "rows: %d gates (expected %d)" % (gates, GATE_COUNT)))
    for key in (sr.KEY_LIGHTS, sr.KEY_BEAMS, sr.KEY_EMITTERS):
        on = sr.FIELDS[key].index("enabled")
        lit = sum(1 for row in t[key] if row[on])
        out.append((lit == 0, "rows: every one of %d %s disabled%s" % (len(t[key]), key, " (%d on)" % lit if lit
                                                                         else "")))
    return out


def _fixture_models(prod, t):
    """{fixture model name: Models index}: the models under the Rig's group models."""
    _, kids = _subtrees(t[sr.KEY_MODELS])
    rig = prod["Show"]["Rig"]
    return {t[sr.KEY_MODELS][m - 1][0]: m for g in kids.get(rig, []) for m in kids.get(g, [])}, kids


def _check_mounts(ctx, prod, t):
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    surfaces = RW["mount_surfaces"](prod, t, SP["fascia"](ctx))
    by_name, kids = _fixture_models(prod, t)
    skipped = prod["Names"]["Group"][fx.GROUP_SKIPPED]
    strip = prod["Names"]["Family"][RW["STRIP_FAMILY"]]
    built = [f for f in prod["Fixtures"] if f["Group"] != skipped]
    want = sorted(f["BindingKey"] for f in built)
    out = [(sorted(by_name) == want, "rows: the fixture models are the %d fixture rows' BindingKeys, one for one"
            % len(want))]
    built = [f for f in built if f["Family"] != strip]  # a strip lies on its ring's face: _check_strips reads it
    family_key = {v: k for k, v in prod["Names"]["Family"].items()}
    names = {part: name for part, name in t[sr.KEY_PART_NAMES]}
    in_model = {}
    for i, row in enumerate(t[sr.KEY_PARTS], 1):
        in_model.setdefault(row[P["model"]], []).append(i)
    worst, bad = {}, []
    for f in built:
        surface = surfaces[f["Mount"]]
        role = fx.MOUNT_PART.get((family_key[f["Family"]], surface["Kind"]))
        mine = [i for m in _under(kids, by_name.get(f["BindingKey"], -1)) for i in in_model.get(m, [])
                if names.get(i) == role]
        gap = max((fx.mount_gap(t[sr.KEY_PARTS][i - 1], surface) for i in mine), default=math.inf)
        key = "%s %s" % (f["Group"], f["Family"])
        worst[key] = max(worst.get(key, 0.0), gap)
        if gap > MOUNT_TOL:
            bad.append(f["Id"])
    detail = ", ".join("%s %.4f" % kv for kv in sorted(worst.items()))
    out.append((not bad, "rows: every fixture's mount part within %.2f of its mount (worst: %s)%s"
                % (MOUNT_TOL, detail, ": " + ", ".join(bad[:5]) if bad else "")))
    return out


def _check_ring_clearance(prod, t):
    """The ring fixtures' lowest part against the floor: far more than a standing avatar above it."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    by_name, kids = _fixture_models(prod, t)
    ring = prod["Names"]["Group"]["Ring"]
    keys = {f["BindingKey"] for f in prod["Fixtures"] if f["Group"] == ring}
    models = {m for k in keys for m in _under(kids, by_name[k])}
    low = min(c[2] for row in t[sr.KEY_PARTS] if row[P["model"]] in models for c in sr.corners(row))
    clear = low - prod["Spots"]["Floor"]["Z"]
    return [(clear > AVATAR_H, "rows: the ring fixtures' lowest part %.1f above the floor (a standing avatar %.1f)"
             % (clear, AVATAR_H))]


def _part_attrs(t):
    """{Parts index: {attribute name: value}} from the decoded PartAttrs."""
    out = {}
    for part, name, value in t[sr.KEY_PART_ATTRS]:
        out.setdefault(part, {})[name] = value
    return out


def _check_strip_runs(prod, t):
    """The LED strip runs: one per ring per sector, and each run's id a domain, a Fixtures row and a Show.Runs entry
    whose model is named by that row's BindingKey."""
    strip = prod["Names"]["Family"][RW["STRIP_FAMILY"]]
    rows = {f["Id"]: f for f in prod["Fixtures"] if f["Family"] == strip}
    rings = len(prod["Rig"]["Rings"])
    per_sector = [sum(1 for f in rows.values() if f["Sector"] == n) for n in range(1, SECTOR_COUNT + 1)]
    out = [(len(rows) == rings * SECTOR_COUNT and per_sector == [rings] * SECTOR_COUNT,
            "rows: %d LED strip runs, per sector %s (expected %d, %d per sector)"
            % (len(rows), per_sector, rings * SECTOR_COUNT, rings))]
    domains = [d["id"] for d in prod["ArchDomains"]]
    runs = prod["Show"]["Runs"]
    named = all(r["Run"] in rows and t[sr.KEY_MODELS][r["Model"] - 1][0] == rows[r["Run"]]["BindingKey"]
                for r in runs)
    same = sorted(domains) == sorted(rows) == sorted(r["Run"] for r in runs) and len(set(domains)) == len(domains)
    out.append((same and named, "rows: every one of %d domain ids is a Fixtures row and a Show.Runs entry, each run "
                "model named by its row's BindingKey" % len(domains)))
    return out


def _carrier_corners(prod):
    """Every PA carrier part's corners, from the Rig table."""
    return [rig.carrier_corners(hang[rig.PA_CARRIER]) for hang in prod["Rig"][rig.RIG_PA]]


def _strip_piece(ring, row, P):
    """The ring piece a strip part stands on, by its centre's angle about the ring's centre."""
    angle = math.degrees(math.atan2(row[P["cy"]] - ring["Centre"][1], row[P["cx"]] - ring["Centre"][0]))
    return math.floor(((angle - rig.RING_PHASE) % 360) / (360 / ring["Segments"]))


def _check_strips_carriers(prod, t):
    """No LED strip part touches or overlaps a PA carrier part."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    runs = {r["Model"] for r in prod["Show"]["Runs"]}
    strips = [row for row in t[sr.KEY_PARTS] if row[P["model"]] in runs]
    by_source = _parts_by_source(t)
    carriers = [c for hang in prod["Rig"][rig.RIG_PA] for c in by_source[hang[rig.PA_CARRIER]["Id"]]]
    hits = sum(1 for row in strips
               if any(fx.mount_gap(row, {"Kind": fx.MOUNT_BOX, "Corners": c}) <= 0 for c in carriers))
    return [(hits == 0, "rows: no LED strip part (%d) touches or overlaps any of %d PA carrier parts%s"
             % (len(strips), len(carriers), ": %d do" % hits if hits else ""))]


def _check_strip_parts(prod, t):
    """Every LED strip part carries its run's domain and meets its ring, and every sample 1..sampleCount has exactly the
    parts its piece's strip_runs gives: one, or more on a piece a PA carrier crosses."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    attrs = _part_attrs(t)
    domains = {d["id"]: d for d in prod["ArchDomains"]}
    mounts = {f["Id"]: f["Mount"] for f in prod["Fixtures"]}
    meta = t[sr.KEY_META]
    ring_parts = {}
    for i, row in enumerate(t[sr.KEY_PARTS], 1):
        if row[P["meta"]] > 0:
            ring_parts.setdefault(meta[row[P["meta"]] - 1][0], []).append(i)
    rings = {r["Id"]: r for r in prod["Rig"]["Rings"]}
    carriers, cut = _carrier_corners(prod), RW["strips"].strip_runs
    count, bad, worst = 0, [], 0.0
    for run in prod["Show"]["Runs"]:
        mine = [i for i, row in enumerate(t[sr.KEY_PARTS], 1) if row[P["model"]] == run["Model"]]
        count += len(mine)
        marks = [attrs.get(i, {}) for i in mine]
        ring_row = rings[mounts[run["Run"]]]
        by_sample = {}
        for i, m in zip(mine, marks):
            by_sample.setdefault(m.get(sr.ATTR_SHOW_SAMPLE, 0), []).append(t[sr.KEY_PARTS][i - 1])
        if (any(m.get(sr.ATTR_SHOW_DOMAIN) != run["Run"] for m in marks)
                or sorted(by_sample) != list(range(1, domains[run["Run"]]["sampleCount"] + 1))
                or any(len(parts) != len(cut(ring_row, _strip_piece(ring_row, parts[0], P), carriers))
                       for parts in by_sample.values())):
            bad.append(run["Run"])
        ring = [sr.corners(t[sr.KEY_PARTS][j - 1]) for j in ring_parts[mounts[run["Run"]]]]
        for i in mine:
            gap = min(fx.mount_gap(t[sr.KEY_PARTS][i - 1], {"Kind": fx.MOUNT_BOX, "Corners": c}) for c in ring)
            worst = max(worst, gap)
    return [(not bad, "rows: every one of %d LED strip parts carries %s and %s, samples 1..sampleCount with no gaps, "
             "more than one part only on a piece a PA carrier crosses%s"
             % (count, sr.ATTR_SHOW_DOMAIN, sr.ATTR_SHOW_SAMPLE, ": " + ", ".join(bad[:5]) if bad else "")),
            (worst <= MOUNT_TOL, "rows: every LED strip part meets its ring within %.2f (worst %.4f)"
             % (MOUNT_TOL, worst))]


def _check_tower_white(prod, t):
    """The Tower white strips: COLUMN_STRIPS on every megacolumn, and a run under every ring piece (the pieces found by
    each run's centre angle about the ring's centre)."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    white = FINISH[rig.FINISH_LIT]
    meta = t[sr.KEY_META]
    by_source = {}
    for row in t[sr.KEY_PARTS]:
        if row[P["finish"]] == white and row[P["meta"]] > 0:
            by_source.setdefault(meta[row[P["meta"]] - 1][0], []).append(row)
    rig_table = prod["Rig"]
    columns = [len(by_source.get(c["Id"], [])) for c in rig_table["Columns"]]
    rings = []
    for r in rig_table["Rings"]:
        runs = by_source.get(r["Id"], [])
        step = 360 / r["Segments"]
        pieces = {math.floor(((math.degrees(math.atan2(row[P["cy"]] - r["Centre"][1], row[P["cx"]] - r["Centre"][0]))
                               - rig.RING_PHASE) % 360) / step) for row in runs}
        rings.append((len(runs), len(pieces), r["Segments"]))
    total = sum(len(v) for v in by_source.values())
    return [(columns == [COLUMN_STRIPS] * len(columns), "rows: Tower white strips on every megacolumn: %s (expected %d "
             "each)" % (columns, COLUMN_STRIPS)),
            (all(n == want for _, n, want in rings), "rows: Tower white under every ring piece, broken round its "
             "mounts: %s" % ", ".join("%d runs under %d of %d pieces" % r for r in rings)),
            (total == sum(columns) + sum(n for n, _, _ in rings), "rows: %d Tower white strips, all on the columns "
             "and rings" % total)]


def _check_strips_clear(prod, t):
    """No Tower white or LED strip part touches or overlaps a fixture part (every part under the Rig and Sensors models
    but the strips)."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    _, kids = _subtrees(t[sr.KEY_MODELS])
    rig_model = prod["Show"]["Rig"]
    runs = {r["Model"] for r in prod["Show"]["Runs"]}
    sensors = [m for m in kids.get(0, []) if t[sr.KEY_MODELS][m - 1][0] == fx.SENSORS_MODEL]
    fixture_models = (_under(kids, rig_model) | {m for s in sensors for m in _under(kids, s)}) - runs
    white, led = FINISH[rig.FINISH_LIT], FINISH[RW["strips"].FINISH_LED]
    strips, fixtures = [], []
    for row in t[sr.KEY_PARTS]:
        if row[P["model"]] in runs or (row[P["finish"]] == white and row[P["model"]] not in fixture_models):
            strips.append(row)
        elif row[P["model"]] in fixture_models:
            fixtures.append(row)
    boxes = [(_aabb(sr.corners(row)), row) for row in fixtures]
    hits = 0
    for row in strips:
        box = _aabb(sr.corners(row))
        near = [c for b, c in boxes if all(b[0][i] <= box[1][i] and box[0][i] <= b[1][i] for i in range(3))]
        if any(fx.mount_gap(row, {"Kind": fx.MOUNT_BOX, "Corners": sr.corners(c)}) <= 0 for c in near):
            hits += 1
    count = (sum(1 for r in strips if r[P["finish"]] == white), sum(1 for r in strips if r[P["finish"]] == led))
    return [(hits == 0, "rows: no Tower white (%d) or LED strip (%d) part touches or overlaps any of %d fixture parts%s"
             % (count + (len(fixtures),) + (": %d do" % hits if hits else "",)))]


def _parts_by_source(t):
    """{Meta source id: [each of its parts' corners]}."""
    P = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    meta = t[sr.KEY_META]
    out = {}
    for row in t[sr.KEY_PARTS]:
        if row[P["meta"]] > 0:
            out.setdefault(meta[row[P["meta"]] - 1][0], []).append(sr.corners(row))
    return out


def _ring_neighbours(prod):
    """{label: [ids]}: what the rings keep FIXTURE_CLEAR from: the PA hangs' carriers, hangers and modules, and every
    compound member and pylon fixture (the pylons and their ladders)."""
    pa = {"PA carrier": [h["Carrier"]["Id"] for h in prod["Rig"]["Pa"]],
          "PA hanger": [h["Hanger"]["Id"] for h in prod["Rig"]["Pa"]],
          "PA module": [m["Id"] for h in prod["Rig"]["Pa"] for m in h["Modules"]]}
    compounds = []
    _walk_ids(prod["Compounds"], compounds)
    compounds += [f["Id"] for f in prod["Fixtures"] if f["Group"] == prod["Names"]["Group"]["Pylon"]]
    return dict(pa, compounds=compounds)


def _check_ring_neighbours(prod, t):
    """Each ring, with every unit hung from it, at least FIXTURE_CLEAR from the PA hangs and the compounds; the
    secondary ring at least PA_ACCEPTED_CLEAR from the PA's hangers and modules (answer 20), its carriers not
    measured."""
    by = _parts_by_source(t)
    hung = {}
    for f in prod["Fixtures"]:
        hung.setdefault(f["Mount"], []).append(f["Id"])
    groups = _ring_neighbours(prod)
    out = []
    for ring in prod["Rig"]["Rings"]:
        mine = [c for i in [ring["Id"]] + hung.get(ring["Id"], []) for c in by.get(i, [])]
        exempt = ring["Role"] == PA_EXEMPT_RING
        notes, ok = [], True
        for label, ids in groups.items():
            if exempt and label == "PA carrier":
                continue
            accepted = exempt and label.startswith("PA")
            d, oid = RINGS["least_gap"](mine, [(i, c) for i in ids for c in by.get(i, [])], ring["Centre"],
                                        FIXTURE_CLEAR)
            ok = ok and (round(d, PA_ACCEPTED_DECIMALS) >= PA_ACCEPTED_CLEAR if accepted else d >= FIXTURE_CLEAR)
            notes.append("%s %s" % (label, "past %g" % FIXTURE_CLEAR if oid == "" else "%.4f (%s)" % (d, oid)))
        rule = "%g, the PA %g (answer 20)" % (FIXTURE_CLEAR, PA_ACCEPTED_CLEAR) if exempt else "%g" % FIXTURE_CLEAR
        out.append((ok, "rows: ring %s and its units at least %s from the PA and the compounds: %s"
                    % (ring["Id"], rule, ", ".join(notes))))
    return out


def _check_rams(prod, t):
    """Every PA ram part clear of its neighbours over the ring's travel, and its brackets on their seats."""
    rams = RW["rams"]
    gaps = rams.sweep(prod, t, RAM_SWEEP_STEP)
    bad = rams.problems(gaps)
    least = min(gaps.items(), key=lambda kv: kv[1][0] if kv[0][1] != rams.NEAR_SEAT else math.inf)
    return [(len(bad) == 0, "rows: PA rams clear over the ring's travel at steps of %g, least %.4f (%s against %s)%s"
             % (RAM_SWEEP_STEP, least[1][0], least[0][0], least[0][1], ": " + "; ".join(bad) if bad else ""))]


def _aabb(points):
    return tuple(min(p[i] for p in points) for i in range(3)), tuple(max(p[i] for p in points) for i in range(3))


def _check_rows(ctx, prod):
    t = sr.reader(prod).decoded()
    return (_check_parts(ctx, prod, t) + _check_locked(prod, t) + _check_dark(t) + _check_mounts(ctx, prod, t)
            + _check_ring_clearance(prod, t) + _check_strip_runs(prod, t) + _check_strip_parts(prod, t)
            + _check_strips_carriers(prod, t) + _check_tower_white(prod, t) + _check_strips_clear(prod, t) + _check_ring_neighbours(prod, t)
            + _check_rams(prod, t))


def _kit_finishes():
    """{(table, entry)}: every Kit.<table>.Finish entry Kit.luau assigns, read as text (Python can't require Kit)."""
    out = set()
    for table, body in re.findall(r"^Kit\.(\w+) = \{\n\tFinish = \{\n(.*?)\n\t\},", KIT_LUAU.read_text(),
                                  re.M | re.S):
        out |= {(table, entry) for entry in re.findall(r"^\t\t(\w+) = ", body, re.M)}
    return out


def _finish_known(v, palette, kit):
    """A finish value names a Kit.Palette entry (PALETTE) or a Kit table's Finish entry (KIT)."""
    if v.startswith(PALETTE):
        return v[len(PALETTE):] in palette
    if v.startswith(KIT):
        table, _, entry = v[len(KIT):].partition(sr.FINISH_KIT_SEP)
        return (table, entry) in kit
    return False


def checks(ctx, tables):
    prod = _tables(tables)
    out = []
    out += _check_one_for_one(ctx, prod)
    out += _check_fixtures(ctx, prod)
    out += _check_structure(ctx, prod)
    out += _check_spots(ctx, prod)
    out += _check_monitors(ctx, prod)
    out += _check_rows(ctx, prod)
    out += RC["checks"](ctx, prod)
    # the rig's LED strip runs against the venue's run contract (the towers' runs join in s4's checks, which run later)
    out += SHOW_RUNS["validate"](SHOW_RUNS["section_runs"](prod), prod["ArchDomains"])
    missing = sorted({o["material"] for r in PRODUCTION_ROLES + RIGGING_ROLES + EXPERIENCE_ROLES
                      for o in ctx.role(r)} - set(FINISH))
    out.append((not missing, "every archive material has a finish%s" % (": " + ", ".join(missing) if missing else "")))
    palette = set(re.findall(r"^\t([A-Za-z]+) = \{", KIT_PALETTE_LUAU.read_text(), re.M))
    kit = _kit_finishes()
    unknown = sorted(v for v in FINISH.values() if not _finish_known(v, palette, kit))
    out.append((not unknown, "every finish is a Kit.Palette entry or a Kit table's Finish entry%s"
                % (": " + ", ".join(unknown) if unknown else "")))
    held = _placeholders_in_use(ctx)
    out.append((True, "stadium values: %d placeholders until s2's Stadium table%s"
                % (len(held), " (" + ", ".join(held) + ")" if held else "")))
    return out
