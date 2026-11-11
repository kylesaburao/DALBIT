"""FBX export (one mesh per file), the re-import check, and the manifest and batch-list files.

Roblox puts an uploaded MeshPart's origin at its box centre, so a manifest records each mesh's box size and centre in
the item's frame and units; the game places the MeshPart there. Roblox -> Blender -> FBX axes: (x, y, z) -> (x, -z, y)
-> (x, y, z) with Blender's default FBX axes (forward -Z, up Y). File coordinates are studs: one Blender unit, one FBX
unit (no unit scaling).
"""
import hashlib
import json
import os
import re
import shutil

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
SHARED = "shared"  # the item column of a swatch: one upload serves every mesh with that value
LIST_TSV = "upload_list.tsv"
LIST_MD = "upload_list.md"
EARLIER_HEADING = "Already uploaded (use the id you already have):"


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


def to_liquid_frame(ctx, obj):
    """Re-frames a liquid mesh (modelled in the item frame) into the spec Liquid piece's own frame: the Roblox-local
    axes of the piece, origin at its centre (so the mesh's box is centred on the origin), in studs."""
    geometry.apply_modifiers(obj)
    geometry.bake_transform(obj)
    cf = frames.cf_matrix(ctx.liquid_piece()["cf"], ctx.unit)
    obj.data.transform(frames.P4 @ cf.inverted() @ frames.P4.inverted())


HASH_DIGITS = 5  # rounding before hashing, so float noise between identical builds doesn't count as a difference


def geometry_hash(obj):
    """A hash of the set of face corners (position and UV), independent of their order. A mesh shared by several items
    (one upload, each item's own maps) must hash the same in each, or one item's maps would sit on another item's UV
    layout; the order may differ between builds, since each item's maps are baked against the same point-to-UV map."""
    me = obj.data
    uv = me.uv_layers.active.data if me.uv_layers.active else None
    corners = []
    for loop in me.loops:
        parts = [round(c, HASH_DIGITS) for c in me.vertices[loop.vertex_index].co]
        if uv is not None:
            parts += [round(c, HASH_DIGITS) for c in uv[loop.index].uv]
        corners.append(tuple(parts))
    return hashlib.sha1(repr(sorted(corners)).encode()).hexdigest()[:16]


def export_item(ctx, objs, maps_by_obj, directory, size_px, swatch_dir):
    """Exports every textured and glow mesh; returns the item's manifest (a dict, also written as manifest.json)."""
    meshes = []
    for obj in objs:
        kind = obj["kind"]
        if kind == ctxmod.KIND_PARTS:
            continue
        check_name(obj.name)
        if kind == ctxmod.KIND_LIQUID:
            to_liquid_frame(ctx, obj)
        lo, hi = frames.bbox_roblox([obj])
        tris = geometry.tri_count([obj])
        ghash = geometry_hash(obj)
        fbx = os.path.join(directory, obj.name + ".fbx")
        export_fbx(obj, fbx)
        r_lo, r_hi = reimport_box(fbx)
        err = max(max(abs(a - b) for a, b in zip(r_lo, lo)), max(abs(a - b) for a, b in zip(r_hi, hi)))
        # per map kind: its upload name, its file (relative to the item folder) and whether the swatch is shared
        maps = {k: {"upload": os.path.splitext(os.path.basename(p))[0], "file": os.path.basename(p), "shared": False}
                for k, p in maps_by_obj.get(obj.name, {}).items()}
        for k, v in (obj.get("uniform") or {}).items():
            name, path = bake.write_swatch(k, v, swatch_dir)
            maps[k] = {"upload": name, "file": os.path.relpath(path, directory), "shared": True, "value": round(
                v * bake.SWATCH_PERCENT) / bake.SWATCH_PERCENT}
        entry = {
            "name": obj.name,
            "kind": kind,
            "file": os.path.basename(fbx),
            "maps": maps,
            "triangles": tris,
            "box_size": [(h - l) / ctx.unit for l, h in zip(lo, hi)],
            "box_centre": [(h + l) / 2 / ctx.unit for l, h in zip(lo, hi)],
            "reimport_error_studs": err,
            "geometry_hash": ghash,
        }
        if kind == ctxmod.KIND_GLOW:
            entry["glow_finish"] = obj["glow_finish"]
        if kind == ctxmod.KIND_LIQUID:
            entry["liquid"] = True
            entry["liquid_finish"] = obj["liquid_finish"]
            entry["frame"] = "Liquid piece local frame (height along +X); box_size is in that frame"
        entry["reimport_ok"] = err <= CHECK_TOLERANCE
        meshes.append(entry)
    manifest = {"item": ctx.id, "unit_studs": ctx.unit, "unit_part": ctx.frame["unit"]["part"],
                "unit_axis": ctx.frame["unit"]["axis"], "texture_px": size_px, "meshes": meshes}
    with open(os.path.join(directory, MANIFEST), "w") as f:
        json.dump(manifest, f, indent=2)
    return manifest


