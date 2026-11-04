#!/usr/bin/env python3
"""SKY GATE's aperture frame (brief 42, s4; answer 53), on a built Frame (seoul_towers_frame_writer), as
seoul_towers_frame.py's header describes.

    aperture_boxes(ctx) -> [(id, role, centre, size, yaw)]: the archive's aperture posts and lintel
    pod_frame(ctx) -> (centre, u, v, (u0, u1)): the lintel's frame and the slot between the posts
    sky_pod(ctx, key): the sky module's pod box at its floor's level, or None without the module
    aperture(frame): the posts and lintel, their lit edge runs, panel joints and node plates
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_frame_values import (  # noqa: E402
    C_APERTURE_DETAIL, EDGE, FACE_OUT, FACE_SLOT, JOINT_FINISH, JOINT_H, JOINT_PROUD, LINTEL_BOTTOM, LINTEL_LABEL,
    LINTEL_TOP, PLATE_DROP, PLATE_INSET, PLATE_T, POD_MARGIN, POST_LABEL, POST_PANELS, RUN_ID, SET, SIDE, SKY_STEM,
    STEEL, STRUCT, TOPOLOGY_PATH, UP)


# -------------------------------------------------------------------------------------------- SKY GATE's aperture
def aperture_boxes(ctx):
    """[(id, role, centre, size, yaw)] of the archive's aperture posts and lintel (seoul_towers.FRAME_IDS)."""
    out = []
    for oid in ST.FRAME_IDS:
        obj = ctx.objects[oid]
        c, s, yaw = ST.box_parts(ctx, obj)
        out.append((oid, obj["role"], c, s, yaw))
    return out


def pod_frame(ctx):
    """The lintel's frame and the slot: (centre, u along the lintel, v across it, (u0, u1) between the posts' inner
    faces)."""
    boxes = aperture_boxes(ctx)
    lintel = next(b for b in boxes if b[1] == ST.ROLE_LINTEL)
    u, _, v = TR.axes(lintel[4], 0, 0)   # local X along the lintel; local Z across it (local Y is up)
    c = lintel[2]
    faces = []
    for _, role, pc, ps, _ in boxes:
        if role == ST.ROLE_POST:
            pu = TR.dot(TR.sub(pc, c), u)
            faces.append(pu - ps[0] / 2 if pu > 0 else pu + ps[0] / 2)
    return c, u, v, (min(faces), max(faces))


