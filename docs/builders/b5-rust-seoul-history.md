# b5 (Rust Seoul): history

Older sections of `b5-rust-seoul.md`, moved here at the 2026-11-11 hand-over (the live file keeps the current state
only). Scratchpad paths here are session-local and may be gone.

## The previous b5's Live state (at the hand-over, main 559a46186)

- **Landed on main:** this file (2be6f748d), the tier table (a96b4c44f), graph timing (ad6e20b0b), `keepout`
  (f93865b2f), `seoul-core` (96e94ad0e), `plandiff` (00a901f6a), `datum` and `rust-roof.md` (6147e8f3f), prepared
  solids (3d856834f), kernel fixes (3d095ab2f); the Seoul integration (5a301ad80: w0 and P1 to P7, the code-hash
  closure `cache::code_closure_of`, the six hermetic oracle fixtures, the build-script guard); the seoul-core element
  move (693d16f0d); the finish keys (5613b881c).
- **The Roof train:** these branches are done and land as one train behind b6's wave 1 (the director's order): retire
  and P8, P10, P11, P12, P9, P13, P14, P3, then the follow-ups below, one `check.sh` after rebasing onto main (it covers
  P11's deferred check), one land.

  | Branch | Sha | What |
  |---|---|---|
  | `b5r-62-retire` | 0c6365c9f | the curb and the fin keep-out class removed; their checks retired in the tier table |
  | `b5r-62-p8` | 7b6e527bb (on retire) | the primaries: trusses, band, towers, slot and member keep-outs, seats, shell |
  | `b5r-62-p9` | dd16920ff | the spines (curve, rows, crown) |
  | `b5r-62-p10` | ebfd0a9b7 | the edges: end frames, mouths, arrival and return, tower edges, spine lights |
  | `b5r-62-p11` | 37e5355ca | the Roof's facts and envelopes, Towers' shoes and housed ranges |
  | `b5r-62-p12` | b91b1ba25 | the lattice's lines and kept crossings (210 ribs, 1427 kept, 57 skipped) |
  | `b5r-62-p3` | 8e16328cd | `seoul.towers.stone_spec.<Tower>`, bit-equal to the Python base_spec (270 floats); also fixes five oracle dump scripts that didn't parse |
  | `b5r-62-p13` | a67fa066b (on P12) | rib frames, stations, crossings node: 1599 runs, 1427 kept crossings, inner stations [2177, 340] as the Python |
  | `b5r-62-p14` | (running) | rib parts, nodes, cross: the rest of the lattice (on P13) |

  Every package's report is in the session scratchpad (may be gone):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5/<pkg>.md`
  (`retire`, `p3`, `p8` to `p14`), with the briefs `wave-common.md` and `wave-packages.md` beside them.
- **The deferred P11 check:** P11's workspace check.sh was stopped on the director's order. The train's one check.sh,
  on main with b4's checkset narrowing (f1c04780e), covers it.
- **Running implementers** (each reports through SubagentHandback; their reports may reach the director):
  - P14, agent a835ffbf2af76e0e5: rib parts, nodes and cross on `b5r-62-p14`; report `S/b5/p14.md`.
  - Models rows, agent a4d8264a6bb705ac8: the `nonatomic` stream and a LevelOfDetail column (optional on read, no
    Python change) for b6, on `b5r-62-models` from main; report `S/b5/models-cols.md`. It lands for b6 (not in the train).
  - Peers move, agent a1c94c673bd1b85b1: the peer-page reader into seoul-core (re-exports left in seoul-roof),
    `RigRing` gains centre, z_min and segments, `RING_PHASE` in consts::production, for b6, on `b5r-62-peers2`;
    report `S/b5/peers-move.md`. It lands for b6 (not in the train).
- **Lattice timing** (release build, CPU user+sys, load average 66 to 84): lines 0.25 ms; all 210 rib frames plus
  the crossings 0.19 s. The recorded Python figure is the whole `_lattice` build at 21 s, 72% of its first 21 s in
  `mitre.clear`, which P14 replaces with keep-out queries; P14's report gives the whole lattice family's figure.
- **The Rust Stadium target** (b3, brief 60 Corrections "The bronze tie's end runs on the new towers"): the AIMED
  re-aims, GUST's two runs and GustSkyGate's last leg onto the drum face, plates whole on stone at z 74 to 79 (intent 5
  above). The Python forks_land test now checks only the straight runs Python builds; the re-aims are the Rust Stadium's.
- **Next, in parallel (the user wants it expedited):**
  1. Land the two b6 packages (models, peers2) as each finishes; send b6 the shas.
  2. The Roof train behind b6's wave 1, then the Roof's finish: P15 skin with the beak-ray crest seams (decision 4),
     P16 deck, P18 the check nodes, P19 the binary and the diff report (`rust-roof.md` waves 3 and 4).
  3. **Production and Stadium start now, beside the Roof's finish, not after it:** each section's survey and element
     design (the Roof's pattern: keep-out classes, node table, fix-up loops to rules, check tiers, packages), then
     packages. Stadium carries brief 65's black glass and the door leaves (intents 7 and the door contract), the
     towers.clear-stadium-envelope keep-outs it reserves (intent 8), and the AIMED tie re-aims. Production carries the
     lowered rig columns (portal columns 001, 002, 004, 005, 006 and collecting beam 002 under the roof's underside
     less FIXTURE_CLEAR).
  4. After towerfix2 lands (b2 sends its sha and counts), b5 reruns the oracle dumps and their record step,
     announced to the director first.


## Roof train follow-ups

- P8's fixture keep-outs cover all of a tower's exposed members, not only the band members (SKY GATE's beam 002, z 115.9
  to 125.7, cuts the spine); the keep-off output type is `ElementOut<()>`, for P9's reader.
- One home each: FIT_TOL (P8's `primaries::offset` and P9) in `seoul-core` `consts::roof_dims`; MEMBER_DEPTH (P9,
  P10); `structure_keep_outs` (P9, P10); `swept_overlap` in `keepout`; the Stadium prism or `trapezoid_pieces` port;
  P10's `vecs::angles`, `emit::wedge_row` and `pieces::piece_rows`, shared with P9.
- The LineBand fact gains `top` (or `depth`), which the brace reads as under + depth. Check the ROLE_MEET mapping to
  `EndSide::Right`. The warning-tier form-C checks (P9's spines, P10's edges) wait for P18's check nodes.
- `ElementWriter::new` (form check only) goes once P8 to P13 use `ElementWriter::with_finishes`.
- `segments_cross` stays in P12's `crossings.rs` until a second reader (Towers) appears, then moves to `poly`.
- At the landing, tell b6 that `roof.envelopes.main` outputs `RoofEnvelopes { members, shell: Vec<ShellTile> }`
  (`seoul-core` `facts/envelope.rs`); b6's Towers envelope checks read it.

## Accepted rulings

- **Integration pass 1:** Frames has no fingerprint fields (the datum items carry them) and has `from_values`;
  production's `sources()` takes a Datum; `joints_all_node` has no frame parameter; towers' inputs end with the frames.
- **P8:** springs within FIT_TOL (ruling 10); the SkyGate chain within 0.506 of the Python sampled chord (decision 2);
  slot keep-outs over the seat band; keep-outs built already offset, with a named Clearance of 0; inputs as built;
  RoofHeights from the lowest spring; `stone_spec` read raw.
- **P9:** A2's spring-end samples stay fixed and out of the measure, and the drop runs to convergence (0.0151 to 0.0179
  at GUST and SKY GATE); A3's cut within FIT_TOL; the hub keep-out is a plumb cylinder of HUB_CLEAR, built offset.
- **P10:** decision 1 sets the tower edges' rows (NEEDLE 10, GUST 12, SKY GATE 16); decision 14's checks are asserted
  in the nodes; the roof's edges keep the shared RoofDims finishes (roof elements, not a tower's visual language).
