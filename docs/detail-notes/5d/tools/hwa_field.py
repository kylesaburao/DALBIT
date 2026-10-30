#!/usr/bin/env python3
"""HWA's music field, modelled offline (phase 5d, DECISIONS 5d-34; b3's subagent, 2026-10-30).

What it does, from the repo root:
    python3 docs/detail-notes/5d/tools/hwa_field.py
1. Fits the level model to Play-test 3's measured grids (docs/detail-notes/5d/playtest-3.md): a listener's level is
   A + 20 log10(volume / 0.3) + 20 log10(sum of the emitters' gains), the gains summed as amplitudes (the zone's
   emitters play one player in step), each emitter's gain by its roll-off (InverseTapered taken as
   min(near / d, (far - d) / (far - near)), Linear as (far - d) / (far - near), 1 within near). It prints the fitted A
   for Dining and for HWA's lounge points as built before 5d-34.
2. Builds HWA's points as Build.luau's hwaPoints does (the same cells, holes, cover and stud sampling) plus the
   private rooms' tables, and prints them.
3. Models the field over HWA with Kit.Sound.Zones.Hwa's roll-off, every private room heard only from its own tables
   and the open floor only from its own points (the walls between them taken as closed, the rooms' openings ignored),
   and prints the spread and the expected level at Kit's HWA_MUSIC.
The plan and Kit values below are copied from Plan.luau and Kit.luau for this model; Build reads the real ones.
"""
import math
import statistics as st

# Plan (studio/build/Plan.luau)
PLATE, INT_X, WALL_IN, NORTH_ROOM_Y, WEST_ROOM_X = 240, 144, 5, 204, 36
WEST_ROOMS = [(40, 72), (72, 104), (136, 166), (166, 196)]
WEST_RESTROOM_ROOM = 0
CORE, VOID = (44, 116, 92, 164), (48, 52, 88, 92)
CROSS, CROSS_ARM, CROSS_SPAN = (120, 120), 16, 32
COLS, COL_R = [(20, 20), (120, 20), (220, 20), (20, 120), (220, 120), (20, 220), (120, 220), (220, 220)], 8
NORTH_ROOMS = [(5, 50, 39), (50, 72, 61), (72, 94, 83), (94, 144, 102)]
NORTH_ROOM_EXTRA_TABLES, NORTH_ROOM_TABLE_Y = [(3, 138)], 220
WEST_ROOM_TABLES, WEST_ROOM_TABLE_X = [[], [80.0], [143.0, 159.0], [173.0, 189.0]], 20
LOUNGE_GROUPS = [(106, 48), (124, 48), (106, 66), (124, 66), (106, 84), (124, 84), (118, 156)]
DINING = [(44, 204), (114.5, 204), (125.5, 64), (220, 120)]   # the Dining zone's points (raft centres)
# Kit (studio/build/Kit.luau)
HWA = {"mode": "lin", "near": 16, "far": 40, "pitch": 32}
HWA_MUSIC = 0.08
HWA_COVER = 0.15
TARGET = -30   # dB: about the main floor's dining level (Play-test 3: -26 to -35 in the dining rooms)

XS = [6, 30, 54, 78, 102, 126, 150, 174, 198, 222]
MEASURED = {   # Play-test 3, x by row, "." silent; before 5d-34
    "Dining": {222: "-49 -33 -33 -38 -33 -38 -43 . . .", 198: "-40 -30 -28 -35 -29 -29 -40 . . .",
               174: "-51 -37 -36 -44 -37 -37 -53 . -95 -74", 102: ". -59 -76 -69 -46 -40 -48 -97 -47 -39",
               78: ". -70 -76 -53 -35 -29 -36 -84 . -53", 54: "-61 -50 -48 -49 -34 -26 -35 -57 . .",
               30: "-61 -49 -46 -46 -42 -38 -49 . . ."},
    "Hwa": {198: ". . . -79 -42 -40 -71 . . .", 174: ". . . -43 -29 -27 -38 . . .",
            150: ". . . -42 -26 -21 -35 -72 . .", 126: ". . . . -30 -36 -47 . . .",
            102: ". . -64 -31 -19 -20 -32 -76 . .", 78: ". . . -26 -11 -11 -24 -50 . .",
            54: ". . -51 -24 -11 -11 -23 -51 . .", 30: ". . . -39 -21 -21 -31 -76 . .",
            6: ". . . -72 -38 -42 -55 . . ."},
}


def gain(d, mode, near, far):
    if d <= near:
        return 1.0
    if d >= far:
        return 0.0
    lin = (far - d) / (far - near)
    return lin if mode == "lin" else min(near / d, lin)


def db(x):
    return 20 * math.log10(x) if x > 0 else -math.inf


def fit():
    """A per zone, from its measured points within 20 studs of an emitter (the far ones fall behind walls)."""
    out = {}
    for zone, points, volume, interior in (("Dining", DINING, 0.3, lambda p: p[0] < INT_X or p[0] > 200),
                                           ("Hwa", LOUNGE_GROUPS, 0.35, lambda p: p[0] < INT_X)):
        offsets = []
        for y, row in MEASURED[zone].items():
            for x, v in zip(XS, row.split()):
                p = (x, y)
                if v == "." or not interior(p) or min(math.dist(p, e) for e in points) > 20:
                    continue
                s = sum(gain(math.dist(p, e), "tap", 10, 60) for e in points)
                offsets.append(float(v) - db(s) - db(volume / 0.3))
        out[zone] = st.median(offsets)
        print("%s: A = %.1f dB (median of %d points near an emitter, spread %.1f to %.1f)" % (
            zone, out[zone], len(offsets), min(offsets), max(offsets)))
    return out


