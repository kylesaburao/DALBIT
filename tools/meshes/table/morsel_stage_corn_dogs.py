"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_stage_corn_dogs): a cut length of corn dog,
built by the dish's own modeller (m3) through table/_morsel.py, one mesh per bite stage, bitten (n - k) / n; gone at
b0.

The bite's cut face is the dog in section as m3 paints its cut ends: the crust material with its Mask read from each
point's distance to the dog's axis (crust at the rim, the batter inside it past a golden blend, the mozzarella core),
not a plain cheese sheet; its edges shade sharp (_morsel.crisp_cut)."""
import importlib

import numpy as np

from . import _morsel, _plated_food

ITEM_ID = "morsel_stage_corn_dogs"
NAME = "CornDogBite"
TEX_SIZE = _morsel.TEX_SIZE
CRUST_MAT = "Crust"  # m3's dish names its crust material NAME + this
RING = 0.1  # the crust-to-batter and batter-to-core blends' width, a share of the dog's radius (a ring of m3's end
# cap's faces, over which its per-point Mask blends)


def _axis_of(ctx, stage):
    """The dog's axis direction after the fit: the parts box's longer plan side (as _morsel.fit_to_box turns it)."""
    box = _morsel.parts_box(ctx, stage)
    lo, hi = np.array(box["min"]), np.array(box["max"])
    return np.array([1.0, 0.0, 0.0]) if hi[0] - lo[0] >= hi[2] - lo[2] else np.array([0.0, 1.0, 0.0])


def _section(crust, centre, axis, r, core, edge):
    """A copy of the crust material whose Mask is the distance from the axis through `centre`: 0 out to edge * r,
    0.5 inside it, 1 inside core * r, each step blended over RING * r."""
    mat = crust.copy()
    nt = mat.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sub = nt.nodes.new("ShaderNodeVectorMath")
    sub.operation = "SUBTRACT"
    nt.links.new(tc.outputs["Object"], sub.inputs[0])
    sub.inputs[1].default_value = tuple(centre)
    across = nt.nodes.new("ShaderNodeVectorMath")
    across.operation = "CROSS_PRODUCT"
    nt.links.new(sub.outputs["Vector"], across.inputs[0])
    across.inputs[1].default_value = tuple(axis)
    dist = nt.nodes.new("ShaderNodeVectorMath")
    dist.operation = "LENGTH"
    nt.links.new(across.outputs["Vector"], dist.inputs[0])
    steps = []
    for share in (edge, core):
        mr = nt.nodes.new("ShaderNodeMapRange")
        nt.links.new(dist.outputs["Value"], mr.inputs["Value"])
        mr.inputs["From Min"].default_value = share * r
        mr.inputs["From Max"].default_value = (share - RING) * r
        mr.inputs["To Min"].default_value = 0.0
        mr.inputs["To Max"].default_value = 0.5
        steps.append(mr.outputs["Result"])
    mask = nt.nodes.new("ShaderNodeMath")
    mask.operation = "ADD"
    nt.links.new(steps[0], mask.inputs[0])
    nt.links.new(steps[1], mask.inputs[1])
    for node in [n for n in nt.nodes if n.type == "ATTRIBUTE" and n.attribute_name == _plated_food.MASK]:
        for link in [lk for lk in nt.links if lk.from_node == node]:
            nt.links.new(mask.outputs["Value"], link.to_socket)
        nt.nodes.remove(node)
    return mat


def build(ctx):
    food = ctx.item["variant"]["item"]
    dish = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food])

    def finish(obj, inside, stage):
        _morsel.crisp_cut(obj, inside)
        crust = [m for m in obj.data.materials if m is not None and m.name.startswith(dish.NAME + CRUST_MAT)][0]
        slot = list(obj.data.materials).index(crust)
        co = np.array([v.co[:] for v in obj.data.vertices])
        idx = sorted({i for p in obj.data.polygons if p.material_index == slot for i in p.vertices})
        lo, hi = co[idx].min(axis=0), co[idx].max(axis=0)
        axis = _axis_of(ctx, stage)
        centre = (lo + hi) / 2  # the axis runs through the crust's middle across and up
        r = (hi[2] - lo[2]) / 2
        section = _section(crust, centre, axis, r, dish.CORE, dish.CRUST)
        for i, m in enumerate(obj.data.materials):
            if m == inside:
                obj.data.materials[i] = section

    return _morsel.plated_stages(ctx, finish=finish)
