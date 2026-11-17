# Brief 74: eating with depth, build design

Design helper (opus) for builder food. A read-only survey of `origin/main` at `2457f31ce`; the spec is
`docs/prompts/74-eating-depth.md` (its numbered items). This note is a planning deliverable and authorizes no code
change. Line numbers are at `2457f31ce`: re-check them before editing. Brief 71's note
(`docs/detail-notes/71/order-row-design.md`, branch `food-71`) is planned beside it, and section 6 marks the overlap.
Paths: RS is `studio/services/ReplicatedStorage/DalbitFood`, SSS is `studio/services/ServerScriptService/DalbitFood`,
`Kit.luau` is `studio/build/Kit.luau`.

Handoff workflow: not offered; assessed unnecessary (one-context implementer sub-tasks from one shared skeleton, run by
a builder that keeps its own area file).

## 0. Where the code contradicts the brief's "What exists"
1. **Players cannot feed today.** Brief 37 item 7 removed feeding (`docs/prompts/37-food-tools.md:37`). `Eat.HAND` has
   no Feed row (SSS `Eat.luau:174`), and `ToolNames.ACT` has none (RS `ToolNames.luau:30,52`). `EatFood.feed` (SSS
   `EatFood.luau:434-453`) has no caller, and nothing plays FeedTablemate. Item 11 is a new tool act end to end, not "as
   feeding works now".
2. **Players cannot dip today.** Only HandIntent makes a Dip (RS `HandIntent.luau:106`), and only with no tool out, but
   a picked piece becomes a tool at once. ToolIntent and ToolHit have no Dip. The Dip spot accepts no kind (RS
   `Spots.luau:113`), so a press on it is `Full` and does nothing (ToolIntent rule 6, `ToolIntent.luau:19-25`).
3. **A carried wrap knows neither its contents nor its sauce.** `Dipped` and `Wrap` are character attributes (SSS
   `EatFoodWorld.luau:104-105`), cleared at put-away (`ToolHold.luau:73`), and fold puts the tool away first
   (`ToolActs.luau:538`). `ToolActs.carriedEntry` mints the wrap from the leaf and consumes the contents
   (`ToolActs.luau:290-299`), and `CarriedItems.mint` keeps only the leaf's FoodItem (`CarriedItems.luau:124-138`;
   `EatHandWorld.luau:62-83`). Contents are keyed by `world.item(e)` (`EatFood.luau:568`), and a banchan morsel's item
   is the class `Banchan`. Kimchi, spinach, bean sprouts and potato differ only by `A.Food`, an index into
   `Kit.Finish.Banchan` (`Kit.luau:220-222`; `Kit.Food.Hand.KimchiBanchan = 1` at `:15588`).
4. **"Perfect" already means something else.** The `PerfectPiece` event and the `perfectPieces` stat (GRILL MASTER at
   100, `studio/build/Catalogue.luau:2012`) count any piece taken off while Done (SSS `FoodGrillHand.luau:98-104`;
   `FoodMeals.luau:73-74`; `DalbitProfile/ProfileHooks.luau:15-16`), and Done includes the char delay (RS
   `GrillPiece.luau:10-20`). The brief's PERFECT is both sides inside DoneWindow (Q1).
5. **Hot and PERFECT need no new grill state.** `Grill.take` stamps `downAt` and folds `secs` (RS `Grill.luau:262-268`).
   `Grill.encode` carries `DownAt`, `Secs1`, `Secs2`, `Class` and `Frozen` onto the piece entry
   (`Grill.luau:96-114,360-380`; SSS `EatHandWorld.luau:232-250`). Only "blown cool" is new state.
6. **MEAL and CHEF MOON are not known at CHECK.** CHECK marks the meal checked and shows THANK YOU (SSS
   `FoodHooks.luau:7-9,180`). MealComplete, which pays MEAL and CHEF, fires when the sitting ends
   (`FoodMeals.luau:19-20`; `ProfileHooks.luau:4`). Item 13's MOON line must update after CHECK.
7. **Points are private.** Decision 23 (`Kit.luau:11351-11352`) conflicts with item 13's card, which shows each diner's
   MOON to everyone nearby (Q9).

