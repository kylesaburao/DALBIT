# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-28, by the second director session (address
`k-bbq-roblox-b3`), after phase 3 passed (bfb0d2e) and the phase 4 brief went to BA2.

## Phase status

| Phase | Builder | State |
|---|---|---|
| 0 Vertical slice | building-builder (now named b1) | Done, reviewed: pass. Commit 7c3eea3. |
| 1 Kit lock | builder-builder-2 (now named b3) | Done, reviewed: pass. Commit 5ae63cc. |
| 2 Full shell | b1 | Done, reviewed: final pass (below). Commit 748b9c7. |
| 3 Main floor fit-out | BA1 | Done. Director review: **pass** (2026-10-28), reproduced independently: plan 873/0, main 102/102, lower 42/42; Building 5552 / 164796100, all 15 modules equal to their mirrors. The user approved the commit and the deletion of Building_PreFitout after it. |
| 4 Lower floor fit-out | BA2 | Brief sent. Answered ahead of its list: ECLIPSE strips plus a loop motion script now (rec); UMBRA bookcases swing via a proximity prompt now (rec). §4 (11 items) answered and relayed 2026-10-28: all as recommended except 8b, the ECLIPSE-side bookcase in **walnut** (against rec: black). Director-verified draft: 900/0, 102/102, 46/46. Built (6948 / 817924739; Building_PreLower kept). Gates pass except a new navmesh failure in the north-rooms lane: the user chose to make the communal counter 6 deep (rec). Prompt fix (one prompt per door, LOS off) approved by the director as made while building. The user then said "Umbra interior is way too sparse. Follow actual dense speakeasy design" (reference saved as reference-images/umbra-dense-speakeasy.jpg). The user then answered the UMBRA redesign directly: round tables (an exception to §8, rec); a coffered ceiling with chandeliers (an exception to §9, rec); patterned rugs (rec); **teal + gold with the full reference palette** (against rec; supersedes F18); dense as the reference (rec). The user also asked to open ECLIPSE's façade walls to a deep black-tinted glass (2026-10-28). UMBRA v2 proposal verified (945/0, 102/102, 55/55; ~68 seats). The user approved TealVelvet, Lacquer and Crystal plus an UMBRA-only Gold (Foil 205,168,92; against rec of reusing Brass); phase 4 target ≤ 2,150 (rec); bookcase inside faces Lacquer (rec). The user then said it is "still too sparse": UMBRA aisles may be **3 studs** (UMBRA-only exception to §4; against my rec of 4); fill with 2-tops, banquettes on every wall, and the band in front of the stools (rec). ECLIPSE tint **T2** (EclipseGlass Glass 12,12,14, refl 0.25, T 0.5; against BA2's rec of T3), and **UMBRA's façade tinted too** (against rec). UMBRA v3 verified (1026/0, 102/102, 65/65; ~96 seats). Phase 4 target ≤ 2,400 (rec); UMBRA's south façade tinted too (against rec). The user then said: "The speakeasy layout should not be a hard grid. Add some natural organic variation in seating and layout"; BA2 re-planned with organic clusters, then (user: "Still too far apart. Make each of the lounge chairs larger") 4×4 lounge chairs packed about 3 apart, ~72 seats. Single rebuild done: 7613 / 600961001; phase 4 is 2,061 parts. Gates round 2 pass. North-rooms lane accepted as a navmesh limit (rec). Chair arms **kept fat at 0.8** (against rec; hands clip slightly when seated). The user then said: "get BA2 finished up on core need and postpone nits for later". No extra rebuild: the live 7613 / 600961001 is phase 4. Underlay and other nits deferred to README §19. BA2 is reverting the repo to match the place, recording, and sending its final report. Backups: Building_PreLower, Building_Phase4v1, and Phase4v2 to come. 5a: signature towers (lineup reviewed); the user approved ~500 of polish on the weak designs (total ~9,100) and SilverGlass, JadeGlass and FrameRed (rec). 5a: the ring's Play checks pass (+1.2–2.0 ms CPU, +16 MB); its commit waits for the signature-tower redesign. 5a test tower approved (transient). |
| 5a Context | BA1 | Brief `docs/prompts/06-context.md`, from the user's 4 answers (2026-10-28, all as recommended): skyline ring of ~10 massings, own tower visible from the portal, 6–8 air taxis on 3 routes. Runs alongside phase 4 in its own lane (ServerStorage/Workspace.DalbitContext, studio/context/, docs/context-notes.md). Coordinates every write to the place with BA2. §5 answered 2026-10-28: 11-tower ring (rec); detail: the user's own answer "Add even more detail to the latest" (after the second test: ~8,850 parts, LOD-ready, approved by the user as recommended; ≤ 10% over, or BA1 stops). Ring built (8,882 parts, Play checks pending). The user then asked (2026-10-28) for "more architectural variation for each of the exterior towers. Imagine each is the magnus opus for a given developer... keep asian influence. Take influences from Parc One, Lotte World, and others". BA1 is designing per-tower proposals unparented; the director puts them to the user before the ring is rebuilt. The user also told BA1 directly: "Please ensure they are not direct replicas" (each design departs from its reference; docs/context-notes.md §"Amendment: not replicas"); own tower in full with the next junctions (rec); taxis and the 3 finishes approved (rec). The user also told BA1 directly mid-test: "Please add more detail. This is too low poly." |
| 5b Lighting, sound | BA1 | After phase 4. Interview round 1 answered 2026-10-28: mood **more contrast** (against rec: keep §9; darker overall, stronger pools at tables and bars); Lighting service frozen, but changes may be proposed with captures, each needing a yes (rec); sound from the Roblox audio library, zoned (rec); light budget **maximum fidelity** (against rec: shadows only on the sun and hoods). Relayed to BA1 for later. |
| 6a/6b Gameplay | — | Deferred until after phase 5, at the user's direction. |
| 7 Performance, playtest, publish | — | — |

