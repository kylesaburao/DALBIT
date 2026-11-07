#!/usr/bin/env python3
"""Seoul 2100 (briefs 46 and 51): the added lasers' Fixtures rows, s3's, over seoul_production_lasers' layouts, and the
new laser sets of brief 51 (Kit.ShowVenues.hanmadang.Rig's Centre and Edge) over seoul_production_emitters'.

rows(ctx, rig, compounds, rows) -> list: each pylon's four rows on its inner columns, then the ring's, on their archive
family's sizes, each with its id (continuing that family's own numbering) and its BindingKey. rows is the fixture rows
so far, for each pylon's own lasers.
layout(ctx, prod) -> dict: the new sets as placed, whether or not Kit has them live. prod is a Production table, or one
    holding its Spots, Monitors and Detail. Emitters: every emitter of the new sets (the Rig's Sets with a Count) in
    Kit's order, each {Set, Number,
    Id, BindingKey, Cluster, Aim, Mount, Position (x, y, z), Azimuth, Yaw, Tilt}; Posts: the Edge set's posts in its
    order, each {Id, Position (its foot's x, y, z), Yaw, Top, Side}; Unit (the unit's size, the laser projector's); Rig and
    Names, Kit's. The rules:
    - Centre (Kit On Deck): on the DJ platform's deck, on the ring RadiusShare of the way from the deck's opening
      (deckOpeningR) out to the DJs' stand (djStandR), the first half the ring's step past the arrival axis, so the ring
      is symmetric about the grand entrance and each unit stands as far off the DJs' approaches as a ring of its count
      can; facing out, the unit on the deck (its lens half the unit's height over deckTop), built at its aim's Low;
    - Edge (Kit On Rim): on the monitor masts' ring (their archive points' mean radius), the masts' grid moved on
      MastShare of its step; facing in, each on its own post, its lens at the higher of LensMin over the floor and the
      plan's LaserMinZ (the lens-height rule every lens but a stage set's meets), built at its aim's Low. A post's
      section is a mast's clear square (MONITOR_CLEAR) turned square to its ring (its unit's Yaw), its foot on the
      floor, its top the unit's underside;
    - numbers continue today's: Ids PYLON_ID's from the pylon lasers' last, BindingKeys from the ring lasers' last;
    - neighbour groups by Kit's Cluster rule (seoul_production_emitters.group_key): Set, a set on one mount, is one
      group, number SET_GROUP; Half, the deck's ring, groups by the side of the DJ sets' axis (the arrival axis,
      ARRIVAL_AZIMUTH and half a turn on, where the two DJ sets stand), 1 counter-clockwise of ARRIVAL_AZIMUTH (an
      emitter on the axis at ARRIVAL_AZIMUTH included) and 2 past half a turn; Zone, a set whose emitters each stand on
      their own post, groups by the side of the bowl, numbered by the emitter's ring sector (sector_of its archive
      azimuth, the arcs between the radial trusses). Wall isn't placed here.
rig_rows(ctx) -> list: the Fixtures rows of the sets Kit has live (Live), [] while none is; each a ring row (Pylon
    NO_PYLON, Group Ring) with Set and Cluster, on today's projector (its size, fan, rise and reach). The deck's units
    mount on the stage (its archive object), the posts' on their post (POST_ID): built when the set is.
Loaded by seoul_production.py (its _fixtures calls this file's), which it loads by path in turn for the names it shares.
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
# the section's shared names
(Role, FAMILY, GROUP, NO_SOURCE, NO_STATION, NO_PYLON, BINDING_KEY, sector_of, _fixture, _hang, _size, _metres, _r,
 _v, _xyz, _unit, _centre_xy, _one, _plan_azimuth, _stadium_value) = (
    SP[k] for k in ("Role", "FAMILY", "GROUP", "NO_SOURCE", "NO_STATION", "NO_PYLON", "BINDING_KEY", "sector_of",
                    "_fixture", "_hang", "_size", "_metres", "_r", "_v", "_xyz", "_unit", "_centre_xy", "_one",
                    "_plan_azimuth", "_stadium_value"))
RW = SP["_part"]("seoul_production_rows")
LZ = SP["_part"]("seoul_production_lasers")
GLAZING_R = SP["_part"]("seoul_stadium_dims")["GLAZING_R"]  # metres: the drum's glazing line
EM = SP["_part"]("seoul_production_emitters")
KR = SP["_part"]("seoul_production_kitrig")
FX = SP["_part"]("seoul_production_rows")["fixtures"]  # the projector's fan, rise and reach
PYLON_ID = "production.%s.%03d"  # a pylon laser's id: the archive's group, its role, its number
RING_ID = "rigging.%s.%03d"      # a ring laser's id, likewise
POST_ID = "house.production.laser_post.%03d"  # an Edge post's id, s1's house form, numbered with its set
UNIT = "LaserProjector"          # Detail.Fixture's key of the unit every new set's lens is
FULL_TURN = 360
HALF_TURN = 180
SET_GROUP = 1  # the one group's number of a set whose Cluster rule is Set
HALF_GROUPS = (1, 2)  # a Half set's groups: counter-clockwise of ARRIVAL_AZIMUTH, then past half a turn


def _signed_yaw(deg):
    """A plan yaw in (-HALF_TURN, HALF_TURN], as ctx.yaw gives one."""
    return HALF_TURN - (HALF_TURN - deg) % FULL_TURN


def _pylon_rows(ctx, compound, compounds, centre, radius, rows):
    numbers = LZ["NUMBERS"]
    i = compound["Index"]
    own = [r for r in rows if r["Family"] == FAMILY["Laser"] and r["Pylon"] == i]
    first = (i - 1) * LZ["PER_PYLON"]
    turn = ctx.yaw(0)  # the plan angle of archive azimuth 0: the transform turns every angle by it
    out = []
    for k, a in enumerate(LZ["pylon_layout"](i, compounds, centre, radius, own)):
        lens = _v(a["Lens"])
        out.append(dict(
            Id=PYLON_ID % (Role.PYLON_LASER, numbers["PylonId"] + first + k), SourceObjectId=NO_SOURCE,
            Family=FAMILY["Laser"], Group=GROUP["Pylon"], Sector=sector_of((_plan_azimuth(lens, centre) - turn) % FULL_TURN),
            Station=NO_STATION, Pylon=i, Position=_xyz(lens), Yaw=_r(_signed_yaw(a["Yaw"])), Tilt=_r(a["Tilt"]),
            Size=dict(own[0]["Size"]), Mount=a["Column"], Aim=a["Aim"], Fan=_r(a["Fan"]), Rise=a["Rise"],
            Reach=_r(a["Reach"]), AimSpeaker=a["AimSpeaker"],
            BindingKey=BINDING_KEY % (FAMILY["Laser"], numbers["PylonKey"] + first + k)))
    return out


def _ring_rows(ctx, rig):
    """Hung on the band RING_DOWN_RING names, on its outer half, aimed outward and down."""
    numbers = LZ["NUMBERS"]
    ring = next(r for r in rig["Rings"] if r["Id"] == LZ["RING_DOWN_RING"])
    r = _metres(ctx, (ring["InnerR"] + ring["OuterR"]) / 2 + LZ["RING_DOWN_OUT"])
    size = _size(ctx, ctx.role(Role.RING_LASER)[0]["geometry"]["size"])
    cx, cy = _centre_xy(ctx)
    fan, tilt = LZ["RING_FAN"], LZ["RING_TILT"]
    out = []
    for k, a in enumerate(LZ["ring_azimuths"]()):
        ux, uy = _unit(a)
        row = _fixture(ctx, None, FAMILY["Laser"], GROUP["Ring"], (cx + r * ux, cy + r * uy, 0), a, tilt, ring["Id"],
                       size=size)
        _hang(RW["fixtures"], row, ring, "Laser")
        row.update(Id=RING_ID % (Role.RING_LASER, numbers["RingId"] + k),
                   BindingKey=BINDING_KEY % (FAMILY["Laser"], numbers["RingKey"] + k), Aim=LZ["AIM"]["Down"], Fan=fan,
                   Rise=LZ["RING_RISE"], Reach=_r(LZ["RING_REACH"]))
        out.append(row)
    return out


def rows(ctx, rig, compounds, rows_so_far):
    """The module docstring's rows."""
    centre = ctx.xy(*_one(ctx, Role.STAGE)["geometry"]["center_xy"])
    radius = ctx.studs(GLAZING_R)
    out = []
    for c in compounds:
        out += _pylon_rows(ctx, c, compounds, centre, radius, rows_so_far)
    return out + _ring_rows(ctx, rig)


