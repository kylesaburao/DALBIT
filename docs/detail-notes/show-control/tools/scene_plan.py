#!/usr/bin/env python3
"""Runs scene_plan.luau, the heads' scene plan per ECLIPSE track (brief 41 item 14). Run from the repo root:

    python3 docs/detail-notes/show-control/tools/scene_plan.py

scene_plan.luau requires the club's modules from studio/ by relative path and reads Kit's source and the Roblox stubs'
host as its `...`, as the club's tests do. studio/gates/luau_bundle.py copies only the top folder a test sits in, so
this runner lays out a temporary folder outside the repo (removed on exit) with a copy of studio/ (symlinks copied as
files) and the bundled tool at its own repo-relative path, then runs luau on it with luau_bundle's wrapping and
sources (`kit` and studio/npc/tests/kit.luau). luau's output streams through and the runner exits with its status.
"""
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(HERE))))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
import luau_bundle  # noqa: E402

TOOL = os.path.relpath(os.path.join(HERE, "scene_plan.luau"), REPO)
SOURCES = [luau_bundle.KIT_TOKEN, "studio/npc/tests/kit.luau"]
STUDIO = "studio"
TEMP_PREFIX = "scene_plan-"


def main():
    text = luau_bundle.bundle_text(luau_bundle.read_file(TOOL), SOURCES)
    root = tempfile.mkdtemp(prefix=TEMP_PREFIX)
    try:
        luau_bundle.mirror(root, STUDIO)
        bundle = os.path.join(root, TOOL)
        os.makedirs(os.path.dirname(bundle))
        with open(bundle, "w", encoding=luau_bundle.ENCODING) as f:
            f.write(text)
        return subprocess.run([luau_bundle.LUAU, bundle]).returncode
    finally:
        shutil.rmtree(root)


if __name__ == "__main__":
    sys.exit(main())
