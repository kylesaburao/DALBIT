# Director start prompt: the same Rojo and MCP setup as the hand and HUD session

Paste the block below into a new session. It sets up the places and points at the work; the work itself is
`docs/DIRECTOR-HANDOFF.md` "Next session's scope" and the entries under it, which hold every answer and detail.

```text
/moonlight-director Take the role. Set up the same Rojo and Roblox_Studio MCP as the hand and HUD session
(2026-11-01), then do docs/DIRECTOR-HANDOFF.md "Next session's scope" in its order and nothing else.

Setup, in this order:
1. Call list_roblox_studios and confirm these five instances by placeId:
   - MOONLIGHT 104997607967276
   - TestPlace 135283198056591
   - TestPlace2 72231162201649
   - TestPlace3 115358272845375
   - TestPlace4 132261704591630
   Then ask me with AskUserQuestion whether these are the test places open this session (I may open fewer or more).
2. Rojo is stopped everywhere. For each test place I confirm, check its checkout is clean and an ancestor of
   origin/main (git merge-base --is-ancestor HEAD origin/main), move it with git checkout -q --detach origin/main,
   and regenerate its testplace.project.json from default.project.json with that place's placeId in
   servePlaceIds:
   - TestPlace:  ../k-bbq-roblox-testplace,  port 34874
   - TestPlace2: ../k-bbq-roblox-testplace2, port 34873
   - TestPlace3: ../k-bbq-roblox-testplace3, port 34875
   - TestPlace4: ../k-bbq-roblox-testplace4, port 34876
3. Start the serves in the background with logs in your scratchpad:
   - main checkout: rojo serve default.project.json --port 34872 (MOONLIGHT)
   - each test checkout: rojo serve testplace.project.json --port <its port>
   - the auto-pull in the main checkout:
     while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done
   Check each with curl -s localhost:<port>/api/rojo (200).
4. Push a notification and ask me with AskUserQuestion to press Connect in each place's Rojo plugin (Two-Way Sync
   off). Wait for my answer before any other step.

Then start one builder per open test place (and at least one), owning the areas the scope needs
(docs/builders/README.md; route by area, not by last session's builder names), and carry out the scope:
0. CRITICAL first: the lift halls' call prompts, the seat prompts and the door prompts are gone, while the
   tablet's still shows (handoff scope item 0; suspect this session's HousePrompts restyling every prompt). Fix and Play-check a lift call before anything else.
1. The deferred Play checks, each on a fresh playtest subagent (brief 35's hand, every brief 36 HUD panel against
   its spec screenshot, the drone wordmark and STOP), then one look-review round with captures for me.
2. The bugs, the pick-up bug first: served food or drink can't be picked up; a drink that never empties; tipsy
   never wears off; a server's tray flying around; a thrown glowstick starting purple; storm fog left after CYCLE;
   photo mode's plate filling the screen; the staff MUSIC SKIP out of list order. Each handoff entry has my words,
   the area, the captures in docs/bug-captures/ and my answers.
3. Brief 37 (docs/prompts/37-food-tools.md): food and drinks as tools, the plate bug, tipsy audio, the tipsy
   indicator, tipsy wearing off in 30 s.
4. The living photocards and the bigger drone show (answers in the handoff).
Then stop: update the handoff, report, and pause for compaction.

Standing rules: no gate tampering, heavy runs once per merge candidate (BUILDER.md), no `:: any`, plain asset
names, the name is always MOONLIGHT, no middle dot, never change HttpEnabled or load code over HTTP, no new
symlinks, deletes or renames under mapped paths, no time estimates, and the director doesn't build.
```
