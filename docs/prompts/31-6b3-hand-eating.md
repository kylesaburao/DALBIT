# 31: 6b3, hand-steered eating and table ordering devices

Phase 6b3 (`docs/ROADMAP.md` row 6b3). The user made it the first task of the next director session,
once the 2026-10-31 batch has closed (every MOONLIGHT turn saved). Written by the director
`k-bbq-roblox-93` on 2026-10-31, with main at da956933.

The director wrote this as a planning deliverable. Its existence doesn't authorize execution. The next
director dispatches it after confirming the split and owners with the user (see "Before dispatch").

Handoff workflow: assessed applicable (seven tasks, each run in its own builder session); excluded at the
user's request. Builders keep the project's own practice (`docs/HANDOFF.md`, DECISIONS, the director
handoff).

## The spec (read in full before any work)

The spec is the user's interview of 2026-10-31, recorded in `docs/prompts/22-6b1-food-loop.md`:
- **Item 42:** the bug where servers don't visibly carry a tray.
- **Item 43:** pick up and eat at the table: the hand, utensils, pickup, hinting, grilling, cutting,
  wraps, dipping, sharing, feeding, pouring and spills, glasses, somaek, portions, water and its uses,
  flare-ups, stew, grill sides, the toast, tipsy levels, NPC diners, CHEF and SPILL MOON, empties,
  the scrap dish, and the hand's behaviour off the table and over UI.
- **Item 46:** the order limits count what the table holds (delivered food counts until finished or cleared), not
  only orders in progress. Fold it into 6b3-B with the empties.
- **Item 45:** all NPC staff speak in chat bubbles (English sentence case, exempt from upper case).
  - The user approved b1's line table as written (2026-10-31, "Approve as written"; 31-b1-speech a8dad5c7). One line
    at random per action, no closing full stop; {items} is the order in words ("samgyeopsal, japchae and two soju").
    Order: "Ready to order" / "What can I get for you" / "Let me take your order". Bill: "Here's your bill, thank
    you" / "Your bill, thank you for coming" / "Here's the bill, thanks for dining with us". Visit: "How is
    everything" / "Anything else for the table". Plate: "Order up" / "Tray's ready". Carry: "Your {items}" /
    "{items} for you" / "{items}, enjoy". CarryHot: "{items}, careful, it's hot" / "Your {items}, careful, it's
    hot". CarryPlain: "Here you go" / "Your order, enjoy". WipeSpill: "Let me wipe that up" / "I'll clean that for
    you". SwapGrate: "I'll change your grill" / "A fresh grill for you". ReplaceWater: "More water for you" /
    "Here's fresh water". EmptyScrap: "Let me take these" / "I'll clear those for you". ClearPot: "I'll take the
    pot" / "Let me clear the pot". ClearOpenTable: "I'll clear the table" / "Let me tidy up here". Goodbye (host):
    "Thank you, come again" / "Thanks for coming, take care" / "Goodbye, see you soon". The host's greeting is
    unchanged and also shows as a bubble.
  - b1's follow-up questions, the user's answers (2026-10-31):
    1. The host's greeting stays bilingual, "어서 오세요 / Welcome to MOONLIGHT" ("Keep it bilingual").
    2. The bubble cap is per floor (main floor, lower floor), not house-wide ("Cap per floor").
    3. Every leaving party gets a goodbye: the host if the party passes its post, otherwise a nearby server, for
       example on the lower floor ("Every party, nearest staff"). There are two floors, main and lower; there is no
       upper floor.
    4. Club staff (ECLIPSE) and posted workers such as the coat check get lines too ("Give them lines too"): b1
       drafts the lines for the user's approval; b4 wires the club staff through b1's bubble route.
    5. The posted-worker and club lines, approved with one fix ("Approve, with the VIP fix", 2026-10-31). Each
       posted worker speaks once per guest per visit when a guest comes near its post. CoatCheck: "Coat check's
       right here" / "I can hold that for you" / "Enjoy your night". Security: "Welcome to ECLIPSE" / "Have a good
       night" / "Enjoy the music". VipHost (the VIP ledge's host stand): "Right this way" / "Your booth is ready" /
       "Welcome to VIP". HallDj: "Any requests" / "This one's for you" / "Thanks for listening". Bartender, to a
       guest arriving at a bar or cart: "What can I make you" / "Welcome to the bar". Club DJs (Hina, the NPC DJ,
       the B2B and early DJs), DjHype at a peak or crowd moment: "Make some noise" / "Hands up, ECLIPSE" / "Here we
       go"; DjSetEnd when the set changes: "Thank you, ECLIPSE" / "Stay with us" / "One more round".
- **Item 44:** ordering by tapping a device on the table, with no prompts; the table classes Assigned
  and Open, and every surface's class.

Those three items govern. Where this brief and they disagree, they win, and the director asks the user.
Don't re-ask anything they settle. Their decisions in one line each, for orientation only:
- **The hand:** while seated, or standing still within reach of an Open table, the mouse moves the arm (an
  IK arm, never an animation). The hand follows with its utensil: tongs for raw meat, chopsticks for cooked
  food, banchan and rice, a spoon for stew, bingsu and soups, and the glass itself. Utensils auto-swap at
  the tool rest.
- **Pickup and placing:** click to pick and click to place; nothing is held down. A near-miss snaps to the
  nearest item, and the topmost piece is picked first. Right-click returns the item to where it came from.
  The cursor is hidden, so the hand is the cursor. One thing in hand at a time. Reach is the whole table.
  A click that isn't a valid spot ticks softly and drops nothing.
- **Hinting:** with an empty hand, only the item your hand would pick gets a thin warm brass outline. While
  holding something, every valid spot glows faintly, the hovered one brighter, with a landing ghost. Glows
  fade in over about 0.15 s and hold steady, and only you see them.
