#!/usr/bin/env python3
"""Seoul 2100 (brief 46): the 44 added lasers' Fixtures rows, s3's, over seoul_production_lasers' layouts.

rows(ctx, rig, compounds, rows) -> list: each pylon's four rows on its inner columns, then the ring's, on their archive
family's sizes, each with its id (continuing that family's own numbering) and its BindingKey. rows is the fixture rows
so far, for each pylon's own lasers.
Loaded by seoul_production.py (its _fixtures calls this file's), which it loads by path in turn for the names it shares.
"""
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
# the section's shared names
(Role, FAMILY, GROUP, NO_SOURCE, NO_STATION, BINDING_KEY, sector_of, _fixture, _hang, _size, _metres, _r, _v, _xyz,
 _tuple, _unit, _centre_xy, _one, _plan_azimuth) = (
    SP[k] for k in ("Role", "FAMILY", "GROUP", "NO_SOURCE", "NO_STATION", "BINDING_KEY", "sector_of", "_fixture",
                    "_hang", "_size", "_metres", "_r", "_v", "_xyz", "_tuple", "_unit", "_centre_xy", "_one",
                    "_plan_azimuth"))
RW = SP["_part"]("seoul_production_rows")
LZ = SP["_part"]("seoul_production_lasers")
GLAZING_R = SP["_part"]("seoul_stadium_dims")["GLAZING_R"]  # metres: the drum's glazing line
PYLON_ID = "production.%s.%03d"  # a pylon laser's id: the archive's group, its role, its number
RING_ID = "rigging.%s.%03d"      # a ring laser's id, likewise
FULL_TURN = 360
HALF_TURN = 180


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


def _ring_rows(ctx, rig, centre, radius):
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
                   Rise=LZ["RING_RISE"],
                   Reach=_r(LZ["drum_reach"](_tuple(row["Position"]), row["Yaw"], fan, tilt, centre, radius)))
        out.append(row)
    return out


def rows(ctx, rig, compounds, rows_so_far):
    """The module docstring's rows."""
    centre = ctx.xy(*_one(ctx, Role.STAGE)["geometry"]["center_xy"])
    radius = ctx.studs(GLAZING_R)
    out = []
    for c in compounds:
        out += _pylon_rows(ctx, c, compounds, centre, radius, rows_so_far)
    return out + _ring_rows(ctx, rig, centre, radius)
