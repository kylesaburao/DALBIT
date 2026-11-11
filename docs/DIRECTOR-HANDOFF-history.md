# Director handoff: history

The director's earlier live states and its dated log, moved out of
`DIRECTOR-HANDOFF.md` so the live state stays short. Everything here is
history: the current state is the live state in
[`DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md), and the current rules are in
[`DIRECTOR.md`](DIRECTOR.md) and [`ops/`](ops/README.md). Session names below
belong to their time. Read this only for a past detail.

## Live state (2026-11-10; director-1 manages Rojo, MOONLIGHT turns and brief 60; m1 directs monetization, brief 61, builders Opus, agents under them Sonnet)

**Places and serves (on; the director owns them; compaction keeps them on).**
- MOONLIGHT: Rojo 34872 from the main checkout, plus the main auto-pull loop.
- TestPlace: 34874; TestPlace2: 34873; TestPlace3: 34875. Checkouts: TestPlace at b2-60-train 0a0d0d36, TestPlace2 at b2-60-kit 1d5c014c, TestPlace3 at b3-60-cand 8113b817 (each for the kit's finishes); each and serves an
  untracked `testplace.project.json`.
- All four places are open and connected (the user restarted MOONLIGHT, TestPlace and TestPlace3 after they dropped out
  of Studio).
- Logs are in the session scratchpad (`rojo-<port>.log`, `autopull.log`).
- Before moving a served checkout: the folder check from its real HEAD, the project unchanged, `checkout --detach`, then
  `curl :PORT/api/rojo` returns 200.

**Live in MOONLIGHT.** Brief 59, all five items: the crowd fill, the laser clean-up with bars and Edge, the fork foot, the
roof mouth and the bronze tie. Seoul sections read f85c90af14d0; the place totals 396,402 parts.

**Brief 60, the three towers' redesign** (`docs/prompts/60-tower-redesign.md`; read it in full, including "Expedited"
and "Corrections and later answers", which supersede the items above them).
- **Form:** the accepted massing is the base look; the build is the massing plus more detail, checked at 1/10 from the
  K cameras (massing tower and real copy swapped in place).
- **Palette:** "Future Korean first": pale granite piers, marble plinth, limestone fins, dark giwa-gunmetal bands and
  eaves (the user chose them from a swatch), dark bronze joinery, smoked glass, hanji glow, cyan lines, hot red seals;
  no wood. Seals read left to right. GUST's ribbed face kept.
- **GUST's junction:** one structural unit with block 4 from 1,988, alternate piers through, MOONLIGHT's own facade
  re-made for GUST in the openings.
- **Order now (the user: "Ship on essentials", "Drop it, Play in MOONLIGHT", "this is just a roblox game"):** b2's
  train origin/b2-60-train (68af5a33 plus folds) holds everything (kit, core, lifts, roads, m1's boutique c8e30dce,
  GUST 1b491f59/f124edd8, pylons, exposed, SKY GATE skygate3, terrace3, b3-60-cand 8113b817, roof 6edcd23a). b2 is
  running the full regeneration, then folds the eave-top fix (eave5) and b3's roof-edges fix ea1fecfd, regenerates
  Towers and Roof once, runs the plan checks and the gate once, merges to main and sends the sha to me, b1 and b3. b1
  then runs laser_aim_windows and commits any Rig.Aims change. Then ONE moonlight-writer (b2) builds every section
  (district with the prism, site, below, stadium, towers, roof, production) with backups, then one Play in MOONLIGHT
  (fresh Sonnet, deploy.md's checklist); backups stay until it passes. No rehearsal, no per-turn releases. Other suite
  failures go to the second pass (deploy.md lists them).
- **Second pass, after the towers are live:** junction polish and the X screens, the three grand lobbies
  (`docs/detail-notes/60-towers/lobbies/`, about a dozen user questions), lifts at any heading, look fixes; it reruns
  only the turns whose roots it touches.

**Builder replacements in progress (2026-11-10, the user flagged b2 at 750k, b3 at 609k, b1 at 496k tokens):** the
overlapped trial (docs/builders/README.md). Old builders wind down and write docs/builders/b1-gust.md, b2-towers.md,
b3-needle.md; replacements: b1 a2c7f2db229a489bc (took over, file 10d1f29d), b2 a31ecfe3e59434cc2 (took over, file 48db7745), b3 a2085a2e8ebb0746a (took over, file 7b6bb99b1). On each
old builder's final report, tell its replacement to re-read the file at that sha and take over, and give the others the
new ids. The old ids below are never resumed after that.

**Builders (fresh, started for brief 60).** They are not registered by name; the names b1, b2 and b3 point to the old,
stopped builders. Always message by id; they reach me at "main".
- **b1 (GUST), TestPlace, a1b81caae02d28765:**
  - kit pieces: lattice, skin (slot unit), junction;
  - the seoul_tower_gust.py spec;
  - worktree k-bbq-roblox-b1-60;
  - told to start implementers against kit.md without waiting for b2's skeleton.
- **b2 (the kit, then SKY GATE, the roof seats and the site), TestPlace2, a66719d0c5ec26c3a:**
  - writes the kit's skeleton (values, sink, form, face types), plus the band and eave, bracket, seal and collar;
  - does the seoul_towers.py core switch and adds the TOWER_RUNS eave and chamfer roles;
  - builds the terrace module;
  - proposes the slate, cyan and seal-red values with the sample bay.
- **b3 (NEEDLE, the forks' and tie's re-landing on face_at, the collar-to-drum meeting), TestPlace3,
  a66440fa0389fec1a:**
  - kit pieces: fin, roof stone, tier, finial;
  - a tie face-seam implementer on b3-60-shoes;
  - worktree k-bbq-roblox-b3-60;
  - told to start against kit.md.
- The old builders' area files: b1.md 6d86561b, b2.md bf6b5541, w1.md (the "b3" heading) ae26bc5b.

**Pending.**
- From b2: the skeleton sha, sent to b1 and b3.
- Then the sample bay's captures, for me to check and send to the user for acceptance, with b2's proposed palette values
  and the band carrier (my call: board-formed concrete with a brass line).
- No question to the user is open.

**Next actions.**
1. Relay the builders' results.
2. Answer their questions; the user's design questions go through AskUserQuestion and are recorded in brief 60.
3. On the sample bay's acceptance, release the towers.
4. Later: one regenerate on the combined sha, a rehearsal and a Play in a test place, then the MOONLIGHT turns serially
   (Towers, Roof, Stadium, Production, the district), then one look round.

**Scratch.** The massing model Massing59_K (and earlier variants) is in TestPlace, unsaved. Its captures are in
`../k-bbq-roblox-b1-59caps/docs/59-captures/`.

## Next session's scope (as left by the bugs-and-tools session)

None set. The 2026-11-01 bugs-and-tools session finished its scope and the user's additions. A new director takes the
role as DIRECTOR.md says, then asks the user what to do; the open items below are candidates, not scope.

**First question to the user: the external code review.** At the end of the session the director built a read-only
review bundle for the user: `~/Desktop/moonlight-review-9b0b363f.zip` (main 9b0b363f, code and docs without media,
plus `REVIEW_INSTRUCTIONS.md`: 14 system passes and 6 cross-cutting passes, findings with severity, angle,
confidence, file:line and quoted evidence, output `review/REVIEW.md` and `review/passes/NN-*.md`). The user runs it
outside this repo. On taking the role, ask (AskUserQuestion) whether the review was done and, if so, for its output.
Then:
1. File it under `docs/reviews/<date>-external-review/` (REVIEW.md and the pass files as given) and commit.
2. Note that it reviewed 9b0b363f: before routing a finding, check it still holds on current main (later commits may
   have fixed or moved it).
3. Triage with the user before any builder works on it (the user, 2026-11-01, on scope creep: review findings go to
   the user first). Propose a short list (Critical and High first, grouped by area) and ask which to fix.
4. Route the chosen findings to the area builders; record the user's picks in the review folder.

## Live state (2026-11-01, end of the bugs-and-tools session): read this first

- **Published (the user):** MOONLIGHT saved and published at main 540a7724 (BUILD 3607). After it, main gained brief 38
  (the booking trail and its add-ons, 5b3f5410) and the builders' docs: **brief 38 is in MOONLIGHT through Rojo but not
  yet published.**
- **Done this session, all on main:** handoff scope items 0 to 4 (HousePrompts, the deferred Play checks and the look
  round, the bugs, brief 37 food tools, living photocards and the bigger drone show) and the user's additions: the
  deferred food, NPC, lift and sky bugs; brief 38, the booking trail; brief 39, the build version in the STAFF header
  (`BUILD <count>  <sha8>` from the auto-pull's gitignored `studio/sky/client/BuildVersion.txt`); gate batching
  (305830c9); the STAFF panel review fixes (18265cb2; the hover cursor was the CanvasGroup root, the user confirmed
  it fixed, and DANCE got the same, 6e576aab); the three HUD reviews' fixes; the NPC efficiency review's fixes
  (540a7724); the flying trays (0c6fd98c: stale stack gap, empties kept, tray food welded about 175 studs off);
  lost orders (61c84f4f); the round tables, portions and held food (d90e7916, 9215f993); the 13 animation ids
  (USER_REQUIRED_ACTIONS, ddbc8463). Brief answers recorded: 37 answers 137 to 146, 38 answers 4 to 7, 39 answer 3;
  the reviews in `docs/reviews/2026-11-01-*.md` carry theirs.
- **Builders (400k replacement trial, all four replaced once):** b1 a7df44cf0eff08301 (NPCs, staff, animation,
  celebs), b2 a0e5b63c502f778f4 (food, ordering, MOON), b3 a4a55e977278b32e1 (player, sound, HUD helpers, STAFF
  panel), b4 a4889ad2657e8575b (club, lifts, sky). Each `docs/builders/<name>.md` holds its area's state and open
  items. Builders are ephemeral: next session starts fresh ones from those files.
- **Rojo:** serves running at session end: 34872 MOONLIGHT (main, with the auto-pull script
  `scratchpad/autopull.sh`, which also writes BuildVersion.txt), 34874 TestPlace (5b3f5410), 34873 TestPlace2
  (6be4bd20), 34875 TestPlace3 (3eec6293), 34876 TestPlace4 (e278e841). The scratchpad is session-only: the next
  director recreates the auto-pull with the version writer (brief 39 item 1).
- **Rules added this session:** rule 6 relaxed (BUILDER.md: a clean merge where main changed only other entries of a
  shared file counts as not shared); no git stash in worktrees; never write into the main checkout; playtests never
  infer "the server is falling behind" from clock comparisons (the user); keep Play checks short (the user: "DONT OVER
  DO THIS"); review findings go to the user before any builder works on them (the user asked why new scope appeared).

## Open items for the next session (candidates; ask the user)

- **The live NPC walk slowdown (parked, b1.md):** the user sees every NPC glide very slowly live with normal leg
  speed. Ruled out in Studio: group pacing, tipsiness, server load, network ownership, the clock. Studio's MCP can't
  start a multi-player test. Look again if the user still sees it after the 540a7724 publish.
- **Private-room grill smoke (the user: "Yes, add smoke"):** building-code area, `motion = true` in hwaGrillTable
  (`studio/build/Build/init.luau` about line 2342), live after a Lower/Rooms rebuild at a MOONLIGHT turn.
- **Slow bartender deliveries to the Sky Garden loungers** (7 to 12 minutes; b1.md).
- **Parked for the user:** STAFF press look for SKIP, SEND and TELEPORT, and a panel answer for teleport refusals;
  gamepad pick-up, wheel and sliders ("Not now").
- **Code health in the area files:** Sky.server (about 980 lines), EmoteWheel.client (about 904) and HandClient (958)
  near the split rule; NpcWalk strict; FoodClient reading Kit directly; Interact's constant tables; the Kit StyLua
  downward rebaseline; ClubLifeDancer's double bench lookup.
- **Worktrees:** this session's spent builder worktrees can be retired with the user's yes, each after checking it is
  pushed and clean (lists in each area file).

## Scope of the 2026-11-01 bugs-and-tools session (done)

A director that takes the role with plain `/moonlight-director` does exactly this, in this order (item 0 first), then stops and
reports (the user: "Scope next session to include points 1 - 4. Then stop."). Nothing outside it without the user's
word. Start as DIRECTOR.md "Taking the role" says (confirm MOONLIGHT, ask how many test places, Rojo, reconnect),
then start builders for the areas below from `docs/builders/README.md` and the area files.

0. **CRITICAL, first of all (the user, 2026-11-01): "the elevator hall prompts to request elevator are gone";
   then "Same with the seats, and the doors".** So it's general: lift calls, seats and doors have lost their
   prompts, while the table tablet's TABLET MENU prompt still shows in the house look (the user's earlier
   capture). That points at HousePrompts first.
   The lift halls' call prompts (one ProximityPrompt per way, built by `studio/lifts/LiftBuild.luau`, line 67's
   header) no longer show, so players can't call a lift. Likely a regression from this session's HUD pass. Suspects,
   in order: b3's `studio/player/client/HousePrompts.client.luau` (dfbb5ece), which sets every Workspace prompt to
   Style Custom on each client and draws its own pill (a lift prompt it adopts but fails to draw, for example a part
   it can't anchor the BillboardGui to, would vanish, since Custom prompts get no Roblox UI); a lift prompt already
   Custom or carrying PromptOff (left undrawn by design); b5's lift HUD rewrite (95972549). Areas: player features
   (HousePrompts) and lifts. Reproduce offline against HousePromptRules with the lift prompts' real parents, fix,
   test that every lift call prompt is drawn, merge; Play-check a lift call on MOONLIGHT. Find what the tablet prompt has that
   lift, seat and door prompts lack (made at runtime vs built at Edit time, parent kind, already Custom, attributes,
   when they appear), and test every prompt kind is drawn.
1. **The deferred Play checks**, each on a fresh `playtest` subagent: brief 35's hand (cursor-driven pick and
   outline, pour onto a table glass, silent empty click; `docs/builders/b2.md`); every brief 36 HUD panel against
   its spec screenshot (each area file's "Deferred Play checklist"); the drone wordmark reads MOONLIGHT in
   MOONLIGHT, and drone STOP. Then the HUD look review: captures to the user, one round.
2. **The bugs below, the pick-up bug first:** served food or drink can't be picked up anywhere; a drink that never
   empties; tipsy never wears off; a server's tray flying around; a thrown glowstick starting purple; storm fog
   left behind when the staff panel switches to CYCLE; photo mode's plate filling the whole screen;
   the staff MUSIC SKIP jumping out of list order. Each entry
   below has the user's words, the area and where to start.
3. **Brief 37** (`docs/prompts/37-food-tools.md`, answered, 125 answers): food and drinks as tools with the hotbar,
   the plate bug, tipsy muffling audio, the tipsy indicator, tipsy wearing off in 30 s per level.
4. **The two recorded features:** living photocards (11 answers below) and the bigger drone show with flying
   drones (10 answers below).

Then stop: update this file, report to the user, and pause for compaction before anything new.

Optional setup prompt with this session's places and ports: `docs/prompts/director-start-same-setup.md`.

## Live state (2026-11-01, hand and HUD session): read this first

- **Scope (the user):** only brief 35 (hand follows the mouse) and brief 36 (the HUD pass). **No Play runs this
  session** (the user: "Defer playtests to NEXT director session - we are only interested in implementing, merging
  to main, and deploying to MOONLIGHT rojo."). Each builder records its deferred Play checklist in its file.
- **Rojo:** the director serves main on 34872 (MOONLIGHT) with the auto-pull, TestPlace 34874, TestPlace2 34873,
  TestPlace3 34875, TestPlace4 34876; all connected; every test checkout started at main e712b142/22709d52. TestPlace5
  isn't open.
- **Brief 35:** done by b2: main f60eab7f, follow-ups 7 and 8 at 8deb854d. Play check deferred (b2.md).
- **Brief 36, the HUD pass (answers 1 to 27; survey `docs/detail-notes/36/hud-survey.md`, components contract
  `docs/detail-notes/36/hud-components.md`): done, every panel on main, runtime only, live in MOONLIGHT through Rojo;
  no Play run yet (next session's point 1).** b5: Kit.Display names, PlateBlack, lift, staff with drone STOP, banner,
  drone wordmark (a1c4a178, 7bbf6ed9, a4e4aed8, 95972549, 022cf6e5, f5cbaba7). b3: shared components, icons, house
  prompts, discs, settings, photo, emote, tipsy edge, loading (dfbb5ece, 0aedf306, 83354933, 7cca3dcf). b2: MOON,
  album, toasts, tablet and place, menu, orders, send (26dc26af, 02497154, 8072d52b, 9381501e, a5b5eb03). b1: party
  HUD and host desk (3bc1131a, 092b66cb). b4: DANCE (46538a94). Each area file holds its Play checklist and leftovers.
- **All five builders finished and stopped;** nothing of theirs is running. **Rojo is stopped (the user, 2026-11-01: "Stop
  all rojo"):** all five serves and the auto-pull are stopped, so every place has lost Rojo; the next director starts
  the serves and asks the user to reconnect. Test checkouts were left at main as of this session (TestPlace,
  TestPlace2, TestPlace3, TestPlace4 from e712b142/22709d52, never moved since).
- **Held for the user:** retiring this session's spent worktrees (b3's `k-bbq-roblox-b3-36*` set, b4's
  `-b4-36-dance`, b2's `-b2-hud-*` and `-b2-handmouse`, b5's `-b5-36-*`, b1's `-36-b1`), each after checking it is
  pushed and clean; b5's steps 7 and 8 worktrees stay untouched.
- **Subagent budget (the user):** 20 at once: b2 7, b3 6, b5 4, b4 2, b1 1 (b1 lent one to b2).
- **New rules this session:** heavy runs once per merge candidate, implementers run none (BUILDER.md "Heavy runs");
  builders are ephemeral, future briefs name areas (DIRECTOR.md); Screen UI rules follow the HUD spec (rules.md).
- **Next session:** see "Next session's scope" above.
- **Bug deferred to next session, first before brief 37 (the user, 2026-11-01: "No, defer for next session";
  "Generalize the cannot pick up bug"; fix it "First, on its own"), food and ordering area (DalbitFood):** served
  food or drink can't be picked up and shows no hover outline. Treat it as general, not one place: every item the
  hand should target, at every serving spot (grill tables, the main floor's outdoor terrace tables, ECLIPSE, bars,
  lounges, carts, the Sky Garden), and every item kind. The user's reports: "at the outdoor hallway in main floor, I
  ordered cloudline bingsu but I'm unable to pick it up, and there's no hover animation over it" (capture: a terrace
  table under a slatted canopy, the bingsu on a white plate at the centre, no outline) and "I saw the same issue in
  ECLIPSE club where I ordered a drink, but I can't pick it up". Suspects: brief 35's cursor targeting (main
  f60eab7f: HandTarget.under, HandScene.pickableOf), how served items register as hand targets outside the grill
  tables (TableItems entries, DalbitBars SeatServe), and brief 22 item 48 (Sky Garden hotteok arriving as empty
  plates). The fix comes with an offline test per serving path that fails before it.
  The rule's shape (the user, 2026-11-01): "for pick up bug, we should structured the rule to operate in reverse: you
  can pick up everything EXCEPT for items not part of your “table group”. I believe this is an equivalent condition".
  Follow-ups (the user, 2026-11-01): the hand works while standing too ("Standing too": bars, carts, walking past
  tables, anything within reach that isn't another group's; b2 proposes the details for the user first); a seated
  player may also pick open tables' items in reach and their own held table's while sitting elsewhere, and a party
  lead their table's before sitting ("Yes, as described"). Another party's table stays refused.
  Standing pick-up (the user, 2026-11-01): b2's proposal approved with "Reach on click only": on foot the hand is on
  while something pickable is in reach or you hold something; only the item under the cursor outlines, in reach;
  holding, free spots in reach glow; a held item stays in hand as you walk, right-click puts it on the nearest free
  spot in reach or back where it came from; touch by tap; the arm keeps its walk swing and moves only on the click.

- **Bug deferred to next session (the user, 2026-11-01), NPCs and staff area (`studio/npc`) with food
  (DalbitFood):** "I'm seeing a server's tray flying around the map \"spazzing out\"". A server's tray moves wildly
  across the map instead of riding in the server's hands. Code to start from: `studio/npc/TrayCarry.luau` (open
  item in the NPCs builder file: TrayCarry checks), `FoodBus.trayFor`, `LifeJobs`, and DalbitFood's `FoodTray`.
  Suspects: the tray's weld or attachment to the server breaking (a physics-simulated tray left unanchored and
  unowned), the tray outliving its server or job, or network ownership of the tray. The fix comes with an offline
  test of the carry and hand-off states.

- **Bug deferred to next session (the user, 2026-11-01), food and ordering area (DalbitFood), in the published
  game:** "When picking up a drink and clicking on my character head (the current shipped code), I can keep clicking
  the drink to my character and the drink never disappears or seems to get consumed. Therefore, I have to reset my
  character to clear the picked up drink". The user: it "might be fixed automatically in brief 37" (sips become a
  tool's click, answers 2, 8, 23 and 74); still, brief 37's tests must show a drink empties after its sips and
  leaves the hand as an empty tool, and if brief 37 doesn't land first, fix the shipped sip path on its own.
  Cause (b2, 2026-11-01): the drink does empty; the empty glass stays in the hand by design and later clicks are
  refused silently. The user's answer for the shipped code (2026-11-01): "Keep it, show a hint": clicking an empty
  glass shows the EMPTY toast and the hint to put it back (R or right-click), until brief 37 replaces it.
  Follow-up (the user, 2026-11-01): R stays unbound; right-click only, toast "EMPTY  RIGHT-CLICK OR TAP ITS SPOT TO
  PUT IT BACK".

- **Bug deferred to next session (the user, 2026-11-01), tipsy (`studio/player` Tipsy and TipsyTracker), in the
  published game:** "Im also play testing in shipped game and the tipsy/drunk state never seems to go away". The level
  should drop one step per Kit.Food.Tipsy.DecayPeriod (180 s) without a counted drink. First suspect: the endless
  drink bug above, where repeated clicks on a never-emptying drink each count as a drink and keep resetting the decay;
  check also that the decay runs at all (client Tipsy.luau reads DecayPeriod) and survives a reset. Offline test: a
  level with no drinks falls to sober on schedule.

- **Feature for next session (the user, 2026-11-01), celebrity visits (DalbitCeleb photocards) with the MOON album
  (DalbitProfile) and the held card:** "The photo card UI and the photocard itself should show the person of the
  photocard, similar to the 3d rendering in the menu and stores". The album's card (brief 36 panel 08) and the
  physical photocard show that celebrity's real look as a 3D render, the way the menu and shop cards show their item
  in a ViewportFrame (MenuCard, MenuCardModel); the look comes from the celebrity's looks (DalbitCeleb looks). This
  replaces brief 36 answer 11's "cards keep their current art". The user: "the photocard itself should be
  \"futuristic\", it renders the person as well". Interview answers (the user, 2026-11-01):
  1. A 3D portrait inside each card's own design: every card keeps its style, its picture area shows the celebrity's
     real 3D look; the drawn portraits go.
  2. Head and shoulders, a classic idol photocard crop.
  3. A signature still pose each (a finger heart, a chef's crossed arms, a DJ's hand on headphones), from existing
     animations.
  4. The front shows the person; the back keeps its design and signature.
  5. Futuristic: a living glass card. A thin glass card whose face is a screen: the person moves gently in their pose
     (a short idle loop), with a faint shimmer as the card tilts.
  6. Each celebrity's design is kept as the screen's glowing frame and type around the living portrait.
  7. The MOON album shows the same living card, moving the same way, turning when hovered like the shop cards.
  8. Held out, everyone nearby sees the living portrait.
  9. The idle loop: breathing, a blink and a slight shift within the signature pose, looping every few seconds.
  10. No rarity: one card per celebrity or member, all equal.
  11. Reduce motion: the person still and no tilt shimmer.
  Second round (the user, 2026-11-01, all recommended):
  12. Poses: the five UNBROKEN idols each a different idol pose (finger heart, V by the cheek, chin rest, heart hands
      overhead, a held wave); the actor looks back over the shoulder; the esports player a hand on the headset and a
      fist; the racer a helmet under the arm; the model a hand on the hip; the chef crossed arms; the DJ a hand on
      headphones.
  13. The blink: a short swap to a closed-eye face where one exists for that look; otherwise no blink, just the
      breathing and small shift.
  14. The album's hover turn: a small tilt, the view swinging about a quarter turn each way around the person, the
      shimmer following.
  15. Held cards move within about 40 studs, at most 4 at once, the rest hold their pose still; in the album every
      card shows the 3D person, only the hovered or picked one moves.

- **Bug deferred to next session (the user, 2026-11-01), the ECLIPSE club area (`studio/club`, glowsticks):**
  "thrown glowstick inside Eclipse club does not spawn with the club color, it seems to spawn with a default purple
  then transitions to club. It should immediately follow the same rules with in-eclipse glowstick colors". A thrown
  glowstick must be created already in the colour the in-ECLIPSE rules give a held glowstick at that moment, with no
  default colour frame first. Offline test: a thrown stick's first colour equals the held rule's colour.

- **To verify next session (the user, 2026-11-01: "drone feature still reads \"DALBIT\", when it should've said
  \"MOONLIGHT\""), sky area:** the drone show's wordmark is already 달빛 MOONLIGHT on main (b5, a1c4a178,
  `studio/sky/client/DroneConfig.luau` Wordmark glyphs) and Rojo carried it to MOONLIGHT; the published game shows
  DALBIT until MOONLIGHT is published again. Play-check the show in MOONLIGHT; if it still reads DALBIT there, it's a
  bug (another source of the strokes or a stale client copy).

- **Feature for next session (the user, 2026-11-01), sky area (the drone show, `studio/sky` SkyDrones and
  DroneConfig):** "drone feature should be 4x larger, and have some individual movement between drones. They should
  not immediately snap into position and should look like drone entities flying in the wind". Clarified: "The
  shape/show is 4x bigger, individual light is 2x bigger with bloom/flare so it doesn't read as a point dot".
  1. Every shape (moon, wordmark, grill, heart) spans 4 times as wide and tall in the sky.
  2. Each drone's light is 2 times bigger, with a bloom or flare so it reads as a light, not a point.
  3. Each drone flies to its next place over time instead of snapping, and drifts individually as if in wind, while
     the shape still reads.
  Interview (the user, 2026-11-01, all recommended unless noted):
  4. Drift while a shape holds is subtle: each drone bobs and sways a little on its own, a small fraction of the gap
     between drones; the shape stays crisp but alive.
  5. Wind: a gentle shared breeze plus occasional gusts that sweep across the shape as a wave, on top of each
     drone's own wobble.
  6. Between shapes each drone takes off at a slightly different moment and flies its own gentle curve, easing out
     and in, arriving over a spread of time.
  7. A move takes 6 s (DroneConfig.Move, today 4), with a small overshoot and settle, like a drone braking.
  8. 600 drones a swarm (DroneConfig.Count, today 300), about 1,200 in all.
  9. Lights steady, with a faint twinkle as a gust passes.
  10. Reduce motion changes nothing in the show (the user's choice).
  11. Placement at 4x (the user, 2026-11-01): move both swarms clear: South farther out (-20, -920, 400), clear of the
      towers and taxis; North raised to (170, 900, 800), 100 studs above the air-taxi route.
  12. The show runs about 102 s with 6 s moves (the user: keep it).

- **Bug deferred to next session (the user, 2026-11-01), sky area (`studio/sky`: the day's clock, weather, the staff
  sky panel):** "In staff panel set time to night, turned on storm for a few minutes, then clicked cycle. The time
  snapped to sunrise and left behind this extreme fog everywhere. It took a few minutes for the time to hit 09:00 and
  for the storm fog to roll off." Capture: `docs/bug-captures/2026-11-01-storm-fog-after-cycle.png` (the hall in a
  thick pale-blue fog, far tables and the garden barely visible). Two parts: (a) switching to CYCLE snaps the clock
  to sunrise instead of carrying on from the time shown (or easing to the cycle's time); (b) the storm's fog stays
  at full and takes minutes to clear after the change, where weather should ease to the new state's look on its own
  timing. Offline test: from NIGHT plus STORM, CYCLE gives no clock jump and the fog eases to the new state.

- **Bug deferred to next session (the user, 2026-11-01), player features (`studio/player`, photo mode, brief 36
  panel 15, b3's merge 0aedf306 this session):** "Photo mode UI is screwed up and is not a thin bar - it's vertically
  expanding across the whole screen". Capture: `docs/bug-captures/2026-11-01-photo-mode-plate-full-height.png`: the
  near-black plate (PlateSolid) runs from the top control row (EXIT, SPEED - 8 +, FOV - 70 +) down past the bottom of
  the screen, darkening the whole view; the hint row (WASD FLY, E Q UP DOWN, DRAG TO LOOK, WHEEL FOV) floats mid-screen
  inside it, and the second hint line ([Z][X] SPEED, CLICK TO HIDE, [P] EXIT) is missing. The spec
  (`docs/ui-spec/moonlight-hud/docs/panels/15-photo.md` "Top-centre plate", screenshot 15-photo.png) draws one
  compact top-centre plate sized to its content (16 px padding): the 48 px controls row, a rule, then the two hint
  lines 8 px apart; plus small bottom-right plates (UP and DOWN, 168 x 48, the touch hint), the scene clear between.
  Likely the plate's height (a full-screen size or a stretched AutomaticSize). Fix with a layout test that the plate's
  height is its content's; this is new code from this session, so check its Play checklist item too.

- **Bug deferred to next session (the user, 2026-11-01), sound (`studio/sound`: Playlists, Shuffle) with the staff
  sky panel (`studio/sky`, brief 36 panel 04's MUSIC section):** "for the skip options in music: I would expect the
  skip to go to the next song in the list, but it appears to jump around in some other order". Example (the user): in ECLIPSE, SKIP went from track 5 to 9 to 3. The staff panel's
  MUSIC list box shows the tracks in list order, but SKIP plays the next track of the room's shuffled order
  (`studio/sound/Shuffle.luau`), so it lands somewhere else in the list. Fix: SKIP goes to the track after the current
  one in the list as the panel shows it (wrapping at the end). Automatic play between tracks keeps shuffling (the user,
  2026-11-01: "Keep shuffling"); only SKIP follows the list, and after a SKIP the shuffle carries on from the track
  SKIP chose. Offline test: SKIP from track n plays track n + 1.

- **Published (the user, 2026-11-01):** MOONLIGHT saved and published at main 65c766a6 (items 0 to 4 except the work
  still on branches: the tidy, glowstick tool, stow, food bug (a)/(b), npcwalk3, brief 38, gate batching).
- **Published again (the user, 2026-11-01: "Just get the changes deployed"):** saved and published at main 540a7724
  (BUILD 3607): everything above except brief 38 (the booking trail, still on nx-b1-trail).
- **Look round, brief 36 (the user, 2026-11-01):** fix "Clear defects", "Loading screen" and "Drone 달빛 legibility";
  the menu, shop and send keep their tile grids (not picked). Captures in `docs/hud-captures/`. Defects: the picker over
  the open MENU, the desk and TABLE FOR prompts overlapping, the SETTINGS hover label over a slider, the YOUR ORDERS
  state cut off (row 15 px too wide), the MENU header cramped, menu tabs wrapping to three rows, emote names wrapping,
  settings and DANCE panels flush to the disc column, photo SPEED/FOV spans 164 px (spec 104/120), lift content 192
  (spec 188), the YOUR TABLE marker's outline and pointer, the MOON balance alignment, names beside UNBROKEN 14 px
  (spec 12), SHAKE as "1X" (spec %), faint disabled BOOK, the MOON disc not breathing; the loading screen's sizes, glow
  and ghost copy; the drone show's 달빛 too small and sparse.
  Loading size (the user, 2026-11-01): match the spec image's proportion (달빛 about 22% of screen height, read at
  a 518 reference; the wordmark about 39% larger); every other panel stays at the 720 reference.
  Menu tabs (the user, 2026-11-01): AFTER DARK is hidden until UMBRA is found (2 rows until then, 3 after).
  Faint BOOK (the user, 2026-11-01): the host desk's unavailable BOOK shows at 40%; every other disabled chip stays
  at the spec's 20%.
  Emote wheel names (the user, 2026-11-01): shorter names on the wheel only (CHEERS, HEART, ARM BACK, CHIN REST for
  CHEERS TO ALL, FINGER HEART, ARM OVER BACK, CHIN ON HAND); the shop keeps the full names.

- **Scope added (the user, 2026-11-01, asked which deferred bugs could be handled now): "Food", "NPCs and host desk",
  "Lifts and sky leftovers".** Food (DalbitFood, after brief 37's tools land): remote orders dropped after the first
  (carts never arriving), loungers laying food on the floor, Sky Garden hotteok as empty plates (check against the
  plate-bug fix first), YOU and TABLE limits counting items on the table (brief 22 item 46), the bottle right-click
  put-back at grill tables. NPCs and host desk (`studio/npc`, DalbitCeleb): RELEASE leaving the booker's table
  assignment (brief 29 item 9), the held photocard clipping into the arm (brief 23 item 14), NPC NoPath and Stuck
  (long Greet walks from the lift on a second visit), the lower communal table's repeated SEAT 1 to 4 (brief 22 item
  47). Lifts and sky (after the lift-call bug): confirm VISIT chips work (brief 23 item 15), the leftover weak-keyed
  tables (LiftDisplays, ClubShake, DjGear), the LiftWorld Config startup warning.
  Your-limit word (the user, 2026-11-01): the YOU limit's held ORDER word becomes "YOUR SHARE IS FULL" (was WAIT FOR
  DELIVERY, wrong now that limits count what the table holds; brief 22 item 46 is fixed on main d084bee7).
  Lost orders (b2's cause, 2026-11-01): (a) a held-place player could order at another grill table and the MENU never
  showed it: now refused with ONLY AT YOUR OWN TABLE; (b) ordering at a cart or bar while holding a grill place threw
  the grill's open orders away. The user (2026-11-01): "They stay at the grill": the grill's open orders are served
  there as if the player never left; the cart or bar order is a separate small tab; the MENU shows the table you're at.
  Priority (the user, 2026-11-01): "Focus on getting the original scope in, then add in the bug fixes": these start
  only after a builder's original-scope work is in, or while it is blocked.
- **Stash (2026-11-01):** a b2 implementer's `git stash pop` briefly applied the shared `stash@{0}` ("On
  b6-cq-templates: c5-work", an old b6 entry); it conflicted, was restored, and the entry is intact. BUILDER.md now
  forbids `git stash` in worktrees.
- **Lift-call bug found 2026-11-01 (b4, MOONLIGHT):** Landing_151 East Prompt_Down failed 4 times with every car idle,
  then worked. Cause (b4): arriving NPC parties reserve idle cars for up to about 2 minutes and a player's call skips
  reserved cars. The user (2026-11-01): "Players always win": a player's call takes a car NPCs hold if none is free;
  the NPC party gets the next car. In progress.

## Previous live state (2026-11-01, end of the unattended session)

- **Closed out.** All six builders sent FINAL; nothing of theirs is running. Each `docs/builders/<name>.md` is the
  area's state and next steps. A new director starts fresh builders from those files.
- **Brief 31 is NOT publish-ready yet.** Everything is in the live place: brief 31's runtime code on main (c45234b6:
  hand and IK arm, pick-up at tables, trays, grill clock, tablets, per-table isolation), b2's 6b3-F turn (shot glasses,
  Building 55,476) and b6's turn (lounger tables, city screens, KitPalette, ClubRig names, District StreetSound; main
  28fb4cd2, sums b6f4d2de: Building 55,740, Context 38,757). The user stopped the last two items ("nevermind. Just stop
  the fix and playtest, resume for next session."). **First steps next session, both b2's:**
  1. **The hand selection bug** (the user, 2026-11-01): "the food item hover/selection is based on where the IK arm
     points, not where the mouse is over. The food item hover/selection should be based on the mouse and the IK arm is
     just a visual representation." Hover, outline and pick come from the mouse ray; the arm only animates. Branch
     b2-handmouse at main 8d307c5a, not pushed, clean worktree `../k-bbq-roblox-b2-handmouse`.
  2. **The combined Play run on MOONLIGHT** (checklist in b2.md, plus the MOON shop's GIFT, never Play-tested), then
     the one publish-ready push notification. MOONLIGHT was left in Edit mode.
- **Done (the hand and HUD session):** the prompt `docs/prompts/director-resume-hand-and-ui.md` (the user, 2026-11-01): ONLY the hand
  selection fix (confirm the meaning with the user first) and the HUD recreation pass from the required spec in
  `docs/ui-spec/moonlight-hud/` (zip beside it). The user published MOONLIGHT after this session's turns.
- **Rojo is stopped (the user, 2026-11-01: "Kill all shells"):** all six serves and the auto-pull are stopped, so
  every place has lost Rojo; no tails, gates or suites are running. Test
  checkouts as left: TestPlace `../k-bbq-roblox-testplace` 57706425, TestPlace2 293b79ab, TestPlace3 cbf8823a
  (forward-only: main now has both KitPalette paths, so it can fast-forward to main), TestPlace4 0528f8d0, TestPlace5
  a571d3af. A new director starts the serves and asks the user to reconnect.
- **Done this session (the user's asks):**
  - The machine lock is a pool of cores − 2 slots (09cb4694; the user: "MAX_CPU_CORES - 2 parallel "threads"").
  - The Kit test constraint is gone: every test loads its own Kit, one stub source `studio/npc/tests/kitload.luau`,
    no serial chain (375fe9ca; full suite 134 suites in 235 s).
  - Implementers have TaskStop; a Monitor runs its own job and may stay armed across a hand-back; no new symlinks
    under mapped paths (`docs/ops/rojo.md`).
  - b5's architecture steps 7 and 8 approved but not started this session (the user); partial work sits uncommitted
    in `../k-bbq-roblox-b5-s7-sky` and `../k-bbq-roblox-b5-s8-lifts`, nothing on main.
- **Builders' next steps** (each in its file): b1 bug 6, step 2 with LifeDeps typing, FoodBus.groupFor, TrayCarry
  checks; open Play items (long Greet walks from the lift Stuck on a second visit, a 1.7 s pose overlap). b2 as above,
  then table numbers for the Soban and eight grill tables, Profile's SkyClock switch, tray overflow at 3+ plates.
  b3 priceW, "Default_", StreetSharedNames switch. b4 SkyClock switch, Sticks, ClubDance strict. b5 steps 7 and 8,
  Crowd.set. b6 section-4 step 4 part 2, step 5 siblings (real files in DalbitShared).
- **Held for the user:**
  1. Spent worktrees b1, b4 and b6 say can go (b1: `k-bbq-roblox-31-b1-*`; b4's and b6's old ones). Deleting
     them needs the user's yes; recommendation: yes, after next session's director checks each is pushed and clean.
  2. `docs/STATE.md`'s snapshot totals lag the new sums (Building 55,740, Context 38,757); a docs-only refresh.

## Live state (2026-10-29, written before the director's compaction)

- **6e ECLIPSE life (2026-10-29 to 2026-10-30, run by a separate session at the user's direction, brief 11): DONE AND PUBLISHED (e18ea0b).** Record: docs/detail-notes/6e.md; DECISIONS 6e-1 to 6e-28; ROADMAP row 6e. Club NPCs (12 dancers + Hina the DJ), 13 uploaded animations (group-owned ids in Kit.ClubLife.Anim), the dance HUD and the camera shake; scripts Rojo-mapped into ServerScriptService.DalbitClub and ReplicatedStorage.DalbitClub (Building 13551 / 766342801 unchanged). Rojo is stopped. b1's 5s-r1 and 5c2-r1 must rebase onto main (Kit, Fitout, Club, ClubRig, default.project.json and the README changed); 5s's lock rules should treat the runtime scripts and Workspace.DalbitCrowd as outside the Building. The dashboard is a fresh board in this login's account, https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6 (the user's choice: the old board belongs to another organization), filled from docs/dashboard/*.json with the 6e row, 5p Done and the open questions. Open: the user judges NpcHeft by feel; SpectrumEnabled's client CPU in the live F9 check.
The pause below is over (resumed 2026-10-29 by director session `k-bbq-roblox-7a`). The user names the builders **b1** [cfe7fc] and **b2** [21b608]; reuse them if `ListAgents` still shows them. The Sonnet `dash-updater` is a subagent of this director session (reuse it by name while the session lasts; spawn a new one otherwise).

- **Stopped (2026-10-29, after the director's compaction):** the user said "STOP ALL WORK - 5 HOUR LIMIT NEAR". The director had sent b1 the 5s phase start, with a place hold until "PUBLISH CONFIRMED", then cancelled it with a stop. On resume, re-send b1 the 5s phase start, then ask the user about the publish. b1 had already rebased onto new branches (no force-push): `5s-r1` (onto 6314097; its docs commit was dropped and will be redone) and `5c2-r1` (13c2433, pushed; b1 reports columns 2079/0, rings 320/0, corona 16/0, spine 12.05, walkability 102/102 and 174/174). These replace `5s` and `5c2-layout`. b1 confirmed the stop: its lock subagent was cancelled before making any edits; ../k-bbq-roblox-5s is clean on local 5s-r1 (86acaaa, not pushed); no Studio calls or place writes.
- **Published (or about to be):** the user chose "Skip prep, publish now" and publishes 5c1's place as is, publicly (30 players, PC only first). The director gave the user the publish steps. **Ask the user whether it is published, and how the live F9 check went** (errors, audio, frame time with 187 shadowed lights).
- **5c1 ECLIPSE (b2): DONE, 5839c3a, director review PASS** (numbers in the next bullet). b2 is idle. The user runs b2's /compact after publishing; after it, b2 waits for a phase start. b2 is next for 5c3 (main floor) by the alternation, or brief 10 as an update.
- **5c1 director review: PASS (2026-10-29, 5839c3a)**, reproduced by two Sonnet subagents read-only: plan columns 1611/0, rings 218/0, corona 16/0 (tightest 3.20), walkability 102/102 and 111/111; the SVG, Plan.luau (346 constants, 213 targets) and ContextPlan.luau byte-identical; Building 13551 / 766342801 (13,178 parts, 270 lights, 187 shadowed, 0 unanchored, 17 ParticleEmitters = 2 haze-machine nozzles + 15 wash, 30 Beams); context 8930 / 717132973; slice 487 / 393438148; all 23 scripts and the README (94557 / 809204188) equal their mirrors; nothing stray, no test attributes, Cue "Music"; no literals added outside Kit/Plan; DECISIONS covers items 14–17. Note: Context.luau keeps about 31 pre-5c1 literals.
- **5p / brief 10 (preview publish): deferred** to a later update. b2's survey is recorded in the brief; the update needs the backup deletion (7 Building_* in ServerStorage), the Rojo lock, the README sync and the §2 checks.
- **5s (b1): next to start.** Code is on branch `5s` (worktree ../k-bbq-roblox-5s). Brief 09 is answered (item 1 plus its follow-up, item 8, the amended precondition). **First action after the director resumes: release b1 into 5s** with a phase-start message. HEAD = latest main; b1 rebases `5s` onto it; Rojo (the user presses Connect; it now maps Workspace.README too); the lock cases for the new ECLIPSE pieces (DancePit, VipLedge, DjPlatform plinth, SunkenLounge) to the director; precondition snapshot = Building 13551 / 766342801, context 8930 / 717132973. b1 holds the place after the release.
- **5c2 (b1, after 5s):** fully answered in brief 08 items 18–21 (the layout; round 3; round 4 UMBRA extras; round 5: a shallow duct over the trench and one west-room floor platform, both against rec, and the soban gets a grill). The plan is on branch `5c2-layout` (worktree ../k-bbq-roblox-5c2), director-verified at 71579cf: columns 2079/0, rings 320/0, spine 12.05, walkability 102/102 and 174/174. The build design is docs/detail-notes/5c2-layout/build-design.md on that branch.
- **Logged for later:** ROADMAP 5d now also has the user's camera-against-the-floor music mute. The user may want the white mist stronger and the long shallow beams softer (follow-up update).
- **Standing (new this session, in memory):** parallel work over serial; raise costly process rules with the user (also in DIRECTOR.md's binding rules); builders get compacted by the user, so nothing may live only in a session.

## Pause (2026-10-29): read this first

The user paused all work after BA2's W3 swap: "Once the ring is in, we will stop and save. The current phase will be stopped and resume from where we left off." This is a full stop. A new director resumes from this section and docs/PAUSE.md "Resume". The session names below are **historical**: ask the user which sessions to use.

- **Verified by a Sonnet subagent, read-only:** HEAD = origin/main = 68f21c5, tree clean, BA1's 08c7e5d included; live Workspace.Dalbit.Building count 14143 checksum 649372306; ServerStorage backups Building_Phase5b (7931 / 259199450), Building_5c1Rig (9276 / 750619669) and Building_5c1Furniture (13286 / 591439003). The user was asked to press Disconnect in the Rojo plugin (`__Rojo_SessionLock` was still present) and to save the place.
- **5c1 ECLIPSE (BA2 at the time): mid-phase, W1–W3 built.** Notes and pause record: docs/detail-notes/5c1.md. Reports: 5c1-w2-report.md and 5c1-w3-report.md. Brief: docs/prompts/08-detail-refinement.md §2 items 6–13 (item 12 the subtle kinetic wave, item 13 the double halo replacing the truss, the laser rule in item 10). Left: start Rojo (the user presses Connect), the 23 module checksums, removing the item 12 sine-wave light lines (the user, 2026-10-29: "the current visual look is too crowded") and investigating other options for the ceiling with the user, the post-W3 Play check, captures (forward each to the user), the record step, the phase commit. Then the director's independent review (the checklist in "Current state" below; snapshots by checksum now, not text) and the user's look at the captures.
- **5s structural lock and lean snapshots (BA1 at the time): not started.** Brief 09, with item 1 answered. Prep: docs/structural-lock-notes.md. It starts after the 5c1 review, when the director releases it.
- **Then:** 5c2 (layout-survey questions to the user first), 5c3 and 5d (5d includes the club music leak the user heard in the outdoor hallway, and the club's south-west corner, which has no speaker and is silent), as in ROADMAP.
- **Resume order:** the user names the sessions; the 5c1 builder resumes first (ROJO CONNECT NEEDED → the director asks the user); the 5s builder waits for the release.
- **Studio:** Rojo is installed (Homebrew 7.7.1, the plugin in ~/Documents/Roblox/Plugins), with default.project.json at the repo root. Procedures: BUILDER.md "Using Roblox Studio" (Starting Rojo, Restarting Studio).
- **Open with the user:** the published-client F9 frame check (195 shadowed lights); deleting the local branch backup-before-email-rewrite; deleting the Studio backups after the 5c1 review.
- **The dashboard agent** of this session is historical. Spawn a new Sonnet `dash-updater` (docs/dashboard/README.md).
- **Resumed 2026-10-29** by director session `k-bbq-roblox-7a`. The user named the builders: **b2** (ref 21b608) takes 5c1 (BA2's role), **b1** (ref cfe7fc) takes 5s (BA1's role) and waits for the release. In the briefs, read BA2 as b2 and BA1 as b1. Brief 08 §2 item 14 now carries the removal of the wave lines and the ceiling options.

## Current state (2026-10-28, written before the director's compaction)

This section is current. The sections below it are history: read them only
for detail, and prefer this one where they differ.

- **Sessions (this director session's names; a new director re-asks the
  user):**
  - Director: `k-bbq-roblox-b3`.
  - BA2 (uds:/tmp/cc-socks/50819.sock): building **5c1 ECLIPSE**. It was told
    to hold its questions and report until DIRECTOR RESUMED.
  - BA1 (uds:/tmp/cc-socks/50174.sock): idle, compacted; next is **5s**
    (released after 5c1's review), then **5c2**, then 5d.
  - Dashboard agent: a Sonnet subagent spawned this session for the 5s row
    (phases blob now /_blob/6dfd1ec4e85f83a92778292f13f6a870, dataset v3);
    reuse it by SendMessage while this session lasts.
- **Phases:**
  - 0–5b: done, all passed.
  - 5c1: building. The plan was verified (column 1611/0, drink rings 218/0,
    walkability main 102/102 and lower 111/111; +49 seats; about +5,000
    parts, about 30 lights with 8 shadowed). Its scope is brief 08 §2
    items 6, 8 (ECLIPSE), 9, 10 (5c1 list) and 11, plus ClubDoor = Black
    and ClubLeather; the strips stay at 8.3/s.
  - 5s (new, the user, 2026-10-28): structural lock plus lean snapshots, by
    BA1 right after 5c1's review, before 5c2. Brief 09. All three lock answers
    as rec (after 5c1; shell + context; built in at build time). Snapshots:
    checksums per model, diff in Studio (rec); BA2 told to stop full-text
    exports now and record count/checksum at its 5c1 commit.
  - 5c2 and 5c3: briefs in 08 and 08b.
  - 5d atmosphere, then 6a NPCs, 6b food loop, 6c roles; see ROADMAP.
- **On BA2's 5c1 report** (it pushes first; the review follows):
  - a Sonnet check of render_plan and export, every mirror including
    Context, the snapshots (context unchanged at 8930 / 717132973, slice
    traced) and the part count against the 80,000 cap;
  - grep every module for literals;
  - look at the captures and forward each to the user;
  - check the colour values (UvViolet, LightColorUv, ClubLeather) for the
    user's end-of-phase review.
  - Then the user reviews the captures, BA2 compacts at the phase end
    (docs/COMPACTION.md), and 5c2 goes to BA1 or a session the user names.
- **5c2 start:** first ask the user BA2's layout-survey decisions (HWA lower
  84 → up to 122 seats: communal pitch 4, bar lounge 7 groups, north room 4
  second table, west rooms rotated 4-tops). The survey is in
  docs/detail-notes/layout-survey/ if BA2 copied it; otherwise ask BA2.
  Also add the two missing lane targets (west-flight walk-under, staff lane
  x 40).
- **Rojo** (the user, 2026-10-28: "install rojo"): Rojo 7.7.1 installed by Homebrew, plus its Studio plugin. BA2 sets up default.project.json (module scripts only, ignoreUnknownInstances, proved offline with `rojo build` against the place) after W2, before W3. The user restarts Studio and connects, with a yes before the first connect. It replaces retyped patches.
- **Waiting on the user:**
  - the published-client F9 frame check;
  - deleting the local branch `backup-before-email-rewrite`;
  - my unanswered offer to trim DIRECTOR.md's handoff section to pointers
    and add a one-screen command card to HANDOFF.md.
- **Standing orders:**
  - commit and push automatically, never force-push;
  - simple work goes to Sonnet subagents; reuse a named agent;
  - builders orchestrate subagents;
  - the clothing rule;
  - ask for session names in a fresh session;
  - compaction is on request (COMPACTION.md); pause means a full stop
    (PAUSE.md);
  - forward captures; keep the dashboard current at milestones;
  - push notifications for phase ends and questions.
- **Dashboard:** https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6 (since 2026-10-30; the old board 2rmbGusEwmse7bp4o3wsis is in another organization and this login can't write to it), with
  sources in docs/dashboard/. It is current as of 5c1 building.
- **On resume:** send BA2 `DIRECTOR RESUMED: send anything queued`, then
  forward any captures it sent.

## Phase status

| Phase | Builder | State |
|---|---|---|
| 0 Vertical slice | building-builder (now named b1) | Done, reviewed: pass. Commit 255a6fd. |
| 1 Kit lock | builder-builder-2 (now named b3) | Done, reviewed: pass. Commit 146a42d. |
| 2 Full shell | b1 | Done, reviewed: final pass (below). Commit f8f076e. |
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

- HEAD `f8f076e` (phase 2, committed by b1 with the user's approval after the user saved the place). The tree was clean apart from this file.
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
- PAUSED by the user until 4:30 (2026-10-28). State at the pause: phase 4 committed 8eea7c0 (backups deleted); 5a own paths committed 792adc6 (DalbitContext_Prev deleted; the user must save the place). Pending on resume: BA1's 5a docs-merge commit (b), then the director commits this file and writes the 5b brief (lighting and sound; the user's round-1 answers are recorded above) for BA1. BA2 is idle and next by the alternation.
- Resumed 16:30. BA1 is doing its 5a docs-merge commit (b). The phase 5b brief `docs/prompts/07-lighting-sound.md` is committed with this file; it goes to BA1 after (b) lands, and its precondition is the director's commit following (b). If (b) lands after this commit, tell BA1 the precondition is HEAD = (b) with the brief already present. Lessons for later briefs: captures one at a time (a hung screen_capture costs a 5-minute timeout); Studio is slower with ~16,500 parts.
- 5a closed: BA1's docs merge bb821d3. The phase 5b brief went to BA1 (precondition HEAD bb821d3), with corrections: move dancheong_frame's literals into DESIGNS and grep all of Context for literals (the director's 5a review grepped only the Build modules: a gap to avoid in later reviews); make NE-a's junction floors green; remeasure memory on the 8,911 ring. BA2 is idle, next after 5b.
- 5b §5 (2026-10-28): BA1 found the place is ShadowMap/Soft, not Future (DECISIONS S6 is wrong), so local lights cast no pools or shadows. User: run window 2 (Realistic tests) before deciding Realistic, darker ambient and haze (rec); **keep the moon** (against rec); **ember shadows on** (against rec; ~145 shadowed lights); raft uplights off (rec); new Audio API (rec); **thicker club doors** for the leak (against rec of a client filter); music-driven strips in 5b (rec); BA1 picks music, the user reviews (rec). Director calls: audio lines in Snapshot; static screen glow (occupancy in phase 6); context dim glow value to come with window-2 captures.
- 5b window 2 answered (all recs): Realistic plus set C (Ambient 37,34,32; Exposure −0.3); haze warm2 (Color 250,180,120; Decay 230,140,80); the club leak handled by a client muffle filter (thicker doors tested and had no effect: Roblox occlusion has no thickness term); no context dim glow. Studio RenderCPU 7.4–8.7 ms with 147 shadowed lights (GPU not measurable in Studio; the user should run a published-client F9 check). BA1 is building zone by zone.
- 2026-10-28, user: **a new phase 5c, detail refinement, before gameplay** ("A lot of the chairs could be refined with further detail. The furniture looks extremely simple. In general, all of the furniture, the table placement could be improved with a high detail pass. The basement BBQ seating area still feels sparse."). Its scope: a high-detail pass on all furniture, chairs first; better table placement on both floors; the lower floor's BBQ seating (HWA lower: the communal grill, the bar lounge, the private rooms) made denser. It is numbered 5c so 6a/6b/7 and their references keep their numbers. ROADMAP.md is BA1's until 5b is committed, so BA1 adds the row in its 5b record (text sent to BA1). By alternation BA2 builds it; the director writes `docs/prompts/08-detail-refinement.md` after 5b and interviews the user first (detail level and part budget, the layout changes per zone, how dense the lower BBQ area should be, whether lights moved with tables are re-tuned).
- 2026-10-28, user, on 5c's gate: "Skip walk test and frame rate budgets. This place is highly performant and could make great use of extra block detail." 5c's gate is now both plan checks and captures per zone; the part count is reported, not capped. The 5c interview drops the part-budget question.
- 2026-10-28, user: "Raise total part cap to 4x what it is now." No total cap was documented before; the place now has one: 4 × the total part count (Workspace.Dalbit + Workspace.DalbitContext) at BA1's 5b commit. Before 5b that was 7,603 + 8,911 = 16,514, so the cap is about 66,000. The context isn't in 5c's scope, so the headroom is Dalbit's (up to about 57,000 parts). This replaces the "reported, no cap" note above; the frame budget and walk test stay dropped for 5c.
- 2026-10-28: the user confirmed BA2 for 5c (BA1 is at about 600k tokens). The brief `docs/prompts/08-detail-refinement.md` went to BA2 before its commit: BA2 orients and designs unparented, read-only, until BA1's 5b commit and the director's review, then proposes (§5) and builds. The cap's exact figure goes to BA2 once BA1 reports the part counts at its commit.
- BA1's counts before its 5b commit: Dalbit 7,627 + context 8,911 = 16,538, so the 4× cap is **66,152** (provisional until the commit; confirm in the 5b review). The ROADMAP 5c row carries the cap gate.
- 2026-10-28: BA1 committed 5b as **a39de2c** (the user chose "Saved, commit" before the director's hold arrived). Director review **pass**. A Sonnet subagent ran the read-only checks: export_luau identical; all 18 DalbitBuild scripts and the README (72748 / 611940208) equal their mirrors; DalbitContext equals HEAD; Building 7931 / 259199450 live and unparented; slice 487 / 393438148; context 8911 / 510345112; Dalbit 7,627 parts, 201 lights (180 shadowed), 0 unanchored; Lighting as LS1–LS4. The director grepped the 5b Build diff: no stray literals. Context literals: BA1's offline fix in studio/context/ is not yet in the place. The 4× cap is confirmed at **66,152**. Open: lower HWA reads near black between fixtures (lower-03 communal grill); the channel water is still dark; C1/C3 haven't been rechecked; the user's published-client F9 check; deletion of ServerStorage.Building_Phase4 and DalbitBuild_Phase4 needs the user's yes; BA1's context corrections (NE-a greens + 116 literals) wait to be staged.
- User's answers after the review (all recs): lower HWA's darkness is fixed in 5c by BA2 with hidden ceiling downlights (added to brief 08 §2 item 5); BA1 pushes, gates and commits its context corrections now; delete Building_Phase4 and DalbitBuild_Phase4. BA2 stays in §0 until BA1's follow-up commit, then the director commits this file and brief 08 and releases BA2.
- Club lighting interview (2026-10-28), added to brief 08 §2 item 6 for 5c: white + violet/UV accent (against rec ×2: white only, then deep blue); 8 swivel heads in the strip rig (rec); pools only, no visible beams (against rec); down-flashers = dedicated strobes AND heads flashing down (against rec); music-driven now, DJ cue control in phase 6 (against rec of music only); flash cap 3/s (rec); shadows on for movers (against rec).
- 5c interview (2026-10-28), in brief 08 §2 item 7: Korean modern chairs (rec); very rich, about 40–60k parts (rec); mixed staggered layout (rec); HWA lower as a busy restaurant (rec); upholstery per zone (against rec); detailed hoods (rec); full banchan (rec); coverage everything; **build it all and review at the end** (against rec of prototype approval), so BA2's §5 is reduced to the budget and the plan crops; club rig first (against rec).
- 5c furniture interview (2026-10-28), in brief 08 §2 item 8: the user chose nearly every option (ECLIPSE high-tops, ledges, glass banquettes, VIP bottle service, champagne wall, DJ-view table, coat check, photo wall, bar back, speaker stacks; main-floor service stations, planters, art, waiting lounge; HWA aging cabinet, soju fridge, dividers, shelving; UMBRA piano, library, humidor, bar detail; lobby benches and signage, terrace heaters, portal telescopes, lawn games; the full kitchen; smoke, ember flicker and candle flicker). Asked what gives if over budget: **"Raise cap to 80k"** (the user's own answer): total ≤ 80,000, so Dalbit may reach 71,070 with the context at 8,930.
- BA1's follow-up 4e5f471 (context corrections; context 8930 / 717132973; all backups deleted; the user saved). BA1 is done.
- 4e5f471 reviewed by the director: context_plan.py regenerates ContextPlan.luau identically (checks pass); no new literals in Context.luau. BA1 is done (compacting). The director commits this file, ROADMAP (5b pass, 5c cap 80,000) and brief 08; then BA2 starts 5c, club rig first.
- More 5c interview (2026-10-28), brief 08 §2 item 9: UMBRA door bookshelf-lamp hint (rec); ECLIPSE door white edge glow, plaque and violet leak (rec); the UMBRA door area gets a reading nook (rec), a display with plants and a waiting bench; restrooms, one pair per floor by the lift lobbies (rec; a plan change); subtle bilingual signage (rec); window bar ledges (against the rec of sheer curtains); ceilings and walls, rugs, stair and lifts in; staff areas left for phase 6 (against rec).
- **5c split into three phases** (the user: "treat it more like 3 phases"): 5c1 ECLIPSE (BA2), 5c2 HWA lower and UMBRA (BA1, fresh), 5c3 the main floor and everything else (BA2). The split by area is against the rec of splitting by floor; the alternation (rec) and a user review at the end of each phase (rec) replace "build all, review at the end". The brief and the ROADMAP 5c row are updated (uncommitted).
- Detail catalogue `docs/prompts/08b-detail-catalogue.md` written and the user interviewed on it; the picks are in brief 08 §2 item 10 (nearly everything; dropped: B2, B3, C6, C7, D5, D10, I8, J5, J7, K6). ECLIPSE picks already relayed to BA2. BA2's 5c1 questions: strips stay at 8.3/s, the cap covering only new fixtures (against rec); ClubLeather added (rec). BA2's rough 5c1 budget: ~4,500 parts, ~30 lights, ~188 shadowed in all.
- ECLIPSE north-end interview (2026-10-28), brief 08 §2 item 11: standing zone (rec) + sunken sofa lounge by the glass; lit mullions (rec) + mirror panels; bar L-return (rec, plan change); NE corner holds a column (the user), so columns get drink-ledge rings (against rec); strips extended over the bar (rec); a west-wall lounge alcove (against rec). Relayed to BA2.
- Correction (the user): the ECLIPSE service bar keeps its current shape, so no L-return; relayed to BA2.
- Sound interview (2026-10-28) → a new **phase 5d, sound design**, after 5c3 (rec), in ROADMAP. Music: zone playlists, plus DJ control later (against the rec of playlists only). Features, all four: per-table sizzle (rec), walla, door and object sounds, material footsteps. Ambience, all four: kitchen (rec), city at the portal, bass outside ECLIPSE, UMBRA fire and records. Controls: a music slider in the phase 6 UI (rec). Phasing: test and fix per zone (rec). Leaks: only between floors (rec). Reliability: late-join sync (rec), muffle edge cases, streaming; missing-asset fallback not chosen. Builder: 5d alternates after 5c3 (BA2), so BA1.
- BA2's pre-split layout survey (both floors) is in BA2's scratchpad: /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox/837e7afd-e3d5-4aec-8566-ca77fcd1d430/scratchpad/5c/layout/layout.md with crops 01–12. HWA lower can go from 84 to 122 seats (communal stools at pitch 4 = 40; bar lounge 7 groups = 28; a second table in north room 4; west rooms with two rotated 4-tops); these need user decisions at 5c2 (BA2's labels 2a, Corrections 6 and 10, Q31). Gaps: the flush door's parked leaf is missing from the plan obstacles; no target guards the west-flight walk-under lane or the staff lane at x 40. Main floor: no extra 6-seat table fits at the current standard (rhythm and grouping only); a 7th terrace grill at (162, 44) passes; moving the south dining, terrace or cabana rows changes the slice snapshot. BA2 copies the survey into the repo with its 5c1 commit.
- Time-of-day and gameplay interview (2026-10-28), now in ROADMAP rows 5d, 6a–6c (6a "design" row replaced: the interview is the design):
  - Time of day (all recs except control): slow dusk-to-night cycle; city lights on, interior lights adapt, exposure and haze follow (not zone opening by time); clouds below (rec) and rain on the glass; server clock **with a staff override** (against rec). Placed in 5d with sound (rec), so 5d is "Atmosphere".
  - NPCs: fill to feel busy (rec); staff roles host+servers (rec), cooks, bartenders, DJ and club staff; players replace NPCs when they clock in (rec); R15 rigs with catalog outfits (rec; an exception to the built-in-only rule for avatar items).
  - **User rule: character clothing's intended look is judged visually by a Sonnet subagent.**
  - Food: tablet menu (rec); grill it yourself (rec), eat and drink, share and toast, refills; staff carry trays (rec); free food, cosmetic progression (rec).
  - Social: UMBRA discovery badge (rec), party seating, club dancing, photo mode. Roleplay: simple shifts (rec). Saving: points+cosmetics (rec) and stats.
  - Phasing: **NPCs first** (against the rec of the loop first): 6a NPCs, 6b food loop, 6c roles, progression and social.
- 2026-10-28, user: "Please assume from now on that you can commit." The director commits its own files without asking; builders' commits and place changes still need the user's yes.
- 2026-10-28: at the user's request the history was rewritten (git filter-repo in a scratch clone): every commit's author and committer are now 170990857+kylesaburao@users.noreply.github.com, and the Gmail address is replaced in every file version. All hashes changed; the docs' hash references were updated to the new ones (commit 31624f7 is now fb31005, 502ddc4 → 4e5f471, 27a5d5a → a39de2c, and so on). The commit that switched the author email became empty and was dropped. The local branch backup-before-email-rewrite keeps the old history and is not pushed. Remote: origin https://github.com/kylesaburao/DALBIT.git.
- 2026-10-28, user: "new standing order: commit and push are allowed automatically." The director commits and pushes main without asking; no force-push without asking.
- 2026-10-28, user: "in general I want github to be kept up to date automatically." Everyone pushes right after each commit (builders too); reviews happen after the push and their fixes land in follow-up commits.
- 2026-10-28, user: don't assume session names like "BA1" persist; a director in a fresh session asks the user for the Claude session names to delegate to (DIRECTOR.md "Taking the role" step 3). Builder sessions act as orchestrators for their area, dispatching work to subagents to keep their context clean. The Sonnet rule for trivial, mechanical or other simple work stands, for the director too. **The names below (BA1, BA2) are this session's; a new director must re-ask.**
- Roles interview (2026-10-28, all recs): `docs/BUILDER.md` added; the director owns ROADMAP; builders forward the user's direct answers in one line; a who-does-what table tops DIRECTOR.md; push first and review after; the user is kept informed by forwarded captures, a **phase dashboard artifact** and **push notifications** (dashboard to be built); builders compact at the end of each committed phase; answers go into briefs and builders file them in DECISIONS.
- 5c1 §5 from BA2: the plan change verified by a director Sonnet subagent (column 1611 pairs, 0 below 6; a new drink-ring check of 218 pairs, 0 below 6, tightest 6.1; walkability main 102/102, lower 111/111; export identical, 344 constants and 213 targets). 49 seats added; ECLIPSE about +5,000 parts, about 30 lights, 8 shadowed; Dalbit about 12,600. Crops sent to the user. The user's answer: ClubDoor = Black (rec). No pit ledge on the south run (6.8 aisle). BA2 is building (the rig first).
- Phase dashboard built: https://claude.ai/artifact/2rmbGusEwmse7bp4o3wsis ("Dalbit build board"). Its data are three attached JSON files (phases, budget, questions); to update it, upload a new file version and update the dataset's url, name and updated. Sources: docs/dashboard/ (the three JSON files and index.html).

## Live state superseded 2026-10-31 (night, before the director's second compaction)

**Last updated:** 2026-10-31 late, before the director's compaction (main at or after 757f1980).

## Resume attempt (2026-10-31, later; the user restarted Claude before builders started): read this first

- The user: "MOONLIGHT roblox studio MCP is the published game. All the other TestPlace from MCP query are
  available for use on MCP and [Rojo]." All six places were listed in the MCP: MOONLIGHT and TestPlace 1 to 5.
- At the user's word ("Please kill the prior ROJO servers and restart for all of them") the director stopped the
  old serves and the auto-pull, then started six serves from its session: 34872 main → MOONLIGHT, 34874
  `../k-bbq-roblox-testplace` (still at 192e6a7d, b1's 6b3-L test commit), 34873 `../k-bbq-roblox-testplace2`
  (still at 692526ee, b2's), 34875/34876/34877 TestPlace3/4/5 checkouts, moved to main edc2eecd before their
  serves started. The user answered "All six connected". Then, at the user's word ("shutdown the rojo
  to[o]"), the director stopped all six serves and the auto-pull: nothing is serving. A new director starts
  all six serves and the auto-pull (`docs/ops/rojo.md`), and asks the user to reconnect every place.
- **Builder split for five test places (the user's answer, the recommended option):** b1 TestPlace (34874)
  NPCs, staff, animation, tipsy, celebrities; b2 TestPlace2 (34873) food, ordering, MOON shop, bars;
  b3 TestPlace3 (34875) player features (sprint, emotes, settings, photo mode, events, updraft, HUD helpers)
  and sound; b4 TestPlace4 (34876) the ECLIPSE club; b5 TestPlace5 (34877) lifts, sky, streets, and the
  building and city build code (`studio/build`, `studio/context`). b3 to b5 need new `docs/builders/<name>.md`
  files and rows in `docs/builders/README.md`. No builders were started.
- **Pending question:** whether to lift the subagent pause. The user wanted to clarify it before answering; ask
  what they want to clarify first.

## Live state (2026-10-31, closed up at the user's word)

- **Closed up:** the director session ended with both builder subagents idle and their state on main
  (`docs/builders/b1.md`, `b2.md`); the builders' subagent pause is still in force. A new director: take the
  role, restart Rojo and the auto-pull, ask the user to reconnect the places, start b1 and b2 from their files,
  and ask the user whether to lift the pause.
- **Serving (the director's session, background):** Rojo 34872 main → MOONLIGHT, 34874 TestPlace checkout,
  34873 TestPlace2 checkout, plus the main auto-pull loop (fetch + ff-only every 15 s). The user reconnected all
  three. Both test checkouts are detached at 9dd8a108 (main at dispatch); move them only by the safe
  fast-forward checks in the director skill.
- **Builders (subagents of the director's session since 2026-10-31):** the old b1 and b2 sessions handed off
  (`docs/builders/b1.md` b84a149e, `b2.md` 25f634b4) and closed. New `builder` subagents b1 (TestPlace 34874,
  NPCs/staff/animation/tipsy/celebrities) and b2 (TestPlace2 34873, food/ordering/MOON shop/Bars/Profile) run
  in the background; if this session is lost, start new ones of the same names from their files.
  - b2: 6b3-away merged into 6b3-b2 (814bea2c); 6b3-f continues on 6b3-f2 (merge blockers: the +8 analyze
    raise fixed with no raise, the user's ruling; garlic and mushrooms laid by SideRecipe); HandClient's +1
    raise removed the same way; Food.server split (6b3-foodsplit) and MenuPanel split (6b3-menusplit) before
    B1 to B3 and the cards. Grill v2 Kit values merge with its scripts (no constructor reads them).
  - b1: first step is 31-b1-life 7ae527e0 (6b3-L) rebase, then the director's TestPlace move and the smoke
    run; 31-b1-tipsy 5bef9f10 (D1 to D3) merges with D4; then E1 to E4, D4, item 45, E's Play run. Tipsy
    levels 3-4 walk much slower (the user, brief 31).
- **Subagent pause (the user, 2026-10-31):** "Please do not permit the builders to spawn any more subagents",
  then "Pause until I say". Builders start no new subagents; the ones already running finish and get merged,
  then the builders wait. Lift only on the user's word.
  - Both builders idle, no subagents running (2026-10-31 late). b1: Life split, E2, D4 and the Dining anim ids
    on main (cf784de8); next steps in b1.md. b2: 6b3-b2 at 38efef6b (wave 1 merged except B2); B2 done on
    6b3-w1-b2 84875932, merge held (Eat.core conflict needs an implementer); next steps in b2.md (adec7850).
    Today's answers in brief 31: soju by volume, all food multi-bite (replaces single bite), spot capacities.
    Gate (main): --allow-raise prints a GATE TAMPERING WARNING; --rebaseline only lowers and refuses new-file
    debt.
  - Pending after the pause (the user, 2026-10-31): new files start at 0 analyze diagnostics; the gate gets
    Roblox type definitions (gate-tool change, studio/gates, unowned), then every file is rebaselined down and
    this session's new files are fixed to 0 (b1: TipsyTracker 32, TipsyWalk 17, LifeJobs 20, TableJobs 2, the
    Life* modules; b2: its new Food*/Menu* modules).
  - b1 at the pause: D4 ready on 31-b1-tipsy2 45319e4a (not merged; rebase onto main first, its diff vs main
    shows the pre-split Life files as D). It touches studio/player/client/Sprint.client.luau (player area,
    unowned; the director allowed it as the single WalkSpeed writer). Hiccup sound is a stand-in id 0: a
    library sound, not a user upload, when work resumes. b2 must add the Drink and Chaser BindableEvents in
    ServerStorage.DalbitFood. E2 done on 31-b1-jobs2 1e0d89cd (rebased on main, no DR, 94/0, not merged);
    LifeJobs.SPOT copies b2's spot names until 6b3-b2 merges. b1 has no subagents running.
- **6b3 (brief 31) state:** contracts C1 to C8 all signed off (b2's interfaces.md "6b3" on 6b3-b2; b1's C5 and
  keyed-parts list). b1: 6b3-G merged (10 Dining animations, main 2c1a2dcb); Tipsy D1 done on 31-b1-tipsy
  2b375951 (not merged). b2: B0 Eat split and Grill v2 on 6b3-b2 b6b6a57a, held off main until B1 to B3 and one
  TestPlace2 run; hand groundwork 6b3-a, away timer 6b3-away. New items added today, all in brief 31: ordering
  cards on every ordering screen and the MOON shop (b2 owns MenuPanel/MenuLayout), the away timer ring, the
  tipsy answers, TableItems and DalbitProfile (C7) to b2.
- **User to-do:** upload the 10 Dining animations (USER_REQUIRED_ACTIONS "Ready now"); sounds need no uploads.
- **Bugs logged today, after 6b3 (the user: "6b3 only, bugs later"):** brief 23 items 14 (photocard clips into
  the arm) and 15 (STAFF VISIT chips do nothing), brief 29 item 9 (RELEASE keeps the booker's table), brief 22
  item 47 (communal seats repeat SEAT 1 to 4); item 48 (hotteok empty plates) is in b2's 6b3-F. Brief 25 item 9
  closed (the user was STAFF).
  Also seen in b1's Life smoke on TestPlace: EventsHud nil errors at lines 93 and 308 (player area, unowned).
- **Open suggestions to the user, unanswered:** one bug list per area in the builder files; clean the stale
  `.claude/worktrees/agent-*` and give each builder a fixed worktree.
