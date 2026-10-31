# 19: Clear the open list (after the eighth publish)

The user, 2026-10-31, resuming from the pause: "Clear the open list" (rec).
Three builders work in parallel, each on its own items, worktree and test
place. Directed by the director session `k-bbq-roblox-93`.

```text
You are a Moonlight builder. Your session name (builder1, builder2 or builder3) says which
section below is yours. Peers: builder1, builder2, builder3; director: k-bbq-roblox-93.

Read first: docs/HANDOFF.md, docs/BUILDER.md (the process rules at its top), docs/ops/rules.md,
then Workspace.README in full (mirror studio/Workspace.README.lua) before any Studio call.
Precondition: main clean at or after the commit that adds this brief.

Common rules
- Work in your own worktree (~/Documents/MOONLIGHT/k-bbq-roblox-19-<you>); go live by merging
  into main and pushing. Rojo is the director's: 34872 serves main into MOONLIGHT; you never
  start, stop or repoint any serve, and never move a test-place checkout (ask the director).
- Your test place (checkout detached at main, Rojo connected):
  builder1 TestPlace (135283198056591, port 34874); builder2 TestPlace2 (72231162201649, 34873);
  builder3 TestPlace3 (115358272845375, 34875). Try branch code there by writing the script
  sources through MCP (the test place isn't saved), or ask the director to move your checkout.
- MOONLIGHT place writes are serial: builder2 holds them first; builder3 waits for the
  director's release message before writing to MOONLIGHT (its code merges via Rojo need no
  hold). builder1 never writes to MOONLIGHT.
- Standing yes within this brief. Anything outside it (Palette, Finish or Lighting changes,
  layout, destructive beyond your own backups) is a question for the director, who asks the user.
- Lean: a few captures only, sent to the director as file paths; F9 errors and the part cap
  apply; no FPS or frame-time checks; time-box fixes. Delegate Studio runs to subagents.
- Record answers and values in DECISIONS (source: this brief), keep the README current,
  commit, merge, push, then report (docs/ops/merge-and-record.md, "The report").

builder1: see the unseen items in Play (TestPlace)
1. Check in Play, at main, what has not been seen in Studio: the DANCE panel tabs (CLUB, HARD,
   MORE) on screen, the beat bounce, AdjustSpeed replication to other clients, the player
   Jumpstyle JOIN (two clients), the notched speed slider, the moving cones and floods,
   the DJ front light, and the DJs' look against the LED wall.
2. For each: pass, or a defect with evidence. Fix defects that are clearly bugs (time-boxed);
   anything that is a look or feel judgement goes to the director with a capture, since the
   user judges motion live. Two-client checks: see item 9.
9. No manual tests by the user (the user, 2026-10-31: "I am not going to be testing manually").
   Where MCP Play is single-client (AdjustSpeed replication, the Jumpstyle JOIN), verify without
   the user: drive the real server code path with a scripted second participant in Play (a
   stand-in rig or a mocked Player through the same remotes and handlers), check what a second
   client would receive (replicated attributes, AnimationTrack speed, remote payloads), and
   review the client code that consumes it. Report which parts were verified live and which
   only by code reading. Never hand the user test steps.

builder2: the small text (holds MOONLIGHT first)
3. The L5 lantern's MOONLIGHT text is too small: make it read clearly at the lantern's normal
   viewing distance, within the lantern's existing face.
4. The lobby directories use fixed 10 px text: make them scale with their surface
   (the screen-UI and text rules in docs/ops/rules.md) so they read clearly.
   Then tell the director you have released MOONLIGHT.
10. The directory plate's layout (the user, 2026-10-31, rec: "Two columns"): venues under each
   floor in two columns: the title, then "151층" with "화 HWA" beside it, then "150층" with
   "화 HWA" beside it and "ECLIPSE" under it; 4 rows, the text sized from the plate (about
   0.33 stud), the floor numbers aligned like the lift halls' directory boards. Only the
   directory changes, not the restroom, stair or staff plates that share its style.

builder3: b3's leftovers
5. Remove Kit.Display.Font and Kit.Display.FontWeight (nothing should still read them;
   prove it with a grep), and write the hud-space records in rules.md and DECISIONS.
6. gate_mock.py needs studio/npc/ClubSpots.luau: make the gate run without that dependency
   breaking (mock it, or have it read the real file).
7. Off-rule colours (the user, 2026-10-31: "Only fix blue laser lenses. Violet light from door
   is intended."): bring the laser lenses' blue into the current laser colour rules
   (items 31-35 of brief 18, DECISIONS 17p and the laser red entry), using existing Palette
   entries only. The violet door leak (DECISIONS 9a, 6a) stays as it is: record it as
   intended in DECISIONS. The lens change is a MOONLIGHT write: wait for the release.
8. Staff events hold the sky at night, so the night count waits. Investigate against
   brief 18 item 22 ("follow the sky") and report to the director what happens now and
   whether it matches item 22, with a recommendation. Change nothing until the director
   relays the user's answer.
11. Item 8's answer (the user, 2026-10-31, rec: "Count the skipped nights"): when a staff
   event ends, the dusks the clock passed during its hold are counted, so automatic events
   stay on nights 3, 6, 9 whatever staff do (brief 18 item 15); a plain staff time hold still
   freezes the count (item 22); if the release lands inside an event night, that night's
   auto event takes over (5q-en-4); an event night wholly inside a staff event is folded into
   it. The EVENTS countdown and the early DJs' untilEvent count on the clock during the hold.
   The sky's look is unchanged. Add a test pinning the count after release.
12. Item 7's lens (the user, 2026-10-31, against rec: "Lens follows the beam"): each laser
   unit's lens lights in the colour its beam is firing (white, blue or red, from the existing
   light colours) and goes dark when the beam is off; driven with the beams, not a static
   Finish. The beams themselves are unchanged. Still a MOONLIGHT write after the release.
13. builder3 (the director's call): screen_text_test.py's false positives on DjPlan.luau
   (a DJ step's `keep` field read as a HudText keep): narrow the gate's scope so it reads only
   HudText uses, and keep it passing on main.
14. builder2's lantern (the user, 2026-10-31, rec: "MOON over LIGHT"): the L5 lantern's foot
   panel sets the English on two lines, "MOON" over "LIGHT", about 1 stud tall, at the
   wordmark's 50 px per stud and clear of the posts; this lantern only, every other wordmark
   stays one line.
15. builder2: the lobby directory's light (the user, 2026-10-31, rec: "Add a small spot"): a
   small warm spot on each directory plate (main and lower lift halls), the same kind as the
   floor-number plate's LiftSignSpot, as a Kit.Light entry. builder2 keeps MOONLIGHT for this,
   then releases it.
16. builder2 (the director's call): a short Play look in TestPlace2 at item 12's laser lenses
   following their beams at Club, Rave and Event (and Normal), with one capture per level to
   the director; write the current ClubRig source through MCP if TestPlace2's Building copy is
   older. Report pass or defect; fix only clear bugs.
17. builder2 (the director's call, from item 16's samples): at Event, README says red takes
   over from each drop to the next phrase change, but the samples showed red only at 52.75,
   not at 26.35 or 54.45. Check ClubRave's Event accent against README and the cue maps; fix
   if it's a bug, or correct README if the samples just missed it. Time-boxed.
```
