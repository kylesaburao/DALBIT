"""NECK kit: what the NECK items share (midnight_velvet_scarf, aurora_scarf, the five silk scarves via _silk_scarf,
neck_black_chain, neck_pearl_strand).

- The neck form: its radius from the dumped StandNeck, and the snug pull that brings a strand in to just clear it.
- The neckerchief form shared by the three scarf modules: the neck band and the fold ring under it (rolled cloth with
  soft diagonal creases), the tied knot (a core with a wrapping band across it) and the hemmed tails (a cloth sheet
  with a rolled hem along its sides and free end). Each scarf passes a ScarfStyle; the form is the same, the drape
  values differ (velvet heavy and close, silk lighter with crisper folds).
- Colour-map shading helpers: every variation is a value or saturation change of the finish's own colour, never a new
  hue (base colour = finish colour x a value factor, optionally pulled toward its own grey). Attributes painted at build
  time (bmesh float layers, e.g. "hem", "wear", "tone") drive it, since Cycles bakes and EEVEE renders both read them.
- Render-only lights and deep_black (copied from _batch3_common.deep_black: a black cloth with no grey specular).

Shapes are built in Roblox axes (studs) and turned to Blender axes by to_object."""
import math
from dataclasses import dataclass

import bmesh
import bpy
import mathutils

from lib import frames

NECK_PIECE = "StandNeck"
NOISE_SPAN = (0.3, 0.7)  # the Fac range Blender's noise mostly falls in, mapped to 0..1
RIM_COLOUR = (0.8, 0.88, 1.0)  # the render-only rim light's cool tint (midnight_velvet_scarf's approved rim)


# ---------------------------------------------------------------- the neck form

def neck_radius(ctx):
    """The neck form's radius in studs (its cylinder's diameter is the dumped size.y)."""
    neck = next(p for p in ctx.pieces if p["name"] == NECK_PIECE)
    return neck["size"][1] * ctx.unit / 2


def pieces_by_name(ctx):
    out = {}
    for p in ctx.worn_pieces():
        out.setdefault(p["name"], []).append(p)
    return out


def snug(points, rest_r, full_y, none_y):
    """Pulls each point's horizontal radius in to rest_r: fully at/above full_y, not at all at/below none_y (the part of
    a strand that hangs down the chest keeps its dumped radius)."""
    out = []
    for v in points:
        k = min(1.0, max(0.0, (v.y - none_y) / (full_y - none_y)))
        r = math.hypot(v.x, v.z)
        r2 = r + (min(r, rest_r) - r) * k
        out.append(mathutils.Vector((v.x * r2 / r, v.y, v.z * r2 / r)))
    return out


def to_object(name, bm, material):
    """A Blender-axes object from a bmesh built in Roblox axes (studs)."""
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def shade_smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True
    w = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    return obj


def float_layer(bm, name):
    """A per-vertex float (a point attribute once the bmesh is a mesh); 0 where never set."""
    return bm.verts.layers.float.get(name) or bm.verts.layers.float.new(name)


def tile_uv(bm, faces_uv):
    """Writes item-made UVs: faces_uv is [(face, [(u, v) per loop])]."""
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f, uvs in faces_uv:
        for loop, c in zip(f.loops, uvs):
            loop[uv].uv = c


