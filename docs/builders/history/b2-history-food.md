# b2 history: food, ordering and the MOON shop (to 2026-11-01)

The b2 file as it stood when b2 held food and ordering, kept for the next owner of those areas (b1 holds food now,
b3 ordering and tables). The live b2 file is `docs/builders/b2.md`.

b2's durable state (docs/builders/README.md). Written by the session b2 on 2026-10-31 at the switch to builders run as
the director's subagents; a new b2 carries the area on from here and updates this file at each phase end.

## The area
- **Food** (`studio/services/ServerScriptService/DalbitFood`, `.../ReplicatedStorage/DalbitFood`): the menu and orders
  (Menu.server, MenuServer, MenuRules, MenuData), tables and places (Tables, Setting, SettingLayout, SettingPieces,
  PlaceRules, PlaceClient, TableItems, SeatServe), eating (Eat and EatHold, EatFood, EatDrinks, EatWorld,
  EatHeldModel, EatNames; Interact; Toast), the grill (Grill and GrillPiece, GrillCuts, GrillFlare, GrillGrate,
  GrillChef; Stew; FoodTone), the models (FoodModels and its split modules, FoodRecipes, SettingModels,
  SettingRecipes, TableDetail and its client), the hand (Hand, Spots, and 6b3-A's HandClient and helpers), the MENU
  panel (MenuPanel, MenuLayout), the tablet and seat-menu clients, FoodRules and Food.server.
- **Bars** (`DalbitBars`): bar delivery and the champagne tower.
- **MOON** (`DalbitProfile`): Profile.server, ProfileRules, the shop and its client. 6c2's shifts code there
  rebases onto b2's C7 edits.
- Contracts: `docs/detail-notes/6b/interfaces.md` (b2 owns it). Design notes: `docs/detail-notes/6b-design.md`,
  `docs/detail-notes/6b/`. Kit tables b2 tends: Kit.Food.*, Kit.Profile, and Kit.Sound.Assets entries for food.
- Peers: b1 (NPCs, staff, animation, tipsy) owns Life, Staff, Service, Kitchen and FoodBus's NPC side; send it every
  change you need there, and take its requests for food files.
- Test place: TestPlace2 (placeId 72231162201649, Rojo 34873), served by the director. Ask the director to move its
  checkout to a sha; never check it out yourself.

# State, 2026-11-01 (the second b2 of the day, after the 400k replacement)

Read `docs/HANDOFF.md`, `docs/BUILDER.md`, `docs/DIRECTOR-HANDOFF.md` "Next session's scope", brief 37
(`docs/prompts/37-food-tools.md`, answers 1 to 146), then this file. Peers: b1 (NPCs, tipsy, celebs), b3 (player,
sound, prompts, gates), b4 (club, lifts, sky, display).

## What's live (on main; Rojo carries runtime into MOONLIGHT; each candidate had its gate (RATCHET DOWN ONLY), full suite and one Play run)
- **b7577ba8, brief 37 food and drink tools**: Tool picks, the hotbar, HANDS FULL at 10, bites and sips with
  ToolBitesLeft/Total for drinks too, put back, Mix, Fold, Grill, Scrap, drops with TAKE, respawn keeps tools, swig
  (answer 136), toast with any hand. The re-equip fix: the grip offset is kept as the CFrame attribute
  `Kit.Food.Tools.GripAttribute`, not a weak table; the held copy trims from the part attributes `FullSizeAttribute`
  and `FullAtAttribute`; the hold pose is found by its id on the Animator. Play: playtests a0ae14b1 (full), a02fda12
  (re-equip).
- **16964147, food bugs**: bug 2, lounger own-face seat spots and the first glass handed over as a Tool (SeatServe
  handOver via `Eat.handPick` for players); bug 5, a held bottle's right-click on foot goes back where it came from,
  and a refused on-foot Place retries as Return (`HandStand.retry`); `Kit.Food.Menu.HeldWordPlayerFull` "YOUR SHARE IS
  FULL" (the user). Bugs 3 (hotteok, 58bc9fc1) and 4 (limits count what the table holds, d084bee7) confirmed in Play.
  Bug 1 at carts, bars and the jeongja: PASS in MOONLIGHT (playtest a870ed71).
- **ac8b894e, held-lock recovery and lounger plates**: `tools.heal` before every pick, place and return; ToolWorld's
  Destroying and an owner-less unequip clear the hold; adopt and makeTool run in pcall; carry never holds without a
  Tool. Answer 138 for the hand's held drinks: a click onto a full spot sends and plays nothing (drinks only; raw
  strips and dishes keep their tick). `Kit.Npc.Anim.HoldFoodChest` 107351782225926 and `HoldFoodChestLeft`
  89440505933468 (b1 points the photocard hold at it on nx-b1-portraitids). Lounger plates go biggest-first on a finer
  lattice (`Kit.Food.Table.SeatTop.Fine`; the umbrella pole was the main cause). Play: ab4b1ff9 (TestPlace2),
  a9df88c5 (MOONLIGHT loungers PASS).
