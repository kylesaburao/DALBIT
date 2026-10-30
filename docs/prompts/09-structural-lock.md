# Prompt 09: structural lock and lean snapshots (phase 5s)

Written by the director session for the phase 5s builder session: BA1, the names at the time of writing (`docs/DIRECTOR.md`, "Taking the role").

````text
This session does phase 5s of docs/ROADMAP.md: the structural lock, and lean snapshot gates. It is a quick phase between 5c1 (ECLIPSE detail) and 5c2. Nothing more.

The user's words (2026-10-28): "Please add a quick phase in phase 5 to build lock structural core components like buildings so they cannot be accidently moved." The user's answers (2026-10-28, all as recommended):
- Timing: right after 5c1, before 5c2, so the shell is protected during the rest of the detail work.
- Scope: **the shell and the context.** Lock the floors, slabs, columns, walls, façades, glass, stairs and the core in Workspace.Dalbit.Building, plus every context tower and Dalbit's own tower in Workspace.DalbitContext. Furniture, props, lights and moving pieces stay selectable so the user can nudge them by hand.
- Mechanism: **built in at build time.** The Kit sets `Locked` (and checks `Anchored`) on structural pieces as they are built, so every rebuild and swap stays locked. A gate fails if a structural part is unlocked or unanchored. TOOLING gets a one-line unlock and relock snippet for hand edits.

The user also said (2026-10-28): "I also feel like this process to snapshot literally the entire inventory during building is wasteful." Their answer (as recommended): **checksums, with the diff done in Studio.** Studio computes count and checksum per top-level model and returns only those numbers. The repo keeps a small checksum table instead of the full snapshot text. On a mismatch, Studio diffs the new build against the backup copy it already holds and returns only the changed lines. This is §2 part B.

`Locked` only stops selection and dragging in the Studio editor. Scripts, the swing doors, the bookcase, the strips and the taxis move by CFrame and are not affected by it.

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (including "Using Roblox Studio"), this brief, and the place's Workspace.README (or studio/Workspace.README.lua).

## 1. Preconditions

- Until BA2's 5c1 commit has passed the director's review, BA2 holds the place. Meanwhile you may read and design from the repo mirrors (studio/build/, studio/context/) only: no Studio reads, no place writes, no Play mode, no captures and no repo edits. Never stage, edit, revert or stash BA2's uncommitted work.
- **Amendment (the user, 2026-10-29: "Can you do work in parallel. It's taking a lot of time for serial operation.")** While b2 holds the place, b1 works in parallel on two tracks:
  - **5s code in a git worktree** outside the repo folder (for example `git worktree add ../k-bbq-roblox-5s -b 5s`), so b2's `rojo serve`, which watches the main checkout, never syncs b1's edits into the place. Write part B (Snapshot.rows, the diff, studio/gates/locks.luau) and part A's Kit lock and constructor calls there, commit on branch `5s` and push the branch. Still no Studio reads or writes, Play mode or captures, and nothing on main. After the release: rebase `5s` onto the director's commit after b2's 5c1 commit, add the ECLIPSE and SunkenLounge lock cases, then test and gate in Studio as the brief says.
  - **The 5c2 layout interview now** (brief 08, 5c2; the pre-split survey in docs/detail-notes/layout-survey/, layout.md and crops 01–12). Prepare the HWA lower and UMBRA layout questions (the HWA lower seat increase: communal pitch 4, bar lounge 7 groups, north room 4 second table, west rooms rotated 4-tops; the flush door's parked leaf; the missing lane targets for the west-flight walk-under and the staff lane at x 40) with plan prototypes run in the worktree's render_plan.py. Both checks must pass, and each proposal comes with a crop. Send them to the director as numbered questions. The director asks the user now, so 5c2 can start building right after 5s.
- The director then releases you by message. From then on: `git status` is clean, and `git log -1` is the director's commit after BA2's 5c1 commit. Pick the Studio instance by placeId 104997607967276 ("DALBIT"). Check that the README and every DalbitBuild and DalbitContext script match their mirrors by checksum, and that the live snapshots equal the count and checksum recorded at b2's 5c1 commit (its report and docs/detail-notes/5c1.md; building.txt is deliberately not regenerated in 5c1, the user's checksum-only rule) and context.txt as committed (8930 / 717132973). You are then the only builder and hold the place.

