"""Shared plate machinery for plate_bangjja_brass, plate_black_stoneware and plate_celadon (not an item itself).

A plate is one turned body: a profile (radius, height; item units) spun round Z, optionally deformed per angle (a lobed
outline, a throwing wobble) and given a small displacement along the surface normal (hammer facets). UVs: faces looking
up take a planar top tile (the lower-left TOP_FRACTION of the atlas, x, y in [-HALF, HALF] studs); everything else is
unwrapped round the plate in a strip above BAND_V (u the angle, v the arc length along the profile). Colour is painted
into a working image with the same layout (numpy), so render and bake agree. The caller supplies the colour function."""
import math

import bmesh
import bpy
import numpy as np

from lib import geometry

TEX = 512
TOP_FRACTION = 0.8
BAND_V = 0.82
HALF = 0.6  # studs: the top tile covers x, y in [-HALF, HALF]
TOP_NORMAL_Z = 0.4  # faces steeper than this (walls, the rim's outer slope) unroll into the strip, not a planar tile
STRIP_MIN_ARC = 0.01  # studs: the least arc a strip run is given


# ---------------------------------------------------------------- profile

def chaikin(pts, passes):
    for _ in range(passes):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        out.append(pts[-1])
        pts = out
    return pts


def simplify(pts, tol):
    """Drops interior points whose turn (as a distance off the chord of their neighbours) is under tol."""
    out = [pts[0]]
    for k in range(1, len(pts) - 1):
        a, b, c = out[-1], pts[k], pts[k + 1]
        ln = math.hypot(c[0] - a[0], c[1] - a[1]) or 1.0
        off = abs((c[0] - a[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (c[1] - a[1])) / ln
        if off > tol:
            out.append(b)
    out.append(pts[-1])
    return out


def densify(pts, step_at):
    """Splits every segment longer than step_at(mid_r, mid_h) (same units as pts) into equal pieces."""
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        d = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(math.ceil(d / step_at((a[0] + b[0]) / 2, (a[1] + b[1]) / 2))))
        for k in range(1, n + 1):
            t = k / n
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def smoothstep(e0, e1, v):
    t = np.clip((np.asarray(v, dtype=float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- body

class Plate:
    """The spun body (studs) and what its UV layout needs: the profile, its arc lengths, the vertex grid indices."""

    def __init__(self, name, prof, segs, outline=None, bump=None):
        """prof: [(r, h)] studs from the top centre, out over the rim and back in under the plate, to the bottom centre.
        outline(theta, r, h) -> (dr, dh) moves a vertex in the plate's plane (a lobed rim). bump(x, y, r, h) -> d moves
        it along the profile's outward normal (hammering)."""
        self.prof = prof
        self.segs = segs
        n = len(prof)
        normals = []
        for i in range(n):
            a, b = prof[max(i - 1, 0)], prof[min(i + 1, n - 1)]
            dr, dh = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dr, dh) or 1.0
            normals.append((-dh / ln, dr / ln))
        pr = np.array(prof)
        self.arc = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pr, axis=0).T))])
        bm = bmesh.new()
        self.grid = []  # per vertex: (profile index, segment index)
        rows = []
        for i, (r, h) in enumerate(prof):
            if r < 1e-9:
                rows.append([bm.verts.new((0.0, 0.0, h))] * segs)
                self.grid.append((i, 0))
                continue
            row = []
            for j in range(segs):
                th = 2 * math.pi * j / segs
                dr, dh = outline(th, r, h) if outline else (0.0, 0.0)
                rr, hh = r + dr, h + dh
                x, y = rr * math.cos(th), rr * math.sin(th)
                d = bump(x, y, r, h) if bump else 0.0
                row.append(bm.verts.new((x + d * normals[i][0] * math.cos(th), y + d * normals[i][0] * math.sin(th),
                                         hh + d * normals[i][1])))
                self.grid.append((i, j))
            rows.append(row)
        for i in range(n - 1):
            for j in range(segs):
                j1 = (j + 1) % segs
                a, b, c, d = rows[i][j], rows[i][j1], rows[i + 1][j1], rows[i + 1][j]
                if a is b:
                    bm.faces.new((a, d, c))
                elif d is c:
                    bm.faces.new((a, d, b))
                else:
                    bm.faces.new((a, d, c, b))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        self.obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(self.obj)
        geometry.smooth(self.obj)
        self._classify()

    def _classify(self):
        """Per polygon: 'top' (planar tile, normal up), 'bottom' (planar tile, normal down) or 'strip' (the sides).
        The strip is split into runs of consecutive profile indices that sides use, each given a share of the strip's
        height by arc length, so the outer wall is not stretched over the whole profile."""
        me = self.obj.data
        self.kinds = []
        used = set()
        for poly in me.polygons:
            nz = poly.normal.z
            kind = "top" if nz > TOP_NORMAL_Z else ("bottom" if nz < -TOP_NORMAL_Z else "strip")
            self.kinds.append(kind)
            if kind == "strip":
                used.update(self.grid[me.loops[li].vertex_index][0] for li in poly.loop_indices)
        idx = sorted(used)
        runs = []
        for i in idx:
            if runs and i - runs[-1][1] <= 1:
                runs[-1][1] = i
            else:
                runs.append([i, i])
        lens = [max(self.arc[b] - self.arc[a], STRIP_MIN_ARC) for a, b in runs]
        height = 1.0 - BAND_V - 0.01
        v = BAND_V
        self.runs = []
        for (a, b), ln in zip(runs, lens):
            vh = height * ln / sum(lens) if lens else 0.0
            self.runs.append((self.arc[a], max(self.arc[b], self.arc[a] + STRIP_MIN_ARC), v, v + vh))
            v += vh

    def _strip_v(self, i):
        s = self.arc[i]
        for a0, a1, v0, v1 in self.runs:
            if a0 - 1e-9 <= s <= a1 + 1e-9:
                return v0 + (v1 - v0) * (s - a0) / (a1 - a0)
        return BAND_V

    def assign_uvs(self):
        me = self.obj.data
        layer = me.uv_layers.new(name="UVMap")
        co = np.array([v.co[:] for v in me.vertices])
        bot = 1.0 - TOP_FRACTION
        for poly, kind in zip(me.polygons, self.kinds):
            us, vs = [], []
            for li in poly.loop_indices:
                vi = me.loops[li].vertex_index
                i, j = self.grid[vi]
                p = co[vi]
                if kind == "top":
                    us.append(TOP_FRACTION * (p[0] + HALF) / (2 * HALF))
                    vs.append(TOP_FRACTION * (p[1] + HALF) / (2 * HALF))
                elif kind == "bottom":
                    us.append(TOP_FRACTION + bot * (p[0] + HALF) / (2 * HALF))
                    vs.append(bot * (p[1] + HALF) / (2 * HALF))
                else:
                    centre = self.prof[i][0] < 1e-9
                    us.append(None if centre else j / self.segs)
                    vs.append(self._strip_v(i))
            if kind == "strip":
                known = [q for q in us if q is not None]
                if known and max(known) - min(known) > 0.5:
                    us = [q + 1.0 if (q is not None and q < 0.5) else q for q in us]
                    known = [q for q in us if q is not None]
                fill = sum(known) / max(1, len(known))
                us = [fill if q is None else q for q in us]
            for li, uu, vv in zip(poly.loop_indices, us, vs):
                layer.data[li].uv = (uu, vv)

    # ---- the colour image's coordinates
    def pixel_grid(self):
        """Per texel of the atlas layout (rows bottom first): x, y (studs), r, h (the surface point's radius and height,
        studs), theta, in_top and in_bottom (the planar tiles). Strip texels are the profile point at that arc length."""
        rows = np.arange(TEX) + 0.5
        v, u = np.meshgrid(rows / TEX, rows / TEX, indexing="ij")
        bot = 1.0 - TOP_FRACTION
        in_top = (u < TOP_FRACTION) & (v < TOP_FRACTION)
        in_bot = (u >= TOP_FRACTION) & (v < bot)
        pr = np.array(self.prof)
        k_out = int(np.argmax(pr[:, 0]))  # the top surface runs from the centre to the outermost point
        tx = (u / TOP_FRACTION) * 2 * HALF - HALF
        ty = (v / TOP_FRACTION) * 2 * HALF - HALF
        bx = ((u - TOP_FRACTION) / bot) * 2 * HALF - HALF
        by = (v / bot) * 2 * HALF - HALF
        r_top, r_bot = np.hypot(tx, ty), np.hypot(bx, by)
        h_top = np.interp(r_top, pr[:k_out + 1, 0], pr[:k_out + 1, 1])
        under = pr[k_out:][::-1]  # the underside, centre outward
        h_bot = np.interp(r_bot, under[:, 0], under[:, 1])
        s = np.zeros_like(v)
        for a0, a1, v0, v1 in self.runs:
            m = (v >= v0) & (v < v1)
            s = np.where(m, a0 + (v - v0) / (v1 - v0) * (a1 - a0), s)
        r_str = np.interp(s, self.arc, pr[:, 0])
        h_str = np.interp(s, self.arc, pr[:, 1])
        th = u * 2 * math.pi
        x = np.where(in_top, tx, np.where(in_bot, bx, r_str * np.cos(th)))
        y = np.where(in_top, ty, np.where(in_bot, by, r_str * np.sin(th)))
        r = np.where(in_top, r_top, np.where(in_bot, r_bot, r_str))
        h = np.where(in_top, h_top, np.where(in_bot, h_bot, h_str))
        theta = np.where(in_top, np.arctan2(ty, tx), np.where(in_bot, np.arctan2(by, bx), th)) % (2 * math.pi)
        return dict(x=x, y=y, r=r, h=h, theta=theta, in_top=in_top, in_bottom=in_bot)


