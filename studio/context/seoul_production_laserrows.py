#!/usr/bin/env python3
"""Seoul 2100 (briefs 46 and 51): the added lasers' Fixtures rows, s3's, over seoul_production_lasers' layouts, and the
new laser sets of brief 51 (Kit.ShowVenues.hanmadang.Rig's Centre and Edge) over seoul_production_emitters'.

rows(ctx, rig, compounds, rows) -> list: each pylon's four rows on its inner columns, then the ring's, on their archive
family's sizes, each with its id (continuing that family's own numbering) and its BindingKey. rows is the fixture rows
so far, for each pylon's own lasers.
layout(ctx, prod) -> dict: the new sets as placed, whether or not Kit has them live. prod is a Production table, or one
    holding its Spots, Monitors and Detail. Emitters: every emitter of the new sets (the Rig's Sets with a Count) in
    Kit's order, each {Set, Number, Id, BindingKey, Cluster, Aim, Mount, Position (x, y, z), Azimuth, Yaw, Tilt};
    Posts: every set's posts, set by set in Kit's order, each {Id, Position (its foot's x, y, z), Yaw, Top, Side};
    Deck: each deck set's derived values by name {R, Z, Low} (the ring's radius, the lens's z at Kit's Low, the lowest
    tilt the clearance rule allows on the plan's precision grid, seoul_production_emitters.lowest_on_grid); Rig and
    Names, Kit's. Every unit is the bar unit (brief 51 item 48; seoul_production_fixtures' bar_size and bar_plan), its
    lens where today's projector's stands (brief 59 item 2, the user: "Keep lenses at today's height"): standing_rise
    of that projector (Detail.Fixture[seoul_production_fixtures.PROJECTOR]) at the unit's Tilt over its post's top.
    The rules:
    - Centre (Kit On Deck, brief 51 item 84): one unit on each free slot of Kit's Slot grid (the grid through the main
      DJ set's bearing, Spots.Sets' first Facing; a slot is free when it stands outside every DJ set's span, its bearing
      either side by the set's half-span, s2's djSets records), so the units stand in the two walk sectors between the
      sets, mirrored half a turn apart; on the ring midway from the DJs' walk band's outer edge (Spots.Walk.R1) to the
      stage parapet's inner face (s2's parapetR), the least clearance to both; facing out; each standing on a post from
      the deck (deckTop) up to the parapet's top (Spots.Stage.ParapetTop), its lens the standing unit's rise over the
      top (standing_rise at its aim's Low, brief 55 item 24); built at its aim's Low. Its lowest
      tilt (Deck's Low) is the radial line from the lens to the clearance plane (Floor.Z + Clearance.OverFloor) at
      the floor's inner edge (Floor.InnerR), where the crowd starts, the unit standing at that tilt, on the plan's
      precision grid rounded up (seoul_production_emitters.lowest_on_grid): an outward beam never crosses the DJs'
      walk, which lies inside the ring;
    - Edge (Kit On Rim): on the monitor masts' ring (their archive points' mean radius), the masts' grid moved on
      MastShare of its step; facing in, each on its own post, its lens at the higher of LensMin over the floor and the
      plan's LaserMinZ (the lens-height rule every lens but a stage set's meets), built at its aim's Low: where the
      window names LowRule Clearance (brief 55 items 25 and 29), each unit at its own lens's clearance Low (the dip to
      the clearance plane at the nearest wall-face point, Stands' inner radius WALL_R, within its Pan, as the runtime's
      LaserAimWorld.clearanceLow), on the plan's precision grid rounded up (seoul_production_emitters.lowest_on_grid:
      its lens doesn't move with the tilt, the post's top does);
    - a post's section is a mast's clear square (MONITOR_CLEAR) turned square to its ring (its unit's Yaw), its foot on
      the floor (the deck for a deck set), its top the standing unit's rise under its lens (standing_rise at the unit's
      Tilt), where the unit's flange sits; posts numbered (POST_ID, Meta role seoul_production_rig.LASER_POST) on
      through the sets;
    - numbers continue today's: Ids PYLON_ID's from the pylon lasers' last, BindingKeys from the ring lasers' last;
    - neighbour groups by Kit's Cluster rule (seoul_production_emitters.group_key): Set, a set on one mount, is one
      group, number SET_GROUP; Half, the deck's ring, groups by the side of the DJ sets' axis (seoul_production_emitters
      .side, from the main set's bearing to the second's, Spots.Sets' Facings); Zone, a set whose emitters each stand on
      their own post, groups by the side of the bowl, numbered by the emitter's ring sector (sector_of its archive
      azimuth, the arcs between the radial trusses). Wall isn't placed here.
rig_rows(ctx) -> list: the Fixtures rows of the sets Kit has live (Live), [] while none is; each a ring row (Pylon
    NO_PYLON, Group Ring) with Set and Cluster, the bar unit (its Size bar_size) with today's projector's fan, rise and
    reach, each mounted on its post (POST_ID): built when the set is.
live(ctx, prod) -> {Posts, StageSets}: what the sets Kit has live build besides their rows, for seoul_production_rows'
    build: Posts, their posts as layout gives them (seoul_production_rig.post_rows writes them); StageSets, their names
    whose rows the lens-height rule exempts (seoul_production_rigchecks.stage_exempt). prod as layout's.
Loaded by seoul_production_fixturelist.py (its fixture_rows calls this file's); it loads seoul_production.py by path
for the names it shares.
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
FX = SP["_part"]("seoul_production_rows")["fixtures"]  # the projector's fan, rise and reach; the bar unit
PYLON_ID = "production.%s.%03d"  # a pylon laser's id: the archive's group, its role, its number
RING_ID = "rigging.%s.%03d"      # a ring laser's id, likewise
POST_ID = "house.production.%s.%%03d" % RW["rig"].LASER_POST  # a post's id, s1's house form, numbered through the sets
UNIT = FX.PROJECTOR              # Detail.Fixture's key of the projector whose standing rise holds every new set's lens
FULL_TURN = 360
HALF_TURN = 180
SET_GROUP = 1  # the one group's number of a set whose Cluster rule is Set
PARAPET_INNER = "parapetR"  # s2's interface: the stage parapet's inner face, plan studs
DECK_TOP = "deckTop"        # s2's interface: the deck's top, plan studs (the deck posts' feet)
WALL_R = "washR"            # s2's interface: the first inner wall's radius, the Stands band's inner radius (the wall face)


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


def _deck_ring(ctx, prod, kit, kset, unit):
    """The Centre rule (module docstring): the emitters, their posts and the ring's derived values {R, Z, Low}."""
    spots = prod["Spots"]
    floor, aim = spots["Floor"], kit["Aims"][kset["Aim"]]
    podium = SP["_podium"](ctx)
    ds = SP["_part"](SP["DJSETS_MODULE"])
    half = {r[ds["DJ_SET_ID"]]: r[ds["DJ_SET_HALF_DEG"]] for r in podium[SP["PODIUM_KEYS"]["Sets"]]}
    spans = [(s["Facing"], half[s["Id"]]) for s in spots["Sets"]]
    slots = EM["free_slots"](kset["Slot"], spots["Sets"][0]["Facing"], spans)
    r = EM["share_between"](spots["Walk"]["R1"], podium[PARAPET_INNER], EM["HALF"])
    plane = floor["Z"] + kit["Clearance"]["OverFloor"]

    def lens_z(tilt):
        return spots["Stage"]["ParapetTop"] + FX.standing_rise(unit, tilt)

    def tilt_to_plane(tilt):
        return EM["lowest_tilt"](r, lens_z(tilt), floor["InnerR"], plane)

    z = lens_z(aim["Low"])
    out = EM["at_azimuths"](floor["Centre"], r, z, slots, EM["OUTWARD"], aim["Low"])
    low = EM["lowest_on_grid"](tilt_to_plane, aim["Low"], SP["PRECISION"])
    return out, _posts(out, podium[DECK_TOP], unit), dict(R=r, Z=z, Low=low)


