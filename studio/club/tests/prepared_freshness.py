#!/usr/bin/env python3
"""Required publish-data freshness validation through the normal suite discovery.

Run from the repo root:
    python3 studio/club/tests/prepared_freshness.py

A missing/stale/incomplete shipped package fails. This never compiles show plans,
regenerates data, changes gates, or accepts the first-song staging scope.
The saved boundary is all configured family scene-data stages, shared by every runtime motion policy.
"""
import importlib.util
from pathlib import Path
import sys

REPO = Path(__file__).resolve().parents[3]
GENERATOR = REPO / "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py"


def main():
    # A suite must not write host cache files outside its task's writable roots.
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("prepared_show_generator", GENERATOR)
    if spec is None or spec.loader is None:
        print("FAIL prepared freshness: cannot load " + str(GENERATOR), file=sys.stderr)
        return 1
    generator = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(generator)
    return generator.main(["--check"])


if __name__ == "__main__":
    raise SystemExit(main())
