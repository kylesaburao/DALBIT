"""Shared helpers for the CUP slot items (batch 4): a profile revolver that handles faceted (n-sided) walls, per-ring
material and displacement, and the drink shaped to a bowl's inner wall.

A profile point is P(r, h, w, d, s), item units: r the radius (the apothem where w is 1), h the height, w how far the
point is faceted (0 round, 1 a full n-gon wall), d how much the item's displacement function moves it, s 1 on the
outer surface. Everything is modelled in item units and scaled to studs by `scale` in revolve()."""
import math

import bmesh
import bpy

from lib import geometry, materials

FILL_GAP = 0.004  # item units between the fill and the glass, so they never z-fight
FILL_WALL_SHARE = 0.9  # the fill's top radius is at most the floor's inner radius plus this share of the wall there
FILL_RING_HEIGHTS = 6  # rings along the fill's side
SHARP_DEG = 20.0  # edges sharper than this stay crisp, flatter ones shade smooth


def P(r, h, w=0.0, d=0.0, s=0.0):
    return (r, h, w, d, s)


def _lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def chaikin(pts, passes, closed=False):
    for _ in range(passes):
        out = [] if closed else [pts[0]]
        n = len(pts)
        for i in range(n if closed else n - 1):
            a, b = pts[i], pts[(i + 1) % n]
            out.append(_lerp(a, b, 0.25))
            out.append(_lerp(a, b, 0.75))
        if not closed:
            out.append(pts[-1])
        pts = out
    return pts


def resample(pts, step):
    """Splits long profile segments so no two neighbouring rings are further apart than `step` (item units; or
    step(a, b) per segment)."""
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        st = step(a, b) if callable(step) else step
        n = max(1, math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]) / st))
        out.extend(_lerp(a, b, k / n) for k in range(1, n + 1))
    return out


def interp(poly, y):
    """The point of an ascending profile section at height y (flat stretches skipped)."""
    for a, b in zip(poly, poly[1:]):
        if a[1] <= y <= b[1] and b[1] > a[1]:
            return _lerp(a, b, (y - a[1]) / (b[1] - a[1]))
    return poly[-1] if y > poly[-1][1] else poly[0]


def inner_section(profile):
    """The part of a closed cup profile after its highest point, in ascending height (the bowl's inside)."""
    top = max(range(len(profile)), key=lambda i: profile[i][1])
    return profile[top:][::-1]


def outer_section(profile):
    top = max(range(len(profile)), key=lambda i: profile[i][1])
    return profile[:top + 1]


def revolve(name, pts, segments, scale, facets=0, disp=None, mat_fn=None, closed=False, warp=None, diag=None):
    """Spins a profile round Z. With `facets`, a point with w > 0 pulls its radius out to the n-gon's corners
    (facet centres at angle 0; `segments` is `facets` or a multiple of 2 x facets). `disp(a, h, r)` gives a
    radial offset times the point's d. `warp(a, h, s)` gives a ring vertex's new height (a wavy edge). `diag(pa, pb, j)` picks a quad's split: 0 default, 1
    the LL-UR diagonal, 2 the LR-UL diagonal (so pyramid ridges stay straight). `mat_fn(pa, pb, angle)` gives the material slot of the band between two rings."""
    # a vertex sits on every facet centre and corner when `segments` is a multiple of 2 x facets; with segments equal
    # to facets the vertices are the corners, turned half a facet
    rot = math.pi / facets if facets and segments % (2 * facets) else 0.0
    sector = 2 * math.pi / facets if facets else 0.0
    bm = bmesh.new()
    rings = []
    for p in pts:
        r, h, w, d = p[0], p[1], p[2], p[3]
        ring = []
        for j in range(segments):
            a = rot + 2 * math.pi * j / segments
            k = 1.0
            if facets and w:
                delta = ((a + sector / 2) % sector) - sector / 2
                k = (1 - w) + w / math.cos(delta)
            rr = r * k
            if disp and d:
                rr += d * disp(a, h, r)
            hh = warp(a, h, p[4]) if warp else h
            ring.append(bm.verts.new((rr * math.cos(a) * scale, rr * math.sin(a) * scale, hh * scale)))
        rings.append(ring)
    count = len(pts) if closed else len(pts) - 1
    for i in range(count):
        ra, rb = rings[i], rings[(i + 1) % len(pts)]
        for j in range(segments):
            j2 = (j + 1) % segments
            ll, lr, ur, ul = ra[j], ra[j2], rb[j2], rb[j]
            pb = pts[(i + 1) % len(pts)]
            split = diag(pts[i], pb, j) if diag else 0
            quads = [(ll, lr, ur, ul)] if not split else (
                [(ll, lr, ur), (ll, ur, ul)] if split == 1 else [(ll, lr, ul), (lr, ur, ul)])
            for vs in quads:
                try:
                    f = bm.faces.new(vs)
                except ValueError:
                    continue
                if mat_fn:
                    ang = rot + 2 * math.pi * (j + 0.5) / segments
                    f.material_index = mat_fn(pts[i], pb, ang)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return geometry._object(name, bm)


def shade(obj, sharp_deg=SHARP_DEG):
    """Smooth shading with the edges sharper than sharp_deg kept crisp (facet ridges, pit edges)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    lim = math.radians(sharp_deg)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim:
            e.smooth = False
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def glassy(mat):
    """Clear polished glass: the Glass surface's roughness, a stronger specular, and no back faces drawn."""
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = materials.SURFACE["Glass"][0]
    b.inputs["Specular IOR Level"].default_value = 1.0
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True


def roughness_of(mat):
    return materials.principled(mat).inputs["Roughness"].default_value


def metallic_of(mat):
    return materials.principled(mat).inputs["Metallic"].default_value


def fill_points(ctx, profile, gap=FILL_GAP):
    """The drink's profile, (r, h, w) rings from the floor to the top plus the axis points: its side follows the
    bowl's inner wall (less the gap), never wider than the cap (the inner radius at the floor plus FILL_WALL_SHARE of
    the wall there), so a pour squashed to nearly nothing keeps its edge inside the glass. The Liquid piece gives the
    span."""
    piece = ctx.liquid_piece()
    h = piece["size"][0]
    y0 = piece["cf"]["pos"][1] - h / 2
    inner, outer = inner_section(profile), outer_section(profile)
    f_in, f_out = interp(inner, y0), interp(outer, y0)
    cap = f_in[0] + FILL_WALL_SHARE * (f_out[0] - f_in[0])
    ys = [y0 + h * k / FILL_RING_HEIGHTS for k in range(FILL_RING_HEIGHTS + 1)]
    side = []
    for y in ys:
        p = interp(inner, y)
        side.append(P(min(p[0] - gap, cap), y, p[2]))
    return [P(0, y0)] + side + [P(0, y0 + h)]


def fill_mesh(ctx, name, profile, segments, facets=0):
    from lib.ctx import KIND_LIQUID
    fill = revolve(name, fill_points(ctx, profile), segments, ctx.unit, facets=facets)
    fill.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    geometry.smooth(fill, weighted=False)
    shade(fill)
    ctx.tag(fill, KIND_LIQUID)
    return fill
