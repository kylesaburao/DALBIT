"""Colour and shader helpers for m4's family (the stews, their plates, the scrap dish, the spill), on top of the cup
kit's node helpers (items/_cup_kit.py: coords, noise, remap, math_op, height, shift, mottle, speckle, crackle, bump,
roughness), which every module here uses for patterns, tone shifts and relief. Colours are the dump's finishes
(ctx.finishes), blended and toned here, never typed.

Every material is new (never ctx.material's cached one) with Metallic 0 unless asked, and patterns are in object
space, so the same code gives the same maps in every item and run.

    rgb(ctx, finish) / blend(a, b, t) / tone(c, k) / saturate(c, k)   sRGB 0-255 colours from the dump's finishes
    new(name, colour, rough, metal=0)       a fresh Principled material of that colour
    mix(mat, fac, a, b)                     colour b over a by fac (sockets or colours)
    base(mat, sock)                         a socket into Base Color
    cells(mat, freq, out, feature)          a Voronoi output, cells about 1/freq studs
    wave(mat, freq, kind, stretch)          a Wave texture's Fac
    see_through(mat, finish)                renders show the finish's Transparency (the runtime gives it the MeshPart)
"""
import colorsys

import bpy

from items import _cup_kit as cup
from lib import materials

UNIT = 1.0  # the table dump is in studs: cup-kit helpers take this as their unit
RGB_MAX = 255.0


def rgb(ctx, finish):
    """A dump finish's colour, sRGB 0-255."""
    return tuple(ctx.finishes[finish]["rgb"])


def blend(a, b, t):
    """a toward b by t (0..1), sRGB, as Kit's {Base, Toward, Mix} blends."""
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def tone(c, k):
    """A colour's value scaled by k (darker below 1), clamped."""
    return tuple(min(max(x * k, 0.0), RGB_MAX) for x in c)


def saturate(c, k):
    """A colour's saturation scaled by k (richer above 1), hue and value kept."""
    h, s, v = colorsys.rgb_to_hsv(*(x / RGB_MAX for x in c))
    return tuple(x * RGB_MAX for x in colorsys.hsv_to_rgb(h, min(s * k, 1.0), v))


def lin(c):
    return materials.linear_rgba(c)


def new(name, colour, rough, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = materials.principled(mat)
    b.inputs["Base Color"].default_value = lin(colour)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["IOR"].default_value = materials.GLASS_IOR
    return mat


def _feed(mat, value, target):
    if hasattr(value, "is_output"):
        mat.node_tree.links.new(value, target)
    elif isinstance(value, tuple):
        target.default_value = lin(value)
    else:
        target.default_value = value


def mix(mat, fac, a, b):
    """Colour b over a by fac (0 gives a, 1 gives b); each a socket or an sRGB colour."""
    m = mat.node_tree.nodes.new("ShaderNodeMix")
    m.data_type = "RGBA"
    _feed(mat, fac, m.inputs["Factor"])
    _feed(mat, a, m.inputs["A"])
    _feed(mat, b, m.inputs["B"])
    return m.outputs["Result"]


def base(mat, sock):
    _feed(mat, sock, materials.principled(mat).inputs["Base Color"])


def cells(mat, freq, out="Distance", feature="F1", stretch=(1.0, 1.0, 1.0)):
    v = mat.node_tree.nodes.new("ShaderNodeTexVoronoi")
    v.feature = feature
    v.inputs["Scale"].default_value = 1.0  # cup.coords sets the frequency
    mat.node_tree.links.new(cup.coords(mat, UNIT, freq, stretch), v.inputs["Vector"])
    return v.outputs[out]


def wave(mat, freq, kind="RINGS", stretch=(1.0, 1.0, 1.0), distortion=0.0, detail=2.0):
    w = mat.node_tree.nodes.new("ShaderNodeTexWave")
    w.wave_type = kind
    w.inputs["Scale"].default_value = 1.0
    w.inputs["Distortion"].default_value = distortion
    w.inputs["Detail"].default_value = detail
    mat.node_tree.links.new(cup.coords(mat, UNIT, freq, stretch), w.inputs["Vector"])
    return w.outputs["Fac"]


def see_through(mat, finish):
    """Renders show a mesh at the Transparency its finish gives the MeshPart at run time (the bake ignores it)."""
    t = finish.get("transparency", 0.0)
    if t > 0:
        materials.principled(mat).inputs["Alpha"].default_value = 1.0 - t
        mat.surface_render_method = "BLENDED"
