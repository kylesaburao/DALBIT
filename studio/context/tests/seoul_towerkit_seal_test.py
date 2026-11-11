#!/usr/bin/env python3
"""The shared tower kit's seal (studio/context/seoul_towerkit_seal.py): the block, its frame and its strokes, read back
through the writer's own transform (seoul_rows.corners), on faces turned every way. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_seal_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_glyphs as G  # noqa: E402
import seoul_towerkit_seal as S  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-6                    # studs: float agreement with the writer's transform
PREFIX = "Test"
CENTRE = (120.0, -340.0, 2850.0)   # a stone face point at a seal's height
TURNS = (0.0, 30.0, 135.0, 270.0)  # degrees of the face's outward normal: square, GUST's turn, a chamfer, west
FRAME_PARTS = 4
BLOCK, FIRST_STROKE = 0, 1 + FRAME_PARTS   # seal()'s return order
ATTRS = SR.KEY_PART_ATTRS


def names():
    return (G.NAME_GUST, G.NAME_NEEDLE, G.NAME_SKYGATE)


def normal_at(deg, length=1.0):
    return (length * math.cos(math.radians(deg)), length * math.sin(math.radians(deg)))


def build(key, deg, length=1.0):
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    parts = S.seal(sink, CENTRE, normal_at(deg, length), key)
    return rows, sink, parts


def face_coords(rows, part, deg):
    """A part's corners as (u along the tangent, w out along the normal, z), relative to CENTRE."""
    n = normal_at(deg)
    t = (-n[1], n[0])
    out = []
    for p in rows.corners(part):
        dx, dy = p[0] - CENTRE[0], p[1] - CENTRE[1]
        out.append((dx * t[0] + dy * t[1], dx * n[0] + dy * n[1], p[2] - CENTRE[2]))
    return out


def extent(rows, part, deg):
    """((u0, u1), (w0, w1), (z0, z1)) of a part in face coordinates."""
    pts = face_coords(rows, part, deg)
    return tuple((min(p[i] for p in pts), max(p[i] for p in pts)) for i in range(3))


def every_case():
    for key in names():
        for deg in TURNS:
            yield key, deg, build(key, deg)


def check_block():
    """Catches a block that isn't SEAL_SIZE square, isn't centred on the face point, or isn't SEAL_DEPTH proud with its
    back on the stone face (floating off it or sunk into it)."""
    half = V.SEAL_SIZE / 2
    want = ((-half, half), (0.0, V.SEAL_DEPTH), (-half, half))
    bad = []
    for key, deg, (rows, _, parts) in every_case():
        got = extent(rows, parts[BLOCK], deg)
        if any(abs(g[0] - w[0]) > TOL or abs(g[1] - w[1]) > TOL for g, w in zip(got, want)):
            bad.append((G.HANGUL[key], deg, got))
    return len(bad) == 0, "the block is SEAL_SIZE square, SEAL_DEPTH proud of the stone, centred (off: %s)" % (bad[:2],)


def check_strokes_in_margin():
    """Catches a stroke in the margin or past the frame's inside (the house's margin inside a frame)."""
    bad = []
    for key, deg, (rows, _, parts) in every_case():
        limit = V.SEAL_SIZE / 2 - S.MARGIN_MODULES * S.module(key)
        for p in parts[FIRST_STROKE:]:
            (u0, u1), _, (z0, z1) = extent(rows, p, deg)
            if min(u0, z0) < -limit - TOL or max(u1, z1) > limit + TOL:
                bad.append((G.HANGUL[key], deg, p))
    return len(bad) == 0, "every stroke lies inside the margin (off: %s)" % (bad[:2],)


def check_strokes_apart():
    """Catches two strokes overlapping on the face (z-fighting white faces)."""
    bad = []
    for key, deg, (rows, _, parts) in every_case():
        ext = [extent(rows, p, deg) for p in parts[FIRST_STROKE:]]
        for i in range(len(ext)):
            for j in range(i + 1, len(ext)):
                ou = min(ext[i][0][1], ext[j][0][1]) - max(ext[i][0][0], ext[j][0][0])
                oz = min(ext[i][2][1], ext[j][2][1]) - max(ext[i][2][0], ext[j][2][0])
                if min(ou, oz) > TOL:
                    bad.append((G.HANGUL[key], deg, i, j))
    return len(bad) == 0, "no stroke overlaps another (off: %s)" % (bad[:2],)


def check_no_shared_plane():
    """Catches a stroke or frame face in the block's face plane, or any two seal parts' faces facing the same way in
    one plane over an area (the house's coplanar check), with the stone face behind the seal included."""
    bad = []
    for key, deg, (rows, sink, parts) in every_case():
        n = normal_at(deg)
        stone = sink.box(V.PIECE_SEAL, CENTRE[0] - n[0] * V.SEAL_DEPTH / 2, CENTRE[1] - n[1] * V.SEAL_DEPTH / 2,
                         CENTRE[2], 2 * V.SEAL_SIZE, V.SEAL_DEPTH, 2 * V.SEAL_SIZE,
                         math.degrees(math.atan2(n[0], -n[1])), finish=V.STONE, meta=0)
        decoded = rows.decoded()[SR.KEY_PARTS]
        found = SC.coplanar(decoded, SR.corners)["offenders"]
        if len(found) > 0:
            bad.append((G.HANGUL[key], deg, found[:3], stone))
    return len(bad) == 0, "no two parts share a face plane, the stone face included (off: %s)" % (bad[:2],)


