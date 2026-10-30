# Phase 5s notes: structural lock and lean snapshots

Brief: `docs/prompts/09-structural-lock.md`. Builder: BA1 (the session name at the time).

## Final record (b1, 2026-10-30)

Built and gated; waits for the director's review. Everything below this section is the working record (the pause record and the designs are history).

- **Release and branches.** `5s-r1` (e999cec) pushed as a backup, then rebased onto main with the dropped docs commit (496b9a1) redone; merged into main (add8a9a, then bd1b5bd with the ECLIPSE lock calls). Rojo is the director's, on the main checkout; b1 goes live by merging into main.
- **Preconditions (read-only, before any write).** All 27 Rojo-mapped scripts equal origin/main's mirrors; no session lock; Building 13551 / 766342801, Context 8930 / 717132973.
- **Classification as built** (DECISIONS 5s-3 to 5s-6). Systems: Structure, Core (walls, lobby, the fixed lift, service-lift and fire doors), Envelope (glass, fins, mullions, parked panels, portal ends), Stair, the rafts and soffit, the floors and sheets, the walls (hidden doors included), the lower ceilings; zones: the main-floor DJ Plinth, the water channels, the kitchen CounterWall and BackUpstand, the HWA coves, UMBRA's bulkhead, coffers and pilasters; ECLIPSE: SunkenLounge, DancePit, VipLedge, PitNosings, LoungeNosings, the VipRestroomDoor and the DjPlatform Plinth. Context: every tower and the own tower; the taxis unlocked.
- **Item 12, proof on the live place.** `Snapshot.rows` totals: Building 13551 / 766342801, Context 8930 / 717132973, an unparented `Build.slice` 487 / 393438148: equal to the old full-text snapshots. A one-part change (a CoveLip moved 0.5 in an unparented copy of Lower/HwaCoves and Lower/Bar): `rows changed 1 removed 1 added 1`, exactly two diff lines. (A part carrying a SurfaceLight moves its light's line too: four lines.)
- **Item 10.** `studio/snapshots/building.sums`, `context.sums` and `vertical-slice.sums` written byte for byte from those returns (row counts add up to each total). `building.txt`, `context.txt`, `vertical-slice.txt` and `vertical-slice-gate-a.txt` removed (no gate used the last).
- **Build.** The user's standing yes (BUILDER "Process rules", confirmed to b1 directly). `Building_Kit` built from a fresh clone (11 systems, 15 zones, 11 props steps; 13,178 parts) beside the live Building: `Snapshot.diff` against the live one 0 changed rows; instance classes, script sources, the 424 attributes, streaming modes and sign texts identical; no references from outside. Swapped in (old Building to `ServerStorage.Building_Pre5s`). `DalbitContext_Kit` built the same way (skyline, own tower, taxis): 0 changed rows, 40 attributes and the streaming modes identical; swapped in (old to `ServerStorage.Context_Pre5s`).
- **Gates.** locks.luau on the live roots: Building structural 2983, locked 2983, anchored 2983, not structural 10195 with 0 locked: PASS; Context structural 8794, locked 8794, anchored 8794, not structural 136 (the taxis) with 0 locked: PASS. Phase-end rows of both equal `building.sums` and `context.sums` byte for byte. The slice is exact (built by the locking modules). No literals added: the lock calls take chunk models and parts only.
- **Backups.** `Building_Pre5s` and `Context_Pre5s` deleted after the gate (BUILDER "Process rules"). The seven 5c1 `Building_*` backups are not b1's and stay for brief 10.
- **Docs.** TOOLING "Snapshot" and "Structural lock" (the docs commit), README §17 items 5, 7, 8, 9, §18, §19 (the device lighting-cost item dropped: the user, no FPS checks), §20; HANDOFF (snapshot row, 5s state, the structural-lock rule, the F9 lines dropped); BUILDER (frame time out of the Play gates); DECISIONS "Structural lock".
- **Open.** `docs/DIRECTOR.md` line 284 still names `vertical-slice.txt` (the director's file).

## Pause record (2026-10-28, form: pause)
- Phase / step: 5s not started. Item 1 (classify) is answered; waiting for the director's 5c1 review and release before the precondition checks.
- HEAD: this file's commit, on top of ff5d437 (pushed). Uncommitted on purpose: none of BA1's. Everything else in `git status` belongs to BA2's 5c1 work.
- Place: not held by BA1. BA2 holds it for 5c1; its snapshot is in `docs/detail-notes/5c1.md`. Rojo: BA1 never started or connected it (BA2 runs it as place holder).
- Transient changes left in the place: none by BA1. BA1 made no Studio reads or writes for 5s.
- Done this phase: item 1 classification proposed (quoted below) and accepted by the user, all as recommended (brief 09, "Item 1 answered").
- Half done: nothing.
- Waiting on: the director's release after the 5c1 review.
- Resume: (1) after the release, read the committed 5c1 code and re-check the new ECLIPSE pieces against the rule below; send the director only the new borderline cases; (2) run the brief's §1 preconditions (clean tree, mirrors and snapshots), then start Rojo per BUILDER.md "Starting Rojo" (the user presses Connect); (3) do part B (lean snapshot gates, items 8–12) before part A's build.

## Item 1: the proposal as sent

BA1 sent this to the director on 2026-10-28, from the HEAD mirrors at the time (before 5c1 was committed). The text is quoted word for word.

```text
BA1: here is my 5s item 1 proposal, which parts count as structural, for your answer. I read it from the HEAD mirrors only: no Studio, no edits, and BA2's uncommitted 5c1 files untouched. I'll re-check the new ECLIPSE pieces once 5c1 is committed.

The rule I propose: structural means the fixed architecture people walk on, lean on or look through, that is floors and their surfaces, slabs, decks, columns, walls, ceilings, façades, stairs, guards and balustrades, and the core. Not structural means anything that opens or moves, gives light or sound, or stands on the floor as furniture, fittings or props.

LOCKED (structural)
- Systems.Structure: all of it (decks, slab and ledges, mega columns, the cruciform column).
- Systems.Core: the outer walls and the lift lobby (walls, floor and ceiling).
- Systems.Stair: steps, waist, landings, glass guards and the void balustrade. Also the LightShaft's Skin and Core: it's an architectural shaft, and its lights stay attached to the Core part.
- Systems.Envelope: all glass, mullions and fins. The fins are static (the KineticFins name is decorative).
- Systems.Main: StoneFloor, StoneFloorInterior, the OakRaft_South raft, and the kitchen wall itself.
- Systems.Portal: the two glass lines, paving, LawnBed with its kerbs, the two portal ends (including PortalEndInvisibleWall) and the Soffit.
- Systems.EastWing: the floor.
- Systems.Lower:
  - floors: HwaFloor, UmbraFloor, EclipseFloor
  - the DancePit (steps, floor, rim risers and rim rails)
  - the VipLedge and its rails
  - every perimeter, interior, partition, vestibule and private-room wall
  - the GlassBar glass
  - the Ceilings skins
- Raft.raft: every model, i.e. the fascias, slats, diffuser, top panel, hangers and cut-out brass. That includes the zone rafts in Main/Dining and EastWing/Dining.
- Context: every part of every Skyline tower and of OwnTower, their _Detail models included.

UNLOCKED (not structural)
- Furniture, props and table settings, plus the slice's tables, the cabana and the terrace grill inside Systems.Main and Systems.Portal.
- Lights:
  - Systems.Lighting, raftLights and soffitLights, with their invisible carriers
  - the ECLIPSE Strips and VipRailStrips
  - lamps, sconces, chandeliers and wash carriers
- Systems.Sound, including the invisible emitter carriers.
- Systems.Spawn: the LobbySpawn.
- Every door leaf that opens: FlushDoorLeaf, InnerDoorLeaf, the kitchen DoorLeaf, the UMBRA bookcase leaves and the CoreDoorLeaf pocket leaves.
- Context: the Taxis model.

BORDERLINE, each with my recommendation
1. Balustrades and glass guards (stair, void, pit rim, VIP rails): LOCK. They're guarding and they sit on the slab edges; dragging one leaves a hole.
2. Built-in bar counters and back-bars (HWA bars, communal counter with its ember trench, the ECLIPSE service bar, coat check, security podium, the main-floor host desk): UNLOCK. They're joinery the 5c phases still refine, and the user wants fittings editable. The alternative is to lock them as built-ins.
3. DJ plinth (the ECLIPSE DjPlatform Plinth): LOCK the plinth, because it's a raised floor like the VIP ledge. UNLOCK the console and speakers on the same chunk. Also UNLOCK the main-floor DjBooth console.
4. Sunken pit steps: LOCK (item 1 above, as floor).
5. Invisible walls: LOCK PortalEndInvisibleWall, since it's the portal end's barrier. The slice's SliceBounds only exist in the unparented slice, which isn't in Workspace, so the gate doesn't see them; they lock or not by the same rule with no effect. UNLOCK the invisible light and sound carriers (fixtures).
6. Fixed core lift and service-lift doors (ServiceLiftDoor, the lobby's brass lift doors): LOCK. They never open and act as cladding on the core walls. The alternative is to unlock every door leaf, for one simple rule.
7. Kitchen CounterWall and BackUpstand: LOCK, because they're full-height walls (to zWall). The counters, island, pass, appliances, trough hood, butcher display and wall shelves stay UNLOCKED.
8. Ceiling detail: LOCK the HwaCoves coves, the UMBRA ceiling bulkhead (Fitout.soffit with its coffers) and the UMBRA pilasters, since they're architecture. UNLOCK the UMBRA sconces in the same WallDetail chunk, and the backlit banquette panels.
9. Main-floor water channels (WaterChannel_*): LOCK the basin and water, as they sit in the slab recess. My recommendation is to LOCK the cubes too, as part of the channel; the alternative is to unlock them as props.
10. Garden planters (troughs with trees) and UMBRA potted trees: UNLOCK, as landscape fit-out.
11. Private-room sliding screens (Fitout.screenFront): UNLOCK, as fit-out.
12. CoreWordmark on the core wall: UNLOCK, as signage the user may nudge.

How this maps to the Kit, for item 2: most structural pieces are whole chunks, but a few chunks mix structural and movable parts: Core.floor (Walls vs Doors), Systems.Lower's Walls chunk (walls vs the two door leaves), KitchenWall (wall vs DoorLeaf), DjPlatform (plinth vs console and speakers) and UMBRA WallDetail (pilasters vs sconces). So I'd make the rule per part, not per model: Kit.structural(target) sets a Structural attribute and Locked on target's BaseParts and asserts Anchored. It's called once per structural chunk, or on just the structural parts of a mixed chunk. Nothing is locked by default, and the gate reads the attribute. The Snapshot line format doesn't change.
```

## Item 1: the user's answers

Recorded in brief 09 under item 1 (commit 01b7fe5). The user, 2026-10-28, accepted everything as recommended:
- Locked: balustrades and glass guards; the DJ plinth (its console and speakers unlocked); the pit steps; PortalEndInvisibleWall; the fixed lift doors (ServiceLiftDoor, the lobby's brass lift doors); the kitchen CounterWall and BackUpstand; the HWA coves, and UMBRA's bulkhead, coffers and pilasters; the water channels with their basin, water and cubes.
- Unlocked: built-in bar counters and back-bars (the HWA bars, the communal counter, the ECLIPSE service bar, the coat check, the security podium, the host desk); planters and potted trees; the private-room screens; the CoreWordmark.
- Mechanism: per part. Kit.structural(target) sets a Structural attribute and Locked, and asserts Anchored; the gate reads the attribute.
- Still to do: re-check the new 5c1 ECLIPSE pieces by the same rule, and send the director only the new borderline cases.

## Part B design (b1, 2026-10-29, written offline during the hold)

Prerequisites, all read in full before starting: docs/prompts/09-structural-lock.md (§2 B items 8–12, §3 gate), docs/BUILDER.md ("Using Roblox Studio", "Starting Rojo"), docs/TOOLING.md ("Snapshot: prove two builds are the same", the build recipes at lines ~60–110 and ~225–256), studio/build/Snapshot.luau.

Decided: **row granularity is option (a)** (the user, 2026-10-29, as recommended; recorded in brief 09 under item 8, commit 08cf30b). Rows follow the Folder nesting, with each zone and its Props as separate rows. `Snapshot.rows(root, modelRows)`: Building false, Context true. Rejected: (b) zone and Props merged; (c) rows by ModelStreamingMode, because it ties snapshots to streaming, which phase 7 may change. File it in DECISIONS at the record step. The director also said b1 edits BUILDER.md (including the "Until phase 5s adds the functions" lines) in the 5s commit. The director updates DIRECTOR.md and DIRECTOR-HANDOFF.md after b1's report.

### Behaviour and invariants

- Snapshot line format and `Snapshot.sum` are unchanged (`partLine`, `lightLine`, `audioLine` are untouched). So the brief's item 4 holds automatically: `Locked` and the `Structural` attribute are not in any line.
- `count` counts Snapshot **lines** (parts, lights, audio instances), not parts. For example, Building is 7,931 lines but 7,627 parts.
- **The total row = `Snapshot.take(root)`'s last line, exactly.** It comes from one global sort over all lines and one `sum` over the joined body. Row checksums do not add up to it (the Sonnet check on the committed files confirms this offline).
- **Every line falls in exactly one row**, so the row counts add up to the total count. A row's checksum is computed like `take`'s: its sorted lines, each followed by "\n", then `sum`.
- Rows are keyed by paths relative to the root, never including the root's name. So `Building_Kit`, `Building` and an unparented `Folder` all give the same keys.
- The result is one small string with no instance lines (about 37 rows for Building, 13 for Context). `diff` returns at most `DIFF_CAP` lines.

### Ownership

- **Snapshot** (studio/build/Snapshot.luau) owns the line format, the checksum, the row partition mechanism and the diff. It holds no instance names and no per-root lists.
- **Which partition a root uses** is one boolean the caller passes: `modelRows`. Building and the slice pass `false`; Context passes `true`. The recipes in TOOLING and the README state it next to each root. It is not hidden in a root-name switch.
- The `.sums` tables in studio/snapshots/ are the repo's reference. Studio can't read repo files (HttpService is disabled), so a Sonnet subagent compares the rows Studio returns with the committed file (`diff` or `cmp`).

### Item 8: `Snapshot.rows(root, modelRows)`

Row key: walk from the root down to the instance's parent. Add each Folder's name. Stop at the first ancestor that isn't a Folder. If that ancestor is a Model and `modelRows` is true, add its name too. Join the names with "/". An instance with no Folder (or row Model) ancestor goes in the `(root)` row. Parentheses never appear in the kit's instance names.
- Building (false): Structure, Core, …, Main, Main/Hall, Main/Hall/Props, …, Lower/Eclipse, Lower/Eclipse/Props, …, Sound. A Folder inside a chunk Model doesn't split a row (the walk has already stopped).
- Context (true): Skyline/NW … Skyline/WSW-mid, OwnTower, Taxis. Taxis/Routes is a Folder inside the Taxis Model, so it stays in Taxis.
- The slice (false): its system folders.

Output, sorted by key, one row per line, then the total row:
```
<key> count <n> checksum <sum>
(total) count <N> checksum <S>
```
Every row ends in "\n", `(total)` included. So the return is byte-identical to the `.sums` file, and `cmp` compares them exactly. Parse it from the right (keys may contain spaces). The function asserts that no name on a key path contains "\n" or starts with "(", so the `(root)` and `(total)` sentinels can't collide with a real name. The assert also rejects an empty name and any name containing "/" or "|", so no two paths can produce the same key and diff lines parse cleanly. If a kit name trips it at item 12, that is a finding to report, not something to work around.

Code shape (Luau, in Snapshot.luau):
- Pull the classify-and-format step out of `Snapshot.lines` into `local function lineOf(d)`, which returns the line or nil. `lines` keeps its exact behaviour; render_elevations.py uses it.
- `local function body(sorted)` returns `table.concat(sorted, "\n") .. "\n"`, the same rule as `take`. `take` uses it too, so the total row equals `take`'s last line by construction, even for an empty root (body "\n"). A row key only exists if it has at least one line.
- `local function collect(root, modelRows)` makes one pass over `root:GetDescendants()`. It caches the key per parent instance and returns `byKey` (key → list of lines) and `all` (every line).
- `Snapshot.rows(root, modelRows)`: `assert(type(modelRows) == "boolean")`, then collect. Sort each key's lines, then emit the rows in sorted key order. Sort `all` and emit `(total)`.
- `Snapshot.take` and `Snapshot.lines` keep their behaviour.

Cost: `sum` runs over every byte twice, once for the rows and once for the total, so about twice `take`'s time. Body bytes (offline, the committed files): Building 1,422,562, Context 1,667,982, slice 88,244. Measure the time at item 12.

Offline arithmetic check (Sonnet subagent, scratchpad chk.py, read-only, at 4dfaa98). Each committed file's body recomputes to its last line: building 7931 / 259199450, context 8930 / 717132973, vertical-slice 487 / 393438148, gate-a 495 / 844959408. Every file is sorted bytewise. The files were split into groups (part, light, other) and each group sorted and summed. Those group checksums do not add up to the total (building: 847322706 against 259199450). Merging the groups and re-sorting them as one list reproduces the total exactly. This confirms the total needs its own global pass.

### Item 9: `Snapshot.diff(a, b, modelRows, cap)`

- `a` is the reference: the backup copy, or the live copy when the new build is the unparented one. `b` is the candidate.
- Collect both. For each key in either root, sort both line lists and walk them together as multisets. Lines only in `a` are `-`; lines only in `b` are `+`.
- Output: `a (total) count … checksum …`, `b (total) count … checksum …`, `rows changed <k> removed <r> added <s>`, then at most `cap` lines of `- <key> | <line>` / `+ <key> | <line>`, in key order.
- `cap` defaults to `Snapshot.DIFF_CAP = 200`. Its comment gives the reason: it keeps one execute_luau return small. The brief suggests 200.
- Every output line ends in "\n".
- If a part moved between rows (hierarchy changed), it shows as `-` in one row and `+` in another. That is correct.
- **Tracing a snapshot diff to constants** in TOOLING keeps its method. It reads the removed and added lines from `diff` instead of from exported text.

### Item 10: the repo tables

- Add studio/snapshots/building.sums (`rows(Building, false)`), context.sums (`rows(DalbitContext, true)`) and vertical-slice.sums (`rows(<unparented Build.slice>, false)`). Write each file byte for byte from the Studio return, with a trailing newline.
- Delete these in the same commit, with `git rm` on literal paths (the hook): studio/snapshots/building.txt, studio/snapshots/context.txt, studio/snapshots/vertical-slice.txt, studio/snapshots/vertical-slice-gate-a.txt. No gate uses gate-a (grep: only TOOLING:478, HANDOFF:32 and prompts/02 describe it).
- The tables are "as of the 5s commit". Part A's lock must not change them (brief item 4), so the tables taken at item 12 are the final ones. Re-check them after part A's build.
- Always call `rows` and `diff` from the current `DalbitBuild` clone, whichever modules built either root. A `DalbitBuild_*` backup's own Snapshot may predate `rows` and `diff`.
- Slice on a mismatch: `diff(<slice built by ServerStorage.DalbitBuild_<backup> clone>, <slice built by the current clone>, false)`. This needs a module backup in ServerStorage. A phase that changes modules keeps `DalbitBuild_*` until the director's review (BUILDER.md). Write this in TOOLING.

### Item 11: docs (b1's paths only)

- docs/TOOLING.md:
  - module table line 47: the API is now `take`, `lines`, `rows`, `diff`, `sum`;
  - the build recipes (~60–110, 225–242): return `S.rows(root, false)` instead of `S.take(...):match(...)`, and compare with the .sums;
  - the log-export recipe (~248–256): keep it only for render_elevations.py's `--log` rows; drop its snapshot use;
  - "Snapshot: prove two builds are the same" (424–480): the line format stays; add rows, diff, the `modelRows` rule per root, a call example, the three .sums files; drop paging (line 461) and the full-text Python check;
  - the dated "Observed" notes (581–599) stay as logs.
- docs/HANDOFF.md: line 32 (snapshots row → .sums), 96 and 106 (references to .txt). Fix the slice figure: HANDOFF:96 says 489 / 546628619, while 72 and TOOLING:475 say 487 / 393438148. Take the value measured at item 12, not either of these.
- Workspace.README and its mirror: §17 item 4 Snapshot (767–768), item 5 Rebuild (854–858), item 7 Rebuild (881–884), §18 line 895, §20 lines 1066–1067 and 1117–1120. Rojo doesn't map the README. Push it to the place with TOOLING's line-patch recipe (`push.py`), which is a place write and needs the user's yes. Then check the place copy against the mirror by checksum.
- docs/BUILDER.md:98–103 ("Snapshot gates return numbers"): state the method (`rows`, then `diff` against the backup on a mismatch, then compare with the .sums). Drop the "Until phase 5s adds the functions" sentence. The director gave b1 this edit.
- Not b1's to edit; the director edits these after b1's report: DIRECTOR.md:270 and DIRECTOR-HANDOFF.md:108/128/147.
- Write only the method, never "previously". Leave past logs as they are (SESSION-LOG, DECISIONS history, prompts, notes, detail-notes).

### Item 12: proof on the current build (after release, Rojo connected, the user's yes to push Snapshot.luau)

1. Check the preconditions (brief §1). Push Snapshot.luau through Rojo, then check the place copy against the mirror by checksum. Run the checks below from a fresh clone (`DalbitBuild:Clone()`), because require caches.
2. `rows(workspace.Dalbit.Building, false)`: `(total)` must equal BA2's 5c1 count and checksum (taken from b2's 5c1 commit or report). The row counts must add up to the total.
3. `rows(workspace.DalbitContext, true)`: `(total)` must be 8930 / 717132973.
4. Slice: an unparented `Build.slice`. `rows(...).(total)` must equal `take`'s last line, and the committed vertical-slice.txt total.
5. One-part change: `local c = workspace.Dalbit.Building:Clone()` (unparented). Pick a BasePart in `c` that has no Light, AudioEmitter or other descendants and is not a Wire end. Move it +1 in Y. Then:
   - `rows(c, false)` against the live rows: exactly one row differs;
   - `diff(workspace.Dalbit.Building, c, false)`: `rows changed 1 removed 1 added 1`, and two lines.
   - Destroy `c`.
   This is read-only for the place: the clone is never parented. Also check that an untouched clone's rows equal the live rows.
6. Record the elapsed time of `rows` for Building and Context in the phase notes.
7. Write the three .sums and run item 10's deletes.

The gate for part B (brief §3): steps 2–5 pass, and Snapshot.luau, the README and their mirrors match by checksum.

### Literal grep (brief §3)

The binding rule (README §17, DIRECTOR.md:83/267) covers the Build and Context constructors' numeric literals. Snapshot is gate tooling. Its numbers are the checksum's 31 and 1000000007, the colour conversion's 255 and 0.5, and the new `DIFF_CAP = 200`. Each is a named constant or part of the documented line format. Report them in the grep result as declared, not stray.

### Hazard at release

**Before editing any mirror under studio/build/ or studio/context/, run BUILDER.md "Starting Rojo" step 1** (`curl -s localhost:34872/api/rojo` and `ServerStorage.__Rojo_SessionLock`). If b2's Rojo is still connected, a mirror save writes into the place through b2's session. Hold all mirror edits until b2 has disconnected and b1 has connected its own session.

### Draft and offline test

The scratchpad files named below (the draft and snaptest/test.luau) were session-local. The draft is the code in commit 7c4952d, and the results are recorded here.

- Draft: scratchpad/Snapshot.draft.luau (the whole module, with `lineOf`/`body` pulled out, and `rows`, `diff`, `DIFF_CAP` added; luau-analyze is clean). It goes to studio/build/Snapshot.luau only at release, after the Rojo check above.
- A default-model subagent tested it with a mock instance API (scratchpad/snaptest/test.luau; run `luau test.luau` there). After b1 tightened the name assert, it passes 35 of 35 checks:
  - `(total)` equals `take` on Building- and Context-shaped trees, an empty root, and 9,000 lines;
  - the keys for both shapes are as specified;
  - `take` and `lines` are byte-identical between the current module and the draft;
  - diff: one change gives 1/1/1, an identical copy gives 0/0/0, the multiset and cap cases are right;
  - all the asserts fire;
  - every line ends in "\n";
  - Luau's sort order equals Python's bytes order.
  CLI cost on 9,000 lines: take 0.03 s, rows 0.04 s, diff 0.06 s. Studio will be slower because of property reads.
- Item 12's one-part change must move a bare part: a part carrying Lights or an emitter changes more lines (1/3/3 measured).

### Non-goals

- No change to the line format or to `sum`.
- No new gate script for snapshots: the TOOLING recipes are enough. The locks gate is part A.
- No change to the place's hierarchy.
- No edits to the director's files.

### Branch `5s` state and release checklist (b1, 2026-10-29)

Branch `5s` (pushed), in worktree /Users/kyle/Desktop/k-bbq-roblox-5s:
- 7c4952d: Snapshot rows/diff (code). The Snapshot draft above is already on the branch.
- bb54942, 92ee49b: Kit.structural, the constructor calls, locks.luau (code, subagent).
- 496b9a1: docs only (TOOLING snapshot recipes and the Structural lock entry, BUILDER's snapshot lines, README §17 items 5/7/8). If it conflicts with b2's record step, drop it and redo it after the rebase.

At release, in order:
1. Rebase `5s` onto the director's post-5c1 commit. Resolve docs against b2's rewrite; never touch b2's work.
2. Re-check the line numbers. Add the ECLIPSE calls: DancePit, VipLedge, the ECLIPSE DjPlatform Plinth, SunkenLounge. Re-check the new 5c1 ECLIPSE pieces against the rule, and send the director only the new borderline cases.
3. After the rebase:
   - HANDOFF: the snapshots row → .sums; the references at lines 96 and 106; the rule line (Kit.structural, and the locks gate runs with the snapshot gates).
   - TOOLING module table: rows/diff/DIFF_CAP, Kit.structural.
   - TOOLING "Persistent streaming check": it quotes 8,911; fix it to the current count.
4. Brief §1 preconditions (as amended on main): compare the live Building with the count and checksum recorded at b2's 5c1 commit, not with building.txt, which 5c1 doesn't regenerate. Expect a small rebase in BUILDER.md, where b2 edits the "Starting Rojo" step.
   - Rojo per BUILDER: check that b2 has disconnected first.
   - With the user's yes, push the modules and the README, then check the mirrors by checksum.
   - Push Kit before any Context build or locks gate.
5. Item 12 proof. Then write the .sums files and delete the four .txt files (literal paths, one command each).
6. Part A build: siblings, then the gates (rows equal to the .sums, locks gate PASS, slice exact), then swap, keep the backups, and the user saves.
7. DECISIONS: item 8 (option a), item 1 and its follow-ups. Then SESSION-LOG and the notes. Commit to main, push, report.

## Part A call-site map (a subagent's read-only survey at HEAD 619ee37; the code on this branch supersedes its line numbers)

### 5s part A: where `Kit.structural(target)` is called

Read-only design notes for b1. Every line number is at HEAD 619ee37 (committed files only). While I was
reading, b2 began uncommitted edits to Build.luau, Club.luau, ClubRig, StripMotion and Kit.luau in the
working tree, so I rechecked every Build.luau, Club.luau and Kit.luau number against
`git show HEAD:<path>`. Line numbers in b2's working copy differ, for example the Eclipse zone. The
constructor modules, Fitout, Core, Walls, Snapshot and Context had no working-tree changes. No Studio
reads, no repo edits.

Labels: **[read]** means the file:line shows it. **[inferred]** means it is my judgement from the rule
or the accepted list, and b1 needs to confirm it.

### 0. What the helper has to do (requirements that follow from the code)

- **It must recurse.** [read] Chunks nest Models: `Structure.deck` puts its edge-band Models inside
  the chunk (Structure.luau:85-89). `Facade.balustrade` makes its own Model inside the caller's chunk
  (Facade.luau:187-198). `Stair.stair` nests Guards, VoidBalustrade and LightShaft (Stair.luau:63,
  99, 108). `Core.floor` nests Walls, Doors, LiftLobby and the LobbyFloor chunk (Core.luau:36-92).
  So one call per chunk only works if `Kit.structural` walks `target:GetDescendants()` (plus target
  itself when it is a BasePart) and touches only BaseParts.
- **Return target.** This is a suggestion: it allows `return Kit.structural(flush(folder))` in the
  constructors.
- **The Anchored assert never fires on today's code.** [read] Every part goes through `Kit.finish`,
  which sets `p.Anchored = true` (Kit.luau:1092). That covers `Kit.box`, `boxAt`, `cylinder`,
  `segment` and `tube` (Kit.luau:1114-1182), `Kit.subtract` (1184-1198), `Club.part`
  (Club.luau:55-66), `Context.partAt` (Context.luau:375-384) and the taxi locals
  (Context.luau:1535-1560). The assert only guards future code.
- **Snapshots are unaffected.** [read] `partLine` writes neither `Locked` nor attributes
  (Snapshot.luau:29-51), and the line text does not depend on names or hierarchy (Snapshot.luau:1-5).
  Setting the attribute and `Locked` leaves the full text and the per-row checksums unchanged.
- **Order matters in mixed chunks.** Calling it on a Model locks only the parts that are in the
  Model at the time of the call. Several mixed chunks rely on this (section 2).

### 1. The design fork: inside the constructor, or at the call site

[read] By my grep of `studio/build/Build.luau`, `studio/build/Build/*.luau` and
`studio/context/Context.luau`, these constructors are only ever called for structural pieces:

| Constructor | Its return line, where the call goes | Called from |
|---|---|---|
| `Structure.slab` | Structure.luau:23 | Build.luau:53 (slice), 282 |
| `Structure.megaDeck` | Structure.luau:72 | Build.luau:62, 63 (slice only) |
| `Structure.deck` | Structure.luau:90 | Build.luau:265, 266 |
| `Structure.megaColumn` | Structure.luau:103 | Build.luau:65 (slice), 290 |
| `Structure.cruciform` | Structure.luau:121 | Build.luau:292 |
| `Stair.stair` | Stair.luau:119 | Build.luau:315 |
| `Facade.facadeBays` | Facade.luau:90 (noFins: glass only, fins nil) and 92 (glass and fins) | Build.luau:67 (slice), 334, 354 |
| `Facade.glassLine` | Facade.luau:166 | Build.luau:89, 92 (slice), 406, 409, 577, 582 (GlassBar) |
| `Facade.portalEnd` | Facade.luau:180 | Build.luau:103 (slice), 422, 423 |
| `Surfaces.tileField` | Surfaces.luau:78 | Build.luau:72, 97 (slice), 362, 367, 414, 416, 428, 454; Core.luau:92 (LobbyFloor) |
| `Surfaces.lawn` | Surfaces.luau:104 | Build.luau:99 (slice), 419 |
| `Surfaces.boards` | Surfaces.luau:118 | Build.luau:457 (UmbraFloor) |
| `Surfaces.sheet` | Surfaces.luau:127 | Build.luau:459 (EclipseFloor) |
| `Raft.raft` | Raft.luau:110 | Build.luau:74 (slice), 369, 845 (`zoneRaft`: CoreSide, North*, Wing, Kitchen) |
| `Raft.soffit` | Raft.luau:134 | Build.luau:104 (slice), 424 |

`Facade.balustrade` (Facade.luau:186) is only called inside chunks that are locked whole: DancePit,
VipLedge and Stair (Build.luau:494, 497, 509, 511; Stair.luau:101-104). It needs no call of its own.
An internal call there would be harmless.

`Raft.raftLights` and `Raft.soffitLights` (Raft.luau:116, 140) are lights. They get no call.

**Recommendation [inferred]:** put one call inside each constructor above, on `m` (or on the flushed
model) at the line listed. The constructor is where "this is structural" is decided once. This
covers Build.slice, Build.building and Core's LobbyFloor with no extra call. It is what makes
item 5 "yes".

The other option is to put the calls at the Build.luau call sites. Then every slice call site
(Build.luau:53, 62, 63, 65, 67, 72, 74, 89, 92, 97, 99, 103, 104) needs its own copy, and
Core.luau:92 too. The two sets can drift apart.

Constructors that are *not* used only for structure keep their calls at the call site: `Fitout.block`
(CounterWall vs. the desks, counters and consoles) and `Kit.box`.

### 2. Every structural item: call site and target

"Internal" means it is covered by section 1, with no call in Build.luau.

### Systems (Build.luau; the function is `Systems.<prefix>` of each row, e.g. `Systems.Lower`)

| Item (accepted list) | Built at | Call | Target |
|---|---|---|---|
| Structure: decks, slab and ledges, mega columns, cruciform | Build.luau:265, 266, 282, 290, 292 | internal (Structure.*) | chunk Models MegaDeckBelow, MegaDeckAbove, MainSlab, MegaColumn_*, CentreColumn_B2 |
| Core: outer walls, lift lobby, lobby floor, ServiceLiftDoor | `Systems.Core` Build.luau:299, 306 → `Core.floor` (Core.luau:48, 56, 88-89, 92) | in Core.luau (mixed, see section 3) | sub-Models `walls`, `lobby`; LobbyFloor internal; ServiceLiftDoor leaves |
| Stair: steps, waist, landings, guards, void balustrade, LightShaft Skin and Core | Build.luau:315 | internal (Stair.luau:119) | chunk MonolithicStair, whole |
| Envelope: glass, mullions, fins (main and lower, tinted included) | Build.luau:334, 354 | internal (Facade.luau:90/92) | Glass* and Fins* chunk Models |
| Main: StoneFloor, StoneFloorInterior | Build.luau:362, 367 | internal | tileField chunks |
| Main: OakRaft_South | Build.luau:369 | internal | raft chunk |
| Main: kitchen wall | Build.luau:373-381 | **mixed**: Build.luau, insert between 379 and 380 | `m` (KitchenWall) before the DoorLeaf is added |
| Portal: GlassInterior, GlassEast | Build.luau:406, 409 | internal | glassLine chunks |
| Portal: Paving, PavingNorth | Build.luau:414, 416 | internal | tileField chunks |
| Portal: LawnBed and kerbs | Build.luau:419 | internal | lawn chunk |
| Portal: SouthEnd, NorthEnd (with PortalEndInvisibleWall) | Build.luau:422, 423 | internal | portalEnd chunks |
| Portal: Soffit | Build.luau:424 | internal | soffit chunk |
| EastWing: floor | Build.luau:428 | internal | tileField chunk |
| Lower: HwaFloor, UmbraFloor, EclipseFloor | Build.luau:454, 457, 459 | internal | tileField, boards, sheet chunks |
| Lower: DancePit (steps, floor, rim risers, rim rails) | Build.luau:473-500 | Build.luau, before `flushPit(f)` at 500 | `pit` |
| Lower: VipLedge and rails | Build.luau:502-514 | Build.luau, before `flushVip(f)` at 514 | `vip` |
| Lower: perimeter, interior, partition, vestibule walls | Build.luau:517-552 | **mixed**: insert after 541, before 543 | `walls` before FlushDoorLeaf (543) and InnerDoorLeaf (551) |
| Lower: private-room walls | Build.luau:554-572 | Build.luau, before `flushRooms(f)` at 572 | `rooms` |
| Lower: GlassBar glass (Folder `GlassBar`, 576) | Build.luau:577, 582 | internal (glassLine) | GlassNorth, GlassWest, GlassEast chunks |
| Lower: Ceilings skins | Build.luau:586-595 | Build.luau, before `flushCeil(f)` at 595 | `ceil` |

### Zones (Build.luau)

| Item | Built at | Call | Target |
|---|---|---|---|
| Zone rafts (CoreSide, North*, Wing, Kitchen) | `zoneRaft` Build.luau:845, called from `Zones.Main.Dining` 863, 865, `Zones.EastWing.Dining` 888, `Zones.Main.Kitchen` 969 | internal (Raft.raft); `raftLights` at 846 stays unlocked | OakRaft_* chunks |
| Water channels (kerbs, water, basin, cubes) | `Zones.Main.Hall`, Build.luau:779-787 | Build.luau, before `flush(f)` at 787 (`Fitout.channel` is only used here, so an internal call is the other option) | `m` (WaterChannel_*) |
| Kitchen CounterWall | `Zones.Main.Kitchen`, Build.luau:1016-1018 | Build.luau, before `flush(f)` at 1018 (not in `Fitout.block`, which is shared) | `m` (CounterWall_*): CounterWall and CounterWallKick only |
| Kitchen BackUpstand | `Zones.Main.Kitchen`, Build.luau:1020-1023 | Build.luau, before `flush(f)` at 1023 (or wrap the `Kit.box` at 1022) | `m` |
| HWA coves | `Zones.Lower.HwaCoves`, Build.luau:1523-1539 | Build.luau, before `flush(f)` at 1539 | `m` (Coves). See section 3, item 6, for CoveGlow |
| ECLIPSE DjPlatform plinth | `Zones.Lower.Eclipse`, Build.luau:1872 | **mixed**: `Kit.structural(Kit.box(m, "Plinth", ...))` | the Plinth part |
| UMBRA bulkhead and coffers | `Zones.Lower.Umbra`, Build.luau:1923-1933 | Build.luau, before `flush(f)` at 1933 | `m` (Ceiling: Fitout.soffit Bulkhead/BulkheadReveal and the Coffer boxes; no lights in it) |
| UMBRA pilasters | `Zones.Lower.Umbra` Build.luau:2033 → `Fitout.pilaster` Fitout.luau:1194-1199 | **mixed**: inside `Fitout.pilaster`, capture both `offFace` returns (1196, 1197) | the Pilaster and PilasterCapital parts |

### 3. Mixed chunks, confirmed against the code

1. **Core.floor** (Core.luau:18-94). [read] The chunk `m` holds four children: Model `Walls`
   (36-48), Model `Doors` (50-56 and 84), Model `LiftLobby` (61-89) and the LobbyFloor tileField
   chunk (92).
   - `Kit.structural(walls)` at Core.luau:48 (Wall_south/north/west/east only).
   - `Kit.structural(lobby)` at Core.luau:88-89. This covers LobbyWall, every LiftDoor (77, the
     brass lift doors) and LobbyCeiling with its light (85-87).
   - LobbyFloor is covered internally by tileField. If you call at the call site instead, it is
     `Kit.structural(Surfaces.tileField(...))` at Core.luau:92.
   - Doors: `Walls.door` returns `m, leaves` (Walls.luau:157). Core.luau:56 drops the list. Change
     it to `local _, svc = Walls.door(leaves, "ServiceLiftDoor", ...)` and lock each leaf.
     CoreDoorLeaf (53) stays unlocked. FireDoor (84) is not classified (section 5).
   - How the code tells them apart: by sub-Model variable, plus the leaf list for ServiceLiftDoor.
2. **Systems.Lower `Walls`** (Build.luau:517-552). [read] Every wall is built through `wall(...)`
   and `Walls.wall` (523-541) before the first leaf (543 FlushDoorLeaf with `Walls.swing` at 550;
   551 InnerDoorLeaf). The code tells them apart by build order: call `Kit.structural(walls)`
   after 541.
   - Fragile: a wall added after 543 would be missed. The other option is per-leaf exclusion,
     which the helper doesn't offer.
3. **KitchenWall** (Build.luau:373-381). [read] `Walls.wall` (378-379) comes before `Walls.door`
   "DoorLeaf" (380). The code tells them apart by build order: `Kit.structural(m)` between 379
   and 380.
4. **DjPlatform** (Build.luau:1869-1883). [read] It holds the Plinth (`Kit.box`, which returns the
   part, 1872), the Console (`Fitout.block` with `led = "W"`, which adds a Light, Fitout.luau:119-121),
   the Speaker_i Models (`Club.speakerStack`, 1875) and the Monitor_i Models (1880). The code tells
   them apart by the return value: lock the part from 1872 only.
5. **UMBRA WallDetail** (Build.luau:2017-2041). [read] `Fitout.pilaster` and `Fitout.sconce` both
   build into the shared `m` and return `m` (Fitout.luau:1194-1213). The sconce shade carries a
   Light (1212). The code can't tell them apart at Build.luau.
   - Put the call inside `Fitout.pilaster`. It is called only at Build.luau:2033 [read, grep].
     `offFace` returns the part (Fitout.luau:898). Locking by name (`Pilaster`/`PilasterCapital`)
     would be a second list.
6. **HWA Coves** (Build.luau:1523-1539). This one is new: the notes don't list it. [read]
   `Fitout.cove` adds a CoveGlow part with `Kit.light(glow, "Cove")` (Fitout.luau:917-919) next to
   CoveLedge and CoveLip. The accepted list says "lock the HWA coves". The rule says anything that
   gives light is not structural.
   - Recommendation [inferred]: lock the whole chunk. The precedent is the LightShaft Core, which
     the accepted list locks with its lights on it.
   - Alternative: capture the CoveLedge and CoveLip returns inside `Fitout.cove` (915-916) and
     leave the glow out.
7. **Facade.glassLine parked panels**. This one is new and minor. [read] The `panel()` parts
   (`Panel*Frame*`, `Panel*Glass`, Facade.luau:137-148) are parked sliding-door panels, built static
   with no script. They sit in the Portal glass lines and the GlassBar.
   - The accepted list locks "the glass lines" and "the GlassBar glass" whole, so they get locked.
   - That is inconsistent with the static kitchen DoorLeaf and InnerDoorLeaf, which are unlocked. If
     b1 wants consistency, the code can tell the panels apart inside `panel()`.

Checked and found not mixed [read]: DancePit, VipLedge, PrivateRooms, Ceilings, SunkenLounge,
WaterChannel_*, CounterWall_*, BackUpstand, UMBRA Ceiling, MonolithicStair and every
Structure/Facade/Surfaces/Raft chunk.

### 4. Structural parts that carry a Light, emitter or Script, or that move

[read]

- **Lights on locked parts:**
  - LiftLobby LobbyCeiling, light "LobbyCeiling" (Core.luau:87).
  - LightShaft Core, four "Shaft" lights (Stair.luau:113-117).
  - HWA CoveGlow, "Cove" (Fitout.luau:919), if Coves is locked whole.
  - No other locked chunk holds a Light. Rafts keep theirs on separate `raftLights` chunks
    (Raft.luau:116-125). The portal soffit's are on `soffitLights` (140-153).
- **AudioEmitters:** only in `Sound_*` chunks (Build.luau:659-716). None are locked.
- **Scripts and what moves:**
  - DoorSwing goes into FlushDoorLeaf (Walls.swing at Build.luau:550, the leaf part itself) and into
    the UMBRA bookcase leaf chunks (2046). It also moves the books through "Carry" (2530-2535).
    None of these is locked.
  - The kitchen DoorLeaf (380) and InnerDoorLeaf (551) never move: they are parked static.
  - StripMotion goes into the Strips chunk (clone 1853, parent 1867). It moves the wave bars and changes the Halo
    Glow's transparency. Unlocked.
  - ClubRig goes into the Rig (clone 1624, parent 1660). It moves the heads' Pan/Tilt and the lasers. Unlocked.
  - ClubMuffle goes into Sound_Eclipse (clone 694, parent 712). It only reads the leaf.
  - SeatResponse goes into the grill tables (Furniture). It moves hoods and vents. Unlocked.
  - TaxiMotion goes into Taxis (Context.luau:1611-1613). It moves the taxis. Unlocked.
- **Result:** no locked part is moved by a script, and no script sits inside a locked chunk, as
  long as the two order-based calls in section 3 (items 2 and 3) sit before the leaves.

### 5. Pieces the classification does not clearly cover (all need b1's re-check)

Every recommendation here is [inferred] from the rule. The code facts are [read].

**New since the classification (committed in d98d792; b2's work, read at HEAD):**

| Piece | Where | What it is | Lean |
|---|---|---|---|
| SunkenLounge (Floor and 4 RimRisers) | **Systems.Lower**, Build.luau:462-470, not the Eclipse zone | a sunken floor, like DancePit | LOCK: `Kit.structural(lounge)` before 470. An ECLIPSE-zone-only scan misses it |
| BodyUnderLounge | Build.luau:264, inside MegaDeckBelow | deck body | covered by the Structure.deck internal call |
| PitNosings | Build.luau:1571-1573, Club.pitNosings (Club.luau:822) | ClubLine lit lines on the pit's step and rim risers, DECOR, no Light | unlock (lit finish) |
| LoungeNosings | Build.luau:1780-1782, Club.rimLines (Club.luau:1218) | same, on the lounge rim | unlock |
| Mirrors | Build.luau:1783-1787, Club.mirrorPanels | mirror panels in the north glass bays, sill to head, static, no light | borderline: cladding (lock) vs dressing (unlock). Lean unlock |
| AcousticPanels | Build.luau:1813-1820 | wall panels, static, no light | borderline. Lean unlock (fit-out) |
| VipRestroomDoor | Build.luau:1803-1806, Club.decorDoor (Club.luau:1004) | casing, a fixed leaf that never opens, and a backlit plaque (SurfaceGui, no Light) | borderline: the ServiceLiftDoor precedent says lock; signage and dressing say unlock. Lean unlock |
| PitLedge_*, WallLedge_*, ColumnRing_* | Build.luau:1715-1729 | leaning ledges on posts and brackets, and a ring round C2/C3 | borderline ("lean on"). Lean unlock (fittings, like the bar counters) |
| DoorFace, Speakers, Haze, Rig (Halo, Heads, Strobes, Arrays, LedWall, LedFace, Lasers, GlassLines), Strips | Build.luau:1568-1655, 1832-1867 | lights, sound, moving parts. GlassLines holds only Line parts (Club.luau:907-930); the real mullions are Envelope's | unlock (clear by the rule) |
| CoatCheck, SecurityPodium, PhotoWall, HighTop_*, StandingTop_*, Banquette_*, Sofa_*, CoffeeTable_*, VipRailTable_*, VipHostStand, ChampagneWall, VipBooth_*, ServiceBar* | Build.luau:1699-1811, 1884-1900 | furniture, fittings, lit walls | unlock (clear) |
| DjPlatform speaker stacks and monitors | Build.luau:1874-1882 | now Club models | unlock (as accepted) |

**Older pieces with no explicit entry:**

| Piece | Where | Lean |
|---|---|---|
| FireDoor (a "closed" leaf, like ServiceLiftDoor) | Core.luau:84 | LOCK by the fixed-door precedent: capture its leaves like ServiceLiftDoor |
| Main-floor DjBooth Plinth (the DJ stands on it) | Build.luau:769 | LOCK by the ECLIPSE plinth precedent: `Kit.structural(Kit.box(dj, "Plinth", ...))`. The answer unlocked only the console |
| LoungeTree Plinth | Build.luau:822 | unlock with its tree (planter precedent) |
| SliceBounds / Temporary (invisible bounds, SliceSpawn) | Build.luau:30-41 | only in the unparented slice, which the gate doesn't see. Lean unlock (no call) |

### 6. Build.slice

[read] Build.slice (Build.luau:43-111) builds its shell only through the shared constructors:
- Structure.slab (53), megaDeck (62, 63), megaColumn (65)
- Facade.facadeBays (67), glassLine (89, 92), portalEnd (103)
- Surfaces.tileField (72, 97), lawn (99)
- Raft.raft (74), soffit (104)

The rest is furniture (grill tables, cabana), lights (107, 108) and SliceBounds.

So the internal calls (section 1) lock the slice's structure by the same code, with no slice-specific
call. Call-site calls would need 13 duplicates in Build.slice. The slice snapshot is unaffected
(section 0).

### 7. Context

[read] Context requires `ServerStorage.DalbitBuild.Kit` (Context.luau:6), so `Kit.structural` is
available.

- **Towers:** `Context.tower` (1450-1470) makes one Persistent Model per tower (1453-1454). The
  design recipes `k.open` and flush chunks `<name>_<kind>` and `<name>_Detail` into it (1456-1465).
  Call `Kit.structural(model)` before `return model` at 1469. The other place is `Context.skyline`
  (1523-1527), wrapping `Context.tower(folder, t)`.
- **OwnTower:** `Context.ownTower` (1475-1520) flushes the Above, JunctionAbove, Top, Crown, Below,
  JunctionBelow and Base chunks and their `_Detail` into `model` (1496-1517). Call
  `Kit.structural(model)` before `return model` at 1519.
- **Taxis:** `Context.taxis` (1584-1615) and `Context.taxi` (1530-1579) get no call.
- **Nothing to watch for:** the towers hold no `Kit.light`, Light, Script or emitter [grep]. The
  `_Detail` "Lit" parts are only Glow-material boxes (Context.luau:152). All context parts are
  `decor`, which affects collision only, and anchored through `Kit.finish`.

### Answers (the user via the director, 2026-10-29, all as b1 recommended; filed in brief 09 above item 8)
- FireDoor: locked. Main-floor DjBooth Plinth: locked; its console and speakers stay unlocked.
- CoveGlow: locked with its cove. The portal glass lines' parked Panel* parts: locked with the glass.
- The lock calls go inside the constructors that only build structure: approved.
- Still to send after b2's 5c1 commit: the new ECLIPSE cases and SunkenLounge. Re-check every line number then: b2's working tree has already shifted Build/Club/Kit.
- Implementation note (b1): don't split the Lower Walls chunk or KitchenWall by build order; capture the structural parts explicitly.