def _posts(emitters, foot_z, unit):
    """Each emitter's post (module docstring), numbered from 1 in emitter order (layout numbers them on)."""
    return [dict(Id=k + 1, Position=(e["Position"][0], e["Position"][1], foot_z), Yaw=e["Yaw"],
                 Top=e["Position"][2] - FX.standing_rise(unit, e["Tilt"]), Side=SP["MONITOR_CLEAR"])
            for k, e in enumerate(emitters)]


def _clearance_low(centre, e, pan, wall_r, plane):
    """A lens's Low by the clearance rule (Kit LowRule Clearance, the runtime's LaserAimWorld.clearanceLow): the dip,
    degrees, whose ray meets the clearance plane at the nearest point of the wall face (wall_r about the centre) along
    a yaw within pan degrees of the lens's facing (its Yaw), the yaw nearest its outward radial."""
    px, py = e["Position"][0] - centre[0], e["Position"][1] - centre[1]
    facing, half = math.radians(e["Yaw"]), math.radians(pan)
    off = (math.atan2(py, px) - facing + math.pi) % (2 * math.pi) - math.pi
    yaw = facing + max(-half, min(half, off))
    along = px * math.cos(yaw) + py * math.sin(yaw)
    run = -along + math.sqrt(along * along - (px * px + py * py - wall_r * wall_r))
    return -math.degrees(math.atan2(e["Position"][2] - plane, run))


