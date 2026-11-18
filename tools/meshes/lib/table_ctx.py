"""The context a table item's build(ctx) receives (tools/meshes/README.md "Table items"): the item's dumped spec (every
stage and its parts pieces, from `tablemeshes dump`), and the tags that say what each mesh is at run time.

The table dump is in studs (unit 1) in the model's WorldPivot frame (the foot centre, Roblox axes: x right, y up, z
back). A module models in that frame in Blender axes (lib/frames.py), builds every stage once, and tags each object with
the stages it shows in, so a mesh unchanged across stages (the bowl, the glass body) is one upload."""
import math

import mathutils

from . import frames, materials

ROLE_SOLID = "solid"  # textured; only a stage swap changes it
# Meat, per side (FoodSide 1|2), named for FoodTone.part's roles (FoodRole): tone and fat are an exact partition of one
# side's surface, each tinted live with SurfaceAppearance.Color; sear is an alpha-cut overlay whose Transparency the
# runtime fades. The cut face is a solid mesh (untinted).
ROLE_TONE = "tone"  # the lean, tinted with the side's ramp colour
ROLE_FAT = "fat"  # the fat, tinted with lerp(Fat, tone, pull)
ROLE_SEAR = "sear"  # sear and grill marks, sideTone lerped to Sear.Color, faded in
ROLE_LIQUID = "liquid"  # untextured, in the Liquid piece's frame (height along +X); FoodDrinks.setFill scales it
ROLE_RIDER = "rider"  # textured, rides the liquid's top (Foam): in the Liquid's frame rotation, setFill moves it
ROLE_GLOW = "glow"  # untextured; the game colours it from `finish` at run time
ROLE_PARTS = "parts"  # not exported; drawn in renders only
ROLES = (ROLE_SOLID, ROLE_TONE, ROLE_FAT, ROLE_SEAR, ROLE_LIQUID, ROLE_RIDER, ROLE_GLOW, ROLE_PARTS)
TEXTURED_ROLES = (ROLE_SOLID, ROLE_TONE, ROLE_FAT, ROLE_SEAR, ROLE_RIDER)
SIDED_ROLES = (ROLE_TONE, ROLE_FAT, ROLE_SEAR)  # carry a side (FoodSide 1|2)
LIQUID_FRAME_ROLES = (ROLE_LIQUID, ROLE_RIDER)  # exported in the Liquid piece's frame rotation
SIDES = (1, 2)  # FoodSide: 1 the side down on the grill when placed, 2 the other
LIQUID = "Liquid"  # the part FoodDrinks.setFill drives (FoodModelKit.PART.Liquid)
RESOLVED = "Resolved_"  # the prefix of a stand-in finish name for a piece the dump gives no finish name
ATTR_RELCF = "RelCF"
ATTR_FULLH = "FullH"
ATLAS_PACK = "pack"  # ATLAS_UV: the pipeline packs every atlas mesh's UVs into the item atlas
ATLAS_ITEM = "item"  # ATLAS_UV: the module's UVs are already the final atlas layout

# shared with the cosmetics pipeline: map kinds and how a module asks for them
from .ctx import DEFAULT_MAPS, LIT_MATERIALS, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, MAPS  # noqa: E402,F401


def camel(token):
    """A stage or part token as CamelCase letters and digits ("p6" -> "P6", "sip_2" -> "Sip2")."""
    return "".join(w[:1].upper() + w[1:] for w in str(token).replace("-", "_").split("_") if w)


def roblox_matrix(offset=(0, 0, 0), yaw_deg=0.0, about=(0, 0, 0)):
    """A Roblox item-frame 4x4: a turn of yaw_deg about the vertical line through `about`, then a move by `offset`
    (studs)."""
    a = mathutils.Matrix.Translation(about)
    r = mathutils.Matrix.Rotation(math.radians(yaw_deg), 4, "Y")
    return mathutils.Matrix.Translation(offset) @ a @ r @ a.inverted()