- **Eating and feeding:** move the hand to your own head (it outlines) and click. On a phone, tap your
  character. Feeding another diner just happens. Plates are open to anyone.
- **Food and drinks on standing:** food goes back to the table when you stand. Drinks are exempt and stay
  in your hand, so you can walk and dance with one.
- **Grilling:**
  - an order is 2 long strips, each cut into 4 with the scissors, one click per cut;
  - about 20 s a side; flip by re-placing; about 20 s past done it burns;
  - doneness shows by look and sound only, no numbers;
  - fatty cuts flare up about every 2 min, pieces there burn twice as fast, water puts it out;
  - a dirty grate is swapped by a server; the grill keeps cooking while you're away;
  - grill sides: kimchi (from the banchan), plus garlic and mushrooms ordered from the GRILL menu.
- **Drinks:**
  - hold the click to pour; holding about 0.5 s past full spills, and the 3rd spill in a meal costs 5 MOON;
  - drink straight from the soju bottle; somaek;
  - every place gets a shot glass and a water cup;
  - a steel water bottle on every table fills cups, puts out flare-ups, thins the stew and works as a
    chaser.
- **Tipsy:** 4 levels building on each other (TIPSY, MERRY, WOBBLY, SPINNING), coming faster the more you
  drink. Only alcoholic drinks count. Players and NPCs both, with the full range for NPCs. The screen
  effects are off under REDUCE MOTION.
- **NPC diners:** a scripted routine that grills, wraps, pours and eats, and burns something in 10 to 30%
  of parties.
- **MOON:** CHEF +10 at CHECK if you grilled 3 or more pieces and none burnt; a burnt piece counts against
  whoever last placed or flipped it.
- **Ordering:**
  - a tablet on every table and counter (on a brass stand where there's no grill table) replaces the
    TABLET and seat MENU prompts;
  - its screen shows TABLE n over MENU, then ON ITS WAY, then THANK YOU;
  - Assigned tables: only members order. Open tables: anyone within about 4 studs orders, the food is
    shared, and a server clears it after 3 min with nobody near;
  - bare ledges are set-down only.
- **Animations:** permitted for actions (the user uploads them). The hand's movement is IK.

## Outcome and acceptance

The outcome is that every seat and Open table in the house plays as item 43 and 44 describe, for players
and NPCs, with no ordering prompts left. It's accepted when:
1. Play runs only where offline tests can't show the result (the user, 2026-10-31: "do not require play
   tests if they do not provide meaningful value"). That's two task runs, 6b3-A (the hand's feel and
   replication, which only a client shows) and 6b3-E (NPC paths and jobs in the real building), plus the
   one combined run below. Every other task proves itself with offline tests. Two-player checks use a
   scripted second participant in Play; the user never runs manual tests.
2. A combined Play run on one test place, with every task merged, covers one full meal at a 6-seat grill
   table: order on the tablet, cut, grill, flip, burn one, wrap, dip, eat, feed, pour and spill, somaek,
   water on a flare-up, tipsy to level 3, CHECK with CHEF or no CHEF. It covers one Open table (the hall
   standing table) with a scripted second diner, and an NPC party's routine at the next table. No capture set (the user, 2026-10-31: captures waste tokens; one only where the user must judge a look).
3. The console has no errors from DalbitFood, DalbitNpcs, the hand client or Tipsy.
4. Code quality (`docs/ops/rules.md` "Code quality"): every new 6b3 module is `--!strict` with typed APIs and no
   magic strings, and the code-quality gate passes with no baseline raised. 6b3-L's split modules are
   `--!strict` from the start.
5. Offline: every suite passes (`studio/services/.../tests`, `studio/npc/tests`, `studio/player/tests`),
   plus build_mock, joints and screen_text.
6. The MOONLIGHT turn for 6b3-F is saved, and the console is clean in live.

Non-goals:
- player staff shifts (6c2);
- changes to the MENU panel's layout beyond what item 44 and the ordering cards (6b3-F) need;
- palette and Lighting, which are frozen (ask the user);
- performance checks (the user: none).

## Current state to build on (main at da956933; reconfirm before starting)

Interfaces: `docs/detail-notes/6b/interfaces.md` (builder2 owns it).

Food runtime modules:
- **`ReplicatedStorage.DalbitFood.Interact`** (`studio/services/ReplicatedStorage/DalbitFood/Interact.luau`):
  pure click rules. Today `Interact.click` maps a click on a target kind to an intent. The user saw
  clicking the table pick something at random; that path goes.
- **`ServerScriptService.DalbitFood.Eat`:** the server owns what a diner holds (the attributes HeldItem,
  HeldKind and SipAt, and a welded Model "Held"). Its acts run through the remote Act: pick, bite, sip,
  pour, toast, drop. NPCs call the same functions.
- **`ReplicatedStorage.DalbitFood.Grill`:** a pure analytic piece model with two sides (raw, browning,
  done, burnt), Kit.Food.Grill config, and place, flip, take and adopt. There are no cuts, no flare-ups
  and no last-placer.
- **TableItems, Setting and SettingLayout:** what lies on a table, and the per-place settings (builder1's
  side).
- **FoodModels, FoodRecipes and TableDetail:** the models.
- **MenuData, MenuPanel and SeatMenuClient:** the one MENU and today's seat MENU prompt.

