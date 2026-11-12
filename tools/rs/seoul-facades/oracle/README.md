# The facades' oracle

The port (`src/study`) is proved against the accepted facade study, `docs/detail-notes/64/facade-3d.html` at main
`34a610342` (sha1 `29dd97e9f0803e90fa981eb66f22431ca1fe9c0c`, the crate's `SPEC_SHA1`). Two sources, which the sampler
checks against each other:

- **The study's export:** the spec's own `#export` view (headless Chrome `--dump-dom` of `facade-3d.html#export`) writes
  each tower's every piece as `<tower>.json` (`meta`, `boxes`, `tris`, `blobs`, and SKY GATE's `ceiling`; floats rounded
  to 4 decimals).
- **The node harness** (this folder): runs the study's geometry code verbatim (html lines 67 to 804 and the lit-room
  textures, 819 to 842, at their own line numbers) with an exact three.js r128 `Matrix4` and stubs for the rest of
  three.js and the DOM, in the study's build order. It refuses any html whose sha1 isn't the spec's, since its line
  ranges (here and in `recorder.js`) are that version's.
  - `harness.js`: the runner. `recorder.js`: attributes each piece to its builder, call site (html line) and outermost
    helper, and writes `groups.json` (seeds, counts, per-site groups), `boxes.csv`, `blobs.csv` and `rnd.txt` (draws per
    site). `tris.js`: prints each tower's triangle counts. `rooms.js`: writes `rooms.json`, the three lit-room textures
    as cell grids (its header comment gives the cell letters).
  - `geom.js`: prints the study's derived massing (tiers, plant floors, polygons, edge lengths) for the kernel's tests.

## Rerun

Never from inside the repo and never with network; node is `/Users/kyle/.nvm/versions/node/v26.9.0/bin/node`. With
`<scratch>` a scratch folder outside the repo and `<crate>` this crate's folder:

1. `git -C <repo> show 34a610342:docs/detail-notes/64/facade-3d.html > <scratch>/facade-3d.html`
2. From `<scratch>`: `node <crate>/oracle/harness.js <scratch>/facade-3d.html <scratch>/out` (both arguments required;
   it prints the seeds, counts and the rooms' tallies). `node <crate>/oracle/geom.js <scratch>/facade-3d.html` prints
   the massing.
3. The exports: `<scratch>/export/{gate,gust,needle}.json` from the spec's `#export` view.
4. From `tools/rs`:
   - `SEOUL_FACADES_EXPORT=<scratch>/export SEOUL_FACADES_HARNESS=<scratch>/out cargo test -p seoul-facades --
     --ignored sample_oracle --nocapture` cross-checks every box and blob of the exports against the harness's csv
     files and each tower's seeds against `groups.json`, then writes `tests/fixtures/<tower>.json` (the export's meta,
     per material key every 10th record and the last with its index, each box's and blob's harness tag, SKY GATE's
     ceiling whole) and copies `rooms.json` to `tests/fixtures/`.
   - `SEOUL_FACADES_HTML=<scratch>/facade-3d.html cargo test -p seoul-facades -- --ignored extract_spec_data` cuts
     `data/park.json` and `data/ceil.rle` from the spec's `var PARK` and `var CEIL` lines, verbatim.

The csv holds a box as its centre, column lengths and unit columns at 6 decimals, so a matrix element rebuilt from it
is checked within its rounding bound (half a step of the export's 4 decimals plus half a step of the csv's 6 decimals
times one plus the column's length); centres, column lengths and blobs within 1e-4.
