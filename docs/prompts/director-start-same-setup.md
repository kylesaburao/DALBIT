# Director start prompt: the same Rojo and MCP setup as the hand and HUD session

Paste the block below into a new session. It only sets up the places; the work itself is
`docs/DIRECTOR-HANDOFF.md` "Next session's scope", which needs no other prompt.

```text
/moonlight-director Take the role. Set up the same Rojo and Roblox_Studio MCP as the hand and HUD session
(2026-11-01), then do the handoff's "Next session's scope" and nothing else.

Setup, in this order:
1. Call list_roblox_studios and confirm these five instances by placeId:
   - MOONLIGHT 104997607967276
   - TestPlace 135283198056591
   - TestPlace2 72231162201649
   - TestPlace3 115358272845375
   - TestPlace4 132261704591630
   Then ask me with AskUserQuestion whether these are the test places open this session (I may open fewer or more).
2. For each test place I confirm, check its checkout is clean and an ancestor of origin/main
   (git merge-base --is-ancestor HEAD origin/main); no serve is running, so move it with
   git checkout -q --detach origin/main. Regenerate its testplace.project.json from default.project.json with
   that place's placeId in servePlaceIds.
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
(docs/builders/README.md), and carry out the scope in its order: the deferred Play checks and the look review,
the bugs with the pick-up bug first, brief 37, then the photocards and the drone show. Then stop, update the
handoff and report.

Standing rules: no gate tampering, heavy runs once per merge candidate (BUILDER.md), no `:: any`, plain asset
names, the name is always MOONLIGHT, no middle dot, never change HttpEnabled or load code over HTTP, no new
symlinks, deletes or renames under mapped paths, no time estimates, and the director doesn't build.
```
