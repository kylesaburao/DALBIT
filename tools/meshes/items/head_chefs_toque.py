"""CHEF'S TOQUE (HEAD): a short starched-white toque, one mesh, ChefsToque (colour map and a baked cotton-weave normal
map; uniform roughness and metalness). A plain headband with a rolled hem and a stitched line, a wall that flares a little over it carrying
sixteen starched box pleats (a flat panel, a raised rib with sloping sides), and a puffed top that overhangs the
pleats with soft gathers across its crown. Hollow, with the inside wall at the head's radius. Band, wall, pleat
and puff sizes come from the dumped pieces.

Modelled in item units (the head's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
import math

from items import _hat_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

MESH_NAME = "ChefsToque"
TOQUE_ROUGHNESS = 0.7  # starched cloth is matte; the dumped finish (SmoothPlastic) would read as glossy plastic
HEAD_R = 0.5  # the head's radius: the inside of the toque's wall
PLEATS = 16
PLEAT_SAMPLES = (0.0, 0.25, 0.33, 0.41, 0.5, 0.59, 0.67, 0.75)  # across one pleat, as a fraction of its width
RIB_HALF = 0.09  # the rib's half-width as a fraction of a pleat (flat top), and its sloping flank beyond it
RIB_FLANK = 0.13
STARCH_FOLD = 0.004  # the soft fold across the flat panels
GATHERS = 10  # soft gathers across the puff's crown
GATHER_DEPTH = 0.01
PUFF_SPLIT = 0.5  # where the puff's lip turns up from the pleats
# cotton plain weave: three crossed families (one per axis, so every face of the round toque crosses two) of object-space bands (studs), baked to the normal map and shading the
# colour a touch; a broad starch tone varies the white's value
WEAVE_SCALE, WEAVE_SHADE, WEAVE_BUMP, WEAVE_DIST = 22.0, 0.025, 0.25, 0.003
STARCH_SCALE, STARCH_AMOUNT = 3.0, 0.035

DETAILS = (
    ("pleats and puff", (0.0, 0.15, -0.55), 0.8, 8, 12),
    ("band and hem", (0.35, -0.08, -0.4), 0.45, -40, 10),
    ("crown top", (0.0, 0.4, 0.0), 0.8, 30, 55),
    ("inside", (0.0, 0.05, 0.0), 1.0, 20, -55),
)


def build(ctx):
    pcs = kit.pieces_by_name(ctx)
    band, wall, pleat, puff = pcs["Band"][0], pcs["Wall"][0], pcs["Pleat"][0], pcs["Puff"]
    band_r = band["cf"]["pos"][0] + band["size"][0] / 2  # the band's outer radius (a block's x position and thickness)
    band_y, band_h = band["cf"]["pos"][1], band["size"][1]
    y_bottom, y_band_top = band_y - band_h / 2, band_y + band_h / 2
    wall_r = wall["cf"]["pos"][0] + wall["size"][0] / 2
    wall_y0 = wall["cf"]["pos"][1] - wall["size"][1] / 2
    wall_y1 = wall["cf"]["pos"][1] + wall["size"][1] / 2
    rib_out = pleat["cf"]["pos"][0] + pleat["size"][0] / 2 - wall_r  # how far a rib stands proud of the wall
    slabs = sorted((p["cf"]["pos"][1] - p["size"][0] / 2, p["cf"]["pos"][1] + p["size"][0] / 2, p["size"][1] / 2)
                   for p in puff)  # (bottom y, top y, radius) of each puff slab
    puff_r = slabs[0][2]  # the widest, lowest slab: the overhang
    puff_y0, y_top = slabs[0][0], slabs[-1][1]
    top_r = slabs[-1][2]
    mid_r = slabs[1][2]

    cloth = ctx.material(band["finish"])
    for direction in ("X", "Y", "Z"):
        w = kit.bands(cloth, WEAVE_SCALE, direction=direction, distortion=0.4, detail=1.0)
        kit.shade_by(cloth, w, WEAVE_SHADE)
        kit.bump(cloth, w, WEAVE_BUMP, WEAVE_DIST)
    kit.vary_value(cloth, STARCH_SCALE, STARCH_AMOUNT, sat=0.15)
    mb = kit.MB()

    # ---- outer profile, bottom up: rolled hem, band with a stitched ridge, the fold where the wall starts, the
    # flaring wall, the puff's overhanging lip and shoulder, then the crown with a gathered dimple
    hem = 0.012
    outer = [(HEAD_R, y_bottom), (band_r - 0.02, y_bottom - 0.002), (band_r - 0.004, y_bottom + hem * 0.6),
             (band_r, y_bottom + hem * 1.6), (band_r + 0.002, y_bottom + 0.04), (band_r, y_bottom + 0.05),
             (band_r, y_band_top - 0.03), (band_r + 0.006, y_band_top - 0.012), (wall_r - 0.006, y_band_top),
             (wall_r, wall_y0 + 0.02)]
    wall_rows = [(wall_r, wall_y0 + (wall_y1 - wall_y0) * k / 9) for k in range(1, 10)]
    lip = [(wall_r + 0.006, puff_y0 + 0.002), (puff_r - 0.03, puff_y0 + 0.006), (puff_r, puff_y0 + 0.022),
           (puff_r + 0.002, (slabs[0][1] + puff_y0) / 2 + 0.01), (puff_r - 0.015, slabs[0][1] + 0.014),
           (mid_r + 0.025, slabs[1][1] - 0.004), (mid_r - 0.03, slabs[1][1] + 0.016),
           (top_r + 0.04, y_top - 0.006), (top_r * 0.72, y_top + 0.001), (top_r * 0.4, y_top - 0.004),
           (top_r * 0.12, y_top - 0.014), (0.0, y_top - 0.02)]
    outer = outer + wall_rows + lip
    inner_r = HEAD_R
    ceil = y_top - 0.03
    inner = [(0.0, ceil - 0.004), (top_r * 0.6, ceil), (mid_r - 0.02, ceil - 0.012), (inner_r, ceil - 0.06),
             (inner_r, y_bottom + 0.03), (inner_r - 0.002, y_bottom + 0.01)]
    profile = inner + outer
    n_in = len(inner)
    wall_lo, wall_hi = n_in + 8, n_in + 18  # rows the pleats shape: the wall's start through its end

    def pleat_shape(u):
        d = abs(u - 0.5)
        if d <= RIB_HALF:
            return 1.0
        return kit.smoothstep(1.0 - (d - RIB_HALF) / RIB_FLANK)

    def mod(k, r, h, theta):
        u = (theta * PLEATS / (2 * math.pi)) % 1.0
        r2, h2 = r, h
        if wall_lo <= k <= wall_hi:
            t = (h - wall_y0) / (wall_y1 - wall_y0)
            fade = math.sin(math.pi * max(0.0, min(1.0, t))) ** 0.45
            r2 = r + rib_out * pleat_shape(u) * fade + STARCH_FOLD * math.cos(2 * math.pi * u) * fade
        elif k >= n_in + len(outer) - 6 and r > 0.05:
            h2 = h + GATHER_DEPTH * math.sin(GATHERS * theta) * min(1.0, r / top_r)
        return r2, h2

    thetas = []
    for i in range(PLEATS):
        thetas += [2 * math.pi * (i + f - 0.5) / PLEATS for f in PLEAT_SAMPLES]  # a rib (f = 0.5) at each multiple of a pleat's angle
    kit.revolve(mb, profile, thetas, mat=0, mod=mod)
    obj = kit.to_object(ctx, MESH_NAME, mb, [cloth])
    bsdf = cloth.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = TOQUE_ROUGHNESS
    return [ctx.tag(obj, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL), uniform={MAP_ROUGHNESS: TOQUE_ROUGHNESS,
                                                 MAP_METALNESS: bsdf.inputs["Metallic"].default_value})]
