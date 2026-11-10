#!/usr/bin/env python3
"""Seoul 2100 (brief 51 items 43, 44, 46, 49, 70 and 84): the checks of the stadium's new laser sets and the ring
rig's gap windows, s3's. They run on the sets as seoul_production_laserrows.layout places them, whether or not Kit has
them live.

checks(ctx, prod) -> list of (passed, message):
- each new set has Kit's Count of emitters;
- a deck set (Kit On Deck): Kit marks it Stage and its aim only rises (its window's Low over level), the lens-height
  rule's named exception (stage_exempt); its aim's Low is the layout's derived lowest tilt (the clearance rule, at the
  plan's PRECISION); every unit's footprints on the deck (its post's square and its bar unit's housing,
  seoul_production_fixtures.bar_plan) clear of the deck's opening (deckOpeningR), outside the DJs' walk band
  (Spots.Walk.R1) and inside the stage parapet's inner face (s2's parapetR), both least clearances said (item 84);
  clear of every DJ set's counter (seoul_stadium_djgear.set_geoms: its radii over the set's span, as an annular
  sector); off every DJ approach line (each Spots.Approach leg), the least gap and how far the units reach into a
  walking lane (LANE_W) beside a line said; the lowest beam, along the radius at its window's Low, at or over the
  clearance plane by the floor's inner edge (Floor.InnerR), where the crowd starts;
- a rim set (Kit On Rim): every post's footprint clear of every Floor.Exclusions box (the compounds' fences and the
  monitor masts), the least gap said; clear of the stair wells by the monitors' keep (seoul_production_monitors.keep);
  inside the floor's rim band, from the compounds' fences' outermost reach to the floor's outer edge; every lens at or
  over Kit's LensMin over the floor and the plan's LaserMinZ;
- the ring rig's gaps: every window's band strictly between two ring bands; every window clear of every cross member and
  hanger, measured apart from the windows' own cut: each window as an annular sector overlaps no member's footprint
  (seoul_production_emitters.sector_overlaps, exact); every band between two rings has a window.
live_lasers(rig) -> int: the laser rows the new sets Kit has live add to the Fixtures.
stage_exempt(row, rig) -> bool: a row (a Fixtures row or a layout emitter) of a set Kit marks Stage whose aim's Low is
over level: the plan's laser lens-height rule (LaserMinZ) doesn't hold it, since it only aims upward (brief 51 item 70).
Loaded by seoul_production_checks.py (its checks call this file's), loading seoul_production.py by path for the shared
names.
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
LR = SP["_part"]("seoul_production_laserrows")
FX = LR["FX"]  # the bar unit's plan (bar_size, bar_plan)
EM = SP["_part"]("seoul_production_emitters")
MON = SP["_part"]("seoul_production_monitors")
RAMS = SP["_part"]("seoul_production_rams")
GEOM = SP["_part"]("seoul_stadium_geom")
DJGEAR = SP["_part"]("seoul_stadium_djgear")  # s2's DJ sets' counters (set_geoms)
LANE_W = SP["_part"]("seoul_stadium_floor")["LANE_W"]  # s2's walking lane, the house's primary route
_stadium_value = SP["_stadium_value"]
SET_FIELD = "Set"    # a row's or emitter's set (RigTypes.StadiumRow)
LEVEL = 0            # an aim's elevation when level
LISTED = 5           # offenders named per failing check


def stage_exempt(row, rig):
    """The module docstring's stage_exempt."""
    kset = rig["Sets"].get(row.get(SET_FIELD))
    return kset is not None and kset["Stage"] and rig["Aims"][kset["Aim"]]["Low"] > LEVEL


def live_lasers(rig):
    """How many laser rows the new sets Kit has live add to the Fixtures (their Counts)."""
    return sum(kset["Count"] for kset in rig["Sets"].values() if "Count" in kset and kset["Live"])


def _listed(ids):
    return ": " + ", ".join(ids[:LISTED]) if ids else ""


def _radius(centre, p):
    return math.hypot(p[0] - centre[0], p[1] - centre[1])


