"""Throwaway proof item (not a real item): a shot glass at two stages from the hand fixture (sample_glass), proving
the liquid, rider and glow paths: the glass body (textured, see-through by its finish) in both stages, the drink as a
liquid mesh in the Liquid piece's frame, a foam rider on it while full, and an alpha-cut lacing ring once empty, a lit ring under the foot. The Liquid piece has no finish name (as in the real
dump)."""
from lib.table_ctx import MAP_COLOR, MAP_ROUGHNESS, ROLE_GLOW, ROLE_LIQUID, ROLE_RIDER, ROLE_SOLID
from table import _kit as kit

ITEM_ID = "sample_glass"
NAME = "SampleShotGlass"
GLASS_ROUGHNESS = 0.05
FILL_GAP = 0.003  # studs between the drink and the glass
LACING_H = 0.01  # studs, the lacing ring's height
FLARE = 0.75  # the foot's radius over the rim's: a flared glass, to show the liquid's top as setFill shortens it
GLOW_H = 0.004  # studs, the lit ring under the foot
GLOW = "Food.Models.Finish.Glow"


def build(ctx):
    body = ctx.piece("Body")
    base = ctx.piece("Base")
    r = body["size"][1] / 2
    h = body["cf"]["pos"][1] + body["size"][0] / 2
    wall = r - ctx.piece("Liquid")["size"][1] / 2
    glass, inner = kit.glass(ctx.mesh_name("Body"), r * FLARE, r, h, wall, base["size"][0])
    glass.data.materials.append(ctx.material("Palette.Glass"))
    out = [ctx.tag(glass, ROLE_SOLID, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: GLASS_ROUGHNESS}, finish="Palette.Glass")]
    cf, full_h = ctx.liquid_frame()
    top = cf.translation[1] + full_h / 2
    drink = kit.fill(ctx.mesh_name("Drink"), inner, top, FILL_GAP)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))
    foam_piece = ctx.piece("Foam")
    foam = kit.mound(ctx.mesh_name("Foam"), foam_piece["size"][1] / 2, foam_piece["size"][0], seed=5, bumps=0.3)
    foam.location.z = top
    foam.data.materials.append(ctx.material("Food.Models.Finish.Foam"))
    out.append(ctx.tag(foam, ROLE_RIDER, stages=["fill2", "fill1"], part="Foam"))
    lacing = kit.lathe(ctx.mesh_name("Lacing", "fill0"),
                       [(kit.radius_at(inner, top) - FILL_GAP, top - LACING_H), (kit.radius_at(inner, top) - FILL_GAP, top)])
    mat = ctx.material("Food.Models.Finish.Foam").copy()
    nt = mat.node_tree
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 6.0
    nt.links.new(wave.outputs["Fac"], nt.nodes["Principled BSDF"].inputs["Alpha"])
    mat.surface_render_method = "BLENDED"
    lacing.data.materials.append(mat)
    out.append(ctx.tag(lacing, ROLE_SOLID, stages=["fill0"], alpha=True))
    ring = kit.lathe(ctx.mesh_name("Glow"), [(r * FLARE, 0.0), (r * FLARE, GLOW_H)])
    ring.data.materials.append(ctx.material(GLOW))
    out.append(ctx.tag(ring, ROLE_GLOW, finish=GLOW))
    return out