def check_relief():
    """Catches strokes or frame flush with the red face, or a stroke not set into the block (a gap behind it)."""
    bad = []
    front = V.SEAL_DEPTH + V.SEAL_RELIEF
    for key, deg, (rows, _, parts) in every_case():
        for p in parts[BLOCK + 1:]:
            (_, (w0, w1), _) = extent(rows, p, deg)
            stroke = p in parts[FIRST_STROKE:]
            back = V.SEAL_DEPTH - V.SEAL_RELIEF if stroke else 0.0
            if abs(w1 - front) > TOL or abs(w0 - back) > TOL:
                bad.append((G.HANGUL[key], deg, p, w0, w1))
    return len(bad) == 0, "strokes and frame stand SEAL_RELIEF proud; strokes set into the block (off: %s)" % (
        bad[:2],)


def check_reads_from_front():
    """Catches a mirrored or upside-down face: each stroke's glyph x runs to the right of a viewer facing the seal and
    its y up, on every turn of the face (so 바 sits on the viewer's right)."""
    bad = []
    for key, deg, (rows, _, parts) in every_case():
        span = G.modules(key) * S.module(key)
        for (x0, y0, x1, y1), p in zip(G.strokes(key), parts[FIRST_STROKE:]):
            (u0, u1), _, (z0, z1) = extent(rows, p, deg)
            want = (-span / 2 + x0 * span, -span / 2 + x1 * span, -span / 2 + y0 * span, -span / 2 + y1 * span)
            if any(abs(a - b) > TOL for a, b in zip((u0, u1, z0, z1), want)):
                bad.append((G.HANGUL[key], deg, p))
    return len(bad) == 0, "every stroke sits where its glyph puts it, read from in front (off: %s)" % (bad[:2],)


def check_frame():
    """Catches a frame that doesn't close round the block's edge, laps onto the red face, or leaves a gap."""
    half, w = V.SEAL_SIZE / 2, V.SEAL_FRAME_W
    bad = []
    for key, deg, (rows, _, parts) in every_case():
        ext = sorted(tuple(tuple(round(v, 6) for v in pair) for pair in (e[0], e[2]))
                     for e in (extent(rows, p, deg) for p in parts[BLOCK + 1:FIRST_STROKE]))
        want = sorted((((-half - w, half + w), (half, half + w)), ((-half - w, half + w), (-half - w, -half)),
                       ((-half - w, -half), (-half, half)), ((half, half + w), (-half, half))))
        if any(abs(a - b) > TOL for e, f in zip(ext, want) for ea, fa in zip(e, f) for a, b in zip(ea, fa)):
            bad.append((G.HANGUL[key], deg))
    return len(bad) == 0, "four bronze bars close round the block's edge (off: %s)" % (bad[:2],)


def check_finishes_and_counts():
    """Catches a wrong finish, a part counted under another piece, or a show attribute (the seal is steady)."""
    bad = []
    for key, deg, (rows, sink, parts) in every_case():
        decoded = rows.decoded()
        fin = [decoded[SR.KEY_PARTS][p - 1][SR.FIELDS[SR.KEY_PARTS].index("finish")] for p in parts]
        want = [V.SEAL] + [V.BRONZE] * FRAME_PARTS + [V.WHITE] * len(G.strokes(key))
        if fin != want or sink.counts() != {V.PIECE_SEAL: len(parts)} or len(decoded.get(ATTRS, [])) > 0:
            bad.append((G.HANGUL[key], deg))
    return len(bad) == 0, "block SEAL, frame BRONZE, strokes WHITE, all counted as seal, no attributes (off: %s)" % (
        bad[:2],)


def check_normal():
    """Catches a normal's length changing the seal, or a zero normal building something."""
    same = all(build(k, d, 7.5)[0].decoded()[SR.KEY_PARTS] == build(k, d)[0].decoded()[SR.KEY_PARTS]
               for k in names() for d in TURNS)
    try:
        build(G.NAME_GUST, 0.0, 0.0)
        zero = False
    except ValueError:
        zero = True
    return same and zero, "a normal of any length builds the same seal; a zero normal raises ValueError"


def report_counts():
    """The parts per seal, for the estimates (always passes)."""
    counts = ["%s %d" % (G.HANGUL[k], len(build(k, 0.0)[2])) for k in names()]
    widths = ["%s %.2f" % (G.HANGUL[k], S.module(k)) for k in names()]
    return True, "parts per seal: %s; stroke width (studs): %s" % (", ".join(counts), ", ".join(widths))


def main():
    results = [check_block(), check_strokes_in_margin(), check_strokes_apart(), check_no_shared_plane(),
               check_relief(), check_reads_from_front(), check_frame(), check_finishes_and_counts(), check_normal(),
               report_counts()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
