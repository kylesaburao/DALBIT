"""Driver: renders and exports the table's items (food, drinks, tableware) with their consumption stages. Run inside
Blender (tools/meshes/README.md "Table items"):

    blender --background --factory-startup --python tools/meshes/build_table.py -- \
        --items mod1,mod2 --specs <tablemeshes dump.json> --out <dir> [--render] [--export] [--baked] \
        [--tex-size 1024] [--upload <dir>] [--uploaded <earlier upload dir> ...] [--ids <file>] [--items-dir <dir>]

--items names modules in tools/meshes/table/ (a module's ITEM_ID names its dump item when the names differ). Each mode
builds the item afresh, so --render, --export and --baked may share a run; --baked reads what --export wrote.
"""
import argparse
import importlib
import json
import os
import sys
import tempfile

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from lib import atlas, bake, export, geometry, materials  # noqa: E402
from lib import table_ctx as tc  # noqa: E402
from lib import table_export, table_render  # noqa: E402

DEFAULT_TEX_SIZE = 1024
IDS_FILE = os.path.join(HERE, "table_ids.json")


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--items", required=True, help="comma-separated module names in tools/meshes/table/")
    ap.add_argument("--specs", required=True, help="the tablemeshes dump JSON")
    ap.add_argument("--out", required=True)
    ap.add_argument("--render", action="store_true", help="turnaround per stage, stage strip, tint strip, fit.txt")
    ap.add_argument("--export", action="store_true", help="atlas bake, FBX per mesh, manifest, upload list, ids")
    ap.add_argument("--baked", action="store_true", help="stage and tint strips drawn from the exported files")
    ap.add_argument("--tex-size", type=int, default=DEFAULT_TEX_SIZE, help="atlas side in px")
    ap.add_argument("--upload", help="folder to fill with only the files to upload, from every item under --out")
    ap.add_argument("--uploaded", action="append", default=[], help="an earlier batch's upload folder (repeatable)")
    ap.add_argument("--items-dir", help="an extra folder of item modules, searched first")
    ap.add_argument("--ids", default=IDS_FILE, help="upload name -> id, null until filled")
    return ap.parse_args(argv)


def fresh_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.reset_cache()


def load(mod_name):
    mod = importlib.import_module("table." + mod_name)
    assert hasattr(mod, "NAME"), "%s: NAME (the upload prefix) is missing" % mod_name
    export.check_name(mod.NAME)
    return mod, getattr(mod, "ITEM_ID", mod_name)


def build_item(mod, item_id, specs):
    fresh_scene()
    ctx = tc.TableCtx(item_id, specs, mod.NAME, getattr(mod, "ATLAS_UV", tc.ATLAS_PACK))
    ctx.tex_size = getattr(mod, "TEX_SIZE", None)
    ctx.details = tuple(getattr(mod, "DETAILS", ()))
    objs = list(mod.build(ctx))
    names = set()
    for o in objs:
        assert o.get("role") in tc.ROLES, "%s: %s has no role (ctx.tag it)" % (item_id, o.name)
        assert o.name not in names, "%s: duplicate mesh name %s" % (item_id, o.name)
        names.add(o.name)
    return ctx, objs


def do_render(mod, item_id, specs, d):
    ctx, objs = build_item(mod, item_id, specs)
    refs = table_render.stage_refs(ctx)
    sets = table_render.stage_sets(ctx, objs)
    table_render.tint_raw(ctx, objs)
    text = table_render.fit_text(ctx, sets, refs)
    print(text)
    with open(os.path.join(d, table_render.FIT), "w") as f:
        f.write(text + "\n")
    with tempfile.TemporaryDirectory() as tmp:
        for p in table_render.turnarounds(ctx, sets, refs, d, tmp):
            print("turnaround", p)
        print("strip", table_render.strip(ctx, sets, refs, os.path.join(d, table_render.STRIP), tmp,
                                          "%s   procedural material" % item_id))
        st = table_render.first_tinted_stage(sets)
        if st:
            print("tint", table_render.tint_strip(ctx, sets[st], os.path.join(d, table_render.TINT), tmp,
                                                  "%s   stage %s   cooking tint per side" % (item_id, st)))


def do_export(mod, item_id, specs, d, out, tex_size):
    ctx, objs = build_item(mod, item_id, specs)
    for o in objs:
        geometry.apply_modifiers(o)
    size = ctx.tex_size or tex_size
    shared = atlas.atlas_objects(objs)
    atlas.pack(ctx, shared)
    atlas_paths = atlas.bake_set(ctx, shared, ctx.name, size, d) if shared else {}
    own = {}
    # an own_maps mesh is shared across items, so it keeps the UVs its module lays in 0..1 whatever the item's
    # ATLAS_UV: packing it per item would change its hash between items
    for o in atlas.own_objects(objs):
        own[o.name] = atlas.bake_set(ctx, [o], o.name, size, d)
    m = table_export.export_item(ctx, objs, atlas_paths, own, d, size, os.path.join(out, bake.SWATCH_DIR))
    for mesh in m["meshes"]:
        print("exported", mesh["file"], mesh["role"], "tris", mesh["triangles"], "size", mesh["size"],
              "reimport_ok", mesh["reimport_ok"], "err", mesh["reimport_error_studs"])
    for st in m["stages"]:
        print("stage", st["name"], "shows", ", ".join(i["mesh"] + ("@" + i["model"] if "model" in i else "")
                                                     for i in st["show"]))


def do_baked(mod, item_id, specs, d):
    fresh_scene()
    ctx = tc.TableCtx(item_id, specs, mod.NAME, getattr(mod, "ATLAS_UV", tc.ATLAS_PACK))
    manifest = json.load(open(os.path.join(d, export.MANIFEST)))
    refs = table_render.stage_refs(ctx)
    sets = table_render.baked_sets(ctx, manifest, d)
    table_render.tint_raw(ctx, [o for v in sets.values() for o in v])
    with tempfile.TemporaryDirectory() as tmp:
        print("baked strip", table_render.strip(ctx, sets, refs, os.path.join(d, table_render.BAKED_STRIP), tmp,
                                                "%s   baked maps from the exported files" % item_id))
        st = table_render.first_tinted_stage(sets)
        if st:
            print("baked tint", table_render.tint_strip(ctx, sets[st], os.path.join(d, table_render.BAKED_TINT), tmp,
                                                        "%s   stage %s   baked maps, cooking tint" % (item_id, st)))


def main():
    a = parse()
    if a.items_dir:
        import table
        table.__path__.insert(0, os.path.abspath(a.items_dir))
    specs = json.load(open(a.specs))
    os.makedirs(a.out, exist_ok=True)
    for mod_name in a.items.split(","):
        mod, item_id = load(mod_name)
        d = os.path.join(a.out, item_id)
        os.makedirs(d, exist_ok=True)
        if a.render:
            do_render(mod, item_id, specs, d)
        if a.export:
            do_export(mod, item_id, specs, d, a.out, a.tex_size)
        if a.baked:
            do_baked(mod, item_id, specs, d)
    if a.export:
        export.write_batch(a.out, a.ids)
    if a.upload:
        rows = export.write_upload_folder(a.out, a.upload, a.uploaded)
        print("upload folder", a.upload, "files", len(rows))
    print("DONE")


main()
