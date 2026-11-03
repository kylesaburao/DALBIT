# Show-control tools

## goldens.py

Writes the golden vectors for the Luau ports of the show core (brief 41 item 7). It imports the archive's Python
reference (`psc`) and writes one `--!strict` fixture module per reference module into
`studio/club/tests/show/fixtures/`: `clock`, `hash`, `geometry`, `motion`, `patterns`, `topology`, `compositor` and
`planner`. Each fixture returns one frozen table of plain data, every input of a case beside the reference's output,
and its header names the Python function each array came from. The fixtures are generated, never hand-edited, and
their headers name no run command, so the suite runner doesn't take them as suites. Two runs write byte-identical
files.

The archive is downloaded data, so its Python never runs from inside `archive/`. Copy `archive/reference/` to a
folder outside the repo and run the generator from the repo root in Python's isolated mode, giving the copy's path:

    cp -R docs/detail-notes/show-control/archive/reference <scratch>/psc-ref
    python3 -I docs/detail-notes/show-control/tools/goldens.py <scratch>/psc-ref

The generator refuses a reference path inside the repo. It reads `archive/examples/hash-golden-vectors.json` in place
(data only) and checks each row against `keyed_u32` before writing it.

The reference's own tests (85) run from the copy the same way, with a short runner outside the copy that puts the
copy on `sys.path` (isolated mode ignores `PYTHONPATH` and the working directory) and calls
`unittest.defaultTestLoader.discover("<copy>/tests", top_level_dir="<copy>/tests")`.

After regenerating, check the fixtures from the repo root:

    stylua --check studio/club/tests/show/fixtures
    luau-lsp analyze --formatter=plain --defs=tools/luau/globalTypes.None.d.luau studio/club/tests/show/fixtures/<name>.luau
