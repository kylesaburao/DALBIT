# Prompt 07: lighting and sound (phase 5b)

Written by the director session for the phase 5b builder session ("BA1").

````text
This session does phase 5b of docs/ROADMAP.md: lighting and sound for the whole of Dalbit, both floors, plus the context's lit elements. Nothing more. The building (phases 2–4) and the context (5a) are built. Gameplay (ordering, staff, seat-driven UI) is phase 6.

## 0. Preconditions
- `git status` is clean, and `git log -1` is the director's commit that adds this prompt, which follows your 5a docs-merge commit. If not, stop and tell me.
- Pick the Studio instance by placeId 104997607967276 ("DALBIT"). Confirm the README and every DalbitBuild and DalbitContext script match their mirrors by checksum, and that the snapshots equal studio/snapshots/building.txt (7613 / 600961001) and context.txt (8911 / 510345112).
- You are the only builder. You own the place, render_plan.py, the README and all modules until this phase is committed.

## 1. The user's decisions for 5b (interview round 1, 2026-10-28)
1. Mood: **more contrast** (the user's choice, against the rec to keep README §9 as is). Darker overall, with stronger pools of light at tables and bars. README §9's zoning still frames it: the main floor brightest, the lower floor dark and intimate, the club and the speakeasy dimmest. One warm colour (255,196,140) everywhere except ECLIPSE's white strips.
2. The Lighting service stays frozen by default. You may propose specific changes with before/after captures; each needs the user's yes. Candidates already noted: the haze reads grey-teal rather than the warm golden hour README §9 intends; the default skybox's large low moon in the ESE.
3. Sound comes from the Roblox audio library (licensed, no uploads), zoned per README §14.
4. Light budget: **maximum fidelity** (the user's choice, against the rec of shadows only on the sun and hoods). Use shadows wherever they look better; a heavier frame is accepted. Still measure it (§6).

## 2. Scope
- Light every zone with Light instances: SurfaceLight, SpotLight or PointLight, placed in the fixtures phases 3–4 built.
  - Turn the `lights` flag on for tables and rafts. Hood spotlights and ember lights already exist in the kit.
  - Coves, washers and the light shaft are hidden light (README §9).
  - Also: the lift lobbies; UMBRA's chandeliers, sconces and lamps; the HWA coves; the private-room screens (their glow; "glowing when occupied" may use SeatResponse, so propose it); the bar back-bars; the butcher case; the portal soffit lines; the DJ.
- The open inputs in README §19:
  - the wordmarks are illegible until lit; their SurfaceGui keeps LightInfluence 1 (the user's choice), so light the plates;
  - the channel water reads black;
  - columns C1 and C3 read pale in the fog;
  - the junction-room Glow ceilings on the context towers read bright at a distance;
  - the moon.
- ECLIPSE: its strips' brightness, and hooking StripMotion to the club's music (F14: "driven by the music"). Propose how, for example client-side PlaybackLoudness, and whether that belongs here or in phase 6.
- Sound, zoned (README §14):
  - a muffled hum in the lift lobby;
  - water and the DJ in the hall;
  - sizzle and quiet music in dining;
  - wind and leaves in the portal;
  - deeper, slower music and bar sounds on the lower floor;
  - the club's set behind its doors, so ECLIPSE's music is muffled outside it;
  - low and close in UMBRA.
  Use SoundGroups and per-zone emitters with roll-off. The doors' state may affect what leaks through.
- Not in scope: the deferred nits that aren't lighting (floor underlay patch, chair-arm hands, UMBRA ceiling finish, VIP props). Gameplay. Geometry changes beyond fixtures, unless one is needed to hide a light. Ask first.

## 3. Values and code rules (binding)
- Light colours, brightness, range, angle and shadows go in Kit (for example Kit.Light per fixture type, derived from Kit.LightColor*), not in Build. Positions come from fixtures already in the plan; new fixture positions go in render_plan.py.
- Kit.Palette, Kit.Finish and Lighting are frozen: new entries or changes only with the user's yes.
- No stray literals in Build. Lights are built by the same Build.building and Context builds, from Plan + Kit, and the snapshot gates see them (Snapshot already records lights).
- Build.slice must still reproduce studio/snapshots/vertical-slice.txt, unless the change is intended and traced (the slice's own lights).
- Sound asset ids live in one table in Kit (for example Kit.Sound), each with its library name and reason. Check every id is available to this experience before using it.
- Keep it fun (README §17 item 6).

## 4. Subagents (the user's rules)
- Use subagents wherever you can, and Sonnet subagents for mechanical tasks (checksums, re-runs and cmp, snapshot diffs, mirror copies, literal greps, captures at given cameras). You keep decisions, questions to the director, user confirmations and commits.
- One writer at a time.
- Captures: take them ONE AT A TIME, never in parallel batches. A hung screen_capture costs a 5-minute timeout, and parallel results can't be told apart. Save each image as soon as it's taken.

## 5. Propose, then stop for answers
Send the director one numbered list, each item with options, a recommendation and your reasoning. Include:
1. A lighting plan per zone: fixture types, counts, brightness targets, shadows. Include a test capture or two of one zone lit both ways, for example the north dining tables, to show what "more contrast" means.
2. Any Lighting service changes you'd propose (haze colour, moon, exposure), with before/after captures.
3. The light count and the shadow-casting count, and the frame-time plan (Play-mode RenderCPU per zone, as 5a measured).
4. The sound plan: the library assets per zone (names and ids), how they're zoned and attenuated, the ECLIPSE door leak, and the music hookup for the strips.
5. The wordmark, the channel water and the context glow fixes.
6. Anything that doesn't work: lights through tinted glass, glow behind Glass, light leaking between floors, and so on.

## 6. Gates and record
- Snapshots: the new building.txt and context.txt differ from the old only by light lines and intended fixture changes, all traced. Build.slice as above.
- Plan checks still pass, if render_plan.py changed.
- Play mode:
  - frame time (RenderCPU) per zone with the lights on against the phase 4 baseline;
  - sound audible in each zone and muffled through closed club doors;
  - SeatResponse's hood light warms on a lit table.
- Captures per zone, sent to the director as each is taken (absolute path, camera): the same cameras as the phase 3, 4 and 5a captures where they exist, so before and after can be compared.
- Record: README (§7 if the palette changed, §9, §14, §19), its mirror, DECISIONS (5b section, rec and against-rec marked), SESSION-LOG, TOOLING, HANDOFF, ROADMAP.
- Report to the director: outcome, light and shadow counts, frame times, sound map, checksums, snapshots, deviations.
- Ask the user before every place change and every commit. The user saves the place before each commit.

Work in steps: orient → propose (stop for answers) → build by zone → gates → verify → record.
````
