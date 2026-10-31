# Prompt 15: the ground city, the elevators and the Sky Garden (phase 5o)

Written by the director session (`k-bbq-roblox-5c2-bf`) from the user's interview of 2026-10-30. Builder: b1 (offline prep after its 5c2 report; place work after 6a).

````text
This session does phase 5o of docs/ROADMAP.md: the ground-level city, full-height tower detail, working elevators, and the Sky Garden at JunctionAbove. Nothing more.

The user's words (2026-10-30): "There should be ground level city with detail ground cars (futuristic Tesla, etc.) and pedestrian traffic. The detail of all of the towers should be extended downwards rather than following LoD reducing at the bottom. The elevator shaft should have functional elevators with proximity call button with floor number display per-elevator, an elevator HUD that appears when inside the car to request floors. Ability to travel down to ground level, or up to JunctionAbove section - JunctionAbove should have a high detail pass."

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (the "Process rules" at the top override the rest), this brief, studio/Workspace.README.lua, docs/context-notes.md (the skyline, the own tower, the repeating junctions, the scale: 1 stud ≈ 0.3 m, the ground at about z −2000), studio/context/ (context_plan.py, Context.luau) and the 6a and 6e notes (docs/detail-notes/6e.md; b4's 6a branch) for the NPC system.

## 1. The user's answers (2026-10-30; all as rec except where marked)
1. Budget: **raise the part cap and use streaming** (rec). One place. The cap rises from 80,000 to about **250,000**; the ground district and JunctionAbove stream in near the player, the skyline stays always loaded. No performance gates (the process rules).
2. The ride: **short and seamless** (rec): doors close, the car hums for about 8–10 s while the floor counter runs, then the doors open at the destination with everyone inside moved with the car.
3. Ground area: **the base district** (rec): Dalbit tower's base plaza and the surrounding blocks between the near towers' bases: a few streets, crossings, shopfronts, a transit stop. Walkable and dense.
4. Traffic: **detailed cars plus pedestrian R15 NPCs** (rec), reusing 6a's NPC system and the clothing look-check rule.
5. JunctionAbove: **a sky garden and observatory** (rec) at high detail: terraced gardens, a reflecting pool, an observation deck with telescopes, a small tea pavilion.
6. Tower detail: **all 11 towers and the own tower at full detail top to bottom** (against rec: near and own only), including street-level lobbies and shopfronts where they meet the ground district.
7. Cars: **original 2100 EVs** (rec): sedans, pods, robotaxis, buses and delivery vans from blocks; no real brands, logos or replicas.
8. Lifts: **all 6 passenger lifts work** (rec), each with its own floor display over the door and one proximity call button per bank; the service lift stays kitchen-only between Dalbit's floors; 6a's NPC parties ride them.
9. Floors: **G, 150, 151, 181** (rec; corrected 2026-10-30 from 251, see §1a item 4): G the street lobby, 150 HWA lower (UMBRA, ECLIPSE), 151 Dalbit main, 181 the Sky Garden; displays show the number and a Korean and English name.
10. HUD: **a black-and-brass panel** (rec) matching the lift lobby: a button per floor (number and Korean/English name), door open and close, the current floor and direction; shown only inside the car.
11. Sharing: **shared cars with real dispatch** (rec): a call sends the nearest free car, everyone inside rides together, requests queue by direction.
12. Timing: **prep now, build after** (rec): offline design and code now; place work after 6a. The user's stop point moves to after this phase.


## 1a. Round 1 of b1's design questions (the user, 2026-10-30; against rec marked)
1. Extent: **the full ring** (rec), about 1,300 × 1,400 studs: streets reach every near tower's street lobby; dense round Dalbit's base, medium density further out; about 50–70k parts.
2. Character: **dense and busy** (against rec: quiet future Seoul): more signage, layered street levels, pedestrian bridges between the tower bases. Signage stays within README §1 (built-in materials, original names, no brands); any lit-sign exception to "no neon" comes to the director as a question.
3. The Sky Garden: **open-air** (rec): no façade glass, low glass guards at the edge, terraced gardens stepping up to the core, a reflecting pool on the south side with a jeongja tea pavilion in it, the observation deck on the west edge toward the sunset corridor with 6 telescopes.
4. The Sky Garden's floor label: **181** (rec): JunctionAbove sits about 600 studs (about 30 floors) above Dalbit, so the director's earlier "251" was wrong; the lift displays read G, 150, 151, 181.
5. Traffic: **about 40 cars and 24 pedestrians** (rec): 6 original car types on looping lanes, client-side from server time, stopping at timed signals; pedestrian R15 NPCs from 6a's look pool, streamed near players.
b1's notes stand: FallenPartsDestroyHeight set below the ground from ContextPlan (in scope); ride times about 9 s long, about 4 s for 150↔151.

## 1b. Round 2 (the user, 2026-10-30; b1's docs/detail-notes/5o/lifts.md on `5o`)
5. Signs: **mostly unlit** (rec): brass letters on stone, painted panels and fabric banners; about one shop in four a backlit light box at Kit.Glow's warm white; no neon, colour or motion.
6. Lift names: **place names** (rec): G 거리 STREET; 150 아래층 LOWER; 151 달빛 DALBIT; 181 하늘정원 SKY GARDEN.
7. The G lobby: **the grand lobby** (rec): double height, both lift banks, a dark-stone and brass concierge desk with the 달빛 DALBIT wordmark, a glass front onto a stone plaza, an entrance canopy.
8. Shops: **about 6 enterable small interiors** (against rec: not enterable): a convenience store, a tea shop, a noodle bar, a flower shop, a bookshop, a phone repair, about 300 parts each; the other shopfronts glazed and lit inside but not enterable.

## 1c. Round 3 (the user, 2026-10-30, all as rec; b1's district draft on `5o` c2b1bdb, docs/context-captures/district/district-plan.png, checked by the director)
9. District parts: **keep the full draft, about 79k** (place total about 160k, under the cap).
10. The Sky Garden plan: **natural**: the lobby opens south onto a stone axis walk; the south half a reflecting pool with a jeongja reached by stepping stones; three low terraces round the core (east and north) with planting, rocks and moss; the observation deck along the whole west edge with 6 telescopes; a perimeter walk behind low glass guards; bollards, step lights and lanterns at dusk.
11. Planting: **a Korean garden** (pine, maple, bamboo, azalea, moss, rocks) with **MapleRed** added to the Palette (the user's yes).
12. Cars: **five muted bodies**: TaxiBody pearl, and new **CarGraphite, CarSilver, CarChampagne, CarMidnight** (the user's yes); robotaxis and buses in TaxiBody with a brass line.
b1's own calls (deck at +24, a 30-stud maeul bus, every corner signalled, no green waves, no tunnel portals, E's lobby on its west face) stand.

## 1d. The pedestrians (b4 on `5o-peds`; the director's calls, 2026-10-30, extending the user's 6a answers)
1. Looks: **a street pool of its own**, about 24 new outdoor looks (coats, bags, casual Seoul 2100), apart from the house's 40, so no twins by construction; each judged by the Sonnet look-check under the clothing rule (extends the user's 6a curated-pool answer).
2. Streaming: **walkers always exist on the server as positions**; each gets an R15 body only while a player is within workspace.StreamingTargetRadius plus a margin, so bodies appear as the district streams in, never in view.
## 2. Who holds what
- Until 6a's commit, others hold the place (5c2 b1 → 5j, 5c3 b2 → 5d b3 → 6a b4). Work offline in your own worktree on branch `5o`: no place writes, no Play, no captures; read-only Studio calls only in the holder's between-writes window. Rojo is the director's and serves main.
- Coordinate with b4 [ebb58d]: 6a slides the lift doors client-side for arriving parties; 5o's elevators replace that with real cars, and NPC parties then call and ride them. Agree the interface.

## 3. Work
1. Scale and plan: the ground (z ≈ −2000), the district's streets, blocks, plaza and lanes, the tower bases, and the Sky Garden's deck, in context_plan.py (and render_plan.py for anything on the plate), checks passing.
2. Towers: extend the full detail kit of every tower to the ground (the own tower's street lobby is the G landing).
3. The ground district: streets, crossings, signals, shopfronts, street furniture and trees; cars on looping lanes with signals; pedestrian NPCs on the sidewalks.
4. The Sky Garden at 181: the deck, gardens, pool, observation deck, telescopes, tea pavilion, lit for the dusk cycle (5d).
5. The elevators: shafts and cars for the 6 passenger lifts, the call buttons (ProximityPrompt), the per-car floor displays, the dispatch, the seamless ride, the HUD; lift lobbies at G and 181.
6. Streaming: model streaming modes for the district and the Sky Garden; the skyline stays Persistent.

## 4. Questions
Further design questions (the district's character, the Sky Garden's plan, car models, NPC counts) go to the director as numbered questions with a recommendation, in rounds of up to four. No questions on part locks or performance.

## 5. Gates and report
The lean gate (the user, 2026-10-30: "I think the exterior work test gates are overcomplicated"; rec):
- Every 5o build runs with no errors, and the place's part total is under the cap (part counts per root; no snapshot rows or .sums for the new roots).
- The locks gate passes. The joints and coplanar gate runs on the Building only, not the district, the towers or the Sky Garden.
- One Play run on a Sonnet subagent: ride G → 181 → 150 → 151 with the HUD, walk the street at G and the Sky Garden at 181, and check the console.
- A few showcase captures (the street, a tower base, the Sky Garden, the HUD).
Dropped: the 12-pair ride matrix, the per-item Studio look list, and the two-player rides (those come in the final release check, docs/ops/release-check.md).
Report to the director with the part totals against the cap and the commit hash.
````

## 1e. Round 4 (the user, 2026-10-30)
13. Signal lamps: **new signal colours** (against rec: reuse Kimchi, Gold and ExitGreen): SignalRed, SignalAmber and SignalGreen added to Context.Finish at standard traffic-signal hues (the user's yes), lit as Neon on the active phase only; Kimchi, Gold and ExitGreen keep their single uses.

## 1f. The lift ride's feel (the user, 2026-10-30)
14. "Please add a camera rumble/shake effect to elevator." Client-side for the local rider only: a small departure jolt after the doors shut, a low rumble through the ride, a gentle settle bump before the doors open; subtle smoothed camera offset and roll, ramping with the hum, stronger on long rides; values in Kit.Lifts; applied after the camera update so it never fights the player's camera, removed cleanly at the ride's end. By b1 in 5o, judged in the lean Play run.
15. The Sky Garden pool (the user, 2026-10-30, rec): Palette.Water read as a black void at night, so the pool gets a new Context.Finish GardenWater (Glass, a dark green-blue, Transparency about 0.4, the slate basin showing), used only there (the user's yes to the Finish addition).
16. The G entrance (the user, 2026-10-30, a screenshot: "Dalbit tower ground level entrance, there's a stray frame piece right in the middle of the walkway"): the lobby door span is one clear opening with the door frames at its edges, its clear width checked, the same for every tower's lobby doors.
17. The lift ride (the user, 2026-10-30: "because they don't actually move: You can still peak outside from inside through the door gap - ensure it actually gets closed shut. Disable the call elevator button from the lobby, while inside an elevator"): shut doors leave no sightline out during a ride; the landing call prompts are disabled for a player inside a cab, and the server ignores calls from riders. By b4 on b1's behalf (b1 paused).
18. The user (2026-10-30): "The lift doors z-fight with the lift body." The car and landing leaves clear every face they lie against by COPLANAR_SET, shut, open and sliding; the coplanar gate run on the lift model in both poses. By b4 with item 17.
19. The lift car interior (the user, 2026-10-30, both rec): brushed stainless (Kit.Palette.Stainless) on the walls, ceiling and the car's inner door leaves, brass trim kept, the floor dark stone; the landing leaves and lobbies unchanged. By b4.
20. The lift buttons (the user, 2026-10-30: "increase the detail of the elevator buttons"): both the lobby call buttons and a new physical floor panel inside each car (decorative; the HUD stays the control), in **black glass** (against rec: brass on stainless): a black glass faceplate, flush round buttons with thin lit rings on active calls, engraved arrows and floor numbers. By b4 with item 19.
21. The lift displays (the user, 2026-10-30: "The elevator signs should read as digital displays, not gold text on stone"): **cool white LED** (against rec: warm amber) on a black glass panel, a new cool-white lit finish in Kit and the lit-sign exception for these displays only (the user's yes); **the car's live floor, an animated direction arrow and the floor's Korean and English name** (rec); **over every landing door and inside each car** (rec), replacing the gold-on-stone signs. By b4 with items 19 and 20.
22. The lift HUD (the user, 2026-10-30, "AND the elevator HUD UI"): restyled to match item 21: black glass panel, the floor and animated arrow in the displays' cool-white LED font, flush black-glass floor buttons with cool-white rings on selected or queued floors; layout unchanged; the font and colour shared with the displays through Kit. By b3.
23. The staff panel (the user, 2026-10-30, "Apply the same design language to the staff UI"): the panel and its STAFF disc in item 21-22's black glass and cool-white LED look from the shared Kit values; layout and behaviour unchanged. By b3 with item 22.
24. The lift doors (the user, 2026-10-30: "Make the elevator doors at 0.85x height, move the LED panel down as well"): car and landing openings and leaves at 0.85 of their height, sill unchanged, the head filled; the LED displays move down with the head; one Kit door height read by LiftBuild and the Building. By b4, landing in b3's Building rebuild and b1's G and 181 rebuild.
25. The arrived display (the user, 2026-10-30: "the elevator LED panel for an arrived elevator awaiting passengers should invert to white background, black text"): while a car waits at a landing with its doors open, that landing's display inverts to a cool-white field with black text, back to black glass as the doors close. By b4 with item 24.
26. Lift doors **dark grey stainless** (the user, 2026-10-30): the landing leaves and the car's outer leaves in a new dark graphite brushed-steel finish; the car interior stays light stainless. By b4.
27. The lift halls' new look (the user, 2026-10-30, all as rec, style **Korean modern**): a dark stone wainscot with dark walnut slats above; a walnut slat ceiling with soft glowing slots and the downlight discs; a backlit hanji moon disc (달빛) on the end wall; the benches, console and planters restyled in walnut and stone with a pine bonsai or moon jar. The floor stays item 24's polished stone. By b3 (150, 151) and b1 (G, 181).
28. Two moons at G (the user, 2026-10-30, rec): the G lift hall skips its moon disc (a per-floor Kit switch), its end wall keeps the hanji backlighting; the concourse moon stays G's hero piece.
29. Door-held strip (the user, 2026-10-30: "When an elevator door is stalled or reopens because of safety reopen, there should be a LED outline strip running along the elevator door frame"): a thin LED strip round each landing and car door frame, off normally, pulsing **amber** (against rec: white) while the doors are held or reopening; a new amber lit finish (the user's yes). By b4.
30. A visible centre seam (the user: "there should be a rendered seam in the middle of the elevator door, rather than merging to a single mass"): every door pair reads as two leaves when shut, a thin dark reveal still light-tight. By b4.
31. One font (the user, 2026-10-30: "Elevator sign font is inconsistent, just use 1 modern font in all the elevator text rather than switch the number to be a unique digital font"): every lift text (displays, inverted state, panels, call buttons, directory boards, the HUD) in Kit.Display's one modern text face; no separate digital digit face; the LED colours stay. By b4 and b3.
32. The moon (the user, 2026-10-30, a screenshot of the hanji moon disc: "make the moon far more detailed. It currently looks like a low-poly pass. Use actual lunar color gradients and roughness"): one shared moon constructor by b2 (the real near-side map, true lunar colours with limb darkening, a fine parts mosaic with slight relief, backlit), used by the lift-hall moons (b3) and the G concourse moon (b1); preview to the user first.
33. The moon, second round (the user, 2026-10-30, on b2's NASA LROC preview: "This is too literal - I didn't want a literal reproduction. I wanted a Korean interpretation of the moon in greater than than just 5 circles"): a **moon jar** (dalhangari) moon (rec): a milky off-white porcelain glaze with soft tonal drift, a fine crackle and a slightly irregular hand-thrown edge, with **faint, low-contrast maria hints** (rec) so it still reads as the moon; well beyond the old few concentric rings; the steady soft glow stays. The main hall moon's **glass skin is removed** (rec), keeping the mount and the Moon light. Same shared constructor and interface (b2's `moon` branch); new preview to the user, with the part counts, before b3 and b1 take it.
34. The moon jar approved (the user, 2026-10-30, rec): b2's preview (origin/moon 105edaa) as shown; **96 cells for the main hall moon (G shares it), 64 for the three lift-hall moons** (rec), about 3,421 parts; the crackle on the 96 tier only; the glow scale and any extra tone contrast set in the Play look. b2 hands the interface to b3 and b1.
35. A grey mounting ring (the user, 2026-10-30: "Apply a grey mounting ring around the moon"): **every moon** (the main hall, the G concourse, the lift halls; rec) gets a slim **dark brushed-stainless** bezel matching the lift doors and interiors (rec), replacing the lift halls' walnut ring. In Moon.build, so all moons share it; the Palette's existing stainless tones. By b3 (with b2's Moon), in the bench-moon rebuild if it's not yet applied, else the next one.