- **P11:** shoe keep-outs built in Roof from ShoePairs, owned by the shoes node; `shoes_node` takes springs as a source
  plus a reader (`seoul_roof::facts::read_springs`); P19 registers `housed_node` in layer 1 and `shoes_node` plus
  `add_shoe_depth` in the Shoes layer; shell tiles are 739 convex prisms with exact coverage.
- **P12:** `lobe_lines(shell, k)` and `kept_crossings(lines, spans)`; the lattice timing comes at P13 and P14.
- **P3:** one values source per tower (the LOBBY_TOP precedent); the helpers stay in `seoul-towers`; `nodes()` needs
  Production's rig node; b6's G2 reads it.
- **Finish keys:** section nodes use `ElementWriter::with_finishes`; Opaque is false outside its rows; SIGNATURE F:
  entries don't resolve, as in the Python.

## Live state (2026-11-11 night, main c3c1dfc94)

Older live state, the Roof train's follow-up list and the accepted rulings of P3 and P8 to P12: `b5-rust-seoul-history.md`.

- **On main:** the shared crates and `seoul-core` (earlier shas in the history file); the Seoul integration (5a301ad80,
  w0 and P1 to P7); models rows for b6 (dcda40c35); the peer-page reader and the one Towers classifier in
  `seoul_core::peers` (ef2bf1d49); the Color3 (kind 5) and CFrame (kind 4) row attributes and a Models row's world pivot
  in seoul-core (c22bad6b2); datum's and pyrandom's parity against committed snapshots, no live Python (4d4da8277); the
  Roof train (c3c1dfc94: retire, P8 to P14, P3, the seat's own member keep-offs, LineBand `top`).
- **For b6's MOONLIGHT turn:** LU on `b5r-62-lu` (68087fd82, on b6-64-rows): SeoulRowsRead and SeoulRows decode and
  set Color3 and CFrame attributes, `SeoulRowsRead.read(tables, kit, plan)`, `SeoulRowsRead.frame` the one transform;
  b6 folds it into its turn (game-side Luau, merges at that turn). The Models row's world pivot isn't read by Luau yet.
- **The Production and Stadium design:** `docs/detail-notes/62/rust-production-stadium.md` (on `b5r-62-psskel`,
  lands with the skeleton): 25 packages (RF, PR1 to PR7, ST1 to ST16, LU) plus wave 0; show data byte-identical to the
  committed pages; the director's answers in its section 10 (Q13 B: crest seams as joint strips in each tower's
  `TowerAccentMetal<T>`, switch `Kit.SeoulTowerKit.CREST_SEAM`; Q3 and Q4 keep today's build). Standing rule (the
  director): an option that keeps today's build is taken without asking; additions go to the next pass. The surveys
  behind it (session-local): `docs/detail-notes/62/b5-paused/survey-{PR,SA,SB,SC}.md`.
