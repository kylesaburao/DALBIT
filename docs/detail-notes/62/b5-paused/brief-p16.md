# Brief: Roof P16, the deck

Worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b5r-p16`, branch `b5r-62-p16` (on the Roof train: P8 to P14 are
in). Common rules: `docs/detail-notes/62/b5-paused/pkg-common.md`. Spec: `docs/detail-notes/62/rust-roof.md`: P16's row in section 9 (files
`seoul-roof/src/deck/{cover,board,run,joints}.rs`, interface `deck_cover`, `deck_run`), the node rows
`roof.deck_cover.l<k>`, `roof.deck_run.l<k>.p<pass>.b<bay:03>` (section 5), decisions 3, 12, 13, rows C1 to C8, F3, F4
(section 6), the deck check ids (section 7). The Python it replaces: `studio/context/seoul_roof_deck_*.py` in the pinned
ref `S/b5/ref-roof` (read only), with b3's ribfill intent (`docs/builders/b5-rust-seoul.md` intent 2: a board's lift is
the met part's exact highest point inside its plumb footprint over its underside along its normal, one placement;
corners and crossings on lines of constant s or w take the line's exact value, no tolerance).

P15 (the skin) runs in parallel on another branch and reserves the `skin-inner` keep-out class the deck stops under
(top COPLANAR_SET under it). Build against the class through the keep-out tiles as every other class; in tests, build
`skin-inner` keep-outs from the committed page's skin rows (each plate's underside slab) so the deck is testable alone.
Don't touch `skin/`.

Oracle: the committed Roof deck rows (`SeoulPlanRoof*.luau`): counts per lobe, pass and bay, and board geometry where
no decision changes it; the three kept boards `house.roof.deck.1.1.000.001` to `.003` stay; invariants for C2 to C7
(exact diagonal split with at most 4 right wedges; the window in closed form; one lift placement; a board that can't
fit is `roof.deck-board-lost` at source), cover closure (`deck-cover`), no board in `structure`, `lattice`, `node` past
its clearance. The misfit boards (F4) become named element exceptions by board id: list them in your report for the
tier table, don't edit the table. Crates: seoul-roof. Report the deck's timing (release, CPU user+sys).
