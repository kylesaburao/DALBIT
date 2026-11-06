#!/usr/bin/env python3
"""Seoul 2100 (brief 46): where the stadium's 44 added lasers stand and aim, s3's. Pure Python 3 over values passed in,
in plan studs and plan degrees; seoul_production_laserrows.py turns its layouts into Fixtures rows and
seoul_production_checks.py holds the built beams to the head clearance with beam_breaches.

The rules
- A pylon's two inner columns (the two nearest the stadium's centre, in id order) each carry two lenses, at the heights
  of that pylon's own lasers, standing as those lasers stand from their column mirrored to the inward side: the same
  distance out from the column along the compound's inward axis and to the side away from the compound's axis.
- The lower lens is aimed at the wall. Its fan sits in a free sector: the bearings from the lens between every other
  pylon's landings, on the first column's side of the inward direction (counter-clockwise) or the second's (clockwise).
  A beam that ends on the drum can't clear a landing's head height, so it misses the landings by bearing.
- The upper lens is aimed at a speaker: the first column's at pylon n + SPEAKER_STEPS[0], the second's at
  n + SPEAKER_STEPS[1], each at the array module SPEAKER_RANK from that array's top, its fan the module's width as seen
  from the lens, so a sweep across the fan stays on the array.
- RING_DOWN_COUNT lasers hang on RING_DOWN_RING's band, on its outer half, aimed outward and down at the drum.
- A wall or ring beam runs on past the drum, since some pass through its openings: a wall lens's Reach is drum_reach plus
  BEHIND_DRUM, to the towers set back behind it, and a ring lens's is RING_REACH, which its tilt clips at LaserMinZ. The
  client's cast stops each at the first thing it hits.

API
    WALL_OFF, WALL_TILT, WALL_FAN, RING_TILT, RING_DOWN_RING and the constants below   the aims, named once here
    NUMBERS                                 ids' and keys' first numbers
    inner_columns(columns, centre) -> [column, column]   a pylon's Columns beams {Id, A, B, W, H}: the two inner ones
    stand_off(lens, column, yaw) -> (out, side)   a lens's distance from its column along a compound's Yaw and across it
    inner_lens(column, yaw, axis_xy, off) -> (x, y)   a lens stand_off's off from an inner column, mirrored inward
    free_sectors(blocked, limit) -> [(lo, hi)]   the gaps in 0..limit between blocked intervals [(lo, hi)]
    wall_offset(lens, inward, sign, landings, fan) -> degrees   the free sector's middle (raises ValueError if none fits)
    drum_reach(lens, yaw, fan, elevation, centre, radius) -> studs   the farthest beam's length to the radius plus
                                            DRUM_MARGIN, its height's run counted
    speaker_aim(lens, module) -> dict       {Yaw, Tilt, Fan, Reach} from a lens to a module {C, S}
    pylon_layout(index, compounds, centre, radius, own_lasers) -> four dicts {Column, Lens, Aim, Yaw, Tilt, Fan, Rise,
                                            Reach, AimSpeaker} in BindingKey order: wall first, wall second, speaker
                                            first, speaker second; own_lasers the pylon's lasers' rows {Position, Mount}
    ring_azimuths() -> [azimuth]            RING_DOWN_COUNT archive azimuths from RING_DOWN_FIRST
    landing_box(platform, clearance) -> dict   a landing {C, S, Yaw} as beam_breaches reads it, Limit its head clearance
    beam_breaches(origin, rays, landings, min_z, step) -> [(what, point)]   rays [(unit direction, length)], each sampled
                                            every step: a point under min_z, or over a landing below its Limit
    sweep_offsets(fan, step) -> [degrees]   yaw offsets across a fan every step, both edges included
Run its test from the repo root: python3 studio/context/tests/seoul_production_lasers_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_rings as rings  # noqa: E402

# The aims. b1's raycasts in TestPlace2 set the wall's and the ring's: level from the lens's height runs over the drum's
# top, so the wall's tilts a little down, and the ring's meet the drum well above the floor.
WALL_OFF = 35          # degrees: the wanted middle of a wall fan off the inward direction
WALL_TILT = -0.5       # degrees: a wall lens's tilt
WALL_FAN = 15          # degrees across a wall lens's fan
WALL_RISE = 0
WALL_MARGIN = 1        # degrees: a landing's bearings widen this much each side, and a fan's sector this much in all
WALL_SECTOR_MAX = 90   # degrees off the inward direction a wall fan's sector may reach
RING_TILT = -20        # degrees: a ring lens's tilt
RING_RISE = 0
RING_FAN = fixtures.LASER["FAN"]  # the projector's
RING_DOWN_RING = rings.NEW_RING_ID % rings.NEW_RINGS  # the outer house ring
RING_DOWN_COUNT = 12
RING_DOWN_FIRST = 273.75  # archive degrees: between the kept heads, clear of the ring's hangers
RING_DOWN_OUT = 5      # studs: a ring lens's radius past its band's mid radius, on the band's outer half
DRUM_MARGIN = 2        # studs drum_reach runs past the drum's glazing line, so a beam there ends in the wall
BEHIND_DRUM = 50       # studs a wall beam runs on past drum_reach: the towers it can meet through an opening lie within this
RING_REACH = fixtures.LASER["MAX_REACH"]  # a ring lens's reach: past its LaserMinZ clip on every bearing
SPEAKER_STEPS = (3, 5)  # the pylons a pylon's speaker lenses aim at, counted on from its own
SPEAKER_RANK = 1       # the aimed module's place from its array's top: 0 the top one
SPEAKER_RISE = 0
INNER_COLUMNS = 2
FULL_TURN = 360.0
HALF_TURN = 180.0
AIM = dict(Out="Out", Wall="Wall", Speaker="Speaker", Down="Down")  # Names.LaserAim
NO_SPEAKER = ""        # a laser's AimSpeaker when it aims at no speaker
# The added rows' numbers: each pylon's run of PER_PYLON from these, the ring's run after them.
PER_PYLON = 4
NUMBERS = dict(PylonKey=29, PylonId=17, RingKey=61, RingId=13)


def _xy(p):
    return p[0], p[1]


def _unit(deg):
    return math.cos(math.radians(deg)), math.sin(math.radians(deg))


def _bearing(a, b):
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def _signed(deg):
    """An angle in (-HALF_TURN, HALF_TURN]."""
    d = (deg + HALF_TURN) % FULL_TURN - HALF_TURN
    return HALF_TURN if d == -HALF_TURN else d


def inner_columns(columns, centre):
    """The module docstring's inner_columns."""
    near = sorted(columns, key=lambda c: math.dist(_xy(c["A"]), _xy(centre)))[:INNER_COLUMNS]
    return sorted(near, key=lambda c: c["Id"])


