"""The context an item script's build(ctx) receives: the item's dumped spec, its unit, and helpers that keep every
value coming from the dump."""
import bpy

from . import frames, materials

KIND_TEXTURED = "textured"  # exported with maps
KIND_GLOW = "glow"  # exported without maps; the game sets its colour or glow at run time
KIND_PARTS = "parts"  # not exported; drawn in renders (a cup's Liquid, a stand)
KINDS = (KIND_TEXTURED, KIND_GLOW, KIND_PARTS)
MAP_COLOR = "color"
MAP_NORMAL = "normal"
MAP_ROUGHNESS = "roughness"
MAP_METALNESS = "metalness"
MAPS = (MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, MAP_METALNESS)
DEFAULT_MAPS = (MAP_COLOR,)
LIT_MATERIALS = ("Neon",)  # a finish with one of these Roblox materials is lit


class Ctx:
    def __init__(self, item_id, specs):
        self.id = item_id
        self.specs = specs
        self.item = specs["items"][item_id]
        self.frame = self.item["frame"]
        self.unit = self.frame["unit"]["studs"]  # studs per item unit
        self.highs = {}  # mesh object name -> a high-detail object its normal map is baked from

    # ---- the dump
    @property
    def pieces(self):
        """Every dumped piece in item units (stand pieces have stand=True)."""
        return self.item["pieces"]

    def worn_pieces(self):
        return [p for p in self.pieces if not p["stand"]]

    def finish_names(self):
        return sorted({p["finish"] for p in self.pieces if not p["stand"]})

    def is_lit(self, piece):
        """A piece the game animates or lights: it has an fx, or its finish is a lit one (Neon)."""
        return bool(piece.get("fx")) or piece["resolved"]["material"] in LIT_MATERIALS

    # ---- units and frames
    def studs(self, v):
        """A length, or a vector, from item units to studs."""
        try:
            return tuple(x * self.unit for x in v)
        except TypeError:
            return v * self.unit

    def piece_matrix(self, piece):
        """A piece's placement in the Blender world (studs); its mesh is in Roblox-local axes."""
        return frames.world_matrix(piece["cf"], self.unit)

    # ---- materials and tags
    def material(self, finish_name):
        return materials.for_finish(finish_name, self.specs)

    def tag(self, obj, kind, maps=None, glow_finish=None, uniform=None):
        """Marks a mesh object for the pipeline. kind: KIND_*. maps (textured only): which maps to bake, default
        colour only; ask for normal, roughness or metalness only when the look needs them. uniform (textured only):
        {map kind: value 0..1} for a roughness or metalness that is one value over the whole mesh: not baked, the
        export points it at a shared swatch PNG uploaded once for every mesh that uses that value. glow_finish (glow
        only): the finish name the game colours it with."""
        assert kind in KINDS, kind
        obj["kind"] = kind
        if kind == KIND_TEXTURED:
            obj["maps"] = list(maps or DEFAULT_MAPS)
            assert all(m in MAPS for m in obj["maps"]), obj["maps"]
            uni = dict(uniform or {})
            assert all(m in (MAP_ROUGHNESS, MAP_METALNESS) and m not in obj["maps"] and 0 <= v <= 1
                       for m, v in uni.items()), uni
            obj["uniform"] = uni
        if kind == KIND_GLOW:
            assert glow_finish, "a glow mesh names its finish"
            obj["glow_finish"] = glow_finish
        return obj

    def high(self, obj, high_obj):
        """Registers a high-detail object the textured mesh's normal map is baked from (hidden from renders)."""
        self.highs[obj.name] = high_obj
        high_obj.hide_render = True
        high_obj.hide_viewport = True
