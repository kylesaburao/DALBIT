# Prompt 06: context (phase 5a)

Written by the director session for the phase 5a builder session ("BA1").

````text
This session does phase 5a of docs/ROADMAP.md, the context around Dalbit: the 2100 skyline, Dalbit's own megatall above and below the junction, and the air taxis. Nothing more. Lighting and sound are phase 5b and come later, after the user's interview. The building itself is not yours.

IMPORTANT: you run at the same time as BA2, who is doing phase 4 (lower-floor fit-out, docs/prompts/05-lower-fit-out.md). You work in the same repo and the same Studio place, so you stay strictly in your own lane (§2).

## 0. Preconditions
- `git log` contains the director's commit that adds this prompt. The tree may hold BA2's uncommitted phase 4 work: never stage, edit, revert or stash it.
- Pick the Studio instance by placeId 104997607967276 ("DALBIT"). Read the place README in full (it is the same as studio/Workspace.README.lua at HEAD, or as BA2 last pushed).

## 1. The user's decisions for 5a (relayed by the director, 2026-10-28; all were the recommended option)
1. Split phase 5: 5a context starts now, in its own module and folder outside the building, so it never touches BA2's files; README notes merge after phase 4. 5b, lighting and sound, follows phase 4.
2. Skyline: a ring of about 10 megatalls around the site at mid to far distance, built as simple block massing with junction floors, sky bridges, green bands and warm window-light bands. No ground; they rise out of the haze. Cheap in parts, and it should read at golden hour (README §1, §16).
3. Dalbit's own megatall: build the host tower's façade and structure up and down from the junction until it fades into haze, visible from the portal and through the glass. Large but simple parts.
4. Air taxis: 6–8 small, sleek part-built capsules with warm running lights, gliding on 3 fixed looping routes between towers at mid distance, never near the portal. Simple tweened motion (README §13: always slow and small).

## 2. Your lane (binding while phase 4 runs)
- Yours: ServerStorage.DalbitContext (your modules), Workspace.DalbitContext (what you build), the mirror folder studio/context/, the snapshot studio/snapshots/context.txt, captures in docs/context-captures/, and a notes file docs/context-notes.md where you record decisions, the session log, tooling and README text for later merging.
- Not yours until phase 4 is committed: plans/render_plan.py, studio/build/**, ServerStorage.DalbitBuild, Workspace.Dalbit, studio/Workspace.README.lua and Workspace.README, docs/DECISIONS.md, SESSION-LOG.md, HANDOFF.md, ROADMAP.md, TOOLING.md. Read them, don't write them. require() DalbitBuild modules read-only if you need Plan coordinates or Kit palette values.
- Place writes: tell BA2 (cross-session message, name "BA2") before each write to the place and wait for its OK, because BA2 runs snapshots, Play-mode gates and captures that your writes could disturb. Keep your place writes few and batched. Never enter Play mode while BA2 is mid-gate.
- Commits: only your own paths (`git add <paths>`), each with the user's approval, author `git -c user.name="Kyle Saburao" -c user.email="170990857+kylesaburao@users.noreply.github.com"`, no attribution lines.

## 3. Values and code rules
- Context values (tower positions, heights, massing, routes, budgets) have one home: a data table in your Context module (for example ContextPlan), with each value's reason. Derive from Plan where they relate to the building (plate size, Z datums, deck top/bottom, façade module). No stray literals in the constructors.
- Finishes: reuse Kit.Palette entries by reference. Kit.Palette, Kit.Finish and Lighting are frozen. If context needs a new finish (for example distant tower glass or window glow), propose it with values; approved entries live in a Context.Finish table for now and are proposed for folding into Kit after phase 4.
- Neon is the only self-lit material, used recessed and at low value (README §9). Window bands and running lights may use it within that rule; no Light instances in 5a (5b lights everything).
- Built-in materials and Parts only; no meshes, uploads or MaterialVariants (README §1).
- Build in chunks (Kit.chunk/flush pattern), from a fresh clone of your modules, with a snapshot (the DalbitBuild Snapshot format) as the gate. Everything anchored; air-taxi motion by TweenService or CFrame on anchored parts, from one Script inside Workspace.DalbitContext.
- Performance: the building is about 5,500 parts plus phase 4. Propose a part budget for context and use large simple parts. Consider StreamingEnabled/LOD later (phase 7); don't change workspace settings now.

## 4. Subagents and "keep it fun" (the user's rules)
- Use subagents wherever you can, to keep your context lean; give trivial mechanical tasks (checksums, re-runs and cmp, snapshot diffs, mirror copies, literal greps, captures at given camera positions) to Sonnet subagents (`model: "sonnet"`). You keep decisions, questions to the director, user confirmations and commits. One writer at a time to anything.
- "This is a game, keep it fun." Restrict players only where the plan needs it.

## 5. Propose, then stop for answers
Send the director one numbered list, each item with options, a recommendation and your reasoning. The user has asked not to be interviewed right now, so the director holds your questions until the user wants them; meanwhile you may prototype unparented, but don't write to the place or commit until the answers come back. Include:
1. The scale and layout: tower count, distances and heights in studs (state the stud-to-metre scale used by the README), the ring's gaps aligned to the portal and façade views, and a top-down sketch or render of positions.
2. The massing kit: how a tower, junction floor, sky bridge, green band and window band are built, with a parts-per-tower figure, and the context part budget.
3. Dalbit's tower above and below: what is built, to what height and depth, and how it meets the existing mega-deck bands without touching Workspace.Dalbit.
4. Air taxis: craft form and size, the 3 routes and speeds, and how the motion script works.
5. Any finish entries needed, with values.
6. How the context reads at the frozen golden-hour Lighting and Atmosphere, from a prototype capture or two.

## 6. Gates and record
- Snapshot of Workspace.DalbitContext equals the unparented build; nothing outside DalbitContext changes (compare Snapshot.take(Workspace.Dalbit.Building) before and after: it must equal BA2's current value).
- Captures, sent to the director as each is taken (absolute path, camera position; the user is watching): from the portal looking out east and west, from the hall through the south glass, looking up from the portal, the north end, and an air taxi passing. Save in docs/context-captures/.
- Report to the director: outcome and decisions, part count, checksums of every module against its mirror, the snapshot, captures, deviations. Merge your notes into README, DECISIONS, SESSION-LOG, TOOLING, HANDOFF and ROADMAP only after phase 4 is committed, in a separate step the director will tell you to start.
````