def _rim_ring(ctx, prod, kit, kset, aim, unit):
    """The Edge rule (module docstring): the emitters and their posts."""
    floor = prod["Spots"]["Floor"]
    centre = floor["Centre"]
    masts = [m["Archive"] for m in prod["Monitors"]]
    r = sum(math.hypot(p[0] - centre[0], p[1] - centre[1]) for p in masts) / len(masts)
    phase = EM["grid_phase"]([EM["azimuth"](centre, p) for p in masts], len(masts), math.degrees(SP["FIT_TOL"] / r))
    lens = max(floor["Z"] + kset["LensMin"], prod["Detail"]["LaserMinZ"])
    first = phase + kset["MastShare"] * EM["FULL_TURN"] / len(masts)
    if "LowRule" not in aim:
        out = EM["ring"](centre, r, lens, first, kset["Count"], EM["INWARD"], aim["Low"])
        return out, _posts(out, floor["Z"], unit)
    if aim["LowRule"] != KR["names"]()["LowRule"]["Clearance"]:
        raise ValueError("seoul_production_laserrows: %s's LowRule %s isn't placed here" % (kset["Aim"], aim["LowRule"]))
    out = EM["ring"](centre, r, lens, first, kset["Count"], EM["INWARD"], None)
    plane = _r(floor["Z"] + kit["Clearance"]["OverFloor"])
    wall_r = _r(_stadium_value(ctx, WALL_R))
    for e in out:
        low = _clearance_low(centre, e, aim["Pan"], wall_r, plane)
        e["Tilt"] = EM["lowest_on_grid"](lambda _tilt, low=low: low, low, SP["PRECISION"])
    return out, _posts(out, floor["Z"], unit)


def _group(ctx, prod, names, name, kset, emitter):
    """The emitter's neighbour group's number by its set's Cluster rule (module docstring)."""
    rule = kset["Cluster"]
    if rule == names["Cluster"]["Set"]:
        return SET_GROUP
    if rule == names["Cluster"]["Half"]:
        sets = prod["Spots"]["Sets"]
        return EM["side"](emitter["Azimuth"], sets[0]["Facing"], sets[-1]["Facing"])
    if rule == names["Cluster"]["Zone"]:
        return sector_of((emitter["Azimuth"] - ctx.yaw(0)) % FULL_TURN)
    raise ValueError("seoul_production_laserrows: %s's Cluster rule %s isn't placed here" % (name, rule))


