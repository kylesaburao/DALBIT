# Partial rebuilds: why small changes rebuild whole sections (2026-11-06)

Read-only analysis, no Studio. I read main at 746aa870 and dd24d6e4 and the `origin/b3-console` branch at 7ff37e83.

- **Row counts** come from decoding `SeoulPlan*` pages at real commits.
- **Timings** come from the writer agents' transcripts for this session and earlier ones, plus `docs/builders/s1.md`. Machine and past-turn times are measured; nothing here predicts agent time.
- **Today's turn** (Stadium, Roof, Towers, agent `a10a9c9…`) was still running at 23:05 UTC, and its checks were still going at 23:06. It had made only one read-only Studio call by 23:05. I cost it from earlier swaps, not from its outcome.

## Findings that change the question

1. **Creating parts is not the expensive step.** All of Seoul builds in 4-5 s. The time goes to the swap, the plan regeneration and reviewing the diff.
2. **The swap's cost doesn't follow part count.** Roof (48,972 parts) took 3 s and Towers (64,034 parts) took 147 s in the same run.
3. **The plan is already stable by content, and the 3,200-line diff is encoding noise.** The laptop commit removed 0 Stadium rows and added 190.
4. **Rows have no ids, and a delta writer doesn't need them.** Comparing built output against live needs no row identity.
5. **Plan rows can't see every change.** Today's tags came from a constructor change with zero row changes, and Towers' 46,648 facade parts are never in the pages.
6. **The trial diff can't see tags, Locked, names or attributes** (`docs/ops/gates.md:181-185`). For the tag part of today's turn, the Roof and Towers trial diff is expected to show nothing. Those sections are being rebuilt to change something the check can't see.
7. **The unit is already moving.** The rig delivery, the second delivery and the Below turn were all section-level by hand, and the Below turn moved 150 chunks one by one. The tooling and rules haven't caught up.

## 1. What a rebuild does

| # | Step | Forced by | Evidence and measured cost |
|---|---|---|---|
| 1 | Regenerate the plan: all six sections and all checks, every time | Procedure (generator design) | `seoul_plan.py:719-745`, `:774-807`. "about 5 to 25 minutes with the roof" (`s1.md:159`). `seoul_plan_check.py` timed out at 1,800 s on the loaded pool (`s1.md:112`). |
| 2 | Regenerate numerics fingerprints | Procedure | `Root.version` hashes the whole plan (`seoul_plan_luau.py:278-280`, `:437`). The laptop commit moved `Index.SourceDigest` with "no module's scene data" (2a810a7e). Today's writer hit a merge conflict here. |
| 3 | Merge to main, Rojo syncs whole pages | Procedure; Rojo sends files | `docs/ops/rules.md:286-292`. About 20 s by auto-pull (`docs/ops/rojo.md:139`). 7b581c4b rewrote 21 plan pages, about 104,760 insertions. |
| 4 | Check Rojo's sums against main | Procedure | 1-3 s per check (16:29-16:32, 19:08:37). |
| 5 | Write the expected diff by hand from `git log` | Procedure | `.claude/agents/moonlight-writer.md:18-20`. Seoul has no `.sums`; live baselines travel in brief prose (`s1.md:19`, `:67-68`). |
| 6 | Fresh clone of the kit | Roblox: `require` caches for the Edit session | `docs/ops/build.md:34-37`. |
| 7 | Build unparented | **Roblox: part creation** | Whole Seoul 4-5 s for 175,940 parts (status lines in transcripts). Stadium 0.1 s, Production 0.2 s, Towers 0.9 s. Below and Roof each finished within a 3 s poll. |
| 8 | Trial diff and reading it | Procedure | The diff itself takes under a second. Reading it does not: 18:11:21 to 18:16:18 went on one roof rib. |
| 9 | Swap in chunks | Mixed: Roblox for the parent writes, the user's no-long-run rule for the pacing (`Build5o.luau:26-27`, `docs/ops/studio-mcp.md:51-56`) | See the table below. |
| 10 | Locks, anchoring, part counts | Procedure | Under 1-2 s. Joints run offline only (`docs/ops/gates.md:262-264`). |
| 11 | BuildVersion | Procedure | Set by hand, on the root only (19:12:23). |
| 12 | Delete backups | Procedure | 1-10 s. |
| 13 | Play run | Procedure | One new agent each time, afterwards (`docs/DIRECTOR.md`). |
| 14 | User saves and publishes | The user's rule | `docs/ops/place.md:37-40`. |