def stand_off(lens, column, yaw):
    """The module docstring's stand_off."""
    ux, uy = _unit(yaw)
    dx, dy = lens[0] - column[0], lens[1] - column[1]
    return dx * ux + dy * uy, abs(-dx * uy + dy * ux)


def inner_lens(column, yaw, axis_xy, off):
    """The module docstring's inner_lens: axis_xy the compound's centre, whose side the lens stands away from."""
    ux, uy = _unit(yaw)
    vx, vy = -uy, ux
    side = 1 if (column[0] - axis_xy[0]) * vx + (column[1] - axis_xy[1]) * vy > 0 else -1
    return (column[0] - off[0] * ux + side * off[1] * vx, column[1] - off[0] * uy + side * off[1] * vy)


def _corners(box):
    ux, uy = _unit(box["Yaw"])
    hx, hy = box["S"][0] / 2, box["S"][1] / 2
    return [(box["C"][0] + a * hx * ux - b * hy * uy, box["C"][1] + a * hx * uy + b * hy * ux)
            for a in (-1, 1) for b in (-1, 1)]


def free_sectors(blocked, limit):
    """The module docstring's free_sectors."""
    out, at = [], 0.0
    for lo, hi in sorted(blocked):
        if lo > at:
            out.append((at, min(lo, limit)))
        at = max(at, hi)
        if at >= limit:
            return out
    out.append((at, limit))
    return out


def wall_offset(lens, inward, sign, landings, fan):
    """The module docstring's wall_offset: sign +1 counter-clockwise of inward, -1 clockwise."""
    blocked = []
    for box in landings:
        offs = [sign * _signed(_bearing(lens, p) - inward) for p in _corners(box)]
        blocked.append((min(offs) - WALL_MARGIN, max(offs) + WALL_MARGIN))
    fits = [s for s in free_sectors(blocked, WALL_SECTOR_MAX) if s[1] - s[0] >= fan + WALL_MARGIN]
    if len(fits) == 0:
        raise ValueError("seoul_production_lasers: no free sector %g degrees wide from lens %r toward %g, sign %d"
                         % (fan + WALL_MARGIN, lens, inward, sign))
    best = min(fits, key=lambda s: abs((s[0] + s[1]) / 2 - WALL_OFF))
    return (best[0] + best[1]) / 2