- **d90e7916 (b2-cand3 c2a33642; Play: playtest a8da667d on TestPlace2, all six PASS; MOONLIGHT lounge-booth run a448c2b3 done 2026-11-01)**:
  - the round table (answers 140, 141, 143): a tool click off any spot eats; a full spot or one that can't take it
    does nothing, silently; a free matching spot puts back. Tablet places get the real table top by a downward cast
    round the seat, outlined with a tool out; grill-meat hover goes through `HandRules.pickableOf` and
    `HandScene.shownOf`;
  - portions (answer 142): the DishLeft stepped look, 6 picks empty a plate, `Kit.Food.Eat.Portions.Dish.Stew` =
    `Kit.Food.Stew.Spoonfuls`, one take per pick, mushroom slices;
  - held food (answers 145, 146): a real recipe piece on the utensil, shrinking as it's eaten; the hotbar slot of a
    portion tool shows the MENU card model; Plated rows for DoenjangJjigae, KimchiJjigae and GyeranJjim.

- **61c84f4f, lost orders (b2-cand4 = b2-bug-orders + b2-bug-tab)**: `Tables.orderOf` refuses an order at another grill
  table while your place is held (ONLY AT YOUR OWN TABLE); the grill place's open orders stay and are served at the
  grill; a tablet-place order while the place holds is its own tab (FoodState tabs, `mealAt`, fold), folding into the
  grill meal on return ("YOUR DRINKS FOLLOW YOU"). Play: TestPlace2 a3bdecb8 (grill side, all PASS), MOONLIGHT
  a3eb241e (booth tab and fold PASS; the grill ticket was still open, not dropped, at the end of the watch).
- **9215f993, the food and MOON HUD review and the booth bugs (b2-cand5)**: H1 (Gifts redraw only what changed, no list
  rebuild or scroll reset), L2 (the server answers each order on the Order remote with (seq, taken), NoKitchen and
  NotServed included via `hooks.onOrder`'s boolean; a refused basket comes back), H2 (MENU, MOON and place-card plates
  Active), H3 (InputGate: the hand, tools and FoodClient stand down in photo mode, toast key too), L3 (FoodClient
  fully strict, baseline lowered), M1 (EdgeBox: each open edge panel publishes its plate Rect as LocalPlayer attribute
  `Kit.Display.EdgeBoxAttribute`..name; the hotbar lifts or slides clear; EdgeBox is b3's now), L1 (MOON redraws on
  held change only on ALBUM); the empty-dish pick (HandRules refuses Pick with Gone at 0 portions, no tool) and the held
  spoon (HeldUtensil: handle and bowl). M2 gamepad: "Not now". Play: TestPlace2 a987357f, four items PASS.

## Next steps, in order
1. Open items below as the director sends them.

## Open items
- b3's half of the HUD review (disabled HudChips sink input, HudText.width pcall) is on main 448d7618. Settings,
  Emote and STAFF will publish an EdgeBox (b3); Dance (b4) and Desk (b1) to follow. Until then the hotbar warns once
  per such panel opened with tools carried.
