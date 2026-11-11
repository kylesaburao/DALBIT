"""Finishes as Blender materials, and procedural detail an item script can add on top.

A finish comes from the spec dump ({material, rgb 0-255, transparency, reflectance}); colours are never typed in an
item script. Roblox material names set the surface look through SURFACE below.
"""
import bpy

# Per Roblox material name: (roughness, metallic). Why: Metal and Foil read as bare metal (Foil the brighter,
# mirror-ish leaf); SmoothPlastic is a glossy hard coat; Fabric is fully rough; Glass is smooth and clear (alpha from
# the finish's Transparency); Neon is emissive (handled in make()); the stone-like materials (Slate, Concrete) are
# matte, Marble polished; Wood is satin. Anything not named takes DEFAULT_SURFACE.
SURFACE = {
    "Metal": (0.32, 1.0),
    "Foil": (0.18, 1.0),
    "SmoothPlastic": (0.28, 0.0),
    "Plastic": (0.45, 0.0),
    "Fabric": (0.92, 0.0),
    "Glass": (0.05, 0.0),
    "Neon": (0.5, 0.0),
    "Slate": (0.8, 0.0),
    "Concrete": (0.9, 0.0),
    "Marble": (0.2, 0.0),
    "Wood": (0.55, 0.0),
}
DEFAULT_SURFACE = (0.5, 0.0)
# A finish's Reflectance (0-1) lowers roughness by up to this fraction: a glossier finish is smoother.
REFLECT_SMOOTHING = 0.5
NEON_STRENGTH = 2.0  # emission strength of a Neon finish in renders
GLASS_IOR = 1.45
SRGB_LINEAR_CUT = 0.04045  # the sRGB transfer function's constants


def srgb_to_linear(c):
    c = c / 255.0
    return c / 12.92 if c <= SRGB_LINEAR_CUT else ((c + 0.055) / 1.055) ** 2.4


def linear_rgba(rgb):
    return tuple(srgb_to_linear(c) for c in rgb) + (1.0,)


def principled(mat):
    return mat.node_tree.nodes["Principled BSDF"]


def make(name, finish):
    """A Principled BSDF material for a resolved finish."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = principled(mat)
    rough, metal = SURFACE.get(finish["material"], DEFAULT_SURFACE)
    rough *= 1.0 - REFLECT_SMOOTHING * finish.get("reflectance", 0.0)
    col = linear_rgba(finish["rgb"])
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["IOR"].default_value = GLASS_IOR
    alpha = 1.0 - finish.get("transparency", 0.0)
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        mat.surface_render_method = "BLENDED"
    if finish["material"] == "Neon":
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = NEON_STRENGTH
    mat["roblox_material"] = finish["material"]
    return mat


_cache = {}


def for_finish(finish_name, specs):
    """The material of a named finish, made once per scene (specs is the dump's top-level dict)."""
    mat = _cache.get(finish_name)
    if mat is None or mat.name not in bpy.data.materials:
        mat = make(finish_name, specs["finishes"][finish_name])
        _cache[finish_name] = mat
    return mat


def reset_cache():
    _cache.clear()


# ---------------------------------------------------------------- procedural detail (Cycles bakes it)

def _nodes(mat):
    return mat.node_tree.nodes, mat.node_tree.links


def _bump_into(mat, height_socket, strength, distance):
    nodes, links = _nodes(mat)
    b = principled(mat)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = distance
    links.new(height_socket, bump.inputs["Height"])
    if b.inputs["Normal"].is_linked:
        links.new(b.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    links.new(bump.outputs["Normal"], b.inputs["Normal"])


def _coords(mat, scale):
    """Object-space texture coordinates scaled by (x, y, z): the pattern stays put when the mesh is baked."""
    nodes, links = _nodes(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def noise_bump(mat, scale=40.0, strength=0.15, distance=0.01):
    """A fine noise bump (stone, cast metal, hammered finish)."""
    nodes, links = _nodes(mat)
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = 8.0
    links.new(_coords(mat, (scale,) * 3), n.inputs["Vector"])
    _bump_into(mat, n.outputs["Fac"], strength, distance)


def brushed_metal(mat, scale=60.0, stretch=120.0, strength=0.1, rough_var=0.12):
    """Brushed metal: noise stretched along the brush axis (object X) varies the roughness and the bump."""
    nodes, links = _nodes(mat)
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = 3.0
    links.new(_coords(mat, (scale / stretch, scale, scale)), n.inputs["Vector"])
    b = principled(mat)
    base = b.inputs["Roughness"].default_value
    mr = nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = max(base - rough_var, 0.0)
    mr.inputs["To Max"].default_value = min(base + rough_var, 1.0)
    links.new(n.outputs["Fac"], mr.inputs["Value"])
    links.new(mr.outputs["Result"], b.inputs["Roughness"])
    _bump_into(mat, n.outputs["Fac"], strength, 0.005)


def fabric_weave(mat, scale=120.0, strength=0.3):
    """A woven bump: two crossed ping-pong bands multiplied."""
    nodes, links = _nodes(mat)
    vec = _coords(mat, (scale,) * 3)
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(vec, sep.inputs["Vector"])
    waves = []
    for axis in ("X", "Y"):
        w = nodes.new("ShaderNodeMath")
        w.operation = "PINGPONG"
        w.inputs[1].default_value = 1.0
        links.new(sep.outputs[axis], w.inputs[0])
        waves.append(w)
    m = nodes.new("ShaderNodeMath")
    m.operation = "MULTIPLY"
    links.new(waves[0].outputs[0], m.inputs[0])
    links.new(waves[1].outputs[0], m.inputs[1])
    _bump_into(mat, m.outputs[0], strength, 0.004)


def edge_wear(mat, wear_rgb=(1.0, 1.0, 1.0), amount=0.5, wear_rough=0.25):
    """Brighter, smoother edges: Geometry Pointiness (Cycles) through a ramp mixes a worn colour over the base colour
    and lowers roughness on convex edges. Needs a subdivided or bevelled mesh to show."""
    nodes, links = _nodes(mat)
    b = principled(mat)
    geo = nodes.new("ShaderNodeNewGeometry")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 1.0 - amount
    ramp.color_ramp.elements[1].position = 1.0 - amount + 0.1
    links.new(geo.outputs["Pointiness"], ramp.inputs["Fac"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["B"].default_value = (*wear_rgb, 1.0)
    links.new(ramp.outputs["Color"], mix.inputs["Factor"])
    if b.inputs["Base Color"].is_linked:
        links.new(b.inputs["Base Color"].links[0].from_socket, mix.inputs["A"])
    else:
        mix.inputs["A"].default_value = b.inputs["Base Color"].default_value
    links.new(mix.outputs["Result"], b.inputs["Base Color"])
    rm = nodes.new("ShaderNodeMapRange")
    rm.inputs["To Min"].default_value = b.inputs["Roughness"].default_value
    rm.inputs["To Max"].default_value = wear_rough
    links.new(ramp.outputs["Color"], rm.inputs["Value"])
    links.new(rm.outputs["Result"], b.inputs["Roughness"])
