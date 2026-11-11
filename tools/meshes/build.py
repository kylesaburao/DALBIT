"""Driver: renders and exports the cosmetics' meshes. Run inside Blender (tools/meshes/README.md):

    blender --background --factory-startup --python tools/meshes/build.py -- \
        --items id1,id2 --specs <specs.json> --out <dir> [--render] [--export] [--tex-size 512] [--upload <dir>]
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

from lib import bake, export, fit, geometry, materials, reference  # noqa: E402
from lib.ctx import Ctx, KIND_PARTS, KIND_TEXTURED, KINDS  # noqa: E402
from lib import render  # noqa: E402

DEFAULT_TEX_SIZE = 512
IDS_FILE = os.path.join(HERE, "ids.json")
TURNAROUND = "turnaround.png"
FIT_FILE = "fit.txt"


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--items", required=True, help="comma-separated item ids")
    ap.add_argument("--specs", required=True, help="the dump_specs.py JSON")
    ap.add_argument("--out", required=True)
    ap.add_argument("--render", action="store_true", help="turnaround PNG and fit report")
    ap.add_argument("--export", action="store_true", help="bake maps, FBX per mesh, manifest, upload list")
    ap.add_argument("--tex-size", type=int, default=DEFAULT_TEX_SIZE, help="atlas side in px (512 or 1024)")
    ap.add_argument("--upload", help="folder to fill with only the files to upload (FBX, PNG, upload_list.md/.tsv) "
                                     "from every item exported under --out")
    ap.add_argument("--uploaded", action="append", default=[],
                    help="an earlier batch's upload folder (repeatable): its files are listed as already uploaded")
    ap.add_argument("--items-dir", help="an extra folder of item modules (a throwaway test item), searched first")
    ap.add_argument("--ids", default=IDS_FILE, help="ids.json (upload name -> id, null until filled)")
    return ap.parse_args(argv)


def fresh_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.reset_cache()


def build_item(item_id, specs):
    fresh_scene()
    mod = importlib.import_module("items." + item_id)
    # a module may build another item's spec (the throwaway sample); FRAME_FROM names a same-slot item whose dumped
    # frame, unit and parts stand in for an item the dump doesn't have yet
    ctx = Ctx(getattr(mod, "ITEM_ID", item_id), specs, getattr(mod, "FRAME_FROM", None))
    refs = reference.build(ctx)
    ctx.details = list(getattr(mod, "DETAILS", ()))  # close-up views for the turnaround sheet
    ctx.tex_size = getattr(mod, "TEX_SIZE", None)  # an item whose fine normal detail needs a larger atlas
    objs = list(mod.build(ctx))
    names = set()
    for o in objs:
        assert o.get("kind") in KINDS, "%s: %s has no kind (ctx.tag it)" % (item_id, o.name)
        assert o.name not in names, "%s: duplicate mesh name %s" % (item_id, o.name)
        names.add(o.name)
    return ctx, refs, objs


def main():
    a = parse()
    if a.items_dir:
        import items
        items.__path__.insert(0, os.path.abspath(a.items_dir))
    specs = json.load(open(a.specs))
    os.makedirs(a.out, exist_ok=True)
    for item_id in (a.items.split(",") if a.render or a.export else []):
        d = os.path.join(a.out, item_id)
        os.makedirs(d, exist_ok=True)
        ctx, refs, objs = build_item(item_id, specs)
        if a.render:
            text = fit.report(ctx, objs, reference.worn(refs))
            print(text)
            with open(os.path.join(d, FIT_FILE), "w") as f:
                f.write(text + "\n")
            with tempfile.TemporaryDirectory() as tmp:
                render.turnaround(ctx, objs, refs, os.path.join(d, TURNAROUND), tmp)
            print("turnaround", os.path.join(d, TURNAROUND))
        if a.export:
            for o in objs:
                geometry.apply_modifiers(o)
            size = ctx.tex_size or a.tex_size
            maps = {}
            for o in objs:
                if o["kind"] == KIND_TEXTURED:
                    maps[o.name] = bake.bake_object(ctx, o, size, d)
            m = export.export_item(ctx, objs, maps, d, size, os.path.join(a.out, bake.SWATCH_DIR))
            for mesh in m["meshes"]:
                print("exported", mesh["file"], "tris", mesh["triangles"], "box", mesh["box_size"], "centre",
                      mesh["box_centre"], "reimport_ok", mesh["reimport_ok"], "err", mesh["reimport_error_studs"])
    if a.export:
        export.write_batch(a.out, a.ids)
    if a.upload:
        rows = export.write_upload_folder(a.out, a.upload, a.uploaded)
        print("upload folder", a.upload, "files", len(rows))
    print("DONE")


main()
