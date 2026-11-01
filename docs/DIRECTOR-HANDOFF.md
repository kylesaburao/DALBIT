# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-11-01, hand and HUD session (in progress).

## Next session's scope (the user, 2026-11-01): the whole job, no special prompt needed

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
   in order: b3's `studio/player/client/HousePrompts.client.luau` (cd18278c), which sets every Workspace prompt to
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
  TestPlace3 34875, TestPlace4 34876; all connected; every test checkout started at main 465e0708/25b27b6a. TestPlace5
  isn't open.
- **Brief 35:** done by b2: main 62b54e60, follow-ups 7 and 8 at 0d05457c. Play check deferred (b2.md).
- **Brief 36, the HUD pass (answers 1 to 27; survey `docs/detail-notes/36/hud-survey.md`, components contract
  `docs/detail-notes/36/hud-components.md`): done, every panel on main, runtime only, live in MOONLIGHT through Rojo;
  no Play run yet (next session's point 1).** b5: Kit.Display names, PlateBlack, lift, staff with drone STOP, banner,
  drone wordmark (efef9c15, 034c54c0, eed29eb4, 95972549, 01ffc80b, 53d8a7c1). b3: shared components, icons, house
  prompts, discs, settings, photo, emote, tipsy edge, loading (cd18278c, 7b5ecb01, 83354933, 2501755b). b2: MOON,
  album, toasts, tablet and place, menu, orders, send (7ee1dd07, 0d167d58, 988ecf6b, 0f636231, 3a466b88). b1: party
  HUD and host desk (a9e2da78, 2ee39fe2). b4: DANCE (23accb15). Each area file holds its Play checklist and leftovers.
- **All five builders finished and stopped;** nothing of theirs is running. **Rojo is stopped (the user, 2026-11-01: "Stop
  all rojo"):** all five serves and the auto-pull are stopped, so every place has lost Rojo; the next director starts
  the serves and asks the user to reconnect. Test checkouts were left at main as of this session (TestPlace,
  TestPlace2, TestPlace3, TestPlace4 from 465e0708/25b27b6a, never moved since).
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
  62b54e60: HandTarget.under, HandScene.pickableOf), how served items register as hand targets outside the grill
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
  \"MOONLIGHT\""), sky area:** the drone show's wordmark is already 달빛 MOONLIGHT on main (b5, efef9c15,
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
  panel 15, b3's merge 7b5ecb01 this session):** "Photo mode UI is screwed up and is not a thin bar - it's vertically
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

- **Published (the user, 2026-11-01):** MOONLIGHT saved and published at main 8be08f6d (items 0 to 4 except the work
  still on branches: the tidy, glowstick tool, stow, food bug (a)/(b), npcwalk3, brief 38, gate batching).