def _numbers(compounds):
    """The new sets' first Id number and first BindingKey number: after the pylon lasers' and the ring lasers'."""
    n = LZ["NUMBERS"]
    return n["PylonId"] + LZ["PER_PYLON"] * compounds, n["RingKey"] + LZ["RING_DOWN_COUNT"]


def layout(ctx, prod):
    """The module docstring's layout."""
    kit, names = KR["rig"](), KR["names"]()
    unit = prod["Detail"]["Fixture"][UNIT]
    next_id, next_key = _numbers(SP["COMPOUND_COUNT"])
    emitters, posts, deck = [], [], {}
    for name, kset in kit["Sets"].items():
        if "Count" not in kset:
            continue
        aim = kit["Aims"][kset["Aim"]]
        if kset["On"] == names["On"]["Deck"]:
            placed, set_posts, deck[name] = _deck_ring(ctx, prod, kit, kset, unit)
        elif kset["On"] == names["On"]["Rim"]:
            placed, set_posts = _rim_ring(ctx, prod, kit, kset, aim, unit)
        else:
            raise ValueError("seoul_production_laserrows: %s mounts On %s, which isn't placed here" % (name, kset["On"]))
        for p in set_posts:
            p["Id"] = POST_ID % (len(posts) + p["Id"])
        for k, e in enumerate(placed):
            e.update(Set=name, Number=k + 1, Id=PYLON_ID % (Role.PYLON_LASER, next_id + k),
                     BindingKey=BINDING_KEY % (FAMILY["Laser"], next_key + k),
                     Cluster=EM["group_key"](name, _group(ctx, prod, names, name, kset, e)), Aim=kset["Aim"],
                     Mount=set_posts[k]["Id"])
        next_id, next_key = next_id + len(placed), next_key + len(placed)
        emitters += placed
        posts += set_posts
    return dict(Emitters=emitters, Posts=posts, Deck=deck, Rig=kit, Names=names)


def _live_sets():
    return {name for name, kset in KR["rig"]()["Sets"].items() if "Count" in kset and kset["Live"]}


def live(ctx, prod):
    """The module docstring's live."""
    sets = _live_sets()
    if len(sets) == 0:
        return dict(Posts=[], StageSets=[])
    lay = layout(ctx, prod)
    mounts = {e["Mount"] for e in lay["Emitters"] if e["Set"] in sets}
    exempt = SP["_part"]("seoul_production_rigchecks")["stage_exempt"]
    return dict(Posts=[p for p in lay["Posts"] if p["Id"] in mounts],
                StageSets=sorted(name for name in sets if exempt({"Set": name}, lay["Rig"])))


def rig_rows(ctx):
    """The module docstring's rig_rows."""
    live_sets = _live_sets()
    if len(live_sets) == 0:
        return []
    prod = dict(Spots=SP["_spots"](ctx), Monitors=SP["_monitors"](ctx), Detail=SP["_detail"](ctx))
    turn = ctx.yaw(0)  # the plan angle of archive azimuth 0
    out = []
    for e in layout(ctx, prod)["Emitters"]:
        if e["Set"] not in live_sets:
            continue
        out.append(dict(
            Id=e["Id"], SourceObjectId=NO_SOURCE, Family=FAMILY["Laser"], Group=GROUP["Ring"],
            Sector=sector_of((e["Azimuth"] - turn) % FULL_TURN), Station=NO_STATION, Pylon=NO_PYLON,
            Position=_xyz(_v(e["Position"])), Yaw=_r(_signed_yaw(e["Yaw"])), Tilt=_r(e["Tilt"]),
            Size=_xyz(FX.bar_size()), Mount=e["Mount"], Aim=e["Aim"], Fan=FX.LASER["FAN"],
            Rise=FX.LASER["RISE"], Reach=FX.LASER["MAX_REACH"], AimSpeaker=LZ["NO_SPEAKER"],
            BindingKey=e["BindingKey"], Set=e["Set"], Cluster=e["Cluster"]))
    return out