- The lower-floor room grill tables (Lower/Rooms, `hwaGrillTable` in studio/build/Build/init.luau about line 2342)
  have a sizzle fader but no smoke: they pass no `motion`, and `Furniture.grill` makes the tagged Smoke emitter only
  with `motion == true`. FoodClient runs a partial fixture silently (ab08329b). The user (2026-11-01): yes, the
  private-room grills get the same faint smoke; the fix is `motion = true` there, live after a Lower/Rooms rebuild at
  the building-code owner's MOONLIGHT turn (in the director's handoff for that area, not b2's).
- HandClient.client.luau is 958 lines, near the 1,000-line split rule.
- Interact should export its remote, act and kind tables; FoodClient keeps local copies until then. FoodClient reads
  Kit directly, not the published Eat attributes (a live attribute edit no longer reaches it).
- In a scripted Seat:Sit the MENU didn't open on its own (TestPlace2 a987357f); check with a real sit.
- The lounge booths (GlassBar_Lounge) are a spotless tablet place: a tool click there always eats or sips. The
  put-back onto a free Drink spot and the full-spot no-op are untested at a grill table in MOONLIGHT.
- Held morsel 1.78 studs from the RightHand (part 0.85); the stew's look steps by Level, its DishLeft stays 1.
- b1 (nx-b1-trays2): when FoodBus.setDown returns false, the tray is let go and destroyed with its pieces once the
  server's act ends; FoodTray.luau's header ("the tray keeps its pieces; Life walks it back", around lines 34-35) goes
  stale when that merges: update it. b1 is checking "food and drinks don't appear on the tray" in MOONLIGHT and will say
  if the cause is in FoodRecipes or FoodModels.
- The left-click Place of a bottle onto an empty Drink spot stays (the director: setting a bottle down there is
  reasonable).
- On foot there's no table glow at tablet places (the top finder runs seated only); a bar counter is outlined whole; the
  lounge booth's outline is on its rim (TopBorder), not a lamp (a448c2b3).
- The instant a dish is held in the hand before adoption it shows morselLook's plain box; morselLook keeps truthiness
  fallbacks (migrate); FoodRules and SeatServe are not `--!strict` (about 30 diagnostics to migrate).
- A carried item that's stowed (not out) whose Tool is destroyed outside a respawn counts toward Max until the next
  reissue.
- Weak-keyed Instance tables remain in DalbitFood (Eat seated/watched, EatDrinks, EatFood, EatHand, EatHold ctx.held,
  HandServer, SeatServe, Toast, FoodGrillHand); low risk while closures hold the characters.
- The StewPot shows no fill level; it runs out and posts ClearPot.
- Partial hiding of a dish's band is by part height; a multi-part piece can half-vanish (look at it in Play).
- Bartender deliveries to the Sky Garden loungers take 7 to 12 minutes (b1's side).
- The playtest role has no TaskStop: playtest briefs repeat that every Monitor ends on its DONE line and Studio
  watchers end with Play.
- Helpers write only in their own worktree or the scratchpad, never the main checkout (the director, after an
  auto-pull broke).

## Worktrees and branches (all pushed)
Earlier: `-b2-37-int`, `-b2-bugs-int`, `-b2-bug-lounger`, `-b2-bug-bottle`, `-b2-bug-share`, `-b2-cand2`,
`-b2-bug-heldlock`, `-b2-bug-plates`, `-b2-cand3`, `-b2-bug-roundtable`, `-b2-bug-portions`, `-b2-bug-heldfood`,
`-b2-bug-orders`, `-b2-bug-tab`, `-b2-cand4`, `-b2-hudrev-menu`, `-b2-hud-input`, `-b2-hud-hotbar`, `-b2-bug-emptypick`,
`-b2-cand5` (all on main); docs `-b2-docs-0111b` (branch b2-docs-0111c). Deletes are the user's call. Never `git stash`.

## Contracts: signed off
interfaces.md "## 6b3" holds C1 to C8. b1 signed C1 (as reader), C2's keyed parts, C4, C5 and C6 (brief 31, main
c3143c10). b2 signs the rest. Settled choices:
- C1: spots are Configurations under Workspace.DalbitFood/Spots/<key>/<spotId>, written by Setting through TableItems;
  `TableItems.spotsOf(key)` and `TableItems.seatSpot(seat, kind)` for the NPC routine (written in w1-b2, on 6b3-b2).
