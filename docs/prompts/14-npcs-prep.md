# Prompt 14: NPCs prep (phase 6a, offline stage)

Written by the director session (`k-bbq-roblox-5c2-bf`) for b4 (started by the user, 2026-10-30), to keep the pipeline full (the user, 2026-10-30: "You are responsible for ensuring continuous work pipelining").

````text
This session prepares phase 6a of docs/ROADMAP.md (NPCs) while other builders hold the place. The 6a scope is the ROADMAP's 6a row, in full: read it first. This stage is the interview, the design and offline code. Place work comes when the director releases the place to you.

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (the "Process rules" section at the top overrides the rest), the ROADMAP 6a, 6b and 6c rows, docs/detail-notes/6e.md and DECISIONS 6e-1 to 6e-28 (the club NPCs, their looks, pathing and pushable dancers: reuse that code and its lessons), studio/club (6e's runtime scripts) and studio/Workspace.README.lua.

## 1. Who holds what
- b2 holds the place for 5j and 5c3; b3 follows for 5d. You make no place writes, no Play mode and no captures. Read-only Studio calls only when the holder says it is between writes (ask it directly).
- Work in your own worktree, `git worktree add ../k-bbq-roblox-6a -b 6a origin/main`. Commit and push only on `6a`. Rojo is the director's and serves main: never start, stop or repoint it; merge into main only when you hold the place.
- Don't edit render_plan.py except for NPC waypoints or spawn targets in their own marked block, with both checks passing.

## 2. Work
1. Customers: up to about 30–40, fewer as real players arrive so players always get seats; arrive by lift, are seated by the host, eat, chat, pay and leave; some dance in ECLIPSE (with 6e's crowd) and sit in UMBRA. A state machine per NPC, seat reservations, and a population controller tied to the player count.
2. Staff: host and servers, grill cooks and kitchen, bartenders, DJs and club staff in brand uniforms (free catalog items, no uploads); the clothing rule: a Sonnet subagent judges every outfit against its intended look from captures before it is accepted (captures once you hold the place).
3. Pathing on the navmesh at agent radius ≤ 5 across both floors and the lifts (G1); list every seat group's approach and any blocked one.
4. Write the code you can offline on `6a` (runtime scripts mapped by Rojo like 6e's, values in Kit), `luau-analyze` clean, with offline tests for the state machine and the population controller.

## 3. Questions
Send the director the design decisions as numbered questions (options, a recommendation, the reasoning), blocking items first, in rounds of up to four. No questions on part locks or performance.

## 4. Report
Notes in docs/detail-notes/6a/ on your branch. Report: the design, the questions, the code and tests written, the branch hash.
````

## 5. Answers

1. 6a round 1 (the user, 2026-10-30, all as rec; b4's questions on `6a`):
   1. Customers come in **parties of 1–6**, seated together at one table (or side by side at a counter or bar), eating, paying and leaving together; some go on to UMBRA or ECLIPSE.
   2. Giving way to players: **seat reserve**: each player reserves a table's worth plus a free-table floor per zone; finishing parties aren't replaced; nobody despawns in view; NPCs never take a player's table.
   3. The host **greets only**; the party walks itself to its table (an escort can come with 6b).
   4. **About 10 custom animations** through the 6e pipeline (studio/anim/build_anims.py), uploaded by the user under the DALBIT group (the 6e-8 exception extended); default emotes until then.
   b4's own calls (shared NPC modules with ClubLife, agent radii, Kit.Npc, ServerScriptService.DalbitNpcs, its own Workspace folder) stand.
2. 6a round 2 (the user, 2026-10-30, all as rec; b4's `6a` 6554435):
   5. Lifts: **the doors open** (client-side slide) for arriving and leaving parties; parties use the stair between venues.
   6. Staff: **the full house, about 17** (host; 4 main-floor servers; 2 lower servers fetching from the service lift; 2 line cooks and 1 at the pass; bartenders at the glass bar, UMBRA and ECLIPSE; a hall DJ; ECLIPSE coat check, security and VIP host).
   7. Uniforms **by venue**: HWA front of house black with a long charcoal apron (host in a black suit); kitchen white chef coats; UMBRA bartender black waistcoat over white; ECLIPSE all black, security in a black suit. No logos.
   8. Customers: **a curated pool of about 40 looks**, each used once per server, each judged by the Sonnet look-check; all NPCs 1.2×.
3. 6a round 3 (the user, 2026-10-30; b4's `6a` 985eada):
   9. Thinning: **one per player** (rec): NPC customers = 36 − 1 per player, never under 12, with the seat reserve on top; parties over the count finish early and walk out.
   10. Hoods: **NPC tables too** (rec).
   11. Speech: **gestures plus the host's one line** (rec), "어서 오세요" over "Welcome to DALBIT".
   12. Staff and players before 6b: **servers also visit seated players with the tablet** (against rec: host only), a look only with no menu yet; the host greets players from the lobby.
4. 6a round 4, clothing (the user, 2026-10-30, all as rec; b4's docs/detail-notes/6a/catalog.md on `6a`):
   13. **Any Roblox-made catalogue item** (priced, free or off sale); still no uploads and no third-party items.
   14. **Build the missing pieces from Parts** welded to the body: HWA's long charcoal apron, the chef-coat front with a white apron over a white tee, UMBRA's black waistcoat; the charcoal Business Coat as the suit jacket and the pale slate Dress Shirt as the white shirt. Each judged by the Sonnet look-check from captures.
   15. **Add a shoe slot**: dress shoes for staff and smarter customers, sneakers for the casual ones (the club's look format too).
5. Club NPCs walk back (the user, 2026-10-30: "NPCs in club should not teleport back to the dance floor if they're not stuck, they should walk back"). A club dancer (6e ClubLife) that has drifted or been pushed off the dance floor walks back to its spot on the navmesh; it is teleported only when truly stuck (no path, or no progress for a stuck time read from Kit, with its reason). Applies to the house's NPCs too. By b4 in 6a, re-gated in Play with the rest of ClubLife.
6. A leaving party's walk to its lift (b4's question; the director's call, a technical one): **a party deadline**, as arrival's ArriveLimit: a guest still walking to the lift after WalkPatience (45 s, in Kit) is set onto its lift spot, inside the lift lobby only.
7. Window-booth benches closed by glass at one end (about 20 seats, nearest standing point 9.5–11.5 studs away; the user, 2026-10-30, rec): **slide along the bench**: the guest walks to the open end, sits and glides along the bench to its seat over about a second (Kit), and slides back out to leave; no pop, the booths stay in use. By b4 in 6a.
8. NPC counts x1.3 (the user, 2026-10-30: "Increase NPC count in DALBIT by 1.3x", everything including staff): guests Cap 36 to 47 and ThinFloor 12 to 16; ECLIPSE dancers 12 to 16; street pedestrians about 24 to 31; staff 17 to about 22 (extra servers and bar staff, b4's roles). The seat reserve and free tables still hold; looks may repeat across zones until the 5q nightlife looks land. By b4.
9. Lift stall (the user, 2026-10-30: "when a player is in a cab, then NPCs board, I think the NPCs are not able to entirely enter. As a result, the cab effectively stalls"): a player can never stall a car: boarding spots avoid players, the doors wait on NPCs only up to a short Kit BoardHold, stragglers take the next car, and a player's request always beats an NPC hold. By b4.
