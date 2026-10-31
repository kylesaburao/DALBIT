# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-30 late evening, before the director's third compaction.

## Live state (2026-10-30 late evening): read this first

- **Sessions:** director `k-bbq-roblox-5c2-bf` [c9b8f6] (cwd the 5c2 worktree; director docs committed in the main checkout /Users/kyle/Desktop/k-bbq-roblox). Builders **b1** [8c45f3], **b2** [3a19c0], **b3** [fdc998], **b4** [ebb58d]. Re-subscribe idle notices for all four on resume. The user grants per-builder subagent budget (currently +7 extra each, "use only where it shortens the critical path").
- **Publishes:** first from 0c91c79; second from 6107d29 (ECLIPSE cue maps, stainless lift cars, LED displays, staff TELEPORT, lift HUD left, NPC fixes, 1.3x NPC counts). The user saved DALBIT after the ceiling apply (main bb128fc era).
- **In DALBIT and saved since:** the Sky Garden ceiling art (b2; v4 unstretched, 1-stud, cool white/bluish "digital art installation" night glow, HaloScale 0.6, MoonScale 0.7, Halo 0.55, garden lights 0.8 at night; brief 16 answers 5-7).
- **Re-landed:** b4's npc-pockets and lift-board are back on main at 3461dfa with the clock, NoPath-loop, door-line, exit-hold and curb-lane fixes, after a clean TestPlace2 re-verify (0 Dispatch errors, cab trials 3/3, overrule pass). Live in DALBIT by Rojo. Watch: the club stall ratio rose late in that run (11.9%); b4 checks it in the B2B and clubber Play runs.
- **Place allocation (the user: test places with Rojo remove the DALBIT bottleneck; DALBIT is the apply step only):**
  - TestPlace 135283198056591, Building only, Rojo 34874, worktree /Users/kyle/Desktop/k-bbq-roblox-testplace: **b3 alone**, at gate-b3-r3 9ff3430 (studio/first ReplicatedFirst mapping in; the user reconnected).
  - TestPlace2 72231162201649, full world, Rojo 34873, worktree k-bbq-roblox-testplace2: b2 (photo mode Play) then **b4** (the 5q-looks look-check, life-fix and clock-fix re-verify, the 5 hard-techno cue logs; HttpEnabled allowed there temporarily for the logger only, the user's yes).
  - TestPlace3 115358272845375, built from code by b1, Rojo 34875, worktree k-bbq-roblox-testplace3: **b1** (5g).
  - A background loop (scratchpad regen_tp.py) regenerates each test place's testplace.project.json from its checkout's default.project.json; Rojo does not reload project files, so a new top-level mapping needs a serve restart and a user reconnect. All script dirs map whole (rojo-dirs a1091f6, rojo-split 8ff90fb: `<dir>/client/` to ReplicatedStorage), so new files sync live.
  - **One reconnect left:** DALBIT 34872 when the studio/first mapping reaches main with b3's rebuild.
- **DALBIT order:** b3's Building rebuild next (gate-b3-r3: Korean modern 150/151 lift halls, furniture, ambient zone, polished floor, VIP inlay, all of 5q, b4's 5q-looks aa30ecd and door bundle; hall captures to the user first; the VIP inlay may read too bright white), then b1's 5g (on top; G hall skips its moon), then b4's re-landed stall fixes, then photo mode (b2) and the moon.
- **Open user-facing items:** b2's detailed lunar moon preview (NASA LROC near side, soft glow; brief 15 item 32); b3's hall and VIP captures; b1's G concourse and hall captures; the ECLIPSE hard set's in-game ear check once mapped.
- **Decided this stretch (briefs):** brief 13 §5 items 20-25 (lift HUD left and the phone 2x2 grid, staff panel teleport, lift-hall lighting rounds, cue map closed); brief 14 §5 items 8-9 (NPC counts x1.3, cab stall); brief 15 §1f items 19-32 (stainless cars, black-glass buttons, digital displays, the HUD and staff in the LED language, 0.85 doors, the inverted arrived display, dark grey stainless doors, Korean modern halls, two moons at G, the amber door-held strip, the door seam, one font, the detailed moon); brief 16 answers 5-7; brief 17 §5 (the plaza pool stays); brief 18 (5q quality of life) with §5 items 1-10 (event music: hall Mesmerize and Moon; ECLIPSE 70/30 normal-to-hard, hard set only in event mode, all 5 hard-techno candidates; upscale nightlife looks, Chunky Boots kept; the VIP dance spot; photo mode dims in cars). Rules: every screen UI follows the lift HUD design from Kit.Display and is English only (except the loading 달빛 DALBIT wordmark); world signs stay bilingual.
- **How the user works now:** saves only at Edit save points the director asks for; lean gates; Play tests on Sonnet; questions through the director with AskUserQuestion (non-overlapping questions); expedites by subagent budget; wants the places evenly used.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).

- Rojo pre-map (main 9e0524b, 2026-10-30, the user's yes): every service pre-mapped under studio/services/. Each serve picks it up only on its next restart: 34872 after b1's 5g save point, the test places at their next checkout move. At the first DALBIT connect, check that Lighting's values, SoundService's sounds, TextChatService and StarterPlayer are unchanged.
- Third publish (the user, 2026-10-30): main 396f036 and later in DALBIT. It includes round 3 (Korean modern lift halls, the VIP inlay, 5q), 5g, photo mode, the hard set with its cue maps, the loading screen as a LocalScript, and the pre-mapped services (34872 restarted; Lighting, SoundService, TextChatService, StarterPlayer and the Building verified unchanged). Not in it: b3's hud-space, bench-moon (main hall and lift-hall moons), b4's reland, b2's auto-event, b4's B2B DJs, b1's dances (b1 paused for compaction).
- Queued final task (the user, 2026-10-30, after the user's publish, before the director closes): rename the roman "DALBIT" to "MOONLIGHT" in all player-visible game text (the 달빛 MOONLIGHT wordmark, signs, lift displays and HUD, the host's line, banners) and in the docs and READMEs where they name the venue; keep the hangeul 달빛; code identifiers (DalbitBuild, DalbitClub, ...), folder and file names stay. Building signs need a rebuild and a save point.
