"""A table item's export: one FBX per unique mesh in the mesh's own frame (origin at its box centre; axes the item's,
or the Liquid piece's for a liquid or rider), and manifest.json listing the meshes once and, per stage, where each is
shown (docs/detail-notes/72/mesh-contract.md is the schema). The batch list, the upload folder and the ids file are
lib/export.py's, unchanged: they read the manifest's `meshes`.
"""
import hashlib
import json
import os

import mathutils

from . import bake, export, frames, geometry
from . import table_ctx as tc

SCHEMA = 1
DIGITS = 5  # rounding of the manifest's lengths and rotations
IDENTITY3 = mathutils.Matrix.Identity(3)


def _r(v):
    return [round(float(x), DIGITS) + 0.0 for x in v]


def _rot(m3):
    return [_r(row) for row in m3]


def frame_rot(ctx, obj):
    """The mesh frame's rotation in the item frame (Roblox axes): the Liquid's for a liquid or rider (+X up its
    height, so FoodDrinks.setFill's local-X moves work), else none."""
    if obj["role"] in tc.LIQUID_FRAME_ROLES:
        return ctx.liquid_frame()[0].to_3x3()
    return IDENTITY3.copy()


def to_frame(obj, rot):
    """Moves the object's vertices into its own frame, origin at the box centre; returns (centre in the item frame,
    box size in the mesh frame), studs."""
    geometry.apply_modifiers(obj)
    geometry.bake_transform(obj)
    to_f = frames.P4 @ rot.transposed().to_4x4() @ frames.P4.inverted()  # Blender world -> Blender in frame axes
    obj.data.transform(to_f)
    lo, hi = frames.bbox_roblox([obj])
    centre_f = (lo + hi) / 2
    obj.data.transform(mathutils.Matrix.Translation(-(frames.P @ centre_f)))
    return rot @ centre_f, hi - lo


def shape_hash(obj):
    """A hash of the mesh's corner positions in its own frame, UVs left out: two meshes with the same shape are the
    same upload whatever their atlas islands."""
    me = obj.data
    corners = sorted(tuple(round(c, export.HASH_DIGITS) for c in me.vertices[lp.vertex_index].co) for lp in me.loops)
    return hashlib.sha1(repr(corners).encode()).hexdigest()[:16]


def _maps_entry(obj, atlas_paths, own_paths, swatch_dir, directory):
    maps = {}
    src = own_paths if obj["own_maps"] else atlas_paths
    for k in obj["maps"]:
        p = src[k]
        maps[k] = {"upload": os.path.splitext(os.path.basename(p))[0], "file": os.path.basename(p), "shared": False}
    for k, v in obj["uniform"].items():
        name, path = bake.write_swatch(k, v, swatch_dir)
        maps[k] = {"upload": name, "file": os.path.relpath(path, directory), "shared": True,
                   "value": round(v * bake.SWATCH_PERCENT) / bake.SWATCH_PERCENT}
    return maps


def _placements(obj):
    first = {"matrix": mathutils.Matrix.Identity(4), "stages": list(obj["stages"]), "model": obj["model"]}
    rest = [{"matrix": mathutils.Matrix(p["matrix"]), "stages": list(p["stages"]), "model": p["model"]}
            for p in obj["placements"]]
    return [first] + rest


def export_item(ctx, objs, atlas_paths, own_paths, directory, size_px, swatch_dir):
    """Exports every non-parts mesh; returns the manifest (also written as manifest.json). atlas_paths: {kind: png}
    of the item atlas; own_paths: {mesh name: {kind: png}} of own_maps meshes."""
    meshes, poses, hashes = [], {}, {}
    for obj in objs:
        role = obj["role"]
        if role == tc.ROLE_PARTS:
            continue
        export.check_name(obj.name)
        rot = frame_rot(ctx, obj)
        centre, size = to_frame(obj, rot)
        ghash = export.geometry_hash(obj)
        shash = (shape_hash(obj), role, obj.get("side"))  # a side's tint is its own upload whatever its shape
        assert shash not in hashes, ("%s: %s and %s are the same shape: build it once and tag it with both stages, "
                                     "or ctx.copy it" % (ctx.id, hashes.get(shash), obj.name))
        hashes[shash] = obj.name
        fbx = os.path.join(directory, obj.name + ".fbx")
        tris = geometry.tri_count([obj])
        export.export_fbx(obj, fbx)
        r_lo, r_hi = export.reimport_box(fbx)
        err = max(max(abs(a + s / 2) for a, s in zip(r_lo, size)), max(abs(b - s / 2) for b, s in zip(r_hi, size)))
        entry = {"name": obj.name, "role": role, "file": os.path.basename(fbx),
                 "maps": _maps_entry(obj, atlas_paths, own_paths.get(obj.name, {}), swatch_dir, directory)
                 if role in tc.TEXTURED_ROLES else {},
                 "size": _r(size), "rot": _rot(rot), "triangles": tris, "geometry_hash": ghash,
                 "reimport_error_studs": err, "reimport_ok": err <= export.CHECK_TOLERANCE}
        if role in tc.TEXTURED_ROLES and obj["alpha"]:
            entry["alpha"] = True
        if role in tc.SIDED_ROLES:
            entry["side"] = obj["side"]
        if obj["vessel"]:
            entry["vessel"] = True
        if obj.get("finish"):
            # a finish with no Kit name (a liquid's) is null; look always carries the resolved finish
            entry["finish"] = None if obj["finish"].startswith(tc.RESOLVED) else obj["finish"]
            entry["look"] = dict(ctx.finishes[obj["finish"]])
        if obj["part"]:
            entry["part"] = obj["part"]
        if role == tc.ROLE_LIQUID:
            entry["full_h"] = round(size[0], DIGITS)
        meshes.append(entry)
        poses[obj.name] = (centre, rot, _placements(obj))
    stages = []
    for s in ctx.item["stages"]:
        show = []
        for m in meshes:
            centre, rot, pls = poses[m["name"]]
            for pl in pls:
                if s["name"] not in pl["stages"]:
                    continue
                t = pl["matrix"]
                inst = {"mesh": m["name"], "cf": {"pos": _r(t @ centre), "rot": _rot(t.to_3x3() @ rot)}}
                if pl["model"]:
                    inst["model"] = pl["model"]
                show.append(inst)
        stages.append({"name": s["name"], "driver": s.get("driver"), "value": s.get("value"), "show": show})
    names = [m["name"] for m in meshes] + [mp["upload"] for m in meshes for mp in m["maps"].values() if not mp["shared"]]
    for n in names:
        export.check_name(n)
    manifest = {
        "schema": SCHEMA,
        "item": ctx.id,
        "recipe": ctx.item.get("recipe"),
        "select": ctx.item.get("select"),
        "variant": ctx.item.get("variant"),
        "constructor": ctx.item.get("constructor"),
        "name": ctx.name,
        "texture_px": size_px,
        "atlas": {k: {"upload": os.path.splitext(os.path.basename(p))[0], "file": os.path.basename(p)}
                  for k, p in atlas_paths.items()},
        "meshes": meshes,
        "stages": stages,
        "models": ctx.models(),
        "keep": ctx.keep,
    }
    with open(os.path.join(directory, export.MANIFEST), "w") as f:
        json.dump(manifest, f, indent=2)
    return manifest