def _far_run(lens, yaw, centre, radius):
    """How far from lens along plan yaw the circle of radius about centre lies, in plan."""
    ux, uy = _unit(yaw)
    dx, dy = lens[0] - centre[0], lens[1] - centre[1]
    along = dx * ux + dy * uy
    return -along + math.sqrt(along * along - (dx * dx + dy * dy - radius * radius))


def drum_reach(lens, yaw, fan, elevation, centre, radius):
    """The module docstring's drum_reach: the fan's middle and edges, the farthest of them."""
    run = max(_far_run(lens, yaw + k * fan / 2, centre, radius) for k in (-1, 0, 1))
    return run / math.cos(math.radians(elevation)) + DRUM_MARGIN


def speaker_aim(lens, module):
    """The module docstring's speaker_aim."""
    c = module["C"]
    run = math.dist(_xy(lens), _xy(c))
    reach = math.dist(lens, c)
    return dict(Yaw=_bearing(lens, c), Tilt=math.degrees(math.atan2(c[2] - lens[2], run)),
                Fan=2 * math.degrees(math.atan(module["S"][0] / 2 / reach)), Reach=reach)


def _aimed_module(compound):
    mods = sorted(compound["Pylon"]["Array"]["Modules"], key=lambda m: -m["C"][2])
    return mods[SPEAKER_RANK]


def pylon_layout(index, compounds, centre, radius, own_lasers):
    """The module docstring's pylon_layout."""
    by_index = {c["Index"]: c for c in compounds}
    me = by_index[index]
    pylon, yaw = me["Pylon"], me["Yaw"]
    columns = {c["Id"]: c for c in pylon["Columns"]}
    sample = own_lasers[0]
    p = sample["Position"]
    off = stand_off((p["x"], p["y"]), columns[sample["Mount"]]["A"], yaw)
    low, high = sorted(r["Position"]["z"] for r in own_lasers)
    landings = [b for c in compounds if c["Index"] != index for b in c["Pylon"]["Platforms"]]
    walls, speakers = [], []
    for k, column in enumerate(inner_columns(pylon["Columns"], centre)):
        xy = inner_lens(column["A"], yaw, me["Centre"], off)
        inward = _bearing(xy, centre)
        sign = 1 if k == 0 else -1
        at = inward + sign * wall_offset(xy, inward, sign, landings, WALL_FAN)
        walls.append(dict(Column=column["Id"], Lens=(xy[0], xy[1], low), Aim=AIM["Wall"], Yaw=at, Tilt=WALL_TILT,
                          Fan=WALL_FAN, Rise=WALL_RISE, AimSpeaker=NO_SPEAKER,
                          Reach=drum_reach(xy, at, WALL_FAN, WALL_TILT, centre, radius) + BEHIND_DRUM))
        lens = (xy[0], xy[1], high)
        target = by_index[(index - 1 + SPEAKER_STEPS[k]) % len(compounds) + 1]
        module = _aimed_module(target)
        speakers.append(dict(speaker_aim(lens, module), Column=column["Id"], Lens=lens, Aim=AIM["Speaker"],
                             Rise=SPEAKER_RISE, AimSpeaker=module["Id"]))
    return walls + speakers


def ring_azimuths():
    """The module docstring's ring_azimuths."""
    return [(RING_DOWN_FIRST + k * FULL_TURN / RING_DOWN_COUNT) % FULL_TURN for k in range(RING_DOWN_COUNT)]


def landing_box(platform, clearance):
    """The module docstring's landing_box: clearance the height a head needs above the landing's top."""
    return dict(C=platform["C"], S=platform["S"], Yaw=platform["Yaw"],
                Limit=platform["C"][2] + platform["S"][2] / 2 + clearance)


def _over(p, box):
    ux, uy = _unit(box["Yaw"])
    dx, dy = p[0] - box["C"][0], p[1] - box["C"][1]
    return abs(dx * ux + dy * uy) <= box["S"][0] / 2 and abs(-dx * uy + dy * ux) <= box["S"][1] / 2


def beam_breaches(origin, rays, landings, min_z, step):
    """The module docstring's beam_breaches."""
    out = []
    for d, length in rays:
        for n in range(int(length / step) + 2):
            t = min(n * step, length)
            p = (origin[0] + t * d[0], origin[1] + t * d[1], origin[2] + t * d[2])
            if p[2] < min_z:
                out.append(("under LaserMinZ", p))
            for box in landings:
                if p[2] <= box["Limit"] and _over(p, box):
                    out.append(("over a landing", p))
    return out


def sweep_offsets(fan, step):
    """The module docstring's sweep_offsets."""
    n = int(fan / step)
    return [-fan / 2 + k * step for k in range(n + 1)] + [fan / 2]
