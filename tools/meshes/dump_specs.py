#!/usr/bin/env python3
"""Dumps every item's parts spec to one JSON for the Blender pipeline (tools/meshes/README.md).

    python3 tools/meshes/dump_specs.py --out <dir>/specs.json [--ref mb1-parts | --local] [--catalogue <file>]

The default reads Catalogue.luau, Kit.luau (with its siblings), ProfileParts.luau and Plan.luau at git ref
DEFAULT_REF: the VIP set, the premium items and the pieces' fx field exist only there so far. `--local` reads the
working tree's own files instead; `--catalogue` overrides just the Catalogue (the extracted default is also kept
beside the JSON as Catalogue.<ref>.luau).
"""
import argparse
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
import kit_source  # noqa: E402
import luau_bundle  # noqa: E402

DEFAULT_REF = "mb1-parts"  # the branch that has the VIP set, the premium line and the pieces' fx
LUAU_SCRIPT = os.path.join(HERE, "dump_specs.luau")
PLAN = "studio/build/Plan.luau"
PROFILE = "studio/services/ReplicatedStorage/DalbitProfile/"
PARTS = PROFILE + "ProfileParts.luau"
# ProfileParts' sibling modules, each before the ones that require it: (its require path, its file). Passed to the
# Luau after the four sources as path and source pairs; one missing at an older ref goes as an empty source (skipped)
SIBLINGS = (
    ("./CatalogueMeshes", PROFILE + "CatalogueMeshes.luau"),
    ("./ProfileMeshRules", PROFILE + "ProfileMeshRules.luau"),
)
CATALOGUE = "studio/build/Catalogue.luau"


def source_at(ref, path):
    """The text of a repo file at the ref, or the working tree's when ref is None."""
    if ref is None:
        return luau_bundle.read_file(path)
    return luau_bundle.git_show("%s:%s" % (ref, path))


def sibling_at(ref, path):
    """A sibling's text, or empty when an older ref doesn't have it."""
    try:
        return source_at(ref, path)
    except (luau_bundle.SourceError, FileNotFoundError):
        return ""


def build_sources(ref, catalogue_file):
    kit = kit_source.kit_chunk(REPO, ref) if ref else kit_source.kit_chunk()
    catalogue = open(catalogue_file, encoding="utf-8").read() if catalogue_file else source_at(ref, CATALOGUE)
    sources = [source_at(ref, PLAN), kit, source_at(ref, PARTS), catalogue]
    for name, path in SIBLINGS:
        sources += [name, sibling_at(ref, path)]
    return sources


def dump(ref, catalogue_file):
    """Returns the JSON text."""
    sources = build_sources(ref, catalogue_file)
    test_text = open(LUAU_SCRIPT, encoding="utf-8").read()
    args = luau_bundle.ARG_JOIN.join(luau_bundle.long_string(s.rstrip("\n")) for s in sources)
    text = luau_bundle.WRAP_OPEN + test_text + luau_bundle.WRAP_CLOSE + args + luau_bundle.WRAP_END
    with tempfile.TemporaryDirectory(prefix="dump_specs-") as tmp:
        bundle = os.path.join(tmp, "dump.luau")
        with open(bundle, "w", encoding="utf-8") as f:
            f.write(text)
        result = subprocess.run([luau_bundle.LUAU, bundle], capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit("luau failed:\n" + result.stdout + result.stderr)
    return result.stdout.strip()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True, help="the JSON file to write")
    ap.add_argument("--ref", default=DEFAULT_REF, help="git ref to read the sources at (default %(default)s)")
    ap.add_argument("--local", action="store_true", help="read the working tree instead of a ref")
    ap.add_argument("--catalogue", help="a Catalogue.luau file to use in place of the ref's")
    a = ap.parse_args()
    ref = None if a.local else a.ref
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    if ref and not a.catalogue:
        keep = os.path.join(os.path.dirname(os.path.abspath(a.out)), "Catalogue.%s.luau" % ref)
        with open(keep, "w", encoding="utf-8") as f:
            f.write(source_at(ref, CATALOGUE))
    with open(a.out, "w", encoding="utf-8") as f:
        f.write(dump(ref, a.catalogue))
    print("wrote", a.out)


if __name__ == "__main__":
    main()