- **Amendment (the director, 2026-10-30, release after the 6e publish).** The 5c1 review passed (ee37e94) and 6e ECLIPSE life is done and published (fc8954d). The builder is b1 (read BA1 as b1, BA2 as b2). The release replaces the precondition above:
  - HEAD = origin/main 8a43615 (or the director's later commit). First push local `5s-r1` (worktree ../k-bbq-roblox-5s, e999cec, not yet on origin: it is the only copy), then rebase it onto main and push again (no force-push: push the rebased branch as a new name such as `5s-r2` if needed). Redo the docs commit dropped in the r1 rebase. 6e changed Kit, Fitout, Club, ClubRig, default.project.json and the README: expect conflicts in Kit.luau (the lock rule is a Kit rule) and in the README mirror.
  - The 6e runtime is outside the Building: ServerScriptService.DalbitClub, ReplicatedStorage.DalbitClub and Workspace.DalbitCrowd get no lock rule and no Building snapshot rows; the gates leave them alone.
  - Precondition snapshot: Building 13551 / 766342801, Context 8930 / 717132973 (unchanged by 6e). **Rojo is always on, held by the director** (the user, 2026-10-30: "Please just operate with ROJO always on"; then the user, 2026-10-30: "You should hold ROJO open rather than delegating because if b1 doesn't need it, then it decides to shutdown then my intent was not met."). The director runs `rojo serve` continuously (port 34872), by default from the main checkout. Builders never start or stop Rojo, and sync modules only through it, never by hand. To test branch code live, send the director `ROJO SERVE <checkout path>`; the director restarts the server on that checkout, asks the user to reconnect, and replies `ROJO SERVING <path>`. Send `ROJO CONNECT NEEDED` if the plugin drops. Rojo maps Workspace.README and the 6e scripts too.
  - Send the director the lock cases for the new ECLIPSE pieces (DancePit, VipLedge, DjPlatform plinth, SunkenLounge, and any 6e-era piece) as numbered questions with a recommendation.
  - b1 holds the place from this release until its 5s commit passes review. b2 works offline meanwhile (brief 08 item 22) and never writes the place.

## 2. Work

### A. Structural lock

1. **Classify.** List which constructors, and which pieces inside mixed constructors, are structural. Candidates in Build: Structure, Core, Walls, Facade, Stair, Surfaces, and the fixed parts of Raft. In Context: every tower and Dalbit's own tower. Exclude furniture, props, light fixtures, emitters, doors and other moving or scripted pieces, and the taxis. Send the list to the director as a proposal, with every borderline case named and a recommendation (for example: balustrades, built-in bar counters, the DJ plinth, the sunken pit's steps, invisible walls). Wait for the answer before building.
2. **One home for the rule.** Put the lock in the Kit: a single helper or flag that the structural constructors use (for example a `structural` option on the part factory, or `Kit.lockStructure(model)` called once per structural model). Its comment says why: "locked so the editor can't drag it; scripts are unaffected". It must not lock anything by default. Context uses the same Kit rule (it already requires the live DalbitBuild.Kit). Every structural part also stays `Anchored = true`.
3. **Gate: studio/gates/locks.luau** (Edit mode, read-only). For every BasePart under Workspace.Dalbit.Building and Workspace.DalbitContext, it reports:
   - the count of structural parts, how many are Locked, and how many are Anchored. Pass: all of them.
   - the count of non-structural parts that are Locked. Pass: 0, so furniture stays editable.
   - the names of any failures (at most 20).
   Structural is decided by the same Kit rule (for example an attribute the helper sets), not by a second list in the gate.