- **Held until b6's MOONLIGHT turn** (the director: the pool is full and the towers come first). Each branch is pushed;
  its brief and resume plan are in `docs/detail-notes/62/b5-paused/`; restart each on main c3c1dfc94:

  | Branch | Worktree | State | Brief, plan |
  |---|---|---|---|
  | `b5r-62-psskel` | `../k-bbq-roblox-b5r-psskel` | doc commits and the attribute kinds (landed); wave 0 items 1 to 4, 6, 7 not started | `brief-psskel.md`, `psskel.md` |
  | `b5r-62-p15` | `../k-bbq-roblox-b5r-p15` | no code; plan with the named-case stop first | `brief-p15.md`, `p15.md` |
  | `b5r-62-p16` | `../k-bbq-roblox-b5r-p16` | no code; plan written | `brief-p16.md`, `p16.md` |
  | `b5r-62-p14b` | `../k-bbq-roblox-b5r-p14b` | no code; diagnostics patch `p14b-diag.patch` | `brief-p14b.md`, `p14b.md` |

  Every package reads `docs/detail-notes/62/b5-paused/pkg-common.md` (the rules for a b5 Rust package: no Python, oracles from pages,
  fixtures and invariants, check once).
- **After the hold:** the skeleton (wave 0) lands first; then RF, PR1, PR3, ST1, ST2, ST10 in parallel with P15, P16
  and P14b; then the rest in the design doc's order. P18 (the Roof's check nodes) and P19 (the binary and the diff
  report) follow P15 and P16.
- **Waiting on others:** PR2 (the rig portal) on b3's lowered portal landing (`b3-needle-roof`, b1537fc32 and
  d33ad47a9); ST4's door leaves on `b3-65-doors` and b3's contract at ST4's brief (the doors runtime is b3's); the
  black-glass panes (ST8, ST14) on brief 65's transparency trial (ask the director when they exist).
- **P14's open items, settled** (fix only what a player sees): the 22 loose piece ends (`rib-end-touch`, blocking) are
  P14b; the 26 SECOND ends moved up to 57 studs in the near-parallel band and the cross-try divergence (219 against 211)
  show in the diff report; `Both` into keepout and the parts.rs split are in P14b's dedupes; the tile encoding, model
  names (P19), the stretch rule, intra-rib placement, RibOut's exports (P15 and P16 read the `lattice` tiles), build_cross
  through BuildInputs (P19) and the conservative fill cuts are accepted.
- **Lattice timing** (release, CPU user+sys, load 116 to 138): the whole lattice family on 3 lobes about 2.6 s against
  the Python's 21 s `_lattice`.