def _deck_ring(ctx, prod, kset, aim, unit):
    """The Centre rule (module docstring)."""
    centre = prod["Spots"]["Floor"]["Centre"]
    r = EM["share_between"](_stadium_value(ctx, "deckOpeningR"), _stadium_value(ctx, "djStandR"), kset["RadiusShare"])
    first = ctx.yaw(SP["ARRIVAL_AZIMUTH"]) + EM["FULL_TURN"] / kset["Count"] / 2
    z = _stadium_value(ctx, "deckTop") + unit[2] / 2
    return EM["ring"](centre, r, z, first, kset["Count"], EM["OUTWARD"], aim["Low"])


def _rim_ring(prod, kset, aim, unit):
    """The Edge rule (module docstring): the emitters and their posts."""
    floor = prod["Spots"]["Floor"]
    centre = floor["Centre"]
    masts = [m["Archive"] for m in prod["Monitors"]]
    r = sum(math.hypot(p[0] - centre[0], p[1] - centre[1]) for p in masts) / len(masts)
    phase = EM["grid_phase"]([EM["azimuth"](centre, p) for p in masts], len(masts), math.degrees(SP["FIT_TOL"] / r))
    lens = max(floor["Z"] + kset["LensMin"], prod["Detail"]["LaserMinZ"])
    first = phase + kset["MastShare"] * EM["FULL_TURN"] / len(masts)
    out = EM["ring"](centre, r, lens, first, kset["Count"], EM["INWARD"], aim["Low"])
    posts = [dict(Id=POST_ID % (k + 1), Position=(e["Position"][0], e["Position"][1], floor["Z"]), Yaw=e["Yaw"],
                  Top=lens - unit[2] / 2, Side=SP["MONITOR_CLEAR"]) for k, e in enumerate(out)]
    return out, posts