class TableCtx:
    def __init__(self, item_id, specs, name, atlas_uv=ATLAS_PACK):
        self.id = item_id
        self.specs = specs
        self.item = specs["items"][item_id]
        self.name = name  # the module's NAME: the upload prefix of the item's atlas and stage meshes
        self.unit = 1.0  # the table dump is in studs
        self.atlas_uv = atlas_uv
        assert atlas_uv in (ATLAS_PACK, ATLAS_ITEM), atlas_uv
        self.stages = [s["name"] for s in self.item["stages"]]
        assert self.stages, "%s has no stages" % item_id
        assert len(set(self.stages)) == len(self.stages), "%s: duplicate stage names" % item_id
        for s in self.stages:
            assert camel(s).isalnum(), "%s: stage name %r is not plain letters and digits" % (item_id, s)
        self.finishes = dict(specs.get("finishes") or {})  # plus the resolved look of each piece with no finish name
        self.highs = {}
        self.keep = []  # real Parts the runtime keeps: {name, path, show}
        self.tex_size = None
        self.details = ()

    # ---- the dump
    def stage(self, name):
        return next(s for s in self.item["stages"] if s["name"] == name)

    def pieces(self, stage=None):
        """The parts pieces of a stage (default the first), each with `stand` False and `liquid` set (the direct child
        named Liquid), so lib/reference.py draws them."""
        out = []
        for p in self.stage(stage or self.stages[0])["pieces"]:
            q = dict(p)
            q.setdefault("stand", False)
            q.setdefault("fx", None)
            q["liquid"] = p["name"] == LIQUID and not p.get("path")
            if not q.get("finish"):
                # a colour-jittered or tinted food part has no finish name: its resolved look stands in
                r = q["resolved"]
                q["finish"] = RESOLVED + "%s_%s_%g_%g" % (r["material"], "_".join(str(round(c)) for c in r["rgb"]),
                                                        r.get("transparency", 0), r.get("reflectance", 0))
                self.finishes.setdefault(q["finish"], r)
            out.append(q)
        return out

    def piece(self, name, stage=None, path=()):
        """The first piece called `name` under the nested model `path` (a list of model names, [] the root)."""
        for p in self.pieces(stage):
            if p["name"] == name and list(p.get("path") or ()) == list(path):
                return p
        raise KeyError("%s: no piece %s at %s in stage %s" % (self.id, name, "/".join(path), stage or self.stages[0]))

    def find(self, name, stage=None):
        """Every piece called `name` in a stage, at any path."""
        return [p for p in self.pieces(stage) if p["name"] == name]

    def finish_names(self):
        return sorted({p["finish"] for s in self.stages for p in self.pieces(s)})

    def is_lit(self, piece):
        return bool(piece.get("fx")) or piece["resolved"]["material"] in LIT_MATERIALS

    def models(self):
        """The nested models' WorldPivots in the item frame, {path joined by "/": cf}, from the dump."""
        return self.item.get("models") or {}

    def tones(self):
        """The FoodTone ramp the dump carries (top-level `tones`)."""
        return self.specs.get("tones")

    @property
    def values(self):
        """The dump's resolved Kit values (Kit.Food.Models, Eat, Pour, Stew, Table)."""
        return self.specs.get("values") or {}

    def meat_class(self):
        return self.item.get("class")

    # ---- units and frames
    def studs(self, v):
        return v

    def piece_matrix(self, piece):
        return frames.world_matrix(piece["cf"], 1.0)

    def liquid_piece(self, stage=None):
        """The Liquid piece of the stage, else of the first stage that has one, or None."""
        for s in ([stage] if stage else []) + self.stages:
            for p in self.pieces(s):
                if p["liquid"]:
                    return p
        return None

    def liquid_frame(self):
        """(cf, full height) of the Liquid at full fill: its RelCF and FullH attributes when the dump has them, else
        its own cf and size X. cf is a Roblox 4x4 (studs) whose +X is the liquid's height axis."""
        p = self.liquid_piece()
        assert p is not None, "%s has no Liquid piece" % self.id
        attrs = p.get("attrs") or {}
        cf = attrs.get(ATTR_RELCF) or p["cf"]
        return frames.cf_matrix(cf, 1.0), attrs.get(ATTR_FULLH, p["size"][0])

    # ---- materials and names
    def material(self, finish_name):
        return materials.for_finish(finish_name, {"finishes": self.finishes})

    def mesh_name(self, *tokens):
        """NAME followed by each token in CamelCase: mesh_name("Food", "p6") -> "<NAME>FoodP6"."""
        return self.name + "".join(camel(t) for t in tokens)

    # ---- tags
    def tag(self, obj, role, stages=None, maps=None, uniform=None, side=None, model=None, part=None,
            alpha=False, finish=None, own_maps=False, vessel=False):
        """Marks a mesh object for the table pipeline.

        role: ROLE_*. stages: the stage names it shows in (default every stage; [] a base built, hashed and exported in
        the item's axes but shown only through its ctx.copy placements, so it stays the same upload as another
        item's: a meat plate's pieces, each at its own Piece pivot, are the meat_* meshes). model: the nested Model it
        sits in at run time ("Chopsticks", "Piece3"; None the item's root). part: the runtime part name the game looks
        it up by (Liquid and the riders such as Foam; default the upload name).
        Textured roles: maps to bake (default colour), uniform {roughness|metalness: value} for a one-value map (a
        shared swatch), alpha=True to bake the colour map's alpha from the material's Alpha input (an overlay),
        own_maps=True to give it its own texture set named after the mesh instead of a place in the item atlas (a
        vessel shared by several items). tone, fat, sear: side 1|2; sear implies alpha.
        vessel=True flags a solid mesh as the vessel of a plate or cup flair slot (a plate, a cup's glass): the mesh a
        worn flair replaces, its food or liquid staying.
        liquid: finish defaults to the Liquid piece's. glow: finish required. A liquid or rider tagged with a stage
        subset is that stage's own mesh (its own box, cf and full height), for a flared vessel whose one liquid shape
        would poke through the wall as the level falls. A textured mesh may name a finish too: the runtime gives the
        MeshPart that finish's Transparency (a see-through glass body)."""
        assert role in ROLES, role
        st = list(stages) if stages is not None else list(self.stages)
        assert (st or stages is not None) and all(s in self.stages for s in st), "%s: stages %r not in %r" % (
            obj.name, st, self.stages)
        obj["role"] = role
        obj["stages"] = st
        obj["model"] = model or ""
        obj["part"] = part or ""
        obj["vessel"] = bool(vessel)
        assert not vessel or role == ROLE_SOLID, "%s: only a solid mesh is a vessel" % obj.name
        obj["placements"] = []  # extra placements: ctx.copy
        if role in TEXTURED_ROLES:
            obj["maps"] = list(maps or DEFAULT_MAPS)
            assert all(m in MAPS for m in obj["maps"]), obj["maps"]
            uni = dict(uniform or {})
            assert all(m in (MAP_ROUGHNESS, MAP_METALNESS) and m not in obj["maps"] and 0 <= v <= 1
                       for m, v in uni.items()), uni
            obj["uniform"] = uni
            obj["alpha"] = bool(alpha) or role == ROLE_SEAR
            obj["own_maps"] = bool(own_maps)
        else:
            assert not (maps or uniform or alpha or own_maps), "%s: a %s mesh has no maps" % (obj.name, role)
        if role in SIDED_ROLES:
            assert side in SIDES, "%s: a %s mesh names its side (1 or 2)" % (obj.name, role)
            obj["side"] = side
        if role == ROLE_LIQUID:
            assert self.liquid_piece() is not None, "%s: a liquid mesh needs the spec's Liquid piece" % obj.name
            obj["finish"] = finish or self.liquid_piece()["finish"]
            obj["part"] = part or LIQUID
        if role == ROLE_RIDER:
            assert part, "%s: a rider names the part it replaces (Foam)" % obj.name
        if role == ROLE_GLOW:
            assert finish, "%s: a glow mesh names its finish" % obj.name
        if finish:
            assert finish in self.finishes or finish.startswith(RESOLVED), "%s: no finish %s" % (obj.name, finish)
        if finish and role != ROLE_LIQUID:
            # a glow mesh's colour; on a textured mesh, the finish whose Transparency the runtime gives it (the glass)
            obj["finish"] = finish
        return obj

    def copy(self, obj, matrix, stages=None, model=None):
        """Shows the tagged mesh a second time, moved by `matrix` (a Roblox item-frame 4x4, roblox_matrix()), in its
        own stages and nested model: one upload placed several times (a meat plate's Piece1..Piece4)."""
        assert obj.get("role") in ROLES and obj["role"] not in LIQUID_FRAME_ROLES, "%s: tag it first" % obj.name
        st = list(stages) if stages is not None else list(obj["stages"])
        assert all(s in self.stages for s in st), st
        pl = list(obj["placements"])
        pl.append({"matrix": [list(r) for r in matrix], "stages": st, "model": model or ""})
        obj["placements"] = pl
        return obj

    def keep_part(self, name, path=(), show=True):
        """A real Part of the parts version the runtime keeps beside the meshes: the tablet's Screen (shown, the screen
        client draws on it), the Tablet slab the MENU prompt hangs on and the tray's Board (show=False: kept,
        invisible), a stew's Bubble parts. Renders draw the shown ones from the reference."""
        self.keep.append({"name": name, "path": list(path), "show": bool(show)})

    def high(self, obj, high_obj):
        """A high-detail object the textured mesh's normal map is baked from (hidden from renders)."""
        self.highs[obj.name] = high_obj
        high_obj.hide_render = True
        high_obj.hide_viewport = True