4. **Snapshots stay identical.** Don't add `Locked` to the Snapshot line format: that would change every checksum, the slice included. The rebuilt Building and Context must give the same checksums as before the lock, which proves the lock changed nothing else. The slice must stay exact.
5. **Build** (after part B's tooling is in place, so this build is gated the new way). Follow "Using Roblox Studio": ask the user first, build siblings, gate them (snapshot equal, locks gate passing), swap them in, keep the old copies as backups in ServerStorage, and tell the user to save. Push the changed modules to the place and their mirrors to studio/.
6. **Hand edits.** Add to docs/TOOLING.md a short "Structural lock" entry: what is locked and why, the one-line unlock and relock for a selected model (the Studio command bar, run by the user), and the rule that a hand edit to structure goes back into render_plan.py or the Kit, or a rebuild will undo it. Note it in the README (and its mirror) under the build workflow.
7. **Later phases.** Write one line into docs/HANDOFF.md: every new structural piece uses the Kit's lock rule, and the locks gate runs with the snapshot gates.

**Item 1 answered (the user, 2026-10-28, all as recommended):** BA1's proposal as sent (its message to the director, quoted in its 5s notes) is the classification. Structural means the fixed architecture people walk on, lean on or look through. Not structural means anything that opens or moves, gives light or sound, or stands on the floor as furniture, fittings or props. The borderline cases:
- Locked: balustrades and glass guards; the DJ plinth (its console and speakers unlocked); the pit steps; PortalEndInvisibleWall; the fixed lift doors (ServiceLiftDoor, the lobby's brass lift doors); the kitchen CounterWall and BackUpstand; the HWA coves, and UMBRA's bulkhead, coffers and pilasters; the water channels with their basin, water and cubes.
- Unlocked: built-in bar counters and back-bars (the HWA bars, the communal counter, the ECLIPSE service bar, the coat check, the security podium, the host desk); planters and potted trees; the private-room screens; the CoreWordmark.
- Mechanism: per part. Kit.structural(target) sets a Structural attribute and Locked, and asserts Anchored. The gate reads the attribute. Re-check the new 5c1 ECLIPSE pieces by the same rule, and send the director only the new borderline cases.

### B. Lean snapshot gates

Do this first, before part A's build, so part A's build is gated the new way.

8. **Per-model checksums in Studio.** Add to the Snapshot module a function that returns, for a root, one row per top-level model (and per zone folder where a zone is a folder): `<path> count <n> checksum <sum>`, plus a total row. Use the same line format and rolling checksum as today. The total row is the whole root's count and checksum, computed exactly as today's last line, so it equals the old full snapshot's. Choose the granularity so that one 5c zone (for example ECLIPSE) or one context tower is one row. A call returns only these rows, never the lines.
   **Item 1 follow-up answered (the user, 2026-10-29, all four as recommended; b1's list from the committed code before 5c1):** the FireDoor on the core wall is locked (cladding, like the lift doors); the main-floor DJ booth's Plinth is locked, its console and speakers stay unlocked (a raised floor, as the ECLIPSE plinth); each HWA cove's CoveGlow is locked with its cove (hidden in the locked ledge, like the LightShaft's lights); the parked sliding panels in the portal glass lines are locked with the glass (glazing that never moves). The new ECLIPSE and SunkenLounge cases come after b2's 5c1 commit.
   **Item 8 answered (the user, 2026-10-29, as recommended; b1's option a):** rows follow the Folder nesting, with each zone and its Props as separate rows. `Snapshot.rows(root, modelRows)`: a row's key is its path of Folders below the root; with `modelRows` true the first Model on the path also ends the key. Building uses false (about 37 rows, e.g. Lower/Eclipse and Lower/Eclipse/Props); Context uses true (13 rows: one per tower, OwnTower, Taxis). Snapshot holds no names. The total row is the whole root, as today. Rejected: zone and Props merged (b); rows by ModelStreamingMode (c, it ties snapshots to streaming, which phase 7 may change).
9. **Diff in Studio.** Add a function that takes two roots (the new sibling and the backup, or a fresh unparented build and the live one), compares their lines per model in Studio, and returns only the added and removed lines (capped, for example 200, with the totals). This replaces exporting both texts and diffing them in the repo. Tracing a change to constants (TOOLING, "Tracing a snapshot diff to constants") uses this function too.
10. **The repo keeps the table, not the text.** Replace studio/snapshots/building.txt and context.txt with one small checksum table per root (for example studio/snapshots/building.sums, context.sums), as of the 5s commit. For the slice, keep the reference as a checksum as well: `Build.slice` rebuilds it unparented, and on a mismatch it is diffed in Studio against a slice built by the backup modules (DalbitBuild_* in ServerStorage). Keep vertical-slice-gate-a.txt only if a gate still uses it; otherwise remove it. Delete the full text files in the same commit, so no stale reference remains.
11. **Rewrite the docs.** Update TOOLING's "Snapshot: prove two builds are the same" (the new functions, a call example, the table files; drop the log export and paging recipes that only served the full text), HANDOFF's snapshot rows, and the README's workflow section (and its mirror). Write the method only: no "previously".
12. **Prove the new method on the current build** before relying on it: the total row's count and checksum for Building and Context must equal those of the committed full-text snapshots taken from the same live place (Building: the count and checksum BA2 recorded at its 5c1 commit; Context: 8930 / 717132973). Then a deliberate one-part change in an unparented copy shows up as exactly one changed row and two diff lines.

## 3. Gate

- locks.luau passes on both models.
- Part B proved (item 12): the totals equal the old full snapshots, and a one-part change shows as one row and two diff lines.
- After the lock, Building and Context have the same per-model checksums as before it, and the slice is exact.
- The modules, the README and their mirrors match by checksum. There are no stray literals: grep every module, Context included.
- Optional: one manual check by the user. In Studio they click a column, a façade fin and a context tower (none selects), then a chair (it selects).

## 4. Report

Commit your own paths and push (BUILDER.md). Report to the director: the classification as built, the gate numbers, the checksum tables, the item 12 proof, the backups made, the TOOLING and HANDOFF lines, deviations, and the commit hash. Delete the backups only after the director's review and the user's yes.
````
