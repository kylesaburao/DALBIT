# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-30 night, at the pause after the fourth publish.

## Live state (2026-10-30 night): read this first

- **Paused** (the user: "Once all this in progress is done, pause and don't assign new work"; bugs that come up may still be fixed). Main e9c0fd2 is in MOONLIGHT, saved and published (fourth publish).
- **Active (b3 only), the ECLIPSE cones:** item 38's coverage-driven cones looked wrong to the user. (1) The script-only REVERT is done and saved in MOONLIGHT (main c1a53bd; Kit.ClubLife.Rave.Cones.Enabled = false; heads and PARs on the pre-38 show with item 35's accents; the 4 floods dark; the DJ front light stays). (2) The REDO (brief 18 items 39-42; item 42: the flash cap beats Event double time, the VIP heads join the looks) on its own worktree: each cone stabs its own beam (a sharp hit with a quick fade on the beat), snapping or sweeping by look, aimed mostly into the air and crowd, a dim glow between flashes, Club calm, Rave sharp, Event double time, mirrored groups of 2-4, an all-cone hit on drops, complementing the lasers; two looks in the room in total (lasers drop to one look, cones one other). Then a live look by the user in a test place before it merges, then a MOONLIGHT pass and save. Lesson in DIRECTOR.md ("intent over measurable targets").
- **Sessions:** director `k-bbq-roblox-5c2-bf` [c9b8f6]. Builders b1 [8c45f3], b2 [3a19c0], b3 [fdc998] are stopped; **b4 is shut down** (the user): don't message it; route its areas (NPCs, DJs, clubbers) to another builder with the records as the brief.
- **The place is MOONLIGHT** (placeId 104997607967276; renamed by the user). Roman DALBIT became MOONLIGHT in game text and docs (DECISIONS rn-1, main 143a6ca, Kit.fitLine fix 1626efd); 달빛 and Dalbit-daero stay; code identifiers, the DALBIT group and the GitHub repo keep their names.
- **In since the third publish:** HUD rework (HudText roles, one spacing unit, upper case, the column SETTINGS, STAFF, DANCE, EMOTE, PHOTO, EVENTS from the bottom, one panel open at a time, no CLOSE buttons); event nights every third night (locked on, following the sky) and the EVENTS dialog; moon jar moons with graphite bezels; benches moved; haze machine moved; walk-room 1 and 2; b4's reland, B2B DJs (service-lift entry, early DJs, shoulder to shoulder), experienced clubbers, street-deck; b1's dance set (10 new animations in ServerStorage.DalbitAnims.Hardstyle, DANCE panel tabs CLUB/HARD/MORE everywhere, glowstick gear, LIQUID, beat-counted phase-locked speed, slider steps, jump lag); b3's rave lighting (independent mirrored laser groups, three distinct halo levels, laser red with the mixing rules, cones on the music with 4 moving floods and the DJ front light). Brief 18 items 11-38 hold every answer; docs/ops/rules.md holds the screen-UI rules.
- **Rojo:** every service pre-mapped (no more mapping restarts). Renaming, moving or deleting a mapped file or folder on main still crashes a live serve: restart it and ask the user to reconnect (docs/ops/rojo.md). Serves: 34872 main checkout to MOONLIGHT (auto-pull loop), 34873 TestPlace2, 34874 TestPlace, 34875 TestPlace3; only the director moves test-place checkouts.
- **Open, not started (for after the pause):** not seen in Studio: the DANCE tabs on screen, the beat bounce, AdjustSpeed replication, the player Jumpstyle JOIN (two clients), the notched slider, the moving cones and floods, the DJ front light. The L5 lantern's MOONLIGHT text is small; lobby directories have fixed 10 px text. b3's leftovers: remove Kit.Display.Font/FontWeight, rules.md and DECISIONS records for hud-space, gate_mock.py needs studio/npc/ClubSpots.luau, the two off-rule colours (blue laser lenses, violet door leak). Staff events hold the sky at night (the night count waits). The DJs' look against the LED wall (now front-lit; check in Play).
- **How the user works:** saves at Edit save points the director asks for, with a push notification for every reconnect, save or question; AskUserQuestion with one surface per question; lean gates; Play tests on Sonnet, but the user judges motion live; expedites by subagent budget; no needless simulation once a check has answered its question.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
