# Brief: Roof P14b, the lattice's loose ends, and the train's dedupes

Worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b5r-p14b`, branch `b5r-62-p14b` (on the Roof train). Common
rules: `docs/detail-notes/62/b5-paused/pkg-common.md`. P14's report: `S/b5/p14.md` (logs in `S/b5/p14/`). Spec: `docs/detail-notes/62/rust-roof.md`
P14, decisions 7 and 8, rule B1 and B2, check `rib-end-touch` (blocking).

1. **Loose ends (a player sees them):** 22 of 3,858 off-station piece ends touch nothing: 12 whose own end fill the
   reservation left out (rule B2's case), 7 cross pieces, 3 cut pieces. Make every end touch by construction (a fill
   that lands before the piece end is fixed, or the end stopped on what it meets), never by a trim after the fact.
   Then assert it: zero loose ends over the whole lattice (the `--ignored` whole-lattice test), as `rib-end-touch`'s
   C form. If some end can't touch by any rule, stop and report which and why.
2. **Dedupes (one commit, no behaviour change, outputs identical):** one home each for FIT_TOL (P8's
   `primaries::offset` and P9) in `seoul-core` `consts::roof_dims`; MEMBER_DEPTH (P9, P10); `structure_keep_outs` (P9,
   P10); `swept_overlap` and P14's `Both` in `keepout`; P10's `vecs::angles`, `emit::wedge_row` and
   `pieces::piece_rows`, shared with P9; remove `ElementWriter::new` once nothing uses it (every node on
   `ElementWriter::with_finishes`); split `ribs/parts.rs` (416 lines) into modules under 300.
Don't touch `skin/` or `deck/` (P15 and P16 run in parallel). Crates: seoul-core, keepout, seoul-roof (and reverse
dependents in tests).