## 1. Per item: what it builds on, what is new, which modules
Items 17 and 19 apply throughout: every number is a Kit value, and every rule is a pure module with an offline test.
### Items 1 and 2: hot and PERFECT
- **Builds on:** the frozen piece entry (0.5). `ToolWorld.dress` (SSS `ToolWorld.luau:257-291`) already mirrors
  `Kit.Food.Tools.BurntAttribute` onto the Tool from `Grill.state`. The classes' `DoneAt`, `DoneWindow` and `CharDelay`
  are at `Kit.luau:14252-14279`. FoodTone (the piece's colour) is unchanged: steam is the only hot look.
- **New pure module `RS/BiteRules.luau`:** `grade(piece, cfg) -> Perfect | Done | Burnt | Under`. Perfect means each
  side's frozen seconds lie in `[DoneAt, DoneAt + DoneWindow)`; a one-sided class uses its more-cooked side; a grill
  side is never Perfect (Q2). `hot(piece, now, cooledAt?, seconds)`: frozen, `now - DownAt < Hot.Seconds`, and not
  cooled.
- **ToolWorld:** dress also writes `ToolGrade` and `ToolHotUntil` (server time), named beside BurntAttribute in
  `Kit.Food.Tools` (`Kit.luau:16217`). The new tool act Blow writes `CooledAt` on the carried entry and re-dresses.
- **Steam:** on a hot Tool's copy, and on a frozen piece laid on a plate. `RS/SteamFx.luau` holds a ParticleEmitter,
  driven by a new client script `RS/EatFxClient.client.luau` (FoodClient is quality's).
- **The PERFECT word:** a world BillboardGui over the eater for `Word.Seconds`, within `Word.Distance` (40 studs), on every client.
  `RS/EatWord.luau` is a Fusion component in the PlaceWorldText house sign style (RS `PlaceWorldText.luau:1-14`). It is
  sent by a new RemoteEvent `BiteMoment` (`FireAllClients(char, moment)`).

### Item 3: MOON at the bite
- **Builds on:** `ProfileApi.grantPlay(player, id, points, word)` (`DalbitProfile/ProfileApi.luau:25-27`): DOUBLE MOON
  and VIP multipliers, nothing for STAFF (item 20), and each id counts once.
- **New:** `Kit.Profile.Earn.Perfect = 1` and `Kit.Profile.Perfect = { Cap = 10 }`. The cap is the pure rule
  `MealMoon.perfectBite(rec, cap)`, with a count in `MealMoon.Record`. The id is `perfect:<mealId>:<n>`. A new
  `SSS/EatMoments.luau` grants it, requiring ProfileApi by path in pcall (one warning). Toast noise is Q10.

### Item 4: reactions
- **Builds on:** the client predicts each use. `HandTools.use` (RS `HandTools.luau:369-379`) calls
  `ToolAnim.useFor(kind, burnt)`, `ToolAnimPlayer:play` and `ToolAnim.soundFor`. `ToolAnim.window` holds the hand busy
  for the longer of the track and the gap (RS `ToolAnim.luau:12-13`; `Gaps.bite = 1.2`, `Kit.luau:15150`).
- **New pure `RS/ToolReact.luau`:** it turns the Tool's attributes (Kind, item, ToolGrade, ToolHotUntil) and the table's
  company into `{ use, reaction?, sound, word? }`. The food type comes from `Kit.Food.Eat.React.ByKind`: Crunch (Wrap,
  Leaf, banchan Morsel), Slurp (Spoonful, the stew and noodle items), Chew (Piece, Side) and Sip (Glass, Cup). Burnt
  gives Grimace, hot gives Huff, PERFECT gives Nod (the order is Q14).
- **The reaction is a second, short track** that starts when the use gesture ends, outside the busy window, so a nod
  never slows eating. `ToolAnimPlayer` (food's) gains `react(character, key)`. Others hear the reaction sound at the
  eater through BiteMoment; the eater's own client already played it.

### Item 5: wrap naming and sauce
- **New pure `RS/WrapRules.luau`:** `INGREDIENT` tokens: PorkBelly, PorkNeck, PorkJowl, Brisket, HanwooRibeye,
  HanwooGalbi, YangnyeomGalbi, Bulgogi, MoonriseCut, Garlic, Mushroom, GrilledKimchi, Kimchi, BeanSprouts, Spinach,
  BraisedPotato. `ingredientOf({ kind, item, class, food })` reads `Kit.Food.Wraps.Ingredients`. It maps the MenuData
  keys (RS `MenuData.luau:166-221`), the grill side classes (`Kit.luau:14274-14277`) and the banchan indexes (1 kimchi,
  2 spinach, 3 bean sprouts, 4 braised potato, the order at `Kit.luau:220`) to tokens. `SAUCE` is Gireum (sesame oil and
  salt) or Ssamjang. `sauceAt(point, dish)` gives the well under the landing point from `Kit.Food.Setting.Pieces.Dish`,
  so the one Dip spot stays and SettingSpots is untouched. It also holds `encode` and `decode` of the contents, and
  `name(contents, sauces, classics, words) -> { title, line, classic? }`.
- **On the entry:** the new tool act Dip writes `Sauce` on the carried piece or wrap entry, which meets item 5's
  "replacing the Dipped boolean's meaning". `Hand.ATTR.Dipped` stays for the legacy hand path. `ToolActs.carriedEntry`
  writes `WrapOf`, `Sauce` and `WrapPerfect` (a PERFECT piece inside, Q2) on the minted wrap before it consumes the
  contents. `ToolWorld.name` sets the ToolTip to
  the wrap's title, so the hotbar's name pill reads PORK NECK or KIMCHI WRAP.
- **A free wrap's name:** the meats' menu subtitles joined with " AND " (PORK BELLY AND THIN-SLICED BRISKET); with no
  meat, the first extra + " WRAP". The line under it lists contents and sauce, comma-separated.
- **Names:** `WrapOf`, `Sauce` and `CooledAt` go in a new names table, `RS/EatDepthNames.luau`.

### Item 6: the book
- `Kit.Food.Wraps.Classics` holds the brief's 20 rows as `{ id, name, meats, sauce (SAUCE or None), extras }`. In
  extras, `Kimchi` accepts either kimchi token and `GrilledKimchi` only the grilled one.
- `WrapRules.match(contents, sauces, classics) -> id?`. The distinct token set must equal meats ∪ extras, and the sauce
  set must be {sauce}, or empty for None (Q4, Q5). `WrapRules.book(found, classics)` gives the rows in order.

### Item 7: rewards
- **5 MOON per classic:** `grantPlay(player, "wrap:<id>", Earn.Wrap, "NEW WRAP")`, gated on the saved book (section 5),
  since grant memory keeps 1000 ids only (`Kit.luau:11262-11263`).
- **SSAM MASTER:** a Catalogue title `{ id = "title_ssam_master", name = "SSAM MASTER", slot = "TITLE", earn = { stat =
  "wrapsFound", at = 20 } }`, the existing `stat` earn form (`Catalogue.luau:2012`), so ProfileRules is unchanged. Add
  the counter `wrapsFound` to `Kit.Profile.Counters` and `Stats.Table` (`Kit.luau:11334-11338`), bumped through
  `ProfileApi.bump` (`ProfileApi.luau:28-31`). Catalogue requires nothing, so its 20 is a literal. A comment says why,
  and a test asserts it equals `#Kit.Food.Wraps.Classics`. Catalogue is in `studio/build`. Confirm no Build constructor
  reads titles before merging it with the scripts (`docs/ops/rules.md` "When studio/build merges").
- **The badge:** `Kit.Food.Wraps.BadgeId = 0` until the user makes it (a USER_REQUIRED_ACTIONS item through the
  director). It is awarded by `BadgeService:AwardBadge` in pcall with bounded retries, as the UMBRA badge is
  (`Kit.luau:11376-11379`).

### Item 8: where
- **The WRAPS tab:** a food client registers it through `MoonTabs.register(name, render, { sizing = Pane })`
  (`studio/player/client/MoonTabs.luau:5-30`), as GOALS does (`MoonGoalsTab.luau:326`). Add `"Wraps"` to
  `Kit.Profile.Client.Tabs` (`Kit.luau:11371`). `RS/WrapsTab.luau` (Fusion) holds 20 cards. A found card shows the
  wrap's model through the MenuCard path (`RS/MenuCardFood.luau`), with its name and line. A locked card shows the same
  model as a black silhouette. The private RemoteEvent `WrapBook` sends the found ids to their player on load and on
  change.
- **NEW WRAP:** the grant's points toast (`+5 MOON NEW WRAP`), plus item 15's flash.

### Items 9 and 10: etiquette and the bond
- **Pure state machine `SSS/BondRules.luau`, per table:** Its state is the bond, whether the first toast happened, the
  empty glasses and when each emptied, and who drank. Its events are `Poured { by, intoOwner, othersSeated }`,
  `Emptied`, `Refilled`, `Drank`, `Toasted` and `Tick`. Its output is `{ delta, react? }`. **Polite (+1 each):** a pour
  for another; a refill within `Etiquette.RefillSeconds`; a first drink after the first toast (once a diner). **Breaches
  (−1 each):** a pour into your own glass with others seated; a glass empty past the window (once an emptying); a drink
  before the first toast (once). `moonFor(bond, cap)` gives the MOON at CHECK.
- **Runtime `SSS/FoodBond.luau`:** built, stepped and reset from FoodTablets, beside brief 71's FoodOrderRow. It hears
  toasts from `ToastDone` (SSS `Toast.luau:22-27`) and sips from `Eat.onAct`. Pours need the new drink hook
  `poured(char, target)` (section 2). It watches glasses' Fill through attribute signals, connected only while the table
  is sat (no polling).
- **NPC reactions:** played through `Toast.gesture(model, id)` (SSS `Toast.luau:136-143`, NpcAnimSlots.shot). A laugh
  uses the existing Laugh, the raised eyebrow the new SkepticTilt. An optional bubble goes through
  `StaffSpeech.say(model, nil, text)` (`studio/npc/StaffSpeech.luau:9-15`).
- **Automatic gestures:** ToolReact picks TurnAsideSip for a sip with others at the table. A pour for another layers
  PourAssist.

### Items 11, 12 and 16: feeding a wrap, and NPC asks
- **Feed:** ToolIntent gains a rule between 5 and 6: with a Wrap tool out, a press on another diner at your table is
  `Feed`, its id the diner's name. ToolHit gains `diner`, through `HandTools.dinerOf`. `ToolActs.feed` finds the diner
  at the feeder's table (`world.seatKey`) and calls a new `EatFood.feedWhole` (one rate check, every bite left to the receiver; looping `feed` fails its own
  rate check at `EatFood.luau:448`; Q6). The receiver plays LeanTake
  on the server, through `Toast.gesture`, which also loads on a player's Animator. The feeder plays OfferForward as its
  predicted use.
- **Asks:** The pure `SSS/AskRules.luau` decides the chance (`Ask.Every`, a mean 360 s a table), the lifetime (`Ask.Seconds` 45; a celebrity's
  `Ask.CelebSeconds = 30`), once per request, and the pay (`Earn.Ask = 3`, `Earn.CelebAsk = 10`). The runtime
  `SSS/FoodAsks.luau` shows the bubble through `StaffSpeech.say` and marks the asker with `WrapAsk` (the server time it
  ends) for the hint. A wrap fed to the asker pays `grantPlay("ask:<asker>:<n>")` and plays FirstBiteNod. NPC diners
  come from the seat occupants and `world.seatKey`. Stars need a Celeb API (section 2).

### Item 13: the meal summary
- **Builds on:** CHECK (SSS `FoodHooks.luau:180`); the ThankYou screen (RS `TabletScreen.luau:7-22`, `TabletDraw.luau`);
  FoodTablets as the writer of tablet attributes (SSS `FoodTablets.luau:11-15`); MealMoon's chef and spills.
- **Pure `SSS/MealSummaryRules.luau`:** `{ dishes, perfect, wraps (title, classic, new), toasts, bond, spills, diners
  (name, moon) }` becomes rows, with a JSON encode and decode.
- **Runtime `SSS/FoodSummary.luau`, owned by FoodTablets:** At each player's CHECK it writes `Summary` (JSON) and
  `SummaryAt` on the tablet Model. It sums each player's grants since the meal began from `ProfileApi.granted`, and
  rewrites the attribute when late MEAL and CHEF grants land while the card lives.
- **The tablet:** `TabletScreen.content` lays the summary out on ThankYou, and TabletLayout pages rows every
  `Summary.PageSeconds` (4).
- **The card:** `RS/MealCard.luau` (Fusion) is a world BillboardGui at the grill Part plus `Summary.CardLift` (3 studs),
  above 71's row. `RS/MealCardClient.client.luau` shows it for `CardSeconds` (20) within `CardDistance` (40). S8's
  TabletScreenClient redraws on `Summary`.

### Item 14: hints
- **Builds on:** PlaceClient's world text (RS `PlaceWorldText.luau`). FlashNotice's once-ever settings flags
  (`Kit.luau:11132-11139`; `studio/player/Settings.server.luau:3-10`). They are only-true
  (`studio/player/client/SettingsRules.luau:121-127`).
- **Pure `RS/HintRules.luau`:** `due(state, seen) -> hint?` is one rule: CLICK TO EAT (TAP TO EAT on touch; the gamepad
  word is Q12): the first food tool out; FEED A FRIEND: a wrap out with a diner at the table; BUILD A WRAP: a cooked
  piece out with a leaf on your plate; BLOW TO COOL: a hot piece out.
- **Client:** `RS/HintClient.client.luau` and `RS/HintLabel.luau` (Fusion) stand the label beside its subject. Storage
  is section 5 and Q11.

### Item 15: fullness and the flash
- **Fullness:** FoodMeals already counts a meal's bites (MealComplete's `bites`). The pure `MealMoon.fullness` decides
  when the count crosses `Full.Bites`, and FoodMeals then sets the player attribute `MealFullAt`. `RS/FullLook.luau`
  (own client) plays SlowSigh or SlowPat at random gaps (`Full.GapMin` 40 s, `GapMax` 90 s). Its chance fades to 0 over `Full.FadeSeconds`. It plays only
  while the player is seated or idle, with no busy use and no emote.
- **The flash:** `HotbarRing.ring` takes a moment input. `Hotbar.client.luau` hears its own BiteMoment: Perfect or
  NewWrap gives `Flash` (`Flash.Seconds` 0.6), any other bite `Pulse`. Reduce Motion holds the lit strength with no pulse.

### README §31
Its "Eating" paragraph (`studio/Workspace.README.lua:7349-7357`) still describes the head click. S9 rewrites it as the
tool's press, and adds hot, PERFECT, reactions, wraps and the book, etiquette, feeding, the summary, hints and fullness.

## 2. File ownership: what 74 needs from each owner
### Builder quality (agent aca8bd3854855a639): specs the builder sends before S0 (quality is editing these now)
- **ToolServer.luau** (dispatch `:174-214`): `ACT.Dip (key, spotId, at)`: `hand.mayAct` as a Place, then `tools.dip`.
  `ACT.Feed (dinerName)`: type and length checked; the target resolved on the server among the diners at the feeder's
  table, within `Kit.Food.Eat.Reach`; then `tools.feed`. `ACT.Blow ()`: `tools.blow`. Rates come from new Dip, Feed and
  Blow keys in `Kit.Food.Tools.Gaps`.
- **HandTools.luau:** In `use` (`:369-379`), `ToolReact.of(tool, character, company)` replaces `ToolAnim.useFor`. Play
  its use, then `anim:react` at the gesture's end. On ToolIntent's new `Hold` intent (a hot piece), wait for the
  release: before `Hot.HoldSeconds` send Use; at it, send Blow and play BlowCool. Send Dip and Feed through `sendTool`.
- **HandClient.client.luau** (`InputEnded`, `:650-653`): call `tools.release(input)`.
- **Eat.luau:** `Eat.onAct` (`:795`) passes an optional 4th argument, `info: EatHold.ActInfo?`, from EatHold's emit
  (food's). Its header (`:58-61`) must say players feed wraps.
- **EatDrinks.luau:** at a pour's end (`:375-376`, `:428`, `:553`), call the optional hook `world.poured(char, target)`
  (a glass entry or a diner), nil-checked as `noteSpill` is (`:81-83`, `:695-709`). The hook's name joins
  `PourRules.HOOK` (food's).
- **Food.server.luau:** two lines. `poured = hooks.poured` in the `FoodWire.drinkHooks` deps (`:254-262`).
  `hooks.eatConnected(Eat)` after Eat connects (`:211-220`). Send brief 71's `tablets.usePickups(foodTray.pickup)` line
  in the same request.
- **FoodClient.client.luau** (it plays a player's own pour gesture, header `:28-31`): from a PourBegin into another
  diner's glass to its PourEnd, layer the PourAssist loop (Left for LEFT-HANDED).
- **DalbitCeleb:** a read-only `Celeb.diners() -> { { star, model, key } }`, the stars seated at tables now. Food calls
  it in pcall, and without it there are no celebrity asks (one warning).
- **Not needed:** Hand, HandServer (the Hand remote is unchanged; the new acts are on Remotes.Tools), Interact, Setting, SettingSpots, HandRules, HandIntent, ToolFlip, Bars.server and BarRules. 74's
  other client work goes in new scripts.
- **Order:** until quality's rows land, `dispatch` returns `false, Hand.REASON.Gone` for the new acts
  (`ToolServer.luau:224`), so they are refused and inert.

### Builder sky-car (the Profile.server split)
74 does not touch Profile.server. It uses only ProfileApi (grantPlay, bump, section, setSection, granted) and Kit and
Catalogue data. Ask sky-car to keep ProfileApi's surface unchanged through the split. Q10's quiet grant, if chosen, is food's edit in
ProfileApi and ProfileApiRuntime (DalbitProfile is food's for this brief), coordinated with sky-car.

### Builder npc-clock (`studio/npc`): no change
74 calls `NpcAnimSlots.forModel` and `shot` (through `Toast.gesture`) and `StaffSpeech.say`. Spec to send: keep both
stable under the client-clock switch, and confirm that a Shot on a seated diner overrides its Eat loop while it plays.

### The studio/player owner (Settings; the director routes it, since no builder is named)
A SHOW HINTS AGAIN row in the settings panel that sends `SettingsChange("ResetHints")`, which SettingsRules lets clear
only the `HintSeen_` flags. The flags themselves, and the tab name, are 74's Kit edits.

## 3. Animations
`studio/anim/build_anims.py` builds the sets in its header (lines 1-11) and `studio/anim/README.md`: the food set
(`anims/sets/food.py`: BurnLaugh, FanSmoke, FirstBiteNod, PourTwoHanded), the Dining set (`dining.py`: ChaserRelief,
FeedTablemate, SpoonStew, ToastRaise and Swig with L mirrors) and the tools holds. The ids are in `Kit.Npc.Anim` (`Kit.luau:12033-12080`). The bite and the sip are Roblox's free Eat and Drink
(`Kit.Food.Eat.Anims`, `:15168`).
**Reused, so nothing is uploaded:**
- FirstBiteNod: the PERFECT nod, and a fed NPC's joy; Laugh: the NPCs' laugh; PourTwoHanded: the NPCs' pour; stand-ins
  until uploads land: BurnLaugh (today's `UseAnims.Grimace`), FanSmoke (for the huff) and ChaserRelief (for SipExhale).

**New clips:** a new set `anims/sets/eating.py` (`out/eating`), with rows in the README.
- Upper body only, once-offs and short. Arm clips get L mirrors through `mirrored_upper` (`dining.py:254`); asset names
  name the motion: no body parts, food, drink or intoxication words (`docs/ops/rules.md:180-190`).

| Kit key (asset name) | Plays when | Keys | About |
|---|---|---|---|
| CrispBite | crunch (wrap, leaf, kimchi) | neck, waist | 0.8 s, two firm ticks |
| ChewNod | chew (meat, grill side) | neck | 1.0 s |
| SpoonSlurp | slurp (stew, noodles) | neck, waist | 0.9 s, lean in, draw back |
| SipExhale | sip | neck, waist | 1.0 s, a breath out, shoulders settle |
| QuickFan, QuickFanL | the hot huff | neck, use arm | 1.2 s, fanning near the face |
| WinceShake | a burnt piece | neck, waist | 1.0 s |
| BlowCool, BlowCoolL (CoolingBreath, CoolingBreathL) | blow on a hot piece | neck, use arm | 1.0 s, item raised, two blows |
| OfferForward, OfferForwardL | feeding (feeder) | waist, neck, arms | 1.6 s, offered ahead, the other hand under |
| LeanTake | feeding (receiver) | waist, neck | 1.4 s |
| SlowSigh, SlowPat, SlowPatL | fullness | waist, neck, one arm | 2.0 s each |
| PourAssist, PourAssistL | a pour for another | the free arm | a loop: the free hand to the pouring arm |
| TurnAsideSip | a sip with others seated | neck, waist | 1.2 s |
| SkepticTilt | an NPC's raised eyebrow | neck | 1.0 s |

- Ids are 0 until uploaded. ToolAnimPlayer and Toast.gesture skip a missing one with one warning; the keys live in
  `Kit.Food.Eat.React` (Crunch, Chew, Slurp, Sip, Huff, Grimace, Nod, Blow, Offer, Take, Sigh, Pat, PourAssist, Aside,
  NpcTilt, NpcLaugh, NpcHappy), each a `Kit.Npc.Anim` key plus a Left key; the upload list goes to the director for
  USER_REQUIRED_ACTIONS.

## 4. Sounds
All are `Kit.Sound.Assets` picks; nothing is uploaded.
- **Reused:** crunch `WrapCrunch` ("Celery Breaks 2", `Kit.luau:15486`); chew `Bite`; sip `Sip`; exhale and the fullness
  sigh `Exhale`; PERFECT `ToastClink` at a lower volume; NEW WRAP a quiet `GlassDown` double clink; **New library
  picks:** Slurp, Blow, Huff and NPC Laugh. A studio-reader finds them with `search_asset` (try "Slurp", "Blow Out
  Candle", "Breath Pant Short", "Laugh Small Group"); each gets an `S6.<Key>` row (id, name, why: the 6b3 style,
  `Kit.luau:15432-15553`) and a `Kit.Food.Sounds` key, checked by the existing assert (`:15574-15576`).

## 5. Persistence
- **The wrap book:** a profile section, `ProfileApi.setSection(player, "wraps", { found = { [id] = true } })`
  (`ProfileApi.luau:33-36`; `ReplicatedStorage/DalbitProfile/ProfileSections.luau`). No Kit.Profile.Version bump and no
  ProfileRules change. ProfileRules is 983 lines, at the split threshold, and sections are already stored and merged.
  The section is last-write-wins per session, which is safe: only food writes it, from one server per player. Writes and
  grants are gated on a loaded profile (`ProfileApi.read(player) ~= nil`), never on a nil section, which a new player
  also has. With no loaded profile, no discovery is granted. FoodWraps warns, and the wrap still shows its name.
- **The title:** SSAM MASTER is earned on the `wrapsFound` counter, whose stored merge adds. Nothing new is stored.
- **Hints seen:** settings hidden flags `HintSeen_<name>` (DalbitSettings, Version 1, `Kit.luau:11115-11117`), as
  FlashNotice's are: readable on the client and set through SettingsChange, with no new server code (Q11).
- No new DataStore keys and no version bumps.

## 6. Implementer sub-tasks
### S0, the skeleton (lands first; one implementer)
- **Kit, runtime only** (no Build constructor reads it): `Kit.Food.Eat`: Hot (Seconds 5, HoldSeconds 0.6), Word (Seconds
  1.5, Distance, Text), React, Full (Bites 20, FadeSeconds 300, GapMin, GapMax), Etiquette (RefillSeconds 10), Ask
  (Chance, Seconds, CelebSeconds 30), Summary (CardSeconds 20, CardLift, CardDistance, PageSeconds) and Hints.
  `Kit.Food.Wraps` (Ingredients, Classics, BadgeId, Words), plus the new `Kit.Food.Tools` attribute names and Gaps.
  `Kit.Profile`: Earn (Perfect 1, Wrap 5, Ask 3, CelebAsk 10) with the caps (Perfect 10, Bond 10), the ToastWords, and
  `wrapsFound`, `Client.Tabs` "Wraps" and the hint flags.
- **Names:** `RS/EatDepthNames.luau` (entry attributes, the BiteMoment and WrapBook remotes, moments, sauces, grades)
  and `ToolNames.ACT` Dip, Feed and Blow; **Types:** typed stubs of every pure module, and `EatHold.ActInfo`.

### Pure modules with offline tests (in parallel after S0)
- S1: BiteRules, ToolReact, and MealMoon's `perfectBite` and `fullness`; S2: WrapRules and the Catalogue count test; S3:
  BondRules and AskRules; S4: MealSummaryRules, HintRules, and ToolIntent's Feed, Dip and Hold with `ToolHit.diner`.

### Server
- **S5, moments and tools:** EatHold passes ActInfo, and EatFood's `biteInto` and `feed` send BiteInfo. ToolActs gains
  dip, feed and blow, and writes the wrap's WrapOf and Sauce. ToolWorld sets the grade, the heat and the ToolTip. New:
  EatMoments and FoodWraps (the book, the grants, the badge, WrapBook). FoodMeals sets `MealFullAt`. It sends the
  quality specs of section 2.
- **S6, the table:** FoodBond, FoodAsks and FoodSummary, built, stepped and reset by FoodTablets; FoodHooks' CHECK call,
  `eatConnected` and `poured`; `PourRules.HOOK.poured`.

### Clients (every UI in Fusion)
- **S7:** EatFxClient (steam, the word, others' reaction sounds), `ToolAnimPlayer.react`, the Hotbar and HotbarRing
  flash, and FullLook; **S8:** the TabletScreen, TabletLayout and TabletDraw summary; MealCard with its client;
  WrapsTab; HintClient and HintLabel.

### S9, close-out
`eating.py` and its README rows, the sound picks, README §31, then item 21's Play check through a playtest subagent.

### Shared with brief 71
- FoodTablets.luau: 74's S6 and 71's S2 each build, step and reset a module from `notes` and `reset`. Run 74's S6 after
  71's S2 merges, or give both edits to one implementer; the Kit region: separate sub-blocks (`Kit.Food.OrderRow`
  against 74's); Food.server: one request to quality for both briefs; the tablet Model: 71's `Row` and 74's `Summary`
  and `SummaryAt`, in separate names tables; 71 leaves TabletScreen, TabletDraw and TabletScreenClient to 74.

### Verification
For every sub-task: `tools/rs/bin/which_suites` and `run_suites --only <suite>`, and the code-quality gate at 0 for
every new file with no touched file's count rising.

## 7. Open questions (each with a recommendation)
- **Q1. Two meanings of "perfect".** (a) Keep both, and rename the old in-code count `donePieces`, so GRILL MASTER is
  unchanged. (b) Move GRILL MASTER to the strict PERFECT. **Recommend (a):** no earned title changes.
- **Q2. What can be PERFECT?** **Recommend:** meat pieces only. A wrap holding one shows the word and pays its eater
  once. Feeding pays the feeder nothing.
- **Q3. Per bite or per piece?** A piece is 2 bites. **Recommend:** per piece, on its first bite, so the cap means 10
  pieces.
- **Q4. Wrap matching.** (a) The distinct-token set (two belly pieces still make SAMGYEOPSAL SSAM). (b) An exact
  multiset. **Recommend (a).**
- **Q5. Which sauce counts?** (a) The union, where any mismatch makes a free wrap. (b) The latest dip replaces the rest.
  **Recommend (b):** simpler to play and to read.
- **Q6. Feeding.** **Recommend:** the whole wrap in one feed (ssam is one mouthful), and only wraps, per item 11.
- **Q7. Whose CHECK pays the bond?** **Recommend:** each player's own CHECK pays the bond as it stands, once per meal. A
  solo diner can't breach by pouring their own glass (no one else is seated) and still earns the refill and toast steps.
- **Q8. Bond to MOON.** **Recommend:** MOON is the bond clamped to 0..10, at +1 a polite act and −1 a breach.
- **Q9. Privacy against the card.** (a) The card shows each diner's MOON, an exception the user grants. (b) Table totals
  on the card, and each player's own on their tablet. **Recommend (a):** the user picked it.
- **Q10. Toast noise.** Ten 3 s "+1 MOON PERFECT" toasts would queue 30 s. **Recommend:** no points toast for PERFECT
  (the word, the flash and the summary are the feedback). This needs a quiet option on `grantPlay`, a ProfileApi change
  to request.
- **Q11. Hint storage.** The brief says "on the profile". (a) Settings flags, as FlashNotice's (the reset needs a
  SettingsRules change). (b) A profile section with a food remote. **Recommend (a).**
- **Q12 and Q13.** The gamepad hint: **recommend** PRESS R2 TO EAT (`Kit.Food.Tools.Hotbar.Gamepad.Use`). Missing library
  sounds: **recommend** the stand-ins until a studio-reader finds ids; the user's Play review auditions them.
- **Q14. Reaction order.** **Recommend:** Burnt, then Hot, then Perfect. A perfect piece eaten hot still shows the word.