Tablets:
- Today only grill kinds carry one (`Kit.Food.Table.Kinds`: `^GrillTable_`, `^TerraceGrill_`, `^Soban_`,
  `^Soban$`; Food.server.luau puts one per grill, plus the communal sections' TabletAt).
- The TabletPlace anchors for bars, loungers, the cart and the pavilion come with 6b2
  (23-builder4). Check that they're on main before starting 6b3-F.

NPCs:
- `studio/npc/`: Life.server.luau (parties, the seated activity), Machine, Service, Staff and Kitchen (the
  jobs: Order, Serve, Bill, Carry), NpcWalk, SeatGroups.
- The tray carry exists as a job, but no tray shows in hand (item 42).

Settings: `studio/player/Settings.server.luau` and `client/SettingsRules.luau` (the REDUCE MOTION and
SETTINGS panel entries).

The surface inventory (the classes in item 44) came from Plan.luau and studio/build/Build/*.luau.
Reconfirm counts at dispatch; the user's class per surface type is in item 44.

## Before dispatch (the next director)

**Answered (the user, 2026-10-31).** Two builders, asked "how should the work split?": "6b3 only, bugs
later". Both builders go straight into 6b3; the published bugs (the Order remote dropping orders after the
first, loungers' food on the floor) wait until after 6b3, except item 46, which is 6b3-B scope. 6c2 waits
until a builder frees up (its seams S1 to S3 and T are not dispatched). Owners:
- **b1** (TestPlace, 34874): 6b3-L LIFE SPLIT first, then 6b3-E NPC DINING (item 42's tray included),
  6b3-G ANIMATIONS (day one: the list to the director), 6b3-D TIPSY. Owns Life.server, Staff, Service,
  Kitchen, the new NPC modules and build_anims.py.
- **b2** (TestPlace2, 34873): 6b3-0 CONTRACTS first (b1 drafts C5 and the G keyed-parts list into it),
  then B0 (the Eat split), 6b3-C GRILL V2 AND STEW, 6b3-B EAT V2 (item 46 included), 6b3-A HAND CLIENT,
  6b3-F CONTENT AND DEVICES (day one: the sound list to the director). Owns Eat, Interact, Grill,
  FoodModels, FoodRecipes, MenuData, SettingLayout and Setting.
- Kit merges (b2 asked; the user, 2026-10-31, "allow gameplay-only adds"): additive Kit values no Build
  constructor reads merge with their scripts at any time; geometry or Build-read changes wait for 6b3-F's
  turn (`docs/ops/rules.md`).
- The 6b3 animations' folder (b1 asked; the user, 2026-10-31): `studio/anim/out/Dining`.
- DalbitProfile (Profile.server, ProfileRules) for C7 (the director, 2026-10-31): b2 makes the CHEF and SPILL
  edits; 6c2 is not dispatched, and its owner rebases onto them later.
- MenuPanel.client.luau and MenuLayout (the director, 2026-10-31): b2's for 6b3. Every ordering point opens
  this one MENU panel, so the cards are one change there, with one shared card component that the MOON
  shop also uses.
- Contract sign-off (b1, 2026-10-31): b1 has signed C1 (as reader), C2's keyed parts, C4, C5 and C6. Note for
  b2: Grill v2's relative string requires (`require("./GrillPiece")`) are unverified in the place; check them on
  the first Rojo sync.
- TableItems.luau (the director, 2026-10-31): owned by b2 with Setting and SettingLayout, since it carries
  C1's spots.
- Each builder runs its own sub-tasks in parallel through subagents. Play runs: b1 on TestPlace, b2 on
  TestPlace2; the combined run on TestPlace.
- 6b3-F gate raise (the user, 2026-10-31): the 6b3-f helper's `--allow-raise` of +8 analyze diagnostics
  (FoodDevices, FoodDishes, FoodDrinks, FoodModels) is not accepted: "Fix them, no raise". b2 types the
  modules until the baseline is back at its count before the raise; 6b3-f merges only then.
- 6b3-D tipsy walk speed (the user, 2026-10-31): "Much slower". At levels 3 (WOBBLY) and 4 (SPINNING) the
  player's WalkSpeed drops far enough that the wobbly walk plays at its natural rate with planted feet: a
  clear stagger. The speed is derived from the animation's stride (a Kit value), restored when the level drops.
  NPCs follow the same stride rule (the user, 2026-10-31, "Keep the stride rule"): about 7.7 studs/s against their
  stroll of 8; the stagger shows the level, not the speed.
- 6b3-F MOON shop cards (the user, 2026-10-31): "Tap card, actions below". A shop card shows the item's model
  (turning on hover), its name, the MOON price, and an OWNED or WORN mark when true; no − count + (items are
  owned once). Tapping a card opens the BUY / GIFT (EQUIP for staff) row under the card grid, as today.
- 6b3-D soju in a beer glass (the user, 2026-10-31): "By volume". A glass of straight soju counts toward Tipsy
  as its volume in shots (from Kit, the glass's volume over the shot's).
- 6b3-B bites (the user, 2026-10-31): "I want all food to support multi bite". Every food item, a lettuce wrap
  included, takes several bites and empties in visible steps, each bite one Act "bite" (one SipAt, one
  MealComplete bite). The count per item comes from Kit (Kit.Food.Eat.Bites, per item where they differ); no
  single-bite path remains. This replaces the user's earlier "Single bite" answer.
- 6b3-B spot capacities (the user, 2026-10-31): b2's numbers accepted. Kit.Food.Spot.Capacity: Bottle 3,
  Lettuce 6, Stand 8, Ledge 4, beside C1's Plate 6, Drink 1, Bowl 1, Scrap 12.

1. Confirm with the user the split below and that tasks run in parallel. Assign an owner per task; this
   brief names no builders on purpose (the user). Give each builder the others' socket names and roles.
2. Give 6b3-0 first. The others start their offline groundwork against 6b3-0's draft and wait for its
   sign-off before merging anything.
3. Add the uploads to `USER_REQUIRED_ACTIONS.md` as 6b3-F lists them.

## Tasks

The file owner rule: a file has one owner across 6b3. Anyone else needing a change sends it to the
owner, as with Seating.luau in brief 29. Every task:
- follows docs/BUILDER.md and docs/ops/rules.md (upper-case screen text; spacing from Kit.Display; no
  magic values: everything in Kit.Food.* by name);
- runs Play only where its section says so (offline tests otherwise), and the director moves the checkouts;
- merges scripts to main through Rojo, and Build changes only at a MOONLIGHT turn;
- messages the other 6b3 owners directly as soon as it has a result that changes their work.

### 6b3-0 CONTRACTS (first; blocks the rest)

Owner: whoever owns `docs/detail-notes/6b/interfaces.md` at dispatch.

Write a new section "6b3" in interfaces.md, with stubs in code where noted, then get the other five
owners' sign-off by message. It covers:
1. **Spot schema:** every placeable spot, with its kind (plate slot, grill slot, drink spot, bowl spot,
   dipping dish, lettuce plate, scrap dish, tool rest, standing-table spot, ledge set-down, another
   diner's plate or glass, a diner's mouth), its capacity, the item kinds it accepts, and its owning
   table and class (Assigned or Open). Spots are data (attributes or TableItems entries) that the client
   reads to glow and the server checks to accept.
2. **Hand intent protocol**, replacing the Act remote's arguments:
   - the acts: pick(item), place(spot), return, eat(self), feed(diner), pourBegin(glass) and pourEnd,
     cut(piece, at), dip(dish), swig(bottle);
   - for each, the server's checks: member of an Assigned table or within reach of an Open table, one
     thing in hand, rate limits;
   - the result each act sends back, including a missed grab.
3. **Hand replication:** the client sends a smoothed hand target at a low fixed rate (a named Kit value)
   over an unreliable remote; others' clients interpolate. It's never per frame.
4. **Held state:** the utensil, the item, wrap contents, dipped, fill, and the pour in progress.
5. **Grill v2 piece record:** the strip and cut index, the class (meat or side), the side times, the last
   placer or flipper's UserId, flare state, and grate dirt. Keep Grill's analytic model; extend it.
6. **Tipsy:** a drink event (kind, shots), the level and the decay. Levels are an attribute on the
   character that every client reads.
7. **New job kinds** for the NPC service: TrayCarry (visible), WipeSpill, SwapGrate, ReplaceWater,
   EmptyScrap, ClearPot, ClearOpenTable. Each needs a trigger, a place and an end.
8. **MOON hooks:** CHEF (+10) and SPILL (-5, once per meal, never below 0), against 6c1's profile API on
   main. The debit may need a small addition there, through its owner.
9. **Tablet and table class API:** isMember(player, table); an Open table's reach; the tablet's
   screen-state attribute (MENU, ON ITS WAY, THANK YOU); the device anchor for every surface class.

Done when interfaces.md has the section, the stubs compile, and all five owners have replied OK.

### 6b3-A HAND CLIENT

Client only. It owns a new client script (the hand) and its pure helper modules.

The work:
- the IK arm (IKControl on the right arm, with LEFT-HANDED in SETTINGS swapping it), following the mouse
  ray onto the table surface;
- the hover height over whatever is under the hand; reaching the cursor in about 0.1 s with an ease; the
  body leaning for far reaches;
- hiding the cursor over the table; waiting at the table edge when the mouse is off the table; freezing
  over UI with the arrow shown;
- snap targeting, topmost first;
- the outline on the pick target, the spot glows and the ghost (spots from 6b3-0);
- phone tap-only: tap an item, tap a spot, tap yourself;
- the mouth outline near your head;
- sending intents and receiving results, with the missed-grab snap;
- interpolating other diners' hands from replication.

It's on while seated at a grill or Open seat, or standing still within reach of an Open table. Walking
turns it off.

Play check: a scripted diner and the player at one table; hover, pick, place, return, eat; the glows and
ghost; a phone emulation pass; the arm seen from the second client.

### 6b3-B EAT V2 (server)

It owns Eat.luau and Interact.luau.

The work:
- the intent protocol's server side;
- utensil auto-swap at the tool rest;
- one item in hand;
- pick, place and return against spots;
- eat and feed;
- pour-hold fill and spills (spill entries; the WipeSpill job trigger);
- swig;
- somaek;
- wraps built on a plate;
- dip;
- the scrap dish;
- food back on stand; drinks stay (and still dance in ECLIPSE);
- bite and sip portions (item 43): every food item is multi-bite (the user; "Before dispatch");
- the water bottle's uses: fill, flare-up (calls Grill v2), stew (calls the stew model) and the chaser
  window;
- the toast raising what you hold;
- empties back to spots;
- Open-table rules: shared, and cleared after 3 min with nobody near, via ClearOpenTable;
- removing the random-pick path.

NPCs call the same functions. Offline tests for every rule, including two-diner cases (feed, a contested
grab, a pour into another glass with a spill, somaek, the toast) driven as plain calls. No Play run of its own;
the combined run covers the remotes.

### 6b3-C GRILL V2 AND STEW (pure Luau)

It owns Grill.luau and a new pure Stew module.

The work:
- strips and cuts (3 clicks make 4 pieces, cut at the hand's position);
- item 43's times: about 20 s a side and about 20 s more to burnt;
- sides: kimchi and garlic about 15 s with no flip; mushrooms flip;
- flare-ups on fatty classes, about every 2 min of grilling, doubling the burn rate nearby, out on water
  or after about 10 s;
- grate dirt from burnt pieces, which triggers SwapGrate;
- capacity: about 8 pieces on a 6-seat grill and 4 on a 2-seat;
- the last placer or flipper for CHEF;
- doneness stages for the look and the sizzle (with FoodTone);
- the stew losing a spoonful a minute, +2 spoonfuls on water, scorching at 0 (which triggers ClearPot).

Everything is in Kit.Food.Grill and Kit.Food.Stew. Offline tests drive time exactly. No Play run; it's pure
Luau.

### 6b3-D TIPSY

It owns a new pure Tipsy module, its server tracker and its client effects.

The work:
- the level machine. Level 1 at 3 shots, level 2 two more, level 3 two more, level 4 one more. A beer or
  somaek counts 2 shots. Drinks within 30 s count 1.5. Each 3 min without a drink lowers a level.
  Alcoholic drinks only;
- the effects:
  - rosy cheeks (everyone sees them);
  - hiccups at level 2 or higher (a sound and a small hop, an uploaded animation);
  - the camera sway (level 2 or higher) and blurred screen edge (level 3 or higher), both your own;
  - the wobbly walk (level 3 or higher, an uploaded animation);
  - the swirl (level 4).
- the camera sway, edge blur and swirl are off under REDUCE MOTION;
- the chaser relief animation;
- the NPC side, to 6b3-E: an API NPCs read for the walk and cheeks.

Offline tests for the machine and the REDUCE MOTION switch. No Play run of its own; the combined run reaches
level 3 once.

### 6b3-E NPC DINING

It owns Life.server.luau's seated activity and Service, Staff and Kitchen's new job kinds.

The work:
- the scripted dining routine through 6b3-B's and 6b3-C's APIs: grill, flip, cut, wrap, pour, eat. 10 to
  30% of parties burn a piece;
- tipsy NPCs at every level, the wobbly walk included, while their paths and lift rides still arrive;
- the visible tray carry (item 42; a requirement the user restated on 2026-10-31: "It isn't doing that
  right now and I thought that was a requirement"):
  - every delivery is carried on a tray (or two) held in the server's hands, from the pickup to the table;
  - the tray shows **the order's actual items on it**: the meat platters, banchan, stew, bottles and
    glasses, built from the same FoodModels pieces the table gets;
  - at the table the server sets the tray down (TraySetDown), the items move from the tray to their
    table spots, and the server walks back with the empty tray;
  - two trays a trip when an order is big, one in each hand or stacked, as item 10 already allows;
  - the same at the bars, the cart and the pavilion (the ride-along), and for refills, water bottles and
    a swapped grate;
  - no item ever appears at the table without having been carried there;
- the new jobs: WipeSpill, SwapGrate, ReplaceWater, EmptyScrap, ClearPot, ClearOpenTable.
- all NPC staff speak in chat bubbles (brief 22 item 45): what they bring, service moments,
  greetings and goodbyes, in English sentence case with no closing full stop, one per action, rate-limited, with lines from a data
  table.

Play check: an evening's NPC parties at grill tables; every delivery seen on a tray with its items, set
down and moved to the table; each job triggered once;
an NPC at level 3 walking to the lift.

### 6b3-F CONTENT AND DEVICES (the only task with a MOONLIGHT turn)

It owns FoodModels, FoodRecipes, MenuData, SettingLayout and the Build pieces it adds.

The work:
- the new models: steel water bottle, scrap dish, beer glasses, garlic dish, king oyster mushroom plate,
  lettuce leaves, a soju bottle you can swig, the tablet stand;
- garlic and mushrooms on the GRILL menu;
- a shot glass in every place's empty setting (a Build change);
- an ordering device on every surface per item 44's classes (on a brass stand where there's no grill
  table); the bare ledges get set-down spots, not devices;
- the tablet's screen text (TABLE n over MENU, ON ITS WAY, THANK YOU) in Kit.Display spacing;
- removing the TABLET and seat MENU prompts;
- the sound list: sizzle, flip sizzle, clinks, pour, crunch, sip, hiccup, chaser exhale, a wrong-spot
  tick, a missed-grab click;
- the sound list to the director for USER_REQUIRED_ACTIONS (the animation list belongs to 6b3-G).

Its MOONLIGHT turn deploys the Build changes with the usual trial-diffed swap, after an expected diff from
every studio/build change on main since the last live build.

No Play run: build_mock checks every surface class has its device, and an offline test checks access
(member or anyone) and the screen states. The combined run uses the tablet.

**6b3-F item: ordering cards (the user, 2026-10-31).** "I want the food/drink/item model rendered inside the
tablet UI as part of its listing. The ordering UI should switch to item pictures with the name and amount to
order, under the picture. Essentialy each item is its own card." Answers:
- Where ("which ordering screens get them?"): "Every ordering screen": the table tablet, the bar, cart and
  lounge ordering.
- Amount ("how should you set the amount?"): "− count + under the name": a minus, the count and a plus under
  the name; tapping the picture adds one; one ORDER button sends everything picked.
- Model view ("how should the model sit in its card?"): "Turn on hover only": still at a fixed three-quarter
  view from slightly above, and it turns while the hand or cursor is over the card.
The picture is the item's real model from FoodModels in a ViewportFrame, so a new dish needs no image.
- Scope added (the user, 2026-10-31): "this means food ordering, and moon menu shop". The MOON menu's
  shop gets the same cards, each showing the shop item's own model (the item as equipped or held), with the
  name, its MOON price and the same controls where an amount applies. b2 owns it with the C7 profile edits.
Screen text stays upper case with Kit.Display spacing; card size, columns and the turn speed are Kit values.

**6b3-D answers (the user, 2026-10-31, on b1's interpretations):**
- Drink weights ("keep b1's weights?"): "Keep b1's weights": makgeolli counts like beer (double); cocktails,
  highballs and champagne count single.
- Wearing off ("when it drops you back a level, where does it restart?"): "Near the top of that level": one
  more drink puts you straight back up.

**6b3 item: the away timer (the user, 2026-10-31).** "Also add a timer UI component to the seat indicator
when a player leaves their seat, that communicates how long until their seat is unassigned automatically
from the timeout. Such as a semicircle (moon concept) that renders from full circumference and closes to 0
circumferences like some clock." Answers:
- Look ("which look do you mean?"): "Clock-wipe ring": a thin brass ring round the way-back disc
  (Kit.Food.Place DiscSize) that starts as a full circle and sweeps shut clockwise to nothing over
  Kit.Food.Place.Hold.
- Where ("where should the countdown show?"): "Chair disc and screen": the ring on the chair's disc in the
  world, plus a small copy at the screen edge (the shared EdgeSlot helper) so it reads with the chair out
  of view. Both go when the player sits back down or the place is released.
Owner: b2 (PlaceClient, Setting). The ring's width, colour (Kit.Food.Place.FrameColor) and the screen copy's
size are Kit values; the time comes from the server's away start, so every client's ring agrees.

### 6b3-L LIFE SPLIT (wave 0, first; blocks every NPC change)

Owner: the NPC code's owner at dispatch.

`studio/npc/Life.server.luau` is the house's NPC controller, and it has grown into one super file:
- about 4,200 lines at 2026-10-31, up from 3,395 earlier that day;
- about 190 top-level locals, with only 6 of Luau's 200 local registers left (builder4, 2026-10-31);
- 134 top-level functions in 17 sections, each marked by a `-- ---- <name>` comment.

Every 6b3 NPC sub-task (E2, E3, E4), 6c2's shifts and builder2's route fixes need to edit it. As it
stands, each edit risks the register limit and a merge conflict.

The split:
- **Modules** under `studio/npc/`, one per section by responsibility, with the server script left as thin
  wiring (requires, the controller tick, start):
  - geometry, places from Plan;
  - client values and folders, state;
  - the crowd level and club event;
  - the Building's tables and doors, doors and walking;
  - bodies and animation;
  - the club;
  - walkers;
  - guests and parties;
  - a celebrity visit's party;
  - warm start;
  - staff;
  - the host;
  - visits and walla;
  - the food;
  - the controller.

  Group them as the code's own seams suggest. Shared state moves into one explicit state module that the
  others require, not into globals (no `_G` or `shared`).
- **No behaviour change.** Every existing test passes unchanged: npc, food, celeb, lifts and the rest.
  Tests that loaded Life's internals through the script switch to the new modules. Name the module APIs in
  each module's header comment, per the project convention.
- **Pure logic** that turns up while splitting (route maths, party rules) goes into pure modules with
  offline tests where it's cheap. Don't add new features.
- **Check:** the offline suites, plus one Play smoke run, because Life is mostly runtime glue: an evening's
  parties arrive, seat, eat, pay and leave by lift; staff loops run; a celebrity visit; the club walk-back;
  a clean console. No captures.
- It lands on main before any other task edits NPC code, so other owners rebase onto it once.

### 6b3-G ANIMATIONS (wave 0; needs nothing else)

Owner: whoever owns `studio/anim/build_anims.py` at dispatch.

It's independent of the contracts. Authoring keyframed R15 animations needs only the list of actions, and
the user's uploads are the slow step, so it starts on day one. Follow `studio/anim/README.md`: generated by
build_anims.py, Priority Action, and upper body only for seated and standing staff and diners so the
default sit, idle and walk keep the legs.

What already exists, and gets reused rather than redone:
- `out/Food`: TongsPlace, TongsFlip, ScissorsCut, ChopsticksPick, SsamWrap, PourTwoHanded, GrateSwap,
  PlateClear, TraySetDown, FirstBiteNod, BurnLaugh, FanSmoke and the rest;
- `out/CarryTray`: item 42 needs a tray model in hand, not a new animation.

What's new:
- the hiccup hop (shoulders);
- the chaser relief (an exhale and a head shake);
- the tipsy idle sway (torso and head, levels 2 to 4);
- the wobbly walk (legs and torso, levels 3 to 4; it replaces the walk while tipsy, so it keys the whole
  body);
- the toast raise holding whatever is in hand;
- a swig from the bottle;
- the NPC dining routine's missing moves (eat from the grill, feed a tablemate) where the food set has no
  equivalent.

The rule with the IK arm (6b3-A): while the hand is active, the IK owns the reaching arm (the upper arm,
lower arm and hand on the hand's side). The new player animations don't key those parts, and the existing
food set's one-arm moves play only on NPCs or with the hand idle. G writes that list (which parts each
animation keys) into 6b3-0's section as part of C2 and tells A.

Outputs:
- the .rbxmx files in `studio/anim/out/<a folder the user names>`, merged to main;
- the list to the director for USER_REQUIRED_ACTIONS on day one;
- Kit entries holding stand-in ids until the user's uploads come back.

## Work order: maximum parallelism, with 6c2 alongside

The user, 2026-10-31: "restructure the work order to permit maximum parallelization possible, and identify
where the chokepoints and contracts lie." 6b3 and 6c2 (shifts and social, `docs/prompts/25-6c-progression-and-roles.md`,
offline build on origin/6c2-builder5) run side by side; 6c2 doesn't depend on 6b3.

**Wave 0, at session start.** Nothing below waits on anything else:
- 6b3-0 CONTRACTS (writes C1 to C8 below).
- 6b3-C GRILL V2 AND STEW: pure Luau, offline. It owns the Grill v2 record, so it drafts contract C4
  itself and publishes it into 6b3-0's section.
- 6b3-D TIPSY: the pure level machine and its offline tests. It drafts C5.
- 6b3-F, models only: the new dishes, glasses, water bottle, scrap dish and tablet stand, plus the sound
  list to the director on day one.
- 6b3-G ANIMATIONS: authored and handed to the user for upload on day one, so the slow step (the
  uploads) starts first.
- 6c2-S SEAMS, independent of each other and of 6b3:
  - the player-mixed drink's tint (FoodModels' owner, coordinated with 6b3-F);
  - Playlists.queue and MusicSync reading SoundSync.Crossfade (the sound owner);
  - ClubLife reading PlayerDj, a cheer on Hype, and ClubShakeScale into Kit (the club owner).
- 6c2-T: the 6c2 owner's test-place check of the offline build, with the seams stubbed.
- On request only: brief 32 (whole-codebase review) on idle capacity, and the sign-spacing rebuild if the
  user approves builder3's list.

**Wave 1, once C1 to C8 are signed off:**
- 6b3-B EAT V2;
- 6b3-A HAND CLIENT (offline against the draft since wave 0; it integrates now);
- 6b3-E NPC DINING;
- 6b3-F DEVICES AND SPOTS;
- 6c2's merge of anything touching the job registry or the drink in hand (C6, C3).

**Wave 2, integration:**
- the two task Play runs (6b3-A, 6b3-E);
- the MOONLIGHT turns, serial: 6c2's turn, then 6b3-F's, then the sign-spacing rebuild if approved;
- the combined meal run;
- GO.

### Drill-down: sub-tasks and what each really waits on

Second pass (the user, 2026-10-31: "drill down the parallelization"). Each task splits into sub-tasks a
builder can hand to its own subagents. Most sub-tasks wait only on a contract draft, not on another task.
"W0" means start at session start; "W1" means after the named contract is signed off.

Two refactors come first, because file ownership is itself a chokepoint:
- **B0 (W0): split Eat.luau** (874 lines; one owner today) into thin Eat glue plus separate modules for
  drinks, placing and food acts, with no behaviour change and every existing test passing. B1 to B4 can
  then run in parallel files.
- **E0 (W0): split Life.server.luau** (the user, 2026-10-31: "there should be a task to split up that super
  file"). See task 6b3-L above. It runs first, before any 6b3 or 6c2 work touches NPC code.

| Sub-task | Scope | Wave | Waits on |
|---|---|---|---|
| 0a | Integrate C1 to C8 into interfaces.md and run the sign-off | W0 | the drafts below |
| 0b | Draft C1 spots and C8 table class (with F's surface list) | W0 | nothing |
| 0c | Draft C2 hand acts and replication (with A and B) | W0 | nothing |
| 0d | Draft C3 held drink and C6 job registry (with the 6c2 owner and E) | W0 | nothing |
| 0e | Draft C7 MOON hooks (with the 6c1 profile owner) | W0 | 6c1 on main |
| A1 | IK arm, hover height, ease, lean, hidden cursor, edge wait, freeze over UI | W0 | nothing |
| A2 | Snap and topmost targeting, the item outline, spot glows, the ghost, the mouth outline | W0 on 0b's draft | C1 at merge |
| A3 | Phone tap-only flow | W0 on 0b's draft | C1 at merge |
| A4 | Others' hands: the send rate and interpolation | W0 on 0c's draft | C2 at merge |
| A5 | LEFT-HANDED in SETTINGS (Kit.Settings.Client) | W0 | nothing |
| B0 | Split Eat.luau (above) | W0 | nothing |
| B1 | Drinks: pour-hold, spills, swig, somaek, water's uses, the chaser window, empties | W1 | B0, C1, C2, C3 |
| B2 | Pick, place, return, utensil auto-swap, one in hand, the wrong-spot tick, missed grabs | W1 | B0, C1, C2 |
| B3 | Food: eat, feed, wraps, dip, the scrap dish, food back on stand, the toast with what's held | W1 | B0, C1, C2 |
| B4 | Open tables: shared food, the 3 min clear, members-only on Assigned; remove the random pick | W1 | C8 |
| B5 | CHEF and SPILL | W1 | C7, C4 |
| Ca | Grill v2: cuts, times, sides, flare-ups, grate dirt, capacity, last placer (drafts C4) | W0 | nothing |
| Cb | Stew module: boil-down, water, scorch (a new file) | W0 | nothing |
| Cc | Doneness look and sizzle hooks with FoodTone | W0 | Ca's record |
| D1 | Tipsy level machine, offline (drafts C5) | W0 | nothing |
| D2 | Screen effects: sway, edge blur, swirl, REDUCE MOTION; driven by a test level attribute | W0 | nothing |
| D3 | Avatar look: rosy cheeks | W0 | nothing |
| D4 | Server tracker fed by drink events | W1 | C5, B1 |
| E0 | 6b3-L LIFE SPLIT: Life.server split into modules (above) | W0, first | nothing |
| E1 | Item 42: a tray in the carrying server's hands with the order's actual items on it, set down and moved to the table spots; two trays, bars, cart, ride-along, refills (CarryTray exists) | W0 | nothing (the existing Carry job) |
| E2 | The new job kinds and their triggers | W1 | C6 |
| E3 | The dining routine through the B and C APIs, with burns | W1 | E0, B2, B3, Ca |
| E4 | Tipsy NPCs, the wobbly walk included, paths still arriving | W1 | E0, C5, G's walk |
| F1 | Models: water bottle, scrap dish, beer glasses, garlic dish, mushroom plate, lettuce, swig bottle, tablet stand | W0 | nothing |
| F2 | Menu: garlic and mushrooms on GRILL | W0 | nothing |
| F3 | A shot glass in every empty setting (Build; held for the turn) | W0 offline | the MOONLIGHT turn |
| F4 | The tablet screen text and states in Kit.Display | W0 | nothing |
| F5 | Devices on every surface by class; remove the TABLET and seat MENU prompts | W1 | C8, 6b2 anchors on main |
| F6 | The sound list to the director | W0, day one | nothing |
| G1 | Player animations: hiccup, chaser relief, tipsy sway, wobbly walk, toast raise, swig | W0 | nothing |
| G2 | NPC routine moves the food set lacks | W0 | nothing |
| G3 | The keyed-parts list, into C2 | W0 | nothing |
| S1 to S3 | 6c2 seams: drink tint, Playlists queue and crossfade, ClubLife PlayerDj, Hype and ShakeScale | W0 | nothing |
| T | 6c2 test-place check with stubbed seams | W0 | a free test place |

Counting it up:
- **Start on day one:** 24 sub-tasks (0b to 0d, A1, A5, B0, Ca to Cc, D1 to D3, E0 (6b3-L, first), E1, F1 to F4, F6,
  G1 to G3, S1 to S3, T).
- **Start on day one against a draft:** 3 more (A2 to A4).
- **Truly wait for sign-off:** 11 (B1 to B5, D4, E2 to E4, F5 and 0e's piece).

The real serial spine is short:

  contract drafts -> sign-off -> B0 then B1/B2/B3 -> E3 (after 6b3-L) -> combined run

Everything else hangs off it in parallel.

### Contracts (where the tasks meet)

| # | Contract | Writer | Readers | Blocks |
|---|---|---|---|---|
| C1 | Spot schema: every placeable spot, its capacity, what it accepts, its table and class | 6b3-0 | A, B, E, F | B, A's integration, F's spots |
| C2 | Hand intent protocol and the hand's replication rate | 6b3-0 | A, B | A's integration, B |
| C3 | Held state, including a drink in hand: one model for 6b3's pour-hold, 6c2's player bartender, and dancing with a drink in ECLIPSE | 6b3-0, with the 6c2 owner | B, E, 6c2, club | B, 6c2's bar work |
| C4 | Grill v2 piece record: cuts, last placer, flare-ups, grate dirt | 6b3-C (drafted in wave 0) | B, E, A's visuals | B's grill acts, E's routine |
| C5 | Tipsy events and levels | 6b3-D (drafted in wave 0) | B (the drink source), E (the NPC walk), A (none) | E's tipsy walk |
| C6 | Job registry: the new kinds (TrayCarry, WipeSpill, SwapGrate, ReplaceWater, EmptyScrap, ClearPot, ClearOpenTable), each takeable by a clocked-in player | 6b3-0, with the 6c2 owner | E, 6c2 shifts | E's jobs, 6c2's job merge |
| C7 | MOON hooks: CHEF +10, SPILL -5 (a debit, never below 0) | 6b3-0, with the 6c1 profile owner | B, C | B's CHEF and SPILL only |
| C8 | Tablet and table class API: isMember, an Open table's reach, the screen-state attribute, device anchors; 6c2's HOST desk reads the same membership | 6b3-0 | F, B, menu, 6c2's host desk | F's devices |

The HostDesk contract between 6c2 and brief 29 is already agreed (setPicker, isHost, openHost, pending,
freeTables, assign); C8 must stay consistent with it.

### Chokepoints

1. **Contract sign-off (C1, C2, C3, C6, C8).** It's the one gate for every wave 1 merge. Keep wave 0
   short: the 6b3-0 owner writes first and the others reply within their own wave 0 work.
2. **6b3-B and 6b3-C, the critical path.** Everyone's Play runs test against them. C starts in wave 0 for
   this reason.
3. **MOONLIGHT turns are serial:** 6c2's turn, 6b3-F's turn, and the optional sign-spacing rebuild. Order
   them by readiness; the director releases one at a time.
4. **The director's own serial work:** checkout moves and Rojo restarts.
5. **Test places:** five for about eight streams. Suggested split:
   - TestPlace: 6b3-B with 6b3-C (and later the combined run);
   - TestPlace2: 6b3-A;
   - TestPlace3: 6b3-E;
   - TestPlace4: 6c2;
   - TestPlace5: 6b3-F, with 6b3-D's checks and 6b3-G's in-game look checks riding on it.
6. **The user:** uploads (requested on day one), answers, saves, reconnects and the publish. Ship stand-ins
   named in Kit until upload ids arrive.
7. **Shared files**, one owner each:
   - Eat and Interact: B;
   - Grill: C;
   - Life.server, Staff, Service and Kitchen: E (6c2's shift code sends its changes through E);
   - FoodModels and Setting: F, with Setting confirmed at dispatch;
   - Playlists and MusicSync: the sound owner;
   - ClubLife: the club owner.
8. **External prerequisites already met by this session's turns:** 6b2's TabletPlace anchors (F's
   devices) and 6c1's profile on main (C7). Confirm both are on main before wave 1.
9. **Two-diner checks** need the scripted second participant.

## Stopping condition

Every task's offline tests pass, 6b3-A's and 6b3-E's Play runs and the combined run in "Outcome and acceptance" has passed, 6b3-F's
MOONLIGHT turn is saved, and the director reports GO to the user for publish.

## The user's call (2026-10-31 night): publish-ready, agent Play runs kept

"MOONLIGHT is an internal game - please get brief 31 to publish ready, then start play test. I will do my own
playtest." Then: "I meant you should still do playtest. But I need to be able to playtest myself and that involves
publishing." So the agent Play runs stay: the TestPlace2 run before main, and the combined run once 6b3-F is in. The
goal is MOONLIGHT ready for the user to publish and play:
6b3-b2 → one full suite and the gate → TestPlace2 Play run → fixes → main (Rojo syncs the scripts into MOONLIGHT) →
6b3-F's MOONLIGHT turn (a `moonlight-writer` the director releases) → the combined Play run → the director tells the
user it's ready to save and publish.
- **Scope for this publish (the user, 2026-11-01):** "Keep prompts for now": F5 (tap-a-device ordering on every
  surface, removing the TABLET and seat MENU prompts) is deferred to a follow-up; the prompts stay. "Keep for this
  publish": Somaek and Makgeolli keep laying the soju bottle and shot glasses; their own looks come later.
