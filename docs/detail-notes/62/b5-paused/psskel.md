# psskel (b5's implementer), held on b5's priority change

- **Head sha:** 04be081a8 (the attribute-kinds commit) on `b5r-62-psskel`, pushed to origin. Below it is 72178c352, the doc correction, committed on its own. Nothing else was written, so there is no WIP commit.
- **Attribute kinds (item 5), in seoul-core's writer, encoder and decoder:**
  - AttrKind codes: 1 number, 2 string and 3 boolean are unchanged, each one value cell.
  - **4 CFrame:** six value cells {x, y, z, yaw, pitch, roll}.
  - **5 Color3:** three value cells {r, g, b}, whole numbers from 0 to 255.
  - An attribute row's width follows its kind, in ModelAttrs and PartAttrs alike: 4 cells for kinds 1 to 3, 9 for CFrame, 7 for Color3.
  - New API: `AttrValue::CFrame(CFrame)`, `AttrValue::Color3([u8; 3])`, `AttrValue::kind()`, `rows::attr_value_len`, and in the writer `cframe`, `attr_cframe` and `ElementWriter::world_pivot`.
  - New field `Model.world_pivot: Option<CFrame>` (the builder sets it as WorldPivot). It isn't called `pivot` because `Model.pivot` already exists as the pivotAttr CFrame.
  - Models row widths: 10 cells, 11 (levelOfDetail), or 17 (levelOfDetail, with 0 meaning none, then the six cells `wx wy wz wyaw wpitch wroll`).
  - Old pages are byte-identical.
- **Tests:** `cargo test -p seoul-core` passes, 0 warnings (log `S/b5n/logs/psskel-core.log`, ends `DONE exit 0`).
  - `roundtrip` (every committed section re-assembles unchanged): PASS.
  - New `tests/attr_kinds.rs` (round trip through the page text, kind codes, malformed values): 3 of 3 PASS.
  - Not run, per the hold: clippy, and the reverse dependents.
- **Docs:**
  - `docs/detail-notes/seoul/rows.md` documents both kinds and the world pivot.
  - `rust-production-stadium.md` 10 now carries the director's correction: Q3 B with no head track, Q4 as today's build, L12 and P5 as accepted entries, the standing rule. No `tie-plate-band` anywhere.
- **Left of the brief:** items 1 to 4 (the crate stubs, names, constructors and `register_*`; the 3.1 fact types; the 3.2 constants; the core keep-out table), 6 (tier rows) and 7 (README). mcheck is marked blocked, not done.
- **For LU and b6:** SeoulNames.Rows and `SeoulRowsRead.luau` need to mirror kinds 4 and 5, the variable attribute row widths and the 17-cell Models row.
- **Findings for the resume:**
  - 3.2 at face value means about 600 Python constants; the Roof's wave 0 ported its own up front.
  - Moving `joint_line` and `drum_line` means re-exports in `seoul-towers`, which the brief's crate list leaves out.
  - `KeepOutRow` and `ClearanceSource` need to move to seoul-core, which edits seoul-roof beyond re-exports. The proposal is to move only the `structure` and `shoe` names.
  - `production.spines-outside-towers` stays in `seoul.tiers` with a comment naming b6 as owner (b6's list isn't in the table).

## PR2 input (from b6, after towerfix2)
The committed Production page has the lowered portal: columns 001, 002, 004 to 006 top at 79.057, 003 at 106.7235, beam 002 lowered. seoul-production fixture rig_envelopes.json and the Rust rig nodes still hold the old portal (58.733 vs 37.028). A Python dump of the lowered rig (made by b6 before the freeze): S/b5n/rig_envelopes-lowered.json. PR2 updates the Rust portal and its fixture from that dump and the page.

## P18 note (from b6)
The Rust towers have no terrace ledge (brief 64 item 22), so the Towers Terraces peer table is empty; seoul-roof tests/peers.rs no longer requires it non-empty (b6-64-turn). roof.terrace-headroom then has nothing to check: P18 treats an empty table as no terraces, not a failure.

## Next-pass item (from b6, the director's call): the Towers classifier on the Rust pages
b6's turn changes seoul-roof peers::each_section_has_its_classes (test-only) so Towers' classes are `{tower}`: the Rust pages' copied landing rows (shoe, bearer, bearer_beam, roof seat) may not carry the Python component names `seoul_core::peers::towers::{tower_tag, role_of}` read, so the Rust Roof would class them plain tower (the shoe and bearer exemptions and the shoe checks would miss them). Once b6's pages are on main and b6 sends T3's list of the names the rows carry: pick the classifier rule (match the Rust component names, or have b6's rows carry the Python ones) and restore the test's class set.