## Phase 2 review (director, independently reproduced)

- `render_plan.py`: 0 of 774 column pairs below 6; walkability is exact (Euclidean on a 0.5 grid, every seated side) with main 90/90 and lower 42/42. The SVG and `export_luau` output are byte-identical to the repo.
- Every place script equals its repo mirror. After the fixes: README 30,130 / 835541993, Walls 5,443 / 958461860. The other modules are as in b1's report.
- `Workspace.Dalbit.Building` has 2,705 parts, all anchored, and 10 lights; nothing is outside Dalbit. VerticalSlice was deleted with the user's approval. Spawn: LobbySpawn at plan (68, 138).
- Snapshot: live, and an unparented `Build.building` from a fresh clone, both give 2715 / 770339054 (`studio/snapshots/building.txt`). An unparented `Build.slice` gives 489 / 661747837.
- Captures in `docs/shell-captures/01–10`. The main floor reads right. The lobby and the whole lower floor are nearly black until phase 5 adds lights.
- The user's answers during the review:
  - light shaft = frosted lantern (L1; built opaque cream, because Roblox doesn't draw a transparent part behind Glass);
  - the stair-turn pathfinding failure at radius 6 accepted (DECISIONS G1: NPCs crossing floors use radius ≤ 5);
  - README §9's ECLIPSE line updated to F14 (DECISIONS R9).
- Accepted deviations: swing leaves parked at 180°; the UMBRA inside target at 6 (the door is 6 wide); north room 4's table 3.2 from its west wall, reached from the east end at 6.0.

## Open items

- **Builder rule D1:** builders use subagents wherever possible (user,
  2026-10-28); every brief repeats it (DIRECTOR.md binding rules).
- **Rule D3:** trivial mechanical tasks go to Sonnet subagents (user,
  2026-10-28), for builders and the director alike. Sent to BA1 as a
  correction after its brief.
- **Phase 3 brief** (`docs/prompts/04-main-fit-out.md`, sent to BA1). It covers:
  - DECISIONS F1–F12, including F11 "rich props", which needs a part budget per zone (the shell is already 2,705 parts);
  - F12 hall standing tables and F9 the east-wing raft wrapping C1–C3, both plan changes; F1 vent height;
  - fit-out leftovers from the review: m9, m10, m11;
  - fixtures only: light fixtures are built as parts, and phase 5 places and tunes the lights (told to the user; write it into the brief);
  - the snapshot gate now includes `building.txt`.
- **Phase 4 brief** (`05-lower-fit-out.md`). Inputs:
  - DECISIONS F13–F21;
  - ECLIPSE white-only rave strips running N–S (decide whether phase 4 builds the strip motion or only the strips);
  - UMBRA bookcase doors;
  - the trench grill with downdraft extraction;
  - m4 (the VIP booth overhang).
  It can run alongside phase 3 only if a single session owns `render_plan.py`.
- **Phase 5:** an interview on the skyline, neighbours, air taxis, lighting per zone and sound. The user wants it later. Lighting stays one phase over the whole building (told to the user).
- **Earlier offers the user didn't take up:** wordmark geometry and performance research.

## Last verified (by the director)

- HEAD `748b9c7` (phase 2, committed by b1 with the user's approval after the user saved the place). The tree was clean apart from this file.
- Studio instance id on 2026-10-27: `e4651b8d-da55-4e1e-96b4-d1bc8576149a`. It changes per session.

## Session notes

- Peer sessions on this machine: **BA1** (ref 086639, phase 3) and **BA2** (ref c3f52b, on deck for phase 4). They alternate by phase (D2). b1 and b3 are gone. This director session lists as `k-bbq-roblox-b3`; builders reply to the `from` address on its messages.
- The phase 3 brief re-baselines `vertical-slice.txt` because F1 lowers `VENT_Z` (4.3 → underside +3.0); review that diff before the builder re-baselines. Reply to a builder by its name, or by the `from` address on its message.
- Builders report as cross-session messages. Their reports are claims; verify before giving a verdict.
- Prompts saved so far: `docs/prompts/01-vertical-slice.md`, `02-kit-lock.md`, `03-full-shell.md`.

## Next actions

1. Relay BA2's phase 4 §4 proposals to the user (rounds of up to four), verifying any plan change (checks + crops) first; forward every capture to the user (SendUserFile) as it arrives.
2. Review phase 4 when BA2 reports (DIRECTOR.md list; read-only Studio checks go to a Sonnet subagent).
3. Phase 5a: hold BA1's §5 questions until the user wants them (the user asked for no interview right now), then relay them. Phase 5b's interview (lighting per zone, sound) waits for the user too. Phase 5 inputs are in README §19.

- 5a signature towers: polished to 8,911; the in-place test passed (the jade and silver glass read; the wedges are oriented correctly). The far towers' features were invisible in the haze, so the user chose to lower them to z 300–500 (rec). The ring rebuild comes after BA2's window.
- 2026-10-28: Phase 4 director review **pass** (1242/0, 102/102, 77/77; Building 7613 / 600961001; 17 scripts plus the README equal their mirrors). The user approved BA2's commit and the deletion of Building_PreLower and Building_Phase4v1. Phase 5a review **pass** (context 8911 / 510345112; 3 scripts equal their mirrors; ContextPlan regenerates identically). The user approved BA1's two commits (own paths, then the docs merge after phase 4) and the deletion of DalbitContext_Prev.
- PAUSED by the user until 4:30 (2026-10-28). State at the pause: phase 4 committed 269499f (backups deleted); 5a own paths committed ef3c0b4 (DalbitContext_Prev deleted; the user must save the place). Pending on resume: BA1's 5a docs-merge commit (b), then the director commits this file and writes the 5b brief (lighting and sound; the user's round-1 answers are recorded above) for BA1. BA2 is idle and next by the alternation.
- Resumed 16:30. BA1 is doing its 5a docs-merge commit (b). The phase 5b brief `docs/prompts/07-lighting-sound.md` is committed with this file; it goes to BA1 after (b) lands, and its precondition is the director's commit following (b). If (b) lands after this commit, tell BA1 the precondition is HEAD = (b) with the brief already present. Lessons for later briefs: captures one at a time (a hung screen_capture costs a 5-minute timeout); Studio is slower with ~16,500 parts.