def tile_origin(index, per_row, pad=0.08):
    """The (u0, v0, size) of tile `index` in a per_row x per_row atlas grid, with a padding fraction inside it."""
    size = 1.0 / per_row
    return (index % per_row) * size + size * pad / 2, (index // per_row) * size + size * pad / 2, size * (1 - pad)


# ---------------------------------------------------------------- render-only lights and black cloth

def render_suns(prefix, suns, colour=RIM_COLOUR):
    """Suns (strength, elevation deg, azimuth deg) in the scene only for the renders: never returned, never exported."""
    for i, (strength, elev, az) in enumerate(suns):
        data = bpy.data.lights.new("%s%d" % (prefix, i), "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        data.color = colour
        light = bpy.data.objects.new("%s%d" % (prefix, i), data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def deep_black(mat):
    """Render-only: no specular sheen on a black cloth, so it reads deep black under the sheet's lights. The base colour
    is the finish's own (the export bakes colour only)."""
    mat.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0


# ---------------------------------------------------------------- colour-map shading (value within the finish's hue)

class Shade:
    """A small node builder on a finish material. Factors are sockets or floats; value() returns the final factor
    socket. apply(factor, saturation) sets Base Color = finish colour x factor, pulled toward the colour's own grey by
    1 - saturation (both keep the hue)."""

    def __init__(self, mat):
        self.mat = mat
        self.nt = mat.node_tree
        self.bsdf = self.nt.nodes["Principled BSDF"]
        self.base = tuple(self.bsdf.inputs["Base Color"].default_value)

    def op(self, operation, a, b=0.0, clamp=False):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = operation
        n.use_clamp = clamp
        for i, x in enumerate((a, b)):
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.nt.links.new(x, n.inputs[i])
        return n.outputs[0]

    def coords(self, scale):
        tc = self.nt.nodes.new("ShaderNodeTexCoord")
        mp = self.nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        self.nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        return mp.outputs["Vector"]

    def noise(self, scale, detail=4.0, roughness=0.5, distortion=0.0):
        """Noise 0..1 (stretched) in object space; scale is per axis (x, y, z) in Blender axes, per stud."""
        n = self.nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = roughness
        n.inputs["Distortion"].default_value = distortion
        self.nt.links.new(self.coords(scale), n.inputs["Vector"])
        # Blender's noise sits mostly in NOISE_SPAN round 0.5; stretched to fill 0..1 so a span() reaches its ends
        mr = self.nt.nodes.new("ShaderNodeMapRange")
        mr.clamp = True
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = NOISE_SPAN
        self.nt.links.new(n.outputs["Fac"], mr.inputs["Value"])
        return mr.outputs["Result"]

    def wave(self, scale, axis, distortion=0.0):
        """Sine bands 0..1 along a Blender axis ('X', 'Y', 'Z') in object space; scale per stud."""
        n = self.nt.nodes.new("ShaderNodeTexWave")
        n.wave_type = "BANDS"
        n.bands_direction = axis
        n.wave_profile = "SIN"
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Distortion"].default_value = distortion
        self.nt.links.new(self.coords((scale,) * 3), n.inputs["Vector"])
        return n.outputs["Fac"]

    def attribute(self, name):
        n = self.nt.nodes.new("ShaderNodeAttribute")
        n.attribute_type = "GEOMETRY"
        n.attribute_name = name
        return n.outputs["Fac"]

    def ao(self, distance, samples=16):
        """Ambient occlusion 0..1 of the mesh by itself only (the parts reference in the bake scene must not shade
        it)."""
        n = self.nt.nodes.new("ShaderNodeAmbientOcclusion")
        n.only_local = True
        n.samples = samples
        n.inputs["Distance"].default_value = distance
        return n.outputs["AO"]

    def span(self, fac, lo, hi):
        """fac 0..1 -> lo..hi (unclamped)."""
        return self.op("ADD", self.op("MULTIPLY", fac, hi - lo), lo)

    def _set(self, x, socket):
        if isinstance(x, (int, float)):
            socket.default_value = x
        else:
            self.nt.links.new(x, socket)

    def apply(self, factor, saturation=1.0):
        """Base Color = lerp(the colour's own grey, the colour, saturation) x factor: value and saturation only. The
        factor scales linear colour, so in the sRGB map it reads about factor ** (1 / 2.4)."""
        r, g, b = self.base[:3]
        grey = (r + g + b) / 3
        mix = self.nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.clamp_factor = False
        mix.inputs["A"].default_value = (grey, grey, grey, 1.0)
        mix.inputs["B"].default_value = (r, g, b, 1.0)
        self._set(saturation, mix.inputs["Factor"])
        vm = self.nt.nodes.new("ShaderNodeVectorMath")
        vm.operation = "SCALE"
        self.nt.links.new(mix.outputs["Result"], vm.inputs[0])
        self._set(factor, vm.inputs["Scale"])
        self.nt.links.new(vm.outputs["Vector"], self.bsdf.inputs["Base Color"])
        return vm.outputs["Vector"]

    def roughness(self, socket):
        self.nt.links.new(socket, self.bsdf.inputs["Roughness"])


# ---------------------------------------------------------------- the neckerchief form

FRONT_ANGLE = -math.pi / 2  # theta of the wearer's front (-Z)
NECK_GAP = 0.012  # studs between the neck form and the band's inside
FOLD_OUT = 0.035  # studs the fold ring's centre sits outside the band's, so it tucks under it
TAILS_IN = 0.045  # studs the tails and knot move toward the body with the snug band
RING_STEPS = 96  # segments round a ring
SECTION_POINTS = 14  # points round a ring's rolled section
TAIL_COLS = (-1, -0.97, -0.9, -0.78, -0.63, -0.47, -0.32, -0.16, 0.0, 0.16, 0.32, 0.47, 0.63, 0.78, 0.9, 0.97,
             1)  # samples across a tail's width, close at the hems
TAIL_BODY_ROWS = 28  # length samples from the knot end to the start of the end hem
TAIL_END_ROWS = (0.93, 0.965, 0.988, 1.0)  # length samples through the end hem
HEM_WIDTH = 0.05  # the hem's share of a tail's half width (sides) and of its half length (free end)
TAIL_TOP_WIDTH = 0.5  # the width fraction left where a tail is gathered into the knot
TAIL_GATHER = 0.35  # the part of a tail's length (from the knot) over which it widens to full width
KNOT_SEG, KNOT_RINGS = 24, 14
KNOT_WRAP_STEPS, KNOT_WRAP_SIDES = 40, 10


@dataclass(frozen=True)
class ScarfStyle:
    """The drape of one scarf. Lengths in studs."""
    section_exponent: float  # superellipse exponent of a ring's rolled section (2 = ellipse)
    waves: tuple  # ((lobes, phase, radial amplitude), ...): a ring's soft undulation
    band_wobble: float  # the band's height wobble fraction
    fold_wobble: float  # the fold ring's height wobble fraction
    creases: tuple  # (count round the ring, diagonal slope, depth): soft diagonal creases on a ring's outer face
    tail_thickness: float  # the cloth's thickness in the body of a tail
    hem_thickness: float  # the rolled hem's thickness
    tail_curl: float  # how far a tail's side edges lift
    tail_folds: tuple  # (folds across the width, depth): lengthwise drape folds, crisp valleys and soft crests
    fold_sharpness: float  # crest exponent: under 1 gives sharper valleys
    tail_wave: float  # the S-fold along a tail
    tail_twist: tuple  # radians a tail turns along its length, long then short
    knot_wrap: tuple  # (band width, band thickness) of the wrap across the knot, as fractions of the knot radius


def _wave(style, theta):
    return sum(a * math.sin(n * theta + ph) for n, ph, a in style.waves)


def _crease(x, sharp=0.6):
    """0 at a crease line, rising to 1 between creases: crisp valleys, soft crests."""
    return abs(math.sin(x)) ** sharp


def _section(style, hu, hv, k):
    a = 2 * math.pi * k / SECTION_POINTS
    c, s = math.cos(a), math.sin(a)
    e = 2.0 / style.section_exponent
    return hu * math.copysign(abs(c) ** e, c), hv * math.copysign(abs(s) ** e, s), c


def ring_centre(style, R, y, theta, breathing):
    r = R + _wave(style, theta + breathing)
    return r * math.cos(theta), y, r * math.sin(theta)


def _ring(bm, style, R, y, hu, hv, breathing, wobble):
    count, slope, depth = style.creases
    rows = []
    for i in range(RING_STEPS):
        th = 2 * math.pi * i / RING_STEPS
        cx, cy, cz = ring_centre(style, R, y, th, breathing)
        out = mathutils.Vector((math.cos(th), 0, math.sin(th)))
        h = hv * (1 + wobble * math.sin(7 * th + breathing))
        row = []
        for k in range(SECTION_POINTS):
            du, dv, c = _section(style, hu, h, k)
            # creases cut the outer face only, slanting with height
            du -= depth * (1 - _crease(count * th / 2 + slope * dv / max(hv, 1e-6) + breathing)) * max(0.0, c) ** 2
            row.append(bm.verts.new(mathutils.Vector((cx, cy + dv, cz)) + out * du))
        rows.append(row)
    for i in range(RING_STEPS):
        j = (i + 1) % RING_STEPS
        for k in range(SECTION_POINTS):
            k2 = (k + 1) % SECTION_POINTS
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))


def _ellipsoid_radius(d, radii):
    return 1.0 / math.sqrt(sum((d[i] / radii[i]) ** 2 for i in range(3)))


def _knot(bm, style, centre, radii):
    """A tied knot: a core bulge with slanting folds, squeezed where the tails leave its underside, and a band of cloth
    wrapped across its front at a slant (the tie)."""
    verts = []
    for j in range(1, KNOT_RINGS):
        pol = math.pi * j / KNOT_RINGS
        row = []
        for i in range(KNOT_SEG):
            az = 2 * math.pi * i / KNOT_SEG
            wrap = 1 + 0.06 * math.sin(6 * pol + az)  # slanting folds
            belly = 1 - 0.18 * max(0.0, (pol / math.pi - 0.6) / 0.4) ** 2  # narrower toward the tails
            d = mathutils.Vector((math.sin(pol) * math.cos(az), math.cos(pol), math.sin(pol) * math.sin(az)))
            row.append(bm.verts.new(centre + mathutils.Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2]))
                                    * wrap * belly))
        verts.append(row)
    for i in range(len(verts) - 1):
        for k in range(KNOT_SEG):
            k2 = (k + 1) % KNOT_SEG
            bm.faces.new((verts[i][k], verts[i + 1][k], verts[i + 1][k2], verts[i][k2]))
    top = bm.verts.new(centre + mathutils.Vector((0, radii[1] * 0.97, 0)))
    bot = bm.verts.new(centre - mathutils.Vector((0, radii[1] * 0.8, 0)))
    for i in range(KNOT_SEG):
        j = (i + 1) % KNOT_SEG
        bm.faces.new((top, verts[0][j], verts[0][i]))
        bm.faces.new((bot, verts[-1][i], verts[-1][j]))
    # the tie: a flat band round the core in a plane tilted from horizontal, sitting half proud of it
    width_f, thick_f = style.knot_wrap
    kr = min(radii)
    normal = mathutils.Vector((0.45, 1.0, 0.25)).normalized()
    e1 = normal.cross(mathutils.Vector((0, 0, 1))).normalized()
    e2 = normal.cross(e1).normalized()
    rows = []
    for i in range(KNOT_WRAP_STEPS):
        a = 2 * math.pi * i / KNOT_WRAP_STEPS
        d = e1 * math.cos(a) + e2 * math.sin(a)
        r = _ellipsoid_radius(d, radii) + kr * thick_f * 0.25
        p = centre + d * r
        row = []
        for k in range(KNOT_WRAP_SIDES):
            b = 2 * math.pi * k / KNOT_WRAP_SIDES
            cb, sb = math.cos(b), math.sin(b)
            # a flattened, slightly squared section: wide along the plane normal, thin outward
            u = math.copysign(abs(cb) ** 0.7, cb) * kr * thick_f / 2
            w = math.copysign(abs(sb) ** 0.8, sb) * kr * width_f / 2
            row.append(bm.verts.new(p + d * u + normal * w))
        rows.append(row)
    for i in range(KNOT_WRAP_STEPS):
        j = (i + 1) % KNOT_WRAP_STEPS
        for k in range(KNOT_WRAP_SIDES):
            k2 = (k + 1) % KNOT_WRAP_SIDES
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))