def aperture(frame):
    ctx, rows, t = frame.ctx, frame.rows, frame.tower
    boxes = aperture_boxes(ctx)
    lintel = next(b for b in boxes if b[1] == ST.ROLE_LINTEL)
    lc, ls = lintel[2], lintel[3]
    l_bottom, l_top = lc[2] - ls[2] / 2, lc[2] + ls[2] / 2
    c, u, v, slot = pod_frame(ctx)
    pod = sky_pod(ctx, t["key"])
    if pod is None:
        print("NOTE seoul_towers_frame: %s.py not yet written; the aperture's slot detail runs through the pod's "
              "height" % SKY_STEM)
        band = None
    else:
        band = (pod["z0"], pod["z1"])
    posts = 0
    for oid, role, pc, ps, yaw in boxes:
        meta = rows.meta(oid, ST.GROUP, role, t["key"])
        detail = rows.meta(oid, ST.GROUP, C_APERTURE_DETAIL, t["key"])
        if role == ST.ROLE_LINTEL:
            model = frame.chunks.take(1)
            rows.box(*pc, *ps, yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
            frame.parts += 1
            lintel_strips(frame, pc, ps, u, v, slot, detail)
            continue
        model = frame.chunks.take(1)
        rows.box(*pc, ps[0], ps[1] - 2 * SET, ps[2], yaw, finish=STEEL, meta=meta, flags=STRUCT, model=model)
        frame.parts += 1
        posts += 1
        post_detail(frame, (pc, ps, yaw, posts), u, v, (t["top"], l_bottom, l_top, band), lc, detail)


def _run(frame, a, b, up, detail, label):
    """A Tower white edge run a to b of the aperture frame (depth along up): a domain of one sample."""
    rid = RUN_ID % (frame.tower["key"], label)
    frame.runs[rid] = [TOPOLOGY_PATH, 1]
    frame.strip(a, b, up, frame.chunks.take(1), detail, (rid, 1), label)


def lintel_strips(frame, c, s, u, v, slot, detail):
    """Tower white along the lintel's top long edges and, across the slot only, its bottom ones."""
    for side in SIDE:
        e = TR.scale(v, side * s[1] / 2)
        top = TR.add(TR.add(c, e), (0.0, 0.0, s[2] / 2))
        _run(frame, TR.add(top, TR.scale(u, -s[0] / 2)), TR.add(top, TR.scale(u, s[0] / 2)), UP, detail,
             LINTEL_LABEL % (LINTEL_TOP, EDGE[side]))
        bottom = TR.add(TR.add(c, e), (0.0, 0.0, -s[2] / 2))
        _run(frame, TR.add(bottom, TR.scale(u, slot[0])), TR.add(bottom, TR.scale(u, slot[1])), UP, detail,
             LINTEL_LABEL % (LINTEL_BOTTOM, EDGE[side]))


def sky_pod(ctx, key):
    """The sky module's pod box at its floor's level ({x0, y0, x1, y1, z0, z1, slot}), or None without the module."""
    path = HERE / (SKY_STEM + ".py")
    if not path.exists():
        return None
    sky = runpy.run_path(str(path), run_name="notmain")
    return sky["pod_box"](ctx, sky["level"](ctx, key)[0])


def _pod_clear_runs(z0, z1, band):
    """The parts of z0..z1 clear of the pod's height band (z0, z1) by POD_MARGIN (all of it without a band)."""
    if band is None:
        return [(z0, z1)]
    lo, hi = band[0] - POD_MARGIN, band[1] + POD_MARGIN
    return [(a, b) for a, b in ((z0, min(z1, lo)), (max(z0, hi), z1)) if b > a]


def post_detail(frame, post, u, v, heights, lc, detail):
    """A post's lit edges, panel joints and node plates. post: (centre, size, yaw, its number from 1); heights:
    (shaft top, lintel bottom, lintel top, the pod's height band or None)."""
    rows = frame.rows
    pc, ps, yaw, number = post
    shaft, l_bottom, l_top, band = heights
    sy = ps[1] - 2 * SET
    inward = 1 if TR.dot(TR.sub(lc, pc), u) > 0 else -1
    for face, label, runs in ((-inward, FACE_OUT, [(shaft, l_bottom)]),
                              (inward, FACE_SLOT, _pod_clear_runs(shaft, l_bottom, band))):
        for side in SIDE:
            edge = TR.add(TR.add(pc, TR.scale(u, face * ps[0] / 2)), TR.scale(v, side * sy / 2))
            for n, (z0, z1) in enumerate(runs, start=1):
                _run(frame, (edge[0], edge[1], z0), (edge[0], edge[1], z1), TR.scale(u, face), detail,
                     POST_LABEL % (number, label, EDGE[side], n))
    step = (l_bottom - shaft) / POST_PANELS
    for i in range(1, POST_PANELS):
        z = shaft + i * step
        if _pod_clear_runs(z - JOINT_H / 2, z + JOINT_H / 2, band) != [(z - JOINT_H / 2, z + JOINT_H / 2)]:
            continue
        model = frame.chunks.take(1)
        rows.box(pc[0], pc[1], z, ps[0] + 2 * JOINT_PROUD, sy + 2 * JOINT_PROUD, JOINT_H, yaw, finish=JOINT_FINISH,
                 meta=detail, flags=STRUCT, model=model)
        frame.parts += 1
    l_half = ps[1] / 2
    for z0, z1 in ((l_bottom - PLATE_DROP, l_top - PLATE_INSET), (shaft, shaft + PLATE_DROP)):
        for side in SIDE:
            p = TR.add(pc, TR.scale(v, side * (l_half + PLATE_T / 2)))
            model = frame.chunks.take(1)
            rows.box(p[0], p[1], (z0 + z1) / 2, ps[0] - 2 * PLATE_INSET, PLATE_T, z1 - z0, yaw, finish=STEEL,
                     meta=detail, flags=STRUCT, model=model)
            frame.parts += 1