def _footprints(lay, emitters):
    """Each emitter's Id with its plan footprints on the deck: its post's square and its bar unit's housing."""
    posts = {p["Id"]: p for p in lay["Posts"]}
    along, across, _ = FX.bar_size()
    out = []
    for e in emitters:
        p = posts[e["Mount"]]
        bx, by = FX.bar_plan(e["Position"], e["Yaw"])
        out.append((e["Id"], [GEOM["rect"](p["Position"][0], p["Position"][1], p["Side"], p["Side"], p["Yaw"]),
                              GEOM["rect"](bx, by, along, across, e["Yaw"])]))
    return out


def _counter_hits(ctx, c, feet):
    """The emitters whose footprints overlap a DJ set's counter: its radii over its span, as an annular sector."""
    sectors = [(ctx.studs(g.r0), ctx.studs(g.r1), ctx.yaw(g.a0), g.sweep) for g in DJGEAR["set_geoms"](ctx)]
    return [i for i, fs in feet for r0, r1, a0, sweep in sectors
            if any(EM["sector_overlaps"](c, r0, r1, a0, a0 + sweep, f) for f in fs)]


def _check_deck(ctx, prod, lay, name, emitters):
    rig, spots = lay["Rig"], prod["Spots"]
    floor, derived = spots["Floor"], lay["Deck"][name]
    c = floor["Centre"]
    aim = rig["Aims"][rig["Sets"][name]["Aim"]]
    out = [(all(stage_exempt(e, rig) for e in emitters), "%s: a stage set (Kit Stage) aiming only upward (Low %g over "
            "level): the lens-height rule's named exception" % (name, aim["Low"]))]
    out.append((aim["Low"] == SP["_r"](derived["Low"]), "%s: Kit's Low %g is the clearance rule's lowest tilt %.3f "
                "(the lens at r %.3f, z %.3f to the clearance plane at the floor's inner edge)"
                % (name, aim["Low"], derived["Low"], derived["R"], derived["Z"])))
    feet = _footprints(lay, emitters)
    radii = [_radius(c, p) for _, fs in feet for f in fs for p in f]
    opening = _stadium_value(ctx, "deckOpeningR")
    walk, parapet = spots["Walk"]["R1"], SP["_podium"](ctx)[LR["PARAPET_INNER"]]
    out.append((min(radii) >= opening, "%s: every unit clear of the deck's opening (least radius %.3f, opening %.3f)"
                % (name, min(radii), opening)))
    out.append((min(radii) >= walk, "%s: every unit outside the DJs' walk band (least radius %.3f, the band's outer "
                "edge %.3f: clearance %.3f)" % (name, min(radii), walk, min(radii) - walk)))
    out.append((max(radii) <= parapet, "%s: every unit inside the stage parapet's inner face (most radius %.3f, face "
                "%.3f: clearance %.3f)" % (name, max(radii), parapet, parapet - max(radii))))
    hits = _counter_hits(ctx, c, feet)
    out.append((not hits, "%s: every unit clear of the DJ sets' counters%s" % (name, _listed(hits))))
    legs = [(a["Points"][i], a["Points"][i + 1]) for a in spots["Approach"] for i in range(len(a["Points"]) - 1)]
    least = min(EM["segment_gap"](f, p, q) for _, fs in feet for f in fs for p, q in legs)
    out.append((least > 0, "%s: every unit off every DJ approach line (least gap %.3f; the units reach %.3f into a "
                "%g-stud walking lane beside a line)" % (name, least, max(0.0, LANE_W / 2 - least), LANE_W)))
    over = floor["Z"] + rig["Clearance"]["OverFloor"]
    rise = math.tan(math.radians(aim["Low"]))
    lowest = min(e["Position"][2] + (floor["InnerR"] - _radius(c, e["Position"])) * rise for e in emitters)
    out.append((lowest >= over, "%s: the lowest beam (Low %g) crosses the floor's inner edge (r %.3f) at z %.3f, at or "
                "over the clearance plane %.3f" % (name, aim["Low"], floor["InnerR"], lowest, over)))
    return out


