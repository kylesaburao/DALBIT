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


# ---------------------------------------------------------------- surface detail (procedural, baked by the export)
# Every helper works in item units (the cup's own scale) and only moves value and saturation, never the hue: colours
# stay the finish's own. Patterns use object coordinates, so the render and the bake agree.

NOISE_BAND = (0.3, 0.7)  # where a Noise texture's Fac mostly lies: mapped onto the full -1..1 swing


def _nodes(mat):
    return mat.node_tree.nodes, mat.node_tree.links


def coords(mat, unit, freq, stretch=(1.0, 1.0, 1.0)):
    """Object coordinates scaled so one pattern cell is 1/freq item units (stretch per Blender axis)."""
    nodes, links = _nodes(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = tuple(freq / unit * s for s in stretch)
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def noise(mat, unit, freq, detail=4.0, rough=0.55, stretch=(1.0, 1.0, 1.0), distortion=0.0):
    """A Noise texture's Fac (about 0.3..0.7)."""
    nodes, links = _nodes(mat)
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    n.inputs["Distortion"].default_value = distortion
    links.new(coords(mat, unit, freq, stretch), n.inputs["Vector"])
    return n.outputs["Fac"]


def remap(mat, socket, lo_in, hi_in, lo_out, hi_out, smooth=False):
    nodes, links = _nodes(mat)
    mr = nodes.new("ShaderNodeMapRange")
    if smooth:
        mr.interpolation_type = "SMOOTHSTEP"
    mr.inputs["From Min"].default_value = lo_in
    mr.inputs["From Max"].default_value = hi_in
    mr.inputs["To Min"].default_value = lo_out
    mr.inputs["To Max"].default_value = hi_out
    mr.clamp = True
    links.new(socket, mr.inputs["Value"])
    return mr.outputs["Result"]


def math_op(mat, op, a, b=None, clamp=True):
    """A Math node; a and b are sockets or numbers."""
    nodes, links = _nodes(mat)
    m = nodes.new("ShaderNodeMath")
    m.operation = op
    m.use_clamp = clamp
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            m.inputs[i].default_value = v
        else:
            links.new(v, m.inputs[i])
    return m.outputs[0]


def height(mat, unit, y0, y1):
    """0 at item height y0 rising smoothly to 1 at y1 (y0 > y1 runs the other way)."""
    nodes, links = _nodes(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    if y0 <= y1:
        return remap(mat, sep.outputs["Z"], y0 * unit, y1 * unit, 0.0, 1.0, smooth=True)
    return remap(mat, sep.outputs["Z"], y1 * unit, y0 * unit, 1.0, 0.0, smooth=True)


def hollows(mat, unit, reach):
    """1 in hollows and tight corners (ambient occlusion within `reach` item units, the mesh itself only: the parts
    reference shares the scene at bake time), 0 on open surfaces."""
    nodes, links = _nodes(mat)
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = reach * unit
    ao.only_local = True
    ao.samples = 16
    return remap(mat, ao.outputs["AO"], 0.55, 1.0, 1.0, 0.0, smooth=True)


def _base(mat):
    """The socket feeding Base Color, or a fresh RGB node holding its value."""
    nodes, links = _nodes(mat)
    b = materials.principled(mat)
    if b.inputs["Base Color"].is_linked:
        return b.inputs["Base Color"].links[0].from_socket
    rgb = nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = b.inputs["Base Color"].default_value
    return rgb.outputs[0]


def shift(mat, fac, value=0.0, sat=0.0):
    """Moves the base colour's value and saturation by the given fractions where `fac` (a socket or number) is 1.
    The hue never moves."""
    nodes, links = _nodes(mat)
    b = materials.principled(mat)
    src = _base(mat)
    hsv = nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Hue"].default_value = 0.5
    hsv.inputs["Saturation"].default_value = 1.0 + sat
    hsv.inputs["Value"].default_value = 1.0 + value
    if isinstance(fac, (int, float)):
        hsv.inputs["Fac"].default_value = fac
    else:
        links.new(fac, hsv.inputs["Fac"])
    links.new(src, hsv.inputs["Color"])
    links.new(hsv.outputs["Color"], b.inputs["Base Color"])


def mottle(mat, unit, freq, value, sat=0.0, detail=4.0, stretch=(1.0, 1.0, 1.0)):
    """A soft cloudy tone over the whole surface: value (and saturation) swing by +-value (+-sat)."""
    n = noise(mat, unit, freq, detail=detail, stretch=stretch)
    # two shifts, darker and lighter, each over its half of the noise
    shift(mat, remap(mat, n, 0.5, NOISE_BAND[0], 0.0, 1.0), value=-value, sat=sat)
    shift(mat, remap(mat, n, 0.5, NOISE_BAND[1], 0.0, 1.0), value=value, sat=-sat)


def speckle(mat, unit, freq, density, value, sat=0.0):
    """Small dark (value < 0) or light flecks: the peaks of a fine Voronoi, `density` 0..1 of the surface."""
    nodes, links = _nodes(mat)
    v = nodes.new("ShaderNodeTexVoronoi")
    v.feature = "F1"
    v.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
    links.new(coords(mat, unit, freq), v.inputs["Vector"])
    fleck = remap(mat, v.outputs["Distance"], 0.0, density, 1.0, 0.0, smooth=True)
    shift(mat, fleck, value=value, sat=sat)
    return fleck


def crackle(mat, unit, freq, width, distortion=0.25):
    """A crackle network (glaze crazing): 1 on the crack lines, 0 between; cells about 1/freq item units."""
    nodes, links = _nodes(mat)
    vec = coords(mat, unit, freq)
    warp = nodes.new("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value = 1.5
    warp.inputs["Detail"].default_value = 2.0
    links.new(vec, warp.inputs["Vector"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "VECTOR"
    mix.inputs["Factor"].default_value = distortion
    links.new(vec, mix.inputs["A"])
    links.new(warp.outputs["Color"], mix.inputs["B"])
    v = nodes.new("ShaderNodeTexVoronoi")
    v.feature = "DISTANCE_TO_EDGE"
    v.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
    links.new(mix.outputs["Result"], v.inputs["Vector"])
    return remap(mat, v.outputs["Distance"], 0.0, width, 1.0, 0.0, smooth=True)


def bump(mat, height_socket, strength, depth, unit):
    """Feeds a height (0..1) into the normal as relief `depth` item units deep (chained after any earlier bump)."""
    nodes, links = _nodes(mat)
    b = materials.principled(mat)
    bn = nodes.new("ShaderNodeBump")
    bn.inputs["Strength"].default_value = strength
    bn.inputs["Distance"].default_value = depth * unit
    links.new(height_socket, bn.inputs["Height"])
    if b.inputs["Normal"].is_linked:
        links.new(b.inputs["Normal"].links[0].from_socket, bn.inputs["Normal"])
    links.new(bn.outputs["Normal"], b.inputs["Normal"])


def roughness(mat, fac, lo, hi):
    """Roughness runs from lo (fac 0) to hi (fac 1)."""
    nodes, links = _nodes(mat)
    links.new(remap(mat, fac, 0.0, 1.0, lo, hi), materials.principled(mat).inputs["Roughness"])


def principled(mat):
    return materials.principled(mat)


def drop_empty_slots(obj):
    """Removes the empty material slots a Boolean with an unmaterialled cutter appends (unused by any face; the bake
    refuses an empty slot)."""
    used = {p.material_index for p in obj.data.polygons}
    for i in reversed(range(len(obj.data.materials))):
        if obj.data.materials[i] is None:
            assert i not in used, "%s: faces use empty slot %d" % (obj.name, i)
            obj.data.materials.pop(index=i)