HOLES = [CORE, VOID, (CROSS[0] - CROSS_SPAN / 2, CROSS[1] - CROSS_ARM / 2, CROSS[0] + CROSS_SPAN / 2,
                      CROSS[1] + CROSS_ARM / 2),
         (CROSS[0] - CROSS_ARM / 2, CROSS[1] - CROSS_SPAN / 2, CROSS[0] + CROSS_ARM / 2, CROSS[1] + CROSS_SPAN / 2)]
HOLES += [(0, a, WEST_ROOM_X, b) for a, b in WEST_ROOMS]
HOLES += [(c[0] - COL_R, c[1] - COL_R, c[0] + COL_R, c[1] + COL_R) for c in COLS]
BOX = (WALL_IN, WALL_IN, INT_X, NORTH_ROOM_Y)


def is_open(x, y):
    return not any(h[0] < x < h[2] and h[1] < y < h[3] for h in HOLES)


def hwa_points(pitch):
    """Build.luau hwaPoints."""
    nx = max(1, round((BOX[2] - BOX[0]) / pitch))
    ny = max(1, round((BOX[3] - BOX[1]) / pitch))
    cw, ch = (BOX[2] - BOX[0]) / nx, (BOX[3] - BOX[1]) / ny
    out = []
    for i in range(nx):
        for j in range(ny):
            x0, y0 = BOX[0] + i * cw, BOX[1] + j * ch
            us = [0.5 + k for k in range(int(cw + 0.5)) if 0.5 + k <= cw]
            vs = [0.5 + k for k in range(int(ch + 0.5)) if 0.5 + k <= ch]
            spots = [(x0 + u, y0 + v) for u in us for v in vs if is_open(x0 + u, y0 + v)]
            if len(spots) < HWA_COVER * len(us) * len(vs):
                continue
            p = (sum(s[0] for s in spots) / len(spots), sum(s[1] for s in spots) / len(spots))
            if not is_open(*p):
                p = min(spots, key=lambda s: math.dist(s, p))
            out.append(p)
    return out


def tables():
    out = [(t, NORTH_ROOM_TABLE_Y) for _, _, t in NORTH_ROOMS]
    out += [(x, NORTH_ROOM_TABLE_Y) for _, x in NORTH_ROOM_EXTRA_TABLES]
    out += [(WEST_ROOM_TABLE_X, y) for ys in WEST_ROOM_TABLES for y in ys]
    return out


ROOMS = [(a, NORTH_ROOM_Y, b, PLATE - WALL_IN) for a, b, _ in NORTH_ROOMS]
ROOMS += [(WALL_IN, a, WEST_ROOM_X, b) for k, (a, b) in enumerate(WEST_ROOMS) if k != WEST_RESTROOM_ROOM]


def space(p):
    """The private room index holding p, -1 on the open floor, None in a hole or the restroom room."""
    for i, r in enumerate(ROOMS):
        if r[0] <= p[0] <= r[2] and r[1] <= p[1] <= r[3]:
            return i
    inside = BOX[0] <= p[0] <= BOX[2] and BOX[1] <= p[1] <= BOX[3]
    return -1 if inside and is_open(*p) else None


def field():
    grid = hwa_points(HWA["pitch"])
    emitters = [(p, space(p)) for p in grid + tables()]
    print("HWA points: %d on the open floor, %d at the private rooms' tables" % (len(grid), len(tables())))
    print("  open floor:", ", ".join("(%.1f, %.1f)" % p for p in grid))
    listeners = [(x, y) for x in range(6, INT_X, 2) for y in range(6, PLATE - WALL_IN, 2)
                 if space((x, y)) is not None and all(math.dist((x, y), c) > COL_R for c in COLS)]
    levels = {}
    for p in listeners:
        s = space(p)
        levels[p] = db(sum(gain(math.dist(p, e), HWA["mode"], HWA["near"], HWA["far"]) for e, es in emitters
                           if es == s))
    heard = sorted(v for v in levels.values() if v > -math.inf)
    q = lambda a: heard[int(len(heard) * a)]
    print("  sum of gains over HWA (dB): 5th %.1f, median %.1f, 95th %.1f; %d of %d spots silent" % (
        q(0.05), q(0.5), q(0.95), len(levels) - len(heard), len(levels)))
    for i, r in enumerate(ROOMS):
        v = sorted(l for p, l in levels.items() if space(p) == i)
        print("  room %s: min %.1f, median %.1f, max %.1f" % (r, v[0], st.median(v), v[-1]))
    return q(0.5)


if __name__ == "__main__":
    anchors = fit()
    med = field()
    for name, a in anchors.items():
        print("expected median at HWA_MUSIC %.2f, anchored on %s (A %.1f): %.1f dB (target about %d)" % (
            HWA_MUSIC, name, a, a + db(HWA_MUSIC / 0.3) + med, TARGET))
