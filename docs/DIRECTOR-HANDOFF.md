# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-31, resumed after the pause; brief 19 (the open list) started.

## Live state (2026-10-31, resumed): read this first

- **Resumed** (the user: "Clear the open list"). Brief 19 (`docs/prompts/19-open-list.md`): builder1 Play checks in TestPlace; builder2 the L5 lantern and lobby directory text, holding MOONLIGHT writes first; builder3 b3's leftovers (lens colour after builder2 releases MOONLIGHT; the staff-event sky question waits for the user). The user: "Only fix blue laser lenses. Violet light from door is intended."
- **Sessions:** director `k-bbq-roblox-93` [35e13e]; builders `builder1` [9b711a], `builder2` [51b158], `builder3` [468df0], `builder4` [c5672b] (from 2026-10-31, TestPlace4, builds 6b2, brief 23); `design1` [5662cb] is the user's design session (the 6b interview; 6c interview from 2026-10-31); `builder5` (TestPlace5, port 34877) waits to build 6c. Earlier names (b1-b4, director 5c2-bf) are historical.
- **Rojo:** running and connected in all four places: 34872 main into MOONLIGHT (with the auto-pull loop), 34873 TestPlace2, 34874 TestPlace, 34875 TestPlace3, 34876 TestPlace4, 34877 TestPlace5; test checkouts detached at main c762466; regen loop from the director's scratchpad `regen_tp.py`.
- **Published state:** the eighth publish (main 79e04a2) is in MOONLIGHT. One unsaved change: Building_Pre52 deleted, for the user's next save.
- **The place is MOONLIGHT** (placeId 104997607967276; renamed by the user). Roman DALBIT became MOONLIGHT in game text and docs (DECISIONS rn-1, main 143a6ca, Kit.fitLine fix 1626efd); 달빛 and Dalbit-daero stay; code identifiers, the DALBIT group and the GitHub repo keep their names.
- **In since the third publish:** HUD rework (HudText roles, one spacing unit, upper case, the column SETTINGS, STAFF, DANCE, EMOTE, PHOTO, EVENTS from the bottom, one panel open at a time, no CLOSE buttons); event nights every third night (locked on, following the sky) and the EVENTS dialog; moon jar moons with graphite bezels; benches moved; haze machine moved; walk-room 1 and 2; b4's reland, B2B DJs (service-lift entry, early DJs, shoulder to shoulder), experienced clubbers, street-deck; b1's dance set (10 new animations in ServerStorage.DalbitAnims.Hardstyle, DANCE panel tabs CLUB/HARD/MORE everywhere, glowstick gear, LIQUID, beat-counted phase-locked speed, slider steps, jump lag); b3's rave lighting (independent mirrored laser groups, three distinct halo levels, laser red with the mixing rules, cones on the music with 4 moving floods and the DJ front light). Brief 18 items 11-38 hold every answer; docs/ops/rules.md holds the screen-UI rules.
- **Open, not started (for after the pause):** not seen in Studio: the DANCE tabs on screen, the beat bounce, AdjustSpeed replication, the player Jumpstyle JOIN (two clients), the notched slider, the moving cones and floods, the DJ front light. The L5 lantern's MOONLIGHT text is small; lobby directories have fixed 10 px text. b3's leftovers: remove Kit.Display.Font/FontWeight, rules.md and DECISIONS records for hud-space, gate_mock.py needs studio/npc/ClubSpots.luau, the two off-rule colours (blue laser lenses, violet door leak). Staff events hold the sky at night (the night count waits). The DJs' look against the LED wall (now front-lit; check in Play).
- **How the user works:** saves at Edit save points the director asks for, with a push notification for every reconnect, save or question; AskUserQuestion with one surface per question; lean gates; Play tests on Sonnet, but the user judges motion live; expedites by subagent budget; no needless simulation once a check has answered its question.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