Measured swaps:

| Turn | Scope | Swap time |
|---|---|---|
| First delivery, aebe847b | Whole root, 176,027 parts | About 201 s (`s1.md:77-78`) |
| Whole-root rebuild, 175,940 parts | Whole root | 413 s (transcript) |
| Second delivery, 574a99ca | Stadium 2 s, Production 41 s, Towers 147 s, Below 11 s, Roof 3 s | 206 s by call timestamps |
| Rig delivery, e09cb73c | Production | 17 s; Stadium and Roof were short, not separately timed |
| Below only, dce17eed | Below, 150 chunks moved one by one | 3 s (19:12:08 to 19:12:11) |

Whole-turn agent time, from the transcript timestamps:

| Turn | Whole turn | Inside Studio |
|---|---|---|
| Rig | 10 m 33 s | Not separated |
| Second delivery | 16 m 55 s | Not separated |
| Below only | 4 m 47 s | 37 s for build through delete (19:11:55 to 19:12:32) |

**Why is Towers slow? Unmeasured.**
- **Read:** Below's swap took 11 s through the recursive mover and 3 s through a flat child loop.
- **Inferred:** nesting and the repeated `partsOver` scans contribute (`SeoulBuild.luau:109-148`).
- **Still open:** Towers has 3 top models and about 160 models below them, and writes to Persistent models may also cost more. Neither is tested. Time per write before relying on this.

**Risks the procedure carries:**
- Blind spots: the rig writer needed its own compare to find 2,380 Stadium and 11,788 Roof rows that changed only in Locked. `S.diff` said 0 and 0.
- The Below brief set the root's BuildVersion by hand, so it no longer says when each section was built.
- A backup was deleted before a ruling arrived: "The backup is deleted, so undoing it means a rebuild" (second delivery, rib 1.0.037).
- Build code on main can drift from live (`docs/ops/rules.md:279-285`).
- Nothing is durable until the user saves.

## 2. The unit of rebuild, and row identity

**The unit.** The documented unit is the root (`SeoulBuild.swap`, `Build5o.swap`). The practice today is the section, done by hand. No tool supports this: the section builders are only called from ad hoc `execute_luau` code. A new plan version also doesn't say which sections changed.

The root and section units came from the swap rule and the single plan hash, not from any technical limit:
- `SeoulBuild.buildWith` already calls each section separately.
- The chunk models already exist.

**Row identity.**

| Candidate id | Result |
|---|---|
| Row index | Not stable. Second delivery moved 8,229 Below, 16,297 Roof and 5,938 Production rows that didn't change |
| `Meta.sourceId` | One-to-many. Rows with a unique id: Stadium 572 of 8,964; Site 1 of 5,556; Roof 2,375 of 48,972 |
| `sourceId` across deliveries | Changes while geometry stays. Same geometry but different id, path or attachments: 249 in the rig delivery; 275 Production, 435 Below and 1,916 Roof in the second |
| After compaction | A joined row keeps the earliest piece's Meta and the others go (`seoul_rows_compact.py:21-24`, `:430-442`) |
| Content (decoded row with model path) | **Stable.** Compaction stayed local: the pit commit changed 16 rows and moved 0 others |

**Determinism.** The output looks deterministic across runs and across changes to other sections. This rests on commit evidence; I didn't rerun the generator.
- c030cd0c and 307dd06e changed no built rows and left every section page untouched. Only `SeoulPlan.luau` (the version) and `SeoulShowPlan.luau` moved.
- 81526df2 changed three Below pages by about 20 lines.
- `seoul_plan_check.py` compares committed files with generated ones, and the writer sorts its hash keys.