- C2: the remotes Hand, HandResult and HandAim (unreliable) and Tablet. Keyed parts: ToastRaise and Swig pause the IK
  through `Hand.ATTR.HandPause`; the old player gestures in Kit.Food.Eat.Anims don't play while HandOn.
- C5: option A, per-sip Drink events carrying a `drink` id (Hand.ref(key, id) plus the pour count).
- C6: Carry is the visible tray (payloads Order and Refill); SwapGrate and ReplaceWater are self-contained jobs;
  FoodBus.postJob and JobDone (b1 writes the Service side).
- C7: the director gave the Profile edits to b2.


## Grill v2 choices to confirm with the director (from its report; b2 had not reviewed them)
Capacity counts slots (a strip takes 4, its cuts share them); a piece is pickable at most 0.4 of a strip long; `at`
is a 0..1 fraction from the piece's start; `flip` or `adopt` with a nil actor keeps the stored one; a cut records
`cutBy` and leaves CHEF alone; fatty means the Thick class (no jowl class in Kit); one-sided sides are done when
their more-cooked side is; the stew scorches at 0 even when eaten to the bottom; Mushroom 15 s a side, Trench
capacity 4, SizzleBurnt 0.4. Callers to update in B: Food.server (Grill.step, flames, encodeGrill, actors, the cut
remote, pickable before a take, douse, chefTally), the NPC apply (ACTION.Cut), FoodClient (Grill.look),
Kit.Food.Table.GrillClass (garlic, mushroom, kimchi). Live effect if merged alone: brisket twice as slow, smaller
grills.

## B0 notes for B1 to B4
- The sibling-require idiom drops types offline; copy B0's workaround: `local X = (require(if script then
  script.Parent.X else "./X") :: any) :: typeof(require("./X"))`.
- EatHeldModel is the seam B1, B2 and B3 all touch (setFill, hold and release, holdFood); lift holdFood out if they
  collide.
- EatNames repeats Interact's act and held-kind names; export them from Interact (b2 owns it) and drop the copies.
- A new act touches the module's acts(), Eat.core's table, Eat.CALLS and a public Eat.x wrapper.

## Hand client (6b3-A) findings for wave 1
- FoodClient must stop its own clicks once the hand is live (B): InputBegan MouseButton1 to `click` (about line 463,
  plus DropKey R and ToastKey T, so T would toast twice), TouchTap (476), `click`, `send` and `classify` with
  Interact.click (435, 423), and `playAct` for Eat, Drink, TongsPlace and PourTwoHanded. Colour, smoke, sizzle and
  the toast cue stay.
- Contract gaps to close in C1 and C2 (interfaces.md) as B lands:
  1. a table-top extent for Assigned tables (Pivot and Size on the `Spots/<key>` folder; the client reads them if
     present);
  2. an attribute naming the table the hand is on (a `HandKey` on the character; the client guesses today);
  3. a `Hand.ITEM` kind on entries (Leaf, Strip versus Piece are unknown from FoodKind);
  4. the grill spot's fullness from C4's slots;
  5. the arguments: Pick of a grill piece sends the slab name plus pieceId; PourBegin into a held glass sends
     (Hand.TARGET.Held, characterName); Dip sends the Dip spot's id; Cut's `at` assumes the strip runs along X;
  6. client-side names for the Spots folder (a stand-in in Kit.Food.Hand.SpotsFolder) and Tables.CLASS;
  7. interfaces.md C1's text says `landing -> CFrame` and `nearest(...) -> spotId?`; the stub (Point records,
     entries, returns a Spot) is right, so fix the doc;
  8. HandAim's rebroadcast carries no timestamp (interpolation is by arrival).
- The sounds it plays are Kit.Sound.Assets `HandMissed` and `HandTick` (add them in 6b3-F; it warns once until then).
- For its Play run: the over-UI freeze (gameProcessed on MouseMovement), a local IKControl on other characters,
  MouseIconEnabled contention, touchOnly sampled once. HandOn isn't set by any server yet (B sets it).