# ---------------------------------------------------------------- noise

def hash3(ix, iy, iz, seed):
    n = np.sin(ix * 127.1 + iy * 311.7 + iz * 74.7 + seed * 19.19) * 43758.5453
    return n - np.floor(n)


def voronoi(x, y, z, cell, seed, jitter=0.9):
    """3D jittered-grid Voronoi: (F1, F2, id hash in 0..1), distances in cells."""
    px, py, pz = x / cell, y / cell, z / cell
    ix, iy, iz = np.floor(px), np.floor(py), np.floor(pz)
    f1 = np.full(px.shape, 9.0)
    f2 = np.full(px.shape, 9.0)
    ident = np.zeros(px.shape)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cx, cy, cz = ix + dx, iy + dy, iz + dz
                ox = cx + 0.5 + (hash3(cx, cy, cz, seed) - 0.5) * jitter
                oy = cy + 0.5 + (hash3(cx, cy, cz, seed + 1) - 0.5) * jitter
                oz = cz + 0.5 + (hash3(cx, cy, cz, seed + 2) - 0.5) * jitter
                d = np.sqrt((px - ox) ** 2 + (py - oy) ** 2 + (pz - oz) ** 2)
                closer = d < f1
                f2 = np.where(closer, f1, np.minimum(f2, d))
                ident = np.where(closer, hash3(cx, cy, cz, seed + 3), ident)
                f1 = np.where(closer, d, f1)
    return f1, f2, ident