def _group(ctx, names, name, kset, emitter):
    """The emitter's neighbour group's number by its set's Cluster rule (module docstring)."""
    rule = kset["Cluster"]
    archive = (emitter["Azimuth"] - ctx.yaw(0)) % FULL_TURN
    if rule == names["Cluster"]["Set"]:
        return SET_GROUP
    if rule == names["Cluster"]["Half"]:
        return HALF_GROUPS[int((archive - SP["ARRIVAL_AZIMUTH"]) % FULL_TURN >= HALF_TURN)]
    if rule == names["Cluster"]["Zone"]:
        return sector_of(archive)
    raise ValueError("seoul_production_laserrows: %s's Cluster rule %s isn't placed here" % (name, rule))


def _numbers(compounds):
    """The new sets' first Id number and first BindingKey number: after the pylon lasers' and the ring lasers'."""
    n = LZ["NUMBERS"]
    return n["PylonId"] + LZ["PER_PYLON"] * compounds, n["RingKey"] + LZ["RING_DOWN_COUNT"]


def layout(ctx, prod):
    """The module docstring's layout."""
    kit, names = KR["rig"](), KR["names"]()
    unit = prod["Detail"]["Fixture"][UNIT]
    stage_id = _one(ctx, Role.STAGE)["id"]
    next_id, next_key = _numbers(SP["COMPOUND_COUNT"])
    emitters, posts = [], []
    for name, kset in kit["Sets"].items():
        if "Count" not in kset:
            continue
        aim = kit["Aims"][kset["Aim"]]
        if kset["On"] == names["On"]["Deck"]:
            placed = _deck_ring(ctx, prod, kset, aim, unit)
            mounts = [stage_id] * len(placed)
        elif kset["On"] == names["On"]["Rim"]:
            placed, set_posts = _rim_ring(prod, kset, aim, unit)
            posts += set_posts
            mounts = [p["Id"] for p in set_posts]
        else:
            raise ValueError("seoul_production_laserrows: %s mounts On %s, which isn't placed here" % (name, kset["On"]))
        for k, e in enumerate(placed):
            e.update(Set=name, Number=k + 1, Id=PYLON_ID % (Role.PYLON_LASER, next_id + k),
                     BindingKey=BINDING_KEY % (FAMILY["Laser"], next_key + k),
                     Cluster=EM["group_key"](name, _group(ctx, names, name, kset, e)), Aim=kset["Aim"], Mount=mounts[k])
        next_id, next_key = next_id + len(placed), next_key + len(placed)
        emitters += placed
    return dict(Emitters=emitters, Posts=posts, Unit=unit, Rig=kit, Names=names)


def rig_rows(ctx):
    """The module docstring's rig_rows."""
    live = {name for name, kset in KR["rig"]()["Sets"].items() if "Count" in kset and kset["Live"]}
    if len(live) == 0:
        return []
    prod = dict(Spots=SP["_spots"](ctx), Monitors=SP["_monitors"](ctx), Detail=SP["_detail"](ctx))
    turn = ctx.yaw(0)  # the plan angle of archive azimuth 0
    out = []
    for e in layout(ctx, prod)["Emitters"]:
        if e["Set"] not in live:
            continue
        out.append(dict(
            Id=e["Id"], SourceObjectId=NO_SOURCE, Family=FAMILY["Laser"], Group=GROUP["Ring"],
            Sector=sector_of((e["Azimuth"] - turn) % FULL_TURN), Station=NO_STATION, Pylon=NO_PYLON,
            Position=_xyz(_v(e["Position"])), Yaw=_r(_signed_yaw(e["Yaw"])), Tilt=_r(e["Tilt"]),
            Size=_xyz(prod["Detail"]["Fixture"][UNIT]), Mount=e["Mount"], Aim=e["Aim"], Fan=FX.LASER["FAN"],
            Rise=FX.LASER["RISE"], Reach=FX.LASER["MAX_REACH"], AimSpeaker=LZ["NO_SPEAKER"],
            BindingKey=e["BindingKey"], Set=e["Set"], Cluster=e["Cluster"]))
    return out