# ---------------------------------------------------------------- batch list and ids

def upload_rows(out_root):
    """One row per file the user uploads, from every manifest under out_root: (upload name, type, file relative to
    out_root, item id). A swatch appears once, its item column "shared"."""
    rows = {}
    hashes = {}
    for item in sorted(os.listdir(out_root)):
        path = os.path.join(out_root, item, MANIFEST)
        if not os.path.isfile(path):
            continue
        m = json.load(open(path))
        for mesh in m["meshes"]:
            first = hashes.setdefault(mesh["name"], (mesh.get("geometry_hash"), m["item"]))
            assert first[0] == mesh.get("geometry_hash"), "shared mesh %s differs between %s and %s (positions or UVs)" % (
                mesh["name"], first[1], m["item"])
            rows.setdefault(mesh["name"], (mesh["name"], UPLOAD_MESH, os.path.join(item, mesh["file"]), m["item"]))
            for mp in mesh["maps"].values():
                rows.setdefault(mp["upload"], (mp["upload"], UPLOAD_IMAGE, os.path.normpath(os.path.join(item, mp["file"])),
                                               SHARED if mp["shared"] else m["item"]))
    return list(rows.values())


def _write_lists(directory, rows, earlier=()):
    """The batch's lists: one row per file to upload, the id column blank. earlier: (upload name, type, item, batch
    folder) rows a previous batch's folder already uploads, listed under their own heading so the user reuses those ids
    and uploads nothing twice."""
    head = ("upload name", "type", "file", "item", "id")
    with open(os.path.join(directory, LIST_TSV), "w") as f:
        f.write("\t".join(head) + "\n")
        for r in rows:
            f.write("\t".join(r) + "\t\n")
    with open(os.path.join(directory, LIST_MD), "w") as f:
        f.write("| " + " | ".join(head) + " |\n|" + "---|" * len(head) + "\n")
        for r in rows:
            f.write("| " + " | ".join(r) + " |  |\n")
        if earlier:
            f.write("\n%s\n\n| upload name | type | item | uploaded with |\n|---|---|---|---|\n" % EARLIER_HEADING)
            for r in earlier:
                f.write("| " + " | ".join(r) + " |\n")


def earlier_names(earlier_dirs):
    """{upload name: batch folder name} from the upload_list.tsv of each earlier batch's upload folder."""
    names = {}
    for d in earlier_dirs or ():
        with open(os.path.join(d, LIST_TSV)) as f:
            next(f)
            for line in f:
                names.setdefault(line.split("\t")[0], os.path.basename(os.path.normpath(d)))
    return names


def write_batch(out_root, ids_path):
    """Writes upload_list.tsv and upload_list.md (the id column blank for the user to fill) under out_root, one list
    for every item exported there, and adds every upload name to ids_path (a JSON object name -> id, null until
    filled; filled ids are kept, so a swatch already filled keeps its id)."""
    rows = upload_rows(out_root)
    _write_lists(out_root, rows)
    ids = json.load(open(ids_path)) if os.path.isfile(ids_path) else {}
    for r in rows:
        ids.setdefault(r[0], None)
    with open(ids_path, "w") as f:
        json.dump(dict(sorted(ids.items())), f, indent=2)
        f.write("\n")
    return rows


def write_upload_folder(out_root, upload_dir, earlier_dirs=()):
    """Copies exactly the files to upload (FBX, PNG) flat into upload_dir, plus the list files (file column = the bare
    file name). Nothing else: no manifests, no renders. A file an earlier batch's folder (earlier_dirs) already uploads,
    such as a shared swatch, is not copied; the list names it as already uploaded."""
    rows = upload_rows(out_root)
    done = earlier_names(earlier_dirs)
    os.makedirs(upload_dir, exist_ok=True)
    flat = []
    earlier = []
    seen = {}
    for name, typ, rel, item in rows:
        if name in done:
            earlier.append((name, typ, item, done[name]))
            continue
        base = os.path.basename(rel)
        assert seen.setdefault(base, rel) == rel, "two different files named %s: %s, %s" % (base, seen[base], rel)
        shutil.copyfile(os.path.join(out_root, rel), os.path.join(upload_dir, base))
        flat.append((name, typ, base, item))
    _write_lists(upload_dir, flat, earlier)
    return flat