def value_noise(x, y, freq, seed):
    fx, fy = x * freq, y * freq
    ix, iy = np.floor(fx), np.floor(fy)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a, b = hash3(ix, iy, 0, seed), hash3(ix + 1, iy, 0, seed)
    c, d = hash3(ix, iy + 1, 0, seed), hash3(ix + 1, iy + 1, 0, seed)
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


# ---------------------------------------------------------------- image and material

def make_image(name, rgb):
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    px = np.concatenate([np.clip(rgb, 0, 1), np.ones((TEX, TEX, 1))], axis=2)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.pack()
    return img


def painted_material(base, name, image):
    """A copy of a finish's material with the painted image as its base colour."""
    from lib import materials
    mat = base.copy()
    mat.name = name
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], materials.principled(mat).inputs["Base Color"])
    return mat


def rgb01(ctx, finish):
    return np.array(ctx.specs["finishes"][finish]["rgb"]) / 255.0


def finish_surface(ctx, finish):
    """(roughness, metallic) of a finish's material as the render uses it: what the uniform swatches carry."""
    from lib import materials
    b = materials.principled(ctx.material(finish))
    return b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value


def make_gray(name, values):
    """A Non-Color working image from a TEX x TEX array in 0..1 (height or roughness), same layout as the colour."""
    v = np.clip(values, 0, 1)
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.stack([v, v, v, np.ones_like(v)], axis=2).astype(np.float32).ravel())
    img.pack()
    return img


def textured_material(base, name, colour_img, height_img=None, bump=(1.0, 0.002), rough_img=None):
    """A copy of a finish's material with the painted colour as its base colour, and optionally a height image through
    a Bump node (strength, distance in studs for the full 0..1 range: what the normal map bakes) and a roughness image."""
    from lib import materials
    mat = painted_material(base, name, colour_img)
    nt = mat.node_tree
    b = materials.principled(mat)
    if height_img is not None:
        h = nt.nodes.new("ShaderNodeTexImage")
        h.image = height_img
        h.interpolation = "Cubic"
        bn = nt.nodes.new("ShaderNodeBump")
        bn.inputs["Strength"].default_value, bn.inputs["Distance"].default_value = bump
        nt.links.new(h.outputs["Color"], bn.inputs["Height"])
        nt.links.new(bn.outputs["Normal"], b.inputs["Normal"])
    if rough_img is not None:
        r = nt.nodes.new("ShaderNodeTexImage")
        r.image = rough_img
        r.interpolation = "Linear"
        nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
    return mat


def turning_rings(r, period, seed, jitter=0.35):
    """Fine concentric lathe rings at radius r (any units, same as period): -0.5..0.5, each ring's spacing and depth
    wandering a little so they read as turned by hand."""
    k = r / period
    w = value_noise(r * 0.0 + k * 0.37, np.zeros_like(r), 1.0, seed)
    phase = k + jitter * (w - 0.5)
    depth = 0.6 + 0.4 * value_noise(k * 0.21, np.ones_like(r), 1.0, seed + 1)
    return (np.cos(2 * math.pi * phase) * 0.5) * depth