def _smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


class Tail:
    """A tail sheet from its dumped piece: surface(s, t) with s along its length (-1 knot end .. +1 free end) and t
    across its width, in Roblox studs, with a curl across, lengthwise drape folds, an S-fold along and a slow twist.
    cloth() builds it as a real sheet with a rolled hem along both sides and the free end."""

    def __init__(self, ctx, style, piece, twist):
        m = frames.cf_matrix(piece["cf"], ctx.unit)
        self.style = style
        self.c = m.translation.copy() + mathutils.Vector((0, 0, TAILS_IN))
        self.L = m.col[0].xyz.normalized()
        self.N = m.col[1].xyz.normalized()
        self.W = m.col[2].xyz.normalized()
        sx, _, sz = ctx.studs(piece["size"])
        self.hl, self.hw = sx / 2, sz / 2
        self.twist = twist

    def surface(self, s, t):
        st = self.style
        width = self.hw * (TAIL_TOP_WIDTH + (1 - TAIL_TOP_WIDTH) * min(1.0, (s + 1) / (2 * TAIL_GATHER)))
        ang = self.twist * s
        w_dir = self.W * math.cos(ang) + self.N * math.sin(ang)
        n_dir = self.N * math.cos(ang) - self.W * math.sin(ang)
        spread = min(1.0, (s + 1) / 0.8)  # folds open out from the knot
        n_folds, depth = st.tail_folds
        folds = depth * (_crease(math.pi * n_folds * t * (0.7 + 0.3 * spread) + 1.0 * s, st.fold_sharpness) - 0.5)
        out = (st.tail_wave * math.sin(math.pi * (s + 1) * 1.1 + 0.4) + st.tail_curl * (t * t - 0.4)
               + folds * spread * (1 - t * t * 0.6))
        return self.c + self.L * (s * self.hl) + w_dir * (t * width) + n_dir * out, n_dir, w_dir

    def hem(self, s, t):
        """0 in the body, 1 on the rolled hem (both sides and the free end)."""
        side = _smoothstep(1 - 2 * HEM_WIDTH, 1 - HEM_WIDTH * 0.3, abs(t))
        end = _smoothstep(1 - 2 * HEM_WIDTH, 1 - HEM_WIDTH * 0.3, s)
        return max(side, end)

    def thickness(self, s, t):
        st = self.style
        return st.tail_thickness + (st.hem_thickness - st.tail_thickness) * self.hem(s, t)

    def rows(self):
        body = [-1 + (TAIL_END_ROWS[0] + 1) * i / TAIL_BODY_ROWS for i in range(TAIL_BODY_ROWS)]
        return body + list(TAIL_END_ROWS)

    def _loop(self, s, t_scale=1.0, extra=0.0):
        """One closed cross-section at s: across the top face, round the side hem, back along the bottom face, round the
        other hem. Returns [(point, hem)] and is shared by cloth() and band()."""
        pts = []
        for t in TAIL_COLS:
            p, n, _ = self.surface(s, t * t_scale)
            pts.append((p + n * (self.thickness(s, t) / 2 + extra), self.hem(s, t)))
        p, n, w = self.surface(s, t_scale)
        pts.append((p + w * (self.thickness(s, 1) / 2 + extra), 1.0))  # round the +t hem
        for t in reversed(TAIL_COLS):
            p, n, _ = self.surface(s, t * t_scale)
            pts.append((p - n * (self.thickness(s, t) / 2 + extra), self.hem(s, t)))
        p, n, w = self.surface(s, -t_scale)
        pts.append((p - w * (self.thickness(s, -1) / 2 + extra), 1.0))  # round the -t hem
        return pts

    def _sheet(self, bm, s_values, t_scale, extra, end_cap):
        hem = float_layer(bm, "hem")
        rows = []
        for s in s_values:
            row = []
            for p, h in self._loop(s, t_scale, extra):
                v = bm.verts.new(p)
                v[hem] = h
                row.append(v)
            rows.append(row)
        m = len(rows[0])
        for i in range(len(rows) - 1):
            for k in range(m):
                k2 = (k + 1) % m
                bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k2], rows[i][k2]))
        caps = [rows[0][::-1]]
        if end_cap:
            # the free end rounds over: a fan to a centre pushed out along the tail by half the hem
            s = s_values[-1]
            p, _, _ = self.surface(s, 0)
            centre = bm.verts.new(p + self.L * (self.thickness(s, 0) / 2 + extra))
            centre[hem] = 1.0
            last = rows[-1]
            for k in range(m):
                bm.faces.new((last[k], last[(k + 1) % m], centre))
        else:
            caps.append(rows[-1])
        for c in caps:
            bm.faces.new(c)

    def cloth(self, bm):
        self._sheet(bm, self.rows(), 1.0, 0.0, True)

    def band(self, bm, s0, s1, widen, proud, steps=8):
        """A sheet wrapping the tail between length fractions s0 and s1, `proud` studs off both faces."""
        self._sheet(bm, [s0 + (s1 - s0) * i / steps for i in range(steps + 1)], widen, proud, False)

    def edge_path(self, s, n=24):
        """Points across the tail's top face at s (and its face normal there), for piping and stitches."""
        pts, ups = [], []
        for i in range(n + 1):
            t = -1 + 2 * i / n
            p, nd, _ = self.surface(s, t)
            pts.append(p)
            ups.append(nd)
        return pts, ups


