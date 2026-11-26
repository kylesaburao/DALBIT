#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's client table (SeoulShowPlan.Production), s3's.

client(ctx, tables) -> dict: Names, Fixtures rows, Zones, HeadLimits, HeadRest, SoundPoints, Spots, ArchDomains
(the venue's runs as the Room module's architecture domains, through seoul_show_runs.client_domains: the Production
table's rows as they are, the LED strip runs, then the Stadium table's, the wall's fork and line show runs (brief 56
items 17 and 63), then the Towers table's wall line rows (the towers' base rings' lines), so SeoulRoom drives them as
it drives the rig's, after the towers' by their group) and LaserBeams
(a laser's fan of beams, seoul_production_fixtures.LASER["BEAMS"]), LaserWall {R, Z}: the first inner wall's plan
radius and top height (the concourse roof's fascia, STADIUM_PLACEHOLDER_M's washR and washZ1), the lowest a laser's beam may
aim at (LaserScan.lowest), Rings: every Rig.Rings band
{Id, Centre {x, y}, InnerR, OuterR, ZMin, ZMax}, which stop a beam where a ring isn't streamed in (BeamLimit), and Pylons:
per truss tower in ring order, its Index and each column's top as a point, the towers' lasers aim at (TowerShapes; a Fixtures
row's Pylon is its tower's Index, its Aim its class), and Anchors (brief 51 item 58, RigTypes.StadiumAnchors): the
laser shapes' world anchors by Kit.LaserRigNames.Anchor, every one the venue's Rig.Anchors lists (_anchors gives each
one's rule). A Fixtures row's Aim, Fan,
Rise, Reach and AimSpeaker are a laser's own and SP's NO_LASER on any other row, so every row has one shape but a new
laser set's row (brief 51), which adds its Set and Cluster (RigTypes.StadiumRow). Every point
and size here is an {x, y, z} dict (the manifest's PlanVec); the server-side tables keep tuples. A strip part finds its
domain and sample by its ShowDomain and ShowSample attributes, not by a Parts index: SeoulPlan is server-only and a
built part carries no row index.
head_limits() -> dict: HeadLimits alone, from Kit's head inputs, so a test compares it with the committed page's block.
Loaded by seoul_production.py (its client(ctx, tables) calls this file's), which it loads by path in turn for the
names it shares: the archive roles, the table names, the sentinels and the geometry helpers.
"""
import math
import runpy
from pathlib import Path

SP = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production.py"), run_name="notmain")
# the section's shared names
(NAMES, FAMILY, GROUP, ZONE, AVATAR_H, ARRIVAL_AZIMUTH, SECTOR_COUNT, _tables, _r, _v, _xyz, _tuple, _mean,
 _plan_azimuth) = (
    SP[k] for k in ("NAMES", "FAMILY", "GROUP", "ZONE", "AVATAR_H", "ARRIVAL_AZIMUTH", "SECTOR_COUNT", "_tables", "_r",
                    "_v", "_xyz", "_tuple", "_mean", "_plan_azimuth"))
SHOW_RUNS = SP["SHOW_RUNS"]                     # the venue's run contract (seoul_show_runs.py)

TOPOLOGY = dict(Surface="surface", Volume="volume")  # ShowNames.Topology's values used here
NO_PARENT = ""       # a zone's ParentId when it has no parent
FOCUS_AT_CENTRE = 0  # a zone's FocusHeight (studs above its Center) when its patterns aim at the centre's height
HEAD_TILT_MAX_DEG = 30  # the stadium heads tilt up to this far above level (+pi/6), past ECLIPSE's halo limit
PYLON_ZONE_SPREAD = 1   # a pylon zone's half width per stud of its heads' height: a 45 degree cone's footprint
# ECLIPSE's head limits (EclipseManifest.limits: pan +-PanHalfTurns half turns, the Rave cones' moment speeds and
# acceleration); the stadium's heads share them until its Kit.ShowVenues entry names its own. Their tilt floor is straight
# down plus Kit's HeadTiltPastDown, so a pool crossing under its head is a short tilt (brief 85 items 16, 18).
PAN_HALF_TURNS = SP["_kit_number"]("PanHalfTurns")
PAN_SPEED_DEG = SP["_kit_number"]("MomentPanSpeed")
TILT_SPEED_DEG = SP["_kit_number"]("MomentTiltSpeed")
ACCEL_DEG = SP["_kit_number"]("MomentAccel")
TILT_PAST_DOWN_DEG = SP["_kit_number"]("HeadTiltPastDown")  # the stadium heads tilt this far through straight down
FIXTURES = SP["_part"]("seoul_production_rows")["fixtures"]  # the fixture models, as seoul_production loads them
EM = SP["_part"]("seoul_production_emitters")   # the anchors' geometry
KR = SP["_part"]("seoul_production_kitrig")     # the venue's Rig and the rig's names, Kit's
RAMS = SP["_part"]("seoul_production_rams")     # the ripple's travel, Kit's (kit_travel)
GLAZING_KEY = "glazingR"                        # s2's interface: the drum glazing's outer face
NEW_ROW_KEYS = ("Set", "Cluster")               # a new laser set's row's own fields (RigTypes.StadiumRow)



def _zone_of(f):
    if f["Group"] == GROUP["Pylon"]:
        return "%s%d" % (ZONE["PylonPrefix"], f["Pylon"])
    return "%s%d" % (ZONE["SectorPrefix"], f["Sector"])


def _client_fixtures(prod):
    fc = prod["Spots"]["Floor"]["Centre"]
    counts = {}
    rows = []
    for f in prod["Fixtures"]:
        counts[f["Family"]] = counts.get(f["Family"], 0) + 1
        key = f["BindingKey"] if "BindingKey" in f else "%s%03d" % (f["Family"], counts[f["Family"]])
        rows.append(dict(Id=f["Id"], Family=f["Family"], Group=f["Group"], Sector=f["Sector"],
                         Station=f["Station"], Pylon=f["Pylon"], Position=f["Position"], Yaw=_r(f["Yaw"] % 360),
                         Tilt=f["Tilt"], Azimuth=_r(_plan_azimuth(_tuple(f["Position"]), fc)), Mount=f["Mount"],
                         BindingKey=key, Zone=_zone_of(f), Aim=f["Aim"], Fan=f["Fan"], Rise=f["Rise"],
                         Reach=f["Reach"], AimSpeaker=f["AimSpeaker"], **{k: f[k] for k in NEW_ROW_KEYS if k in f}))
    return rows


def _sector_box(floor, ctx, n):
    """Sector n's floor annulus as a plan box: its corners and every axis crossing inside its arc."""
    width = 360 / SECTOR_COUNT
    hi = ARRIVAL_AZIMUTH - width * (n - 1)
    lo = hi - width
    a0, a1 = ctx.yaw(lo), ctx.yaw(hi)
    angles = [a0, a1] + [q for q in range(-360, 720, 90) if a0 < q < a1]
    c = floor["Centre"]
    pts = [(c[0] + r * math.cos(math.radians(a)), c[1] + r * math.sin(math.radians(a)))
           for a in angles for r in (floor["InnerR"], floor["OuterR"])]
    xs, ys = zip(*pts)
    return (_r((min(xs) + max(xs)) / 2), _r((min(ys) + max(ys)) / 2), c[2]), (_r((max(xs) - min(xs)) / 2),
                                                                              _r((max(ys) - min(ys)) / 2), 0)


def _towers(ctx):
    """The Towers table (every section runs before any client()), or None while it holds nothing."""
    towers = ctx.tables.get(SHOW_RUNS["TOWERS_KEY"]) if hasattr(ctx, "tables") else None
    return towers if towers else None


def _zones(ctx, prod, rows):
    floor = prod["Spots"]["Floor"]
    c = floor["Centre"]
    out = [dict(Id=ZONE["Floor"], Topology=TOPOLOGY["Surface"], Center=_xyz(c),
                HalfExtents=_xyz((floor["OuterR"], floor["OuterR"], 0)), FocusHeight=FOCUS_AT_CENTRE,
                ParentId=NO_PARENT)]
    for n in range(1, SECTOR_COUNT + 1):
        centre, half = _sector_box(floor, ctx, n)
        out.append(dict(Id="%s%d" % (ZONE["SectorPrefix"], n), Topology=TOPOLOGY["Surface"], Center=_xyz(centre),
                        HalfExtents=_xyz(half), FocusHeight=FOCUS_AT_CENTRE, ParentId=ZONE["Floor"]))
    for comp in prod["Compounds"]:
        out.append(_pylon_zone(comp["Index"], rows, c))
    return out


def _pylon_zone(index, rows, centre):
    """Pylon n's zone: the floor in front of it (toward the stage) that its heads light, up to their height."""
    zone = "%s%d" % (ZONE["PylonPrefix"], index)
    heads = [f for f in rows if f["Zone"] == zone and f["Family"] == FAMILY["Head"]]
    hx, hy, hz = _mean([_tuple(f["Position"]) for f in heads])
    rise = hz - centre[2]
    half = rise * PYLON_ZONE_SPREAD
    d = math.hypot(hx - centre[0], hy - centre[1])
    ix, iy = (centre[0] - hx) / d, (centre[1] - hy) / d
    mid_z = centre[2] + rise / 2
    return dict(Id=zone, Topology=TOPOLOGY["Volume"], Center=_xyz(_v((hx + ix * half, hy + iy * half, mid_z))),
                HalfExtents=_xyz(_v((half, half, rise / 2))), FocusHeight=_r(centre[2] + AVATAR_H - mid_z),
                ParentId=NO_PARENT)


def _client_box(box):
    return dict(box, C=_xyz(box["C"]), S=_xyz(box["S"]))


def _client_rings(prod):
    """Rig.Rings as the bands a laser's streaming limit reads: no row here builds anything."""
    return [dict(Id=r["Id"], Centre=dict(x=r["Centre"][0], y=r["Centre"][1]), InnerR=r["InnerR"], OuterR=r["OuterR"],
                 ZMin=r["ZMin"], ZMax=r["ZMax"]) for r in prod["Rig"]["Rings"]]


def _client_pylons(prod):
    """Every truss tower as {Index, Columns}, each column's top an {x, y, z}. The list's order is the ring's, going
    counter-clockwise, and a row's place in it is its Index: TowerShapes counts round the ring by Index."""
    fc = prod["Spots"]["Floor"]["Centre"]
    ordered = sorted(prod["Compounds"], key=lambda c: c["Index"])
    azimuths = [_plan_azimuth(c["Centre"], fc) for c in ordered]
    steps = [(b - a) % 360 for a, b in zip(azimuths, azimuths[1:] + azimuths[:1])]
    if [c["Index"] for c in ordered] != list(range(1, len(ordered) + 1)) or round(sum(steps)) != 360:
        raise ValueError("seoul_production_client: the compounds' Index isn't the ring's order")
    return [dict(Index=c["Index"], Columns=[_xyz(col["B"]) for col in c["Pylon"]["Columns"]]) for c in ordered]


def _client_spots(spots):
    """Spots with every point and box as {x, y, z} dicts."""
    floor = spots["Floor"]
    return dict(
        Sets=[dict(c, Stands=[_xyz(p) for p in c["Stands"]]) for c in spots["Sets"]],
        Approach=[dict(a, Points=[_xyz(p) for p in a["Points"]]) for a in spots["Approach"]],
        Walk=dict(spots["Walk"]), Stage=dict(spots["Stage"]),
        Floor=dict(floor, Centre=_xyz(floor["Centre"]), Exclusions=[_client_box(b) for b in floor["Exclusions"]]),
        Entrances=spots["Entrances"], Exits=spots["Exits"],
        Zone=dict(Min=_xyz(spots["Zone"]["Min"]), Max=_xyz(spots["Zone"]["Max"])))


def _stands(ctx):
    """The concourse roof's band inside the bowl (seoul_production_emitters.stands), from s2's interfaces: from the
    first inner wall (washR) out to the glazing (glazingR), from the roof's top (washZ1) to the drum's top (drumTop).
    glazingR has no placeholder, so the band needs s2's table."""
    if GLAZING_KEY not in SP["_interfaces"](ctx):
        raise ValueError("seoul_production_client: s2's Stadium interfaces have no %s for the Stands band"
                         % GLAZING_KEY)
    value = SP["_stadium_value"]
    band = EM["stands"](value(ctx, "washR"), value(ctx, GLAZING_KEY), value(ctx, "washZ1"), value(ctx, "drumTop"))
    return {k: _r(v) for k, v in band.items()}


def _anchors(ctx, prod):
    """Production.Anchors, by Kit.LaserRigNames.Anchor (seoul_production_emitters' rules):
    Stage       over the floor's centre, midway from the clearance plane to the rings' lowest underside at the trough;
    FloorCentre Spots.Floor.Centre;
    Halo        the floor's rim (Floor.OuterR) about its centre, at the first inner wall's top (LaserWall.Z): where the
                floor meets the bowl's wall, the lowest a beam aims at;
    Ceiling     the clearance plane, Kit's Clearance.OverFloor over the floor;
    RingGaps    the ring rig's clear windows round Rig.Rings, cut at Rig.CrossMembers and Rig.Hangers;
    Stands      the concourse roof's band inside the bowl (_stands)."""
    rig, names = KR["rig"](), KR["names"]()["Anchor"]
    floor = prod["Spots"]["Floor"]
    c = floor["Centre"]
    rings = prod["Rig"]["Rings"]
    travel = RAMS["kit_travel"]()
    ceiling = floor["Z"] + rig["Clearance"]["OverFloor"]
    gaps = EM["ring_gaps"](rings, prod["Rig"]["CrossMembers"] + prod["Rig"]["Hangers"], travel)
    out = {
        names["Stage"]: _xyz(_v((c[0], c[1], EM["stage_z"](ceiling, rings, travel)))),
        names["FloorCentre"]: _xyz(c),
        names["Halo"]: dict(Centre=dict(x=c[0], y=c[1]), Radius=floor["OuterR"],
                            Z=_r(SP["_stadium_value"](ctx, "washZ1"))),
        names["Ceiling"]: dict(Z=_r(ceiling)),
        names["RingGaps"]: [dict(InnerR=_r(g["InnerR"]), OuterR=_r(g["OuterR"]), From=_r(g["From"]), To=_r(g["To"]),
                                 Z=dict(Built=_r(g["Z"]["Built"]), Lowest=_r(g["Z"]["Lowest"]))) for g in gaps],
        names["Stands"]: _stands(ctx),
    }
    missing = [a for a in rig["Anchors"] if a not in out]
    if len(missing) > 0:
        raise ValueError("seoul_production_client: Kit's Rig lists anchors with no rule here: %s" % ", ".join(missing))
    return out


def head_limits():
    """SeoulShowPlan.Production.HeadLimits (radians, radians a second and a second squared) from Kit's inputs: the
    pan turns PAN_HALF_TURNS half turns either way, the tilt runs from HEAD_TILT_MAX_DEG above level down through
    straight down by TILT_PAST_DOWN_DEG."""
    pan = PAN_HALF_TURNS * math.pi
    quarter = math.pi / 2
    return dict(PanMin=-pan, PanMax=pan, TiltMin=-(quarter + math.radians(TILT_PAST_DOWN_DEG)),
                TiltMax=math.radians(HEAD_TILT_MAX_DEG),
                PanVelocity=math.radians(PAN_SPEED_DEG), TiltVelocity=math.radians(TILT_SPEED_DEG),
                PanAcceleration=math.radians(ACCEL_DEG), TiltAcceleration=math.radians(ACCEL_DEG))


def client(ctx, tables):
    """SeoulShowPlan.Production. Every head's Yaw is its mount yaw in Kit.yaw's convention: mount-local -Z faces
    the stadium centre, so Yaw = Azimuth + 90 (Azimuth the plan angle about the centre, [0, 360)); its rest aim is
    HeadRest and its Tilt (-90 straight down). Ring heads' ringPhase is Azimuth / 360."""
    prod = _tables(tables)
    rows = _client_fixtures(prod)
    quarter = math.pi / 2
    return dict(
        Names=NAMES, Fixtures=rows, Zones=_zones(ctx, prod, rows),
        HeadLimits=head_limits(),
        HeadRest=dict(Pan=0, Tilt=-quarter),
        SoundPoints=[dict(p, Position=_xyz(p["Position"])) for p in prod["SoundPoints"]],
        Spots=_client_spots(prod["Spots"]),
        ArchDomains=SHOW_RUNS["client_domains"](prod, SP["_stadium"](ctx), _towers(ctx)),
        LaserBeams=FIXTURES.LASER["BEAMS"],
        LaserWall=dict(R=_r(SP["_stadium_value"](ctx, "washR")), Z=_r(SP["_stadium_value"](ctx, "washZ1"))),
        Rings=_client_rings(prod), Pylons=_client_pylons(prod), Anchors=_anchors(ctx, prod))
