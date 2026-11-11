"""Throwaway sample item (proves the pipeline): vip_crescent_pin as one bevelled mesh built straight from its reference
pieces. Real items model their own detail instead; this shows the module contract."""
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

ITEM_ID = "vip_crescent_pin"
MESH_NAME = "CrescentPin"
BEVEL_FRACTION = 0.25  # a bevel is this fraction of a piece's thinnest side


def build(ctx):
    parts = []
    for i, p in enumerate(ctx.worn_pieces()):
        size = ctx.studs(p["size"])
        name = "P%d" % i
        if p["shape"] == "Cylinder":
            obj = geometry.cylinder(name, size[1] / 2, size[0], axis="X", bevel_width=min(size) * BEVEL_FRACTION)
        elif p["shape"] == "Ball":
            obj = geometry.sphere(name, size[0] / 2)
        else:
            obj = geometry.bevelled_box(name, size, min(size) * BEVEL_FRACTION)
        obj.data.materials.append(ctx.material(p["finish"]))
        obj.matrix_world = ctx.piece_matrix(p)
        parts.append(obj)
    mesh = geometry.join(MESH_NAME, parts)
    geometry.smooth(mesh)
    # all four maps, to prove the bakes; a real item asks only for what its look needs (default: colour)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, MAP_METALNESS))]