**Why about 3,200 insertions for 10 counters.** Decoded, the commit removed 0 rows and added 190.
- Strings are numbered by first use (`seoul_rows.py:646-661`). The new `P:CharcoalWool` landed at index 103 of 1,346, shifting 1,244 entries.
- Every Meta row pointing past that index was rewritten. Meta took 2,095 of the 2,216 insertions in `SeoulPlanStadium.luau`.
- In the page rows, 810 rows moved after the insertion point, which gives 1,000 changed lines in `SeoulPlanStadium2`.
- Second delivery, the same effect on Below: every one of its 23,085 row lines changed as text, while only 513 rows were removed and 468 added when decoded.

The page diff can't be reviewed; the decoded diff can.

**Replay of the live deliveries, offline.** "Chunk" means the highest model holding at most 1,000 plan parts.

| Delivery | Section | Rows removed / added | Same geometry (flags only / other) | Chunks changed | Parts in those chunks |
|---|---|---|---|---|---|
| Rig d837fd3b to e09cb73c | Stadium | 2,380 / 2,380 | 2,380 / 0 | 23 of 61 | 7,283 |
| | Production | 2,536 / 1,176 | 271 / 249 | 144 of 319 | 1,711 |
| | Roof | 11,788 / 11,788 | 11,788 / 0 | 53 of 62 | 40,767 |
| Second e09cb73c to 574a99ca | Stadium | 23 / 34 | 0 / 0 | 1 of 61 | 810 |
| | Production | 290 / 305 | 0 / 275 | 30 of 319 | 677 |
| | Towers | 51 / 89 | 0 / 8 | 10 of 82 | 2,486 |
| | Below | 513 / 468 | 0 / 435 | 7 of 152 | 1,273 |
| | Roof | 31,552 / 31,162 | 0 / 1,916 | 56 of 61 | 48,044 |
| Below 574a99ca to dce17eed | Below | 16 / 16 | 0 / 0 | 1 of 152 | 413 |
| Today, dce17eed to b3-console | Stadium | 10 / 200 | 0 / 10 | 10 of 61 | 910 |

**Cross-check.** After setting aside same-geometry rows, the offline counts against Studio's trial diff:

| Section | Offline | Studio trial diff |
|---|---|---|
| Stadium, second | 23 / 34 | 23 / 34 |
| Production, second | 15 / 30 | 15 / 30 |
| Towers, second | 43 / 81 | 43 / 81 |
| Below, second | 78 / 33 | 78 / 33 |
| Below turn | 16 / 16 | 16 / 16 |
| Stadium, rig | 0 / 0 | 0 / 0 |
| Roof, rig | 0 / 0 | 0 / 0 |
| Production, rig | 2,016 / 656 | 2,112 / 656 |
| Roof, second | 29,636 / 29,246 | 29,701 / 29,311 |

The two gaps fit light lines, which the plan-row count leaves out but `Snapshot` includes. The rig's 96 extra removed lines match the 96 removed ClubHead lights the writer listed. The Roof's 65 is inferred.

**Limits of plan rows.**
- `Facade` is expanded in Luau (`SeoulTowers.luau`; 46,648 parts measured). It didn't change in any replayed delivery, but a Python diff can't see inside it.
- Kit finish values, constructors and `SeoulProductionSound` also change built output without changing rows.
- Today's tags are the live example: 5c83ba61 changed `SeoulRows.buildLight` and no rows, and the plan hash didn't change because of them.

**Some deliveries really are large.** The second delivery's Roof changed 56 of 61 chunks. That is a whole-section change and always will be. It also swapped in 3 s, so large isn't the same as slow.

## 3. Options, smallest first

Today's example as rebuilt: 122,160 parts (Stadium 9,154, Roof 48,972, Towers 64,034).

| Option | Today's cost | Keeps the trial diff? | Catches constructor or Kit changes? | Main risk |
|---|---|---|---|---|
| Today's section rebuild | 122,160 parts; last measured swap for these three 152 s | Yes, blind to the tags | Yes | Long swap; a blind diff |
| a. Tag and attribute patch | 190 tags in 12 chunks, no parts | Needs a count or fingerprint | Only what the patch names | A second write path |
| b. Row delta writer | 200 rows in Stadium; **misses the 190 tags** | Needs rework | No | Identity, facade, drift |
| c. Chunk swap by comparison | 22 chunks, 2,183 parts | Yes, and stronger | Yes | Fingerprint gaps |
| d. Add-on layers | About 190 parts plus 10 lights moved out of the counters | Partly | No | Two sources of geometry |