class Scarf:
    """The neckerchief laid out from the dumped Band, Fold, Knot, TailLong and TailShort pieces, snug on the neck."""

    def __init__(self, ctx, style):
        self.ctx, self.style = ctx, style
        self.pieces = pieces_by_name(ctx)
        u = ctx.unit
        band, fold, knot = self.pieces["Band"][0], self.pieces["Fold"][0], self.pieces["Knot"][0]
        self.band_t, self.fold_t = band["size"][0] * u / 2, fold["size"][0] * u / 2
        self.band_r = neck_radius(ctx) + NECK_GAP + self.band_t  # snug: the band's inside just clears the neck
        self.fold_r = self.band_r + FOLD_OUT
        self.band_y, self.band_h = band["cf"]["pos"][1] * u, band["size"][1] * u / 2
        self.fold_y, self.fold_h = fold["cf"]["pos"][1] * u, fold["size"][1] * u / 2
        self.knot_c = mathutils.Vector(ctx.studs(knot["cf"]["pos"])) + mathutils.Vector((0, 0, TAILS_IN))
        kr = knot["size"][0] * u / 2
        self.knot_radii = (kr * 1.3, kr * 1.2, kr * 1.2)
        self.tails = [Tail(ctx, style, self.pieces["TailLong"][0], style.tail_twist[0]),
                      Tail(ctx, style, self.pieces["TailShort"][0], style.tail_twist[1])]

    def body(self, name, material):
        """The band, fold, knot and both tails as one object."""
        st = self.style
        bm = bmesh.new()
        float_layer(bm, "hem")
        _ring(bm, st, self.band_r, self.band_y, self.band_t, self.band_h, 0.0, st.band_wobble)
        _ring(bm, st, self.fold_r, self.fold_y, self.fold_t, self.fold_h, 1.7, st.fold_wobble)
        _knot(bm, st, self.knot_c, self.knot_radii)
        for t in self.tails:
            t.cloth(bm)
        return shade_smooth(to_object(name, bm, material))

    def band_top_path(self):
        """The band's top edge round the neck (for piping), with up vectors."""
        st = self.style
        path, ups = [], []
        for i in range(RING_STEPS):
            th = 2 * math.pi * i / RING_STEPS
            cx, cy, cz = ring_centre(st, self.band_r, self.band_y, th, 0.0)
            h = self.band_h * (1 + st.band_wobble * math.sin(7 * th))
            path.append(mathutils.Vector((cx, cy + h, cz)))
            ups.append(mathutils.Vector((0, 1, 0)))
        return path, ups


def tube(bm, path, side_up, half_a, half_b, closed, steps=8):
    """An elliptical tube along path (Roblox points); side_up gives, per point, the unit direction of the half_b axis;
    half_a runs along tangent x up."""
    n = len(path)
    rows = []
    for i in range(n):
        a = path[(i - 1) % n] if closed else path[max(i - 1, 0)]
        b = path[(i + 1) % n] if closed else path[min(i + 1, n - 1)]
        t = (b - a).normalized()
        up = side_up[i]
        side = t.cross(up).normalized()
        rows.append([bm.verts.new(path[i] + side * (half_a * math.cos(2 * math.pi * k / steps))
                                  + up * (half_b * math.sin(2 * math.pi * k / steps))) for k in range(steps)])
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for k in range(steps):
            k2 = (k + 1) % steps
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k2], rows[i][k2]))
    if not closed:
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