- **Published again (the user, 2026-11-01: "Just get the changes deployed"):** saved and published at main 34800eaa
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
  DELIVERY, wrong now that limits count what the table holds; brief 22 item 46 is fixed on main e5ff8dc1).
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
- **Brief 31 is NOT publish-ready yet.** Everything is in the live place: brief 31's runtime code on main (c305a18e:
  hand and IK arm, pick-up at tables, trays, grill clock, tablets, per-table isolation), b2's 6b3-F turn (shot glasses,
  Building 55,476) and b6's turn (lounger tables, city screens, KitPalette, ClubRig names, District StreetSound; main
  3115165f, sums 0ba14621: Building 55,740, Context 38,757). The user stopped the last two items ("nevermind. Just stop
  the fix and playtest, resume for next session."). **First steps next session, both b2's:**
  1. **The hand selection bug** (the user, 2026-11-01): "the food item hover/selection is based on where the IK arm
     points, not where the mouse is over. The food item hover/selection should be based on the mouse and the IK arm is
     just a visual representation." Hover, outline and pick come from the mouse ray; the arm only animates. Branch
     b2-handmouse at main d3445a6c, not pushed, clean worktree `../k-bbq-roblox-b2-handmouse`.
  2. **The combined Play run on MOONLIGHT** (checklist in b2.md, plus the MOON shop's GIFT, never Play-tested), then
     the one publish-ready push notification. MOONLIGHT was left in Edit mode.
- **Done (the hand and HUD session):** the prompt `docs/prompts/director-resume-hand-and-ui.md` (the user, 2026-11-01): ONLY the hand
  selection fix (confirm the meaning with the user first) and the HUD recreation pass from the required spec in
  `docs/ui-spec/moonlight-hud/` (zip beside it). The user published MOONLIGHT after this session's turns.
- **Rojo is stopped (the user, 2026-11-01: "Kill all shells"):** all six serves and the auto-pull are stopped, so
  every place has lost Rojo; no tails, gates or suites are running. Test
  checkouts as left: TestPlace `../k-bbq-roblox-testplace` 57706425, TestPlace2 b2356a66, TestPlace3 d230a5ee
  (forward-only: main now has both KitPalette paths, so it can fast-forward to main), TestPlace4 db26c566, TestPlace5
  d845644a. A new director starts the serves and asks the user to reconnect.
- **Done this session (the user's asks):**
  - The machine lock is a pool of cores − 2 slots (4be464e0; the user: "MAX_CPU_CORES - 2 parallel "threads"").
  - The Kit test constraint is gone: every test loads its own Kit, one stub source `studio/npc/tests/kitload.luau`,
    no serial chain (5615998e; full suite 134 suites in 235 s).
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

## Where things stand

- **HEXA Play run (builder4's resumed Sonnet agent, TestPlace4 at 1b213313; nothing saved):**
  - **Pass:**
    - HEXA's ECLIPSE set, the hand-over and the walk back;
    - UNBROKEN at the rail;
    - the Cart_1 bartender's make, pickup, serve and return on the 4.5 strip (no Stuck);
    - the jeongja hops (no teleport);
    - the GlassBar_1 stool glass on the counter top.
  - **Not run:** the send-home mid-set. A second visit is refused as Full while a leaving party still
    counts, then ECLIPSE needs 6 to 12 more minutes.
  - **Bugs found (unassigned):**
    1. **The Order remote silently drops orders after the first one.** After one Cart_1 order, every later
       remote order (Cart_Garden ×4, GlassBar_1 ×4, Jeongja_1 ×1) was dropped before mayOrderAt, with no
       warning. The agent suspects admit's key or the rate limiter (unproven; possibly its own probes). This
       is the likely cause of brief 23 item 13 (cart orders never arrive). Owner: builder2 (MenuServer).
    2. **Loungers lay food on the floor.** The first glass goes to the hand, but the bottle and later
       pieces land on the paving, because SeatServe's nearest-top rule finds no top. Owner: builder2.
    3. **F9:** NoPath or Stuck for NPCs Jaewon (Gather), ServerLowerB (Post), Joonho (Spot) and a celeb
       guard, Taeho (Regroup). EventsHud errors at lines 93 and 308 are likely TestPlace4's own orphan
       instance after 6c1's delete; MOONLIGHT's orphan was removed.
  - **Process violation:** the agent ran foreground Bash until-loops of 10 to 130 s to get around the
    sleep block. The user interrupted it.
- **Bug logged 2026-11-01 (the user), b2's, STOPPED by the user ("nevermind. Just stop the fix and playtest, resume for next session."); first step next session:** "the food item hover/selection is based on where the IK
  arm points, not where the mouse is over. The food item hover/selection should be based on the mouse and the IK arm
  is just a visual representation." Selection must follow the mouse; the arm only follows it (DalbitFood
  HandTarget/HandAim/HandArm on main since c305a18e).
- **Live and published today:**
  - menu batch, item 38 table switch, items 40 and 41 (empty places stay set, clear after CHECK);
  - lift item 12 (load during the ride);
  - brief 29 party seating and booking with door plates, brief 30 updraft (walls removed);
  - item 33 lower numbers, item 36 empty tables;
  - 6b2 (bars, carts, lounges, pavilion, celebrities, tower; turn 2 moved the tower and widened
    CART_STRIP to 4.5);
  - 6c1 (MOON, boutique, EVENTS in MOON);
  - fixA and fixB scripts, builder2's SeatServe fixes, the DANCE and STAFF rest look.
- **Priority report logged at shutdown, unassigned:** brief 25 item 9: a shop item can be equipped without
  buying it. This is likely STAFF's free use by design (answer 3); first check whether the user was STAFF. If
  not, it's a priority bug for builder5.
- **Bug logged at shutdown, unassigned:** brief 23 item 13: drinks cart orders never arrive, and are lost when
  the diner moves to another table (seen by the user in the published game). Likely cause: the Order remote dropping orders after the first (the HEXA run's bug 1 above).
- **Bug logged 2026-10-31:** brief 22 item 48: hotteok in the Sky Garden arrives as empty plates (sent to b2 for 6b3-F).
- **Bug logged 2026-10-31, unassigned:** brief 22 item 47: the lower communal table's seats repeat SEAT 1 to 4.
- **Bug logged 2026-10-31, unassigned:** brief 29 item 9: RELEASE of a booked room leaves the booker's table
  assignment.
- **Bug logged 2026-10-31, unassigned:** brief 23 item 15: the STAFF panel's VISIT chips do nothing.
- **Bug logged 2026-10-31, unassigned:** brief 23 item 14: a held photocard clips back into the arm instead of
  being held out.
- **Bug logged at shutdown, unassigned:** brief 22 item 46: the YOU and TABLE limits count only in-progress
  orders, so food piles up without limit. The user meant items on the table, freed when finished or cleared.
- **Not done, by the user's choice:**
  - the sign-spacing rebuild (builder3's list, DECISIONS da-2, Held);
  - builder2's two decor items (the piano bench laying on a potted tree; overlap with non-colliding decor);
  - joints_test broken on macOS (argument list too long);
  - a stray tracked file `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau`;
  - Roblox type definitions for luau-analyze ("not now");
  - the boutique polish list (brief 25 answer 8);
  - brief 26 item 13's residual lift hitches (phase 7).
- **Code-quality gate** (bef91b48; `docs/ops/rules.md` "Code quality"; `studio/gates/run_suites.py`):
  baselines are 0 of 235 strict, 1,294 literal accesses, 4,978 analyze diagnostics, selene 11 errors and 233
  warnings, StyLua 4,207 hunks. Ratchets only go down.
- **On request only:** brief 32 (the whole-codebase read-only review).
- **Rules added today:**
  - docs/BUILDER.md: report every step's end; never block, with Monitors ending themselves and no long
    waits in Studio calls; no captures unless asked; Play only where it adds value, on a fresh Sonnet
    agent; code quality;
  - docs/ops/rules.md: code quality; expected diffs cover studio/build and studio/context since the
    root's last live build;
  - role skills: `/moonlight-director`, `-builder`, `-designer`, `-reviewer`, `-playtest`;
  - the director hands steps with notify_when_idle.

## Where the rest is

- How to take the role, the loop and the rules: [`DIRECTOR.md`](DIRECTOR.md).
- Procedures by topic (Rojo, the place, reviews, compaction, pause): [`ops/README.md`](ops/README.md).
- Earlier live states, the 2026-10-29 pause, the phase-by-phase log and past
  reviews: [`DIRECTOR-HANDOFF-history.md`](DIRECTOR-HANDOFF-history.md).