The 22 chunks are 10 Counter models, 9 Roof models (994 parts) and 3 Terrace Seating models (279 parts).

### a. Attribute and tag patches

**Edit-time patch (my choice for changes like today's).** Walk Roof and Towers, yielding as required, and call `Kit.dayNight(part)` where a child Light has the kind's name (`Kit.luau:10306-10318`; `Kit.light` names the Light by its kind).
- Must change: one small script or module. The plan and the generator don't change.
- Today's cost: 139 Roof and 51 Towers tags.
- Safety: the Snapshot can't see tags, so the proof is a count (190) and an unchanged `S.rows`. Backups aren't needed, because removing a tag is the undo.
- The same route fits lock-only changes. The rig's 14,439 flags-only rows needed no geometry at all, and 11,788 of them were Roof parts that were rebuilt.

**Client or server tagging at runtime (alternative, a user decision).**
- `DayNight.client.luau` already works from tags as parts stream in, and `Kit.dayNight` already derives the hour from the Light's name. A client scan would work with no build.
- I'd avoid it: the tag rule would have two owners (`CLAUDE.md:161-163`), each client pays for a scan, and the build-time tag is already written on `b2-46-gaps52`.
- Server-start tagging also conflicts with "Edit time; never run at server start" (`CLAUDE.md:122`).

**ECLIPSE:** applies directly. `Kit.dayNight` and Kit attributes are the same code there.

### b. Row delta writer in place

- **Must change:** closures per part (lights, attachments, beams, attributes, signs, tablets, gates), a way to find a live part from a row (no id exists, so it would match on Snapshot's rounded line), a Luau or Python port of the facade expansion, a recorded live baseline per section, and a fallback when a change is large.
- **Today's cost:** create 190 parts, add 10 lights. Against a chunk swap that saves 710 part moves in a section whose whole swap took 2 s.
- **Safety:** the live model drifts from a built one unless the full kit is compared anyway. Once you build that comparison, you have option c.
- **Risks:** it's blind to constructor and Kit changes (today's tags), and Snapshot-keyed matching can't see lock-only deliveries. A crash before the user saves leaves the baseline wrong.
- **Second delivery would have needed** about 62,700 Roof row operations, against a 3 s swap.
- **ECLIPSE:** doesn't apply. The Building is imperative constructors with no rows.
- **Verdict:** not now, and likely never.

### c. Finer units: compare, then swap only changed chunks

Keep today's sibling build and trial diff. Add a per-chunk fingerprint of live against kit, and swap only the chunks that differ.

**What must change:**
- **Plan generator stability:** nothing. It compares built output.
- **Row identity:** nothing. Chunks are found by path under the section.
- **Writer:** a new module, for example `SeoulGraft.luau`, with `plan()` (read-only) and `apply()`. It keeps the old chunks as the backup and moves them one at a time, as the Below turn did.
- **Snapshot and gates:** a new additive fingerprint. Leave `take`, `rows` and `diff` and the `.sums` format alone; nothing about any gate is loosened.
  - It hashes each descendant's class and relative path, the Snapshot line, Locked, tags, attributes, Light.Enabled, the attachment, beam, emitter, sign and prompt fields, and model streaming mode.
  - A class it doesn't know marks the chunk changed, so gaps fail towards swapping.
  - Locks and part counts run on the section as now. Joints stay offline over the full plan, which also covers new neighbours across chunks.
- **`Snapshot.rows(root, true)` isn't enough.**
  - It asserts names contain no `/` (`Snapshot.luau:175`), and live Below chunks are named `Arc A chord 5/1`, so it errors there.
  - It stops at the tower in Towers.
  - It can't see tags or Locked.
  - It works on Stadium and Roof if a cheap look is wanted before the fingerprint exists.
- **BuildVersion:** today it's one hash set by hand. Add per-section versions from the generator. Constructor changes don't alter it, so the fingerprint is the check and the version is only a label.

**Measured safety of the chunk boundary.** At HEAD:
- 0 beams and 0 gates cross a top-level model in any section.
- No PrimaryPart or ObjectValue is used in `SeoulRows`, `SeoulSite`, `SeoulProductionSound` or `Walls`.
- The writers' own checks found 0 refs into the swapped sections.
- 13 nested sibling names repeat in Below, none at top level. Below's unit stays top-level, and paths need an ordinal below that.

**Chunks can ripple.** A generator that fills chunks by count can shift every later chunk after one early insertion. Second-delivery Roof looks like this and swaps whole anyway.

**How MOONLIGHT stays safe:**
- **Trial diff:** the check gets stronger, not weaker. After the swap, the whole section's fingerprint must equal the kit's taken before it. Any difference outside the expected list stops the turn, as today.
- **Undo:** the old chunks stay in ServerStorage. They're small enough to keep until the user has saved, which removes the rib 037 problem.
- **Hand edits and unsaved crashes** show up as differences, because it compares against what is actually live rather than a recorded baseline.

**Rojo:** nothing changes. Workspace is unmapped apart from the README (`docs/ops/rojo.md:73-74`, `:109-110`), so swaps are invisible to it. The new module is one more file in a mapped folder, and no folder vanishes.

**Streaming (inferred):** `SeoulRows.buildModels` sets the mode per row, so a replacement chunk keeps it. Parent models are untouched. Counter models grow from 72 to 91 parts, well under the 1,000 cap.

**Risks:**
- Fingerprint gaps.
- A swap touching a chunk that a section's runtime script expects by name. Names are kept, so this is low.
- Towers chunk moves may stay slow, which is why time per write should be measured first.

**ECLIPSE differs:**
- Units are `Build.system`, `Build.zone` and `Build.props` (`Build/init.luau:849`, `:4334`, `:5409`).
- `S.rows(Building, false)` already gives a row per folder, and tracked `.sums` exist (`building.sums`, 56 lines), so finding what changed is easier.
- Its constructors cross-reference: the Sound rebuild leaves MusicRooms and ClubRig holding stale references (`docs/ops/build.md:106-110`), and the live Rig holds a copied script (`:112-113`).
- It needs its own reference audit, and I haven't measured its duplicate names. `docs/ops/build.md:103` already documents one-zone rebuilds.

### d. Add-on layers for small fittings

**Separately built layer.** A seventh plan section, or one model per fitting.
- Stops today's laptop from rewriting Stadium pages. With option c's plan diff that benefit shrinks to page noise.
- Costs runtime lookups that expect `Counter01/...`, and an Atomic counter can stream without its laptop (inferred).
- Today's cost: about 190 parts plus 10 lights.

**Client-made or runtime-made.**
- Client-built parts escape the Snapshot, locks and joints gates, and geometry checks in Python can't see them.
- There is precedent for client-side visuals (`DjGear`, `TableDetail`).
- Runtime-made geometry conflicts with `CLAUDE.md:122` unless it's truly a client effect.
- Keep this for moving props, not fittings. A user decision if wanted.

### e. Other findings

- **Decoded plan diff tool.** A committed version of what I ran: per-section rows, flags-only classes, chunks. It makes a page change reviewable by a diff and can produce the expected-diff list. Today's 3,217-line insertion becomes 200 row lines.
- **Keep the same comparison for the district and context:** `district_counts.py` is prior art (`docs/ops/gates.md:292-294`). The district swap took about 155 s (`s1.md:77-78`).
- **Plan generation per section.** Regeneration is often the largest wait and is forced by procedure. Sections read earlier ones through `ctx.section`, so it needs a dependency map. Worth it later.
- **Coupling of numerics to `Root.version`.** A cosmetic change re-stamps the numerics. This is a gate-design question for the movement-data owner, not a way past the check. It must not be changed to make something pass.

### What editing live means

- **Studio undo: unmeasured.** No doc mentions it (no `ChangeHistoryService` or undo-waypoint hit under `docs/ops`, `docs/TOOLING.md`, `docs/BUILDER.md` or `docs/DIRECTOR.md`), and I didn't test how `execute_luau` records. Don't rely on it. The real undo is the ServerStorage backup, or not saving.
- **Persistent and Atomic: no effect at edit time (inferred).** No client is connected in Edit, and streaming applies at Play or publish. What matters is that the saved tree has the right mode and chunk size, which rebuilt chunks keep. `docs/ops/gates.md:463-471` remains the Play check. Part-level edits inside Atomic models (options a and b) don't change the mode; adding parts counts towards the chunk cap.
- **The user saves and publishes:** unchanged. Tell the user to save after any write. Keep the "not yet Play-tested" notice and the Play run.

## 4. Recommendation

One path, smallest first. Each step stands alone.

1. **Commit the decoded plan diff** (offline, read-only). **Proof:** it reproduces the cross-check table in section 2.
2. **One-off Edit tag and lock patches**, for changes with no geometry. **Proof:** exact counts (190 today) and `S.rows` unchanged. The next constructor-only tag change is the first real use.
3. **Add the fingerprint** as a new module and offline test. **Proof:** two builds of one commit are equal; each replayed delivery differs in exactly the chunks listed in section 2, plus a tag fixture and a Locked fixture.
4. **Run the comparison read-only at the next full turn**: no behaviour change, and time each chunk move in a test place. **Proof:** the chunks it lists match the plan diff, and any extra is explained.
5. **Replay in a scratch place**, once.
   - Build the baseline at d837fd3b, then graft forward through e09cb73c, 574a99ca, dce17eed and the b3-console merge.
   - At each step do a full section build from that commit and compare with the grafted section: fingerprints, `S.rows`, locks, part and light counts, all equal.
   - Add one Play smoke at the end.
   - This is the replay of real deliveries you asked for.
6. **Turn on chunk swaps for Seoul in MOONLIGHT**, updating `docs/ops/place.md`, `docs/ops/build.md`, `.claude/agents/moonlight-writer.md`. Keep the sibling build, trial diff, gates and Play run. Whole-section swaps stay available and are simply what happens when most chunks differ.
7. **Extend to the district and then ECLIPSE**, after a reference audit of each.
8. **Consider later only with evidence:** section-scoped generation, then per-section numerics inputs.

Row-level deltas stay off the path.

### User decisions needed

1. Allow swaps at chunk level. `place.md:48` and `moonlight-writer.md:27-35` say sibling and swap at root level; the Below turn is precedent for chunks. Recommended: yes.
2. Allow a one-time scratch-place replay. `docs/DIRECTOR.md` has rebuilds skipping test places, and TestPlace's geometry is obsolete. Recommended: yes, one time.
3. Keep chunk backups until after the user saves, rather than deleting after gates. Recommended: yes.
4. Allow an Edit-time patch route for tag and lock-only changes, and choose it over client-side tagging. Recommended: yes to Edit-time.
5. Accept the decoded diff as the review artefact for generated pages. Recommended: yes.
6. Per-section versions beside BuildVersion. Recommended: yes.
7. Whether plan version should keep feeding the numerics freshness check. Recommended: ask the movement-data owner; leave unchanged until then.
8. Whether runtime-made fittings are allowed at all. Recommended: not for fittings.

### Binding rules

- **Gates:** nothing here edits a gate, a baseline or a threshold. New files start at 0 diagnostics and `--!strict`.
- **HTTP:** no HTTP loading.
- **Timing:** no estimates of agent work.
- **Reviewability:** better, not worse.

### Read versus inferred

**Read:**
- Rules, code and line references.
- Decoded row counts at the commits named.
- Chunk and reference counts at HEAD.
- Transcript timings and writer reports.

**Inferred:**
- Why Towers' swap is slow.
- Streaming consequences of replaced chunks.
- That the Roof's 65-line gap is light lines.
- That chunk swap times follow the Below turn's pattern.
- Generator determinism across runs (from commit evidence; not rerun).

**Unmeasured:**
- Studio undo.
- Time per chunk move in Towers.
- Fingerprint cost on a whole section.
- Per-section generator time.

**Roblox behaviour from general knowledge, not tested here:**
- How Atomic and Persistent stream.

**Not done:**
- No Studio access and no generator run.
- `SeoulTowers` chunk counts use plan rows, so facade parts aren't in the 82 chunks.
- Today's turn had not finished when I read it.