def _check_rim(ctx, prod, lay, name, emitters):
    rig, floor = lay["Rig"], prod["Spots"]["Floor"]
    c = floor["Centre"]
    mounts = {e["Mount"] for e in emitters}
    posts = [p for p in lay["Posts"] if p["Id"] in mounts]
    feet = {p["Id"]: GEOM["rect"](p["Position"][0], p["Position"][1], p["Side"], p["Side"], p["Yaw"]) for p in posts}
    boxes = [GEOM["rect"](b["C"][0], b["C"][1], b["S"][0], b["S"][1], b["Yaw"]) for b in floor["Exclusions"]]
    least = min(MON["gap"](f, b) for f in feet.values() for b in boxes)
    out = [(least > 0, "%s: every post clear of the %d floor exclusions (the compounds' fences and the monitor masts; "
            "least gap %.3f)" % (name, len(boxes), least))]
    wells, keep = MON["wells"](ctx), MON["keep"](ctx)
    near = [i for i, f in feet.items() if any(MON["gap"](f, w) < keep for w in wells)]
    out.append((not near, "%s: every post %.3f or more from each of %d stair wells%s" % (name, keep, len(wells),
                                                                                       _listed(near))))
    masts = {m["Id"] for m in prod["Monitors"]}
    fences = [b for b in floor["Exclusions"] if b["Id"] not in masts]
    inner = max(_radius(c, p) for b in fences for p in GEOM["rect"](b["C"][0], b["C"][1], b["S"][0], b["S"][1],
                                                                   b["Yaw"]))
    radii = [_radius(c, p) for f in feet.values() for p in f]
    out.append((min(radii) >= inner and max(radii) <= floor["OuterR"], "%s: every post in the floor's rim band (radius "
                "%.3f to %.3f, band %.3f to %.3f)" % (name, min(radii), max(radii), inner, floor["OuterR"])))
    need = max(floor["Z"] + rig["Sets"][name]["LensMin"], prod["Detail"]["LaserMinZ"])
    low = [e["Id"] for e in emitters if e["Position"][2] < need]
    out.append((not low, "%s: every lens at or over %.3f (LensMin over the floor and LaserMinZ)%s" % (name, need,
                                                                                                  _listed(low))))
    return out


def _check_gaps(prod):
    rings = prod["Rig"]["Rings"]
    members = prod["Rig"]["CrossMembers"] + prod["Rig"]["Hangers"]
    gaps = EM["ring_gaps"](rings, members, RAMS["kit_travel"]())
    bands = sorted((r["InnerR"], r["OuterR"]) for r in rings)
    between = [(a[1], b[0]) for a, b in zip(bands, bands[1:]) if b[0] > a[1]]
    centre = rings[0]["Centre"]
    feet = [(m["Id"], EM["member_footprint"](m)) for m in members]
    stray = [g for g in gaps if (g["InnerR"], g["OuterR"]) not in between]
    blocked = []
    for g in gaps:
        blocked += ["%.1f..%.1f at r %.1f: %s" % (g["From"], g["To"], g["InnerR"], i) for i, f in feet
                    if EM["sector_overlaps"](centre, g["InnerR"], g["OuterR"], g["From"], g["To"], f)]
    empty = [b for b in between if not any((g["InnerR"], g["OuterR"]) == b for g in gaps)]
    return [
        (not stray, "ring gaps: every window's band between two ring bands (%d windows in %d bands)"
         % (len(gaps), len(between))),
        (not blocked, "ring gaps: every window clear of the %d cross members and hangers%s" % (len(members),
                                                                                             _listed(blocked))),
        (not empty, "ring gaps: every band between two rings has a window%s" % _listed(["%g..%g" % b for b in empty])),
    ]


def checks(ctx, prod):
    """The module docstring's checks."""
    lay = LR["layout"](ctx, prod)
    rig, names = lay["Rig"], lay["Names"]
    out = []
    for name, kset in rig["Sets"].items():
        if "Count" not in kset:
            continue
        emitters = [e for e in lay["Emitters"] if e["Set"] == name]
        out.append((len(emitters) == kset["Count"], "%s: %d emitters (Kit's Count %d, %s)"
                    % (name, len(emitters), kset["Count"], "live" if kset["Live"] else "not live: rows not emitted")))
        if kset["On"] == names["On"]["Deck"]:
            out += _check_deck(ctx, prod, lay, name, emitters)
        elif kset["On"] == names["On"]["Rim"]:
            out += _check_rim(ctx, prod, lay, name, emitters)
    return out + _check_gaps(prod)
