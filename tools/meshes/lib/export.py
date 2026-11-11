"""FBX export (one mesh per file), the re-import check, and the manifest and batch-list files.

Roblox puts an uploaded MeshPart's origin at its box centre, so a manifest records each mesh's box size and centre in
the item's frame and units; the game places the MeshPart there. Roblox -> Blender -> FBX axes: (x, y, z) -> (x, -z, y)
-> (x, y, z) with Blender's default FBX axes (forward -Z, up Y). File coordinates are studs: one Blender unit, one FBX
unit (no unit scaling).
"""
import json
import os
import re

import bpy

from . import bake, frames, geometry
from . import ctx as ctxmod

FBX_AXIS_FORWARD = "-Z"
FBX_AXIS_UP = "Y"
FBX_SCALE = 1.0
CHECK_TOLERANCE = 1e-3  # studs, the re-import box check
# Names the user's upload must never trip a safety classifier with (decision: plain object names only). A name that
# contains one is refused. Extend when a name is rejected.
BANNED_WORDS = ("soju", "beer", "wine", "liquor", "alcohol", "drunk", "tipsy", "drug", "blood", "kill", "gun",
                "knife", "weapon", "sword", "bomb", "sexy", "nude")
NAME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9]*$")
MANIFEST = "manifest.json"
UPLOAD_MESH = "Mesh"
UPLOAD_IMAGE = "Image"


def check_name(name):
    assert NAME_RE.match(name), "object name %r must be plain CamelCase letters and digits" % name
    low = name.lower()
    for w in BANNED_WORDS:
        assert w not in low, "object name %r contains %r" % (name, w)


def _fbx_kwargs():
    return dict(use_selection=True, object_types={"MESH"}, axis_forward=FBX_AXIS_FORWARD, axis_up=FBX_AXIS_UP,
                global_scale=FBX_SCALE, apply_unit_scale=False, apply_scale_options="FBX_SCALE_NONE",
                use_mesh_modifiers=True, mesh_smooth_type="OFF", use_triangles=True, add_leaf_bones=False,
                bake_anim=False, path_mode="STRIP")


def export_fbx(obj, path):
    """Writes the one object to an FBX, its transform applied, without materials."""
    geometry.apply_modifiers(obj)
    geometry.bake_transform(obj)
    mats = list(obj.data.materials)
    obj.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(filepath=path, **_fbx_kwargs())
    for m in mats:
        obj.data.materials.append(m)


def reimport_box(path):
    """(lo, hi) in the Roblox frame, studs, of the FBX read back with the same axes."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, axis_forward=FBX_AXIS_FORWARD, axis_up=FBX_AXIS_UP, global_scale=FBX_SCALE)
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    lo, hi = frames.bbox_roblox(new)
    for o in [o for o in bpy.data.objects if o not in before]:
        bpy.data.objects.remove(o)
    return lo, hi


def export_item(ctx, objs, maps_by_obj, directory, size_px):
    """Exports every textured and glow mesh; returns the item's manifest (a dict, also written as manifest.json)."""
    meshes = []
    for obj in objs:
        kind = obj["kind"]
        if kind == ctxmod.KIND_PARTS:
            continue
        check_name(obj.name)
        lo, hi = frames.bbox_roblox([obj])
        tris = geometry.tri_count([obj])
        fbx = os.path.join(directory, obj.name + ".fbx")
        export_fbx(obj, fbx)
        r_lo, r_hi = reimport_box(fbx)
        err = max(max(abs(a - b) for a, b in zip(r_lo, lo)), max(abs(a - b) for a, b in zip(r_hi, hi)))
        entry = {
            "name": obj.name,
            "kind": kind,
            "file": os.path.basename(fbx),
            "maps": {k: os.path.basename(p) for k, p in maps_by_obj.get(obj.name, {}).items()},
            "triangles": tris,
            "box_size": [(h - l) / ctx.unit for l, h in zip(lo, hi)],
            "box_centre": [(h + l) / 2 / ctx.unit for l, h in zip(lo, hi)],
            "reimport_error_studs": err,
        }
        if kind == ctxmod.KIND_GLOW:
            entry["glow_finish"] = obj["glow_finish"]
        entry["reimport_ok"] = err <= CHECK_TOLERANCE
        meshes.append(entry)
    manifest = {"item": ctx.id, "unit_studs": ctx.unit, "unit_part": ctx.frame["unit"]["part"],
                "unit_axis": ctx.frame["unit"]["axis"], "texture_px": size_px, "meshes": meshes}
    with open(os.path.join(directory, MANIFEST), "w") as f:
        json.dump(manifest, f, indent=2)
    return manifest


# ---------------------------------------------------------------- batch list and ids

def upload_rows(out_root):
    """One row per file the user uploads, from every manifest under out_root: (upload name, kind, file, item id)."""
    rows = []
    for item in sorted(os.listdir(out_root)):
        path = os.path.join(out_root, item, MANIFEST)
        if not os.path.isfile(path):
            continue
        m = json.load(open(path))
        for mesh in m["meshes"]:
            rows.append((mesh["name"], UPLOAD_MESH, os.path.join(item, mesh["file"]), m["item"]))
            for png in mesh["maps"].values():
                rows.append((os.path.splitext(png)[0], UPLOAD_IMAGE, os.path.join(item, png), m["item"]))
    return rows


def write_batch(out_root, ids_path):
    """Writes upload_list.tsv and upload_list.md (the id column blank for the user to fill) under out_root, and adds
    every upload name to ids_path (a JSON object name -> id, null until filled; filled ids are kept)."""
    rows = upload_rows(out_root)
    head = ("upload name", "type", "file", "item", "id")
    with open(os.path.join(out_root, "upload_list.tsv"), "w") as f:
        f.write("\t".join(head) + "\n")
        for r in rows:
            f.write("\t".join(r) + "\t\n")
    with open(os.path.join(out_root, "upload_list.md"), "w") as f:
        f.write("| " + " | ".join(head) + " |\n|" + "---|" * len(head) + "\n")
        for r in rows:
            f.write("| " + " | ".join(r) + " |  |\n")
    ids = json.load(open(ids_path)) if os.path.isfile(ids_path) else {}
    for r in rows:
        ids.setdefault(r[0], None)
    with open(ids_path, "w") as f:
        json.dump(dict(sorted(ids.items())), f, indent=2)
        f.write("\n")
    return rows
