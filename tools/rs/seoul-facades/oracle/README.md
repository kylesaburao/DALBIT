# The facades' oracle

The port (`src/study`) is proved against the accepted facade study, `docs/detail-notes/64/facade-3d.html` at main
`b6a96f5a4` (sha256 `35bffbaaa430f6580fa08fabdd7c3257cc20a5436f7187bdb788e01a2f121fa4`, the crate's `SPEC_SHA256`). Two
sources, which the sampler checks against each other:

- **The study's export:** each tower's every piece as `<tower>.json` (`meta`, with the tower's site, collar bay, collar
  seat and fin foot; `boxes`, `tris`, `blobs`, and SKY GATE's `ceiling`; floats rounded to 4 decimals), and the three
  lit-room grids as `lit.json`, in the format of the spec's own `#export` view. The spec loads three.js from a CDN, which
  the rerun never fetches, so `export.js` writes them from the harness's run (its header says what it carries from the
  committed fixtures); the fixtures at this spec come from it, not from a browser.
- **The node harness** (this folder): runs the study's geometry code verbatim (html lines 69 to 1278 and the lit-room
  textures, 1293 to 1328, at their own line numbers) with an exact three.js r128 `Matrix4` and stubs for the rest of
  three.js and the DOM, in the study's build order. It refuses any html whose sha256 isn't the spec's, since its line
  ranges (in `recorder.js`, with the sha256) are that version's.
  - `harness.js`: the runner. `recorder.js`: attributes each piece to its builder, call site (html line) and outermost
    helper, and writes `groups.json` (seeds, counts, each tower's collar bay, collar seat and fin foot, per-site groups),
    `boxes.csv`, `tris.csv` (every triangle each `quad` pushes, with its tower and material from the `Tower.tb` buffer
    it went into), `blobs.csv`, `rnd.txt` (draws per site) and `spec-data.json` (the spec's `SITES` and `STADIUM`
    blocks as `JSON.stringify` writes the study's own objects). `tris.js`: prints each tower's triangle counts. `rooms.js`: writes `rooms.json`, the three lit-room textures
    as cell grids (its header comment gives the cell letters).
  - `geom.js`: prints the study's derived massing (tiers, plant floors, polygons, edge lengths) for the kernel's tests.
  - `kernel_ref.js`: runs the study's kernel (html lines 74 to 133 and `stack`, 439 to 447) on the towers' setup
    inputs and writes `kernel_{rng,math,mat4,poly}.json` (the first draws, `Math.round`, `Math.hypot` and `Math.pow`
    cases, `Matrix4` compositions as `boxW` and `fbox` make them, and every plan polygon, offset, clip and stack),
    which the `kernel_*` tests read.
  - `prims_ref.js`: runs the study's sink, primitives, shared pieces and site functions (html lines 74 to 748) on fixed
    inputs over `data/site.json`'s sites and stadium, and writes `prims_ref.json`, which the `prims_ref` test reads.
  - `rooms_ref.js`: runs the study's `litCells`, `litTexture`, `quad` and `prism` on fixed glass prisms and samples
    the painted canvas through their texture coordinates, and writes `rooms_faces.json`, which the `rooms_faces` test
    reads.

## Rerun

Never from inside the repo and never with network; node is `/Users/kyle/.nvm/versions/node/v26.9.0/bin/node`. With
`<scratch>` a scratch folder outside the repo and `<crate>` this crate's folder:

1. `git -C <repo> show b6a96f5a4:docs/detail-notes/64/facade-3d.html > <scratch>/facade-3d.html`
2. From `<scratch>`: `node <crate>/oracle/harness.js <scratch>/facade-3d.html <scratch>/out` (both arguments required;
   it prints the seeds, counts and the rooms' tallies). `node <crate>/oracle/geom.js <scratch>/facade-3d.html` prints
   the massing. `node <crate>/oracle/kernel_ref.js <scratch>/facade-3d.html <scratch>/kernel` writes the kernel's
   fixtures; copy `<scratch>/kernel/kernel_*.json` to `tests/fixtures/`. `node <crate>/oracle/prims_ref.js
   <scratch>/facade-3d.html <scratch>/prims` writes `prims_ref.json`, and `node <crate>/oracle/rooms_ref.js
   <scratch>/facade-3d.html <scratch>/rooms` writes `rooms_faces.json`; copy each to `tests/fixtures/`.
3. The exports: `node <crate>/oracle/export.js <scratch>/facade-3d.html <scratch>/out <crate>` reruns the harness into
   `<scratch>/out` and writes `<scratch>/out/export/{gate,gust,needle,lit}.json`.
4. From `tools/rs`:
   - `SEOUL_FACADES_EXPORT=<scratch>/out/export SEOUL_FACADES_HARNESS=<scratch>/out cargo test -p seoul-facades --
     --ignored sample_oracle --nocapture` cross-checks every box, triangle and blob of the exports against the
     harness's csv files, each tower's seeds, collar bay, collar seat and fin foot against `groups.json` and its site against the
     spec's `SITES`, and `lit.json` against the harness's `rooms.json` cell for cell, then writes
     `tests/fixtures/<tower>.json` (the export's meta, per material key every 10th record and the last with its index
     and its harness tag, SKY GATE's ceiling whole) and copies `rooms.json` to `tests/fixtures/`.
   - `SEOUL_FACADES_HTML=<scratch>/facade-3d.html SEOUL_FACADES_HARNESS=<scratch>/out cargo test -p seoul-facades --
     --ignored extract_spec_data` cuts `data/park.json` and `data/ceil.rle` from the spec's `var PARK` and `var CEIL`
     lines, verbatim; writes `data/site.json` as `{"sites": SITES, "stadium": STADIUM}` from the harness's
     `spec-data.json` (those blocks span lines, with comments and bare keys, so they aren't cut as text); and records
     the spec's sha256 in `data/spec.sha256`.

The ports' parity tests compare a built piece with a fixture's sample through `tests/support`'s `assert_sample`, within
`TOL`, the plan's tolerance, which covers the export's 4-decimal rounding.

The csv holds a box as its centre, column lengths and unit columns at 6 decimals, so a matrix element rebuilt from it
is checked within its rounding bound (half a step of the export's 4 decimals plus half a step of the csv's 6 decimals
times one plus the column's length); centres, column lengths and blobs within 1e-4. A triangle's corners, normals and
texture coordinates are in the csv as they are, at 6 decimals, so each is checked within half a step of the export's
4 decimals plus half a step of the csv's 6.
