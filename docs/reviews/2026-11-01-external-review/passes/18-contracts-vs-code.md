# Pass 18: Contracts vs code

The food system's named contract, `docs/detail-notes/6b/interfaces.md`, predates brief 37. It has no section for the tool protocol, and its held-state, order-cap and access sections describe rules the code has replaced. README §31 has the same gap. A scrap-dish feature that five documents describe as live is never laid on any table. Elsewhere the drift is in:
- README §14/§15/§22/§29, which are reference sections;
- rules.md's pattern line citations;
- gates.md, which contradicts the gate's own tamper rule;
- a false "never runs at server start" in CLAUDE.md;
- several Kit comments and builder state files.

Most stale module headers are already system findings and are cited, not re-reported. One correction: the "RunContext Legacy" headers that three findings flag are correct.

> Note from the review's editor: this pass originally carried a finding that the scrap dish is documented as live in five places but never laid. The handoff triage reported the same root cause in parallel as F1-17 (pass 1, the owning files), so the block was folded into F1-17 (which now lists the five documents) and the rows below point to it; X18-02 to X18-13 were renumbered from X18-03 to X18-14.

## Stale or wrong contracts

### docs/detail-notes/6b/interfaces.md (the food contract; CLAUDE.md:138, README:6018-6019)

| Contract (doc file:line) | Claim | What the code does (file:line) | Finding ID |
|---|---|---|---|
| interfaces.md:3 | "Worktree /Users/kyle/... branch b2-food. Never merged to main in stage A." | It is main's live food contract | X18-04 |
| :12 | Grill ATTR names: PieceId, Cut, Class, Down, DownAt, Secs1, Secs2, Frozen | Grill.luau:92-122 has 17 piece attributes (StripId, PieceSlots, GrillActor, Boost*…) plus GRILL_ATTR's 8 | X18-04 |
| :21-30 | MenuLayout.new(V, measure) → sendW, buttonW, countW, groupW, textX, textW, toW, targetW, counterW, barH, ordersBoxH; chipWidth, orderW(join), name(name, tag), title(giftsOn, where) | MenuLayout.luau:85 is `new(V, measure, trackH, cardH)`, with its fields at :53-66. None of the listed names exist (grep: 0) | X18-04 |
| :31-38, :420-423 | FoodModels.note/setNote; the tablet shows a note (ORDER ON ITS WAY, THANK YOU) | FoodTablets.luau:12-15: "the server writes no note on the screen". FoodModels.luau:99 re-exports it and nothing calls it | F2-29 |
| :44 | Tables.plane(key) → CFrame, radius | Tables.luau:319-329 returns four values: centre, radius, half extents, round | X18-04 |
| :109-117 | An item is open "until its tray is delivered … a delivered ticket frees its items"; "Gifts are neither counted"; `seated` = occupied seats | FoodMeals.luau:285-328: openAt adds every delivered entry not yet finished (TableHolds over Tables/<key>), gifts included, and counts an Open table as CapDiners. The same file's :795-796 says delivery doesn't free an item | X18-03 (the gift flood is F1-02) |
| :170-193 Remotes | The food remotes are Menu's, Grill, Act and ToastCue | Also Tools and ToolsResult (ToolServer.luau:129; ToolNames.luau:67-76) and Place for SWITCH (Setting.luau:1568; Kit.luau:10833). Grill and Act are listed as live acts, but both are legacy | X18-01 (Grill: F1-21; Act: F1-04) |
| :171-172 | Order (client→server): key, basket | MenuServer.luau:11-15: it also carries the client's seq, and the server answers each order on Order with (seq, taken) | X18-04 |
| :195-201 Held items | HeldKind is Glass/Bottle/Food/Card; "food is a pair of chopsticks and a morsel" | Hand.ITEM kinds sit beside the legacy kinds (F1-42). The utensil follows the item (HeldUtensil), and picks become Tools (ToolActs.luau:5-11) | X18-01 |
| :203-207 Events | MealComplete is (player, mealId, {items, bites, checked}) and fires when the sitting ends | FoodMeals.luau:170-176 adds `chef` and `left`. :19-24 holds the event while a tool from the meal is carried (answers 79-80). ProfileRules.luau:482 reads `left` | X18-01 |
| :216, :255, :329-330 Jobs | StaffBus.clockIn; clocked-in players take jobs | No runtime caller | F4-34 |
| :262 | A bill is dropped "(a new CHECK, the guest left)" | Only a new CHECK drops it | F4-31 |
| :336 | TableItems is "the one writer and reader of entries" | FoodLay's relayEntry reparents entries directly | F1-53 |
| :425-433 vs :780-781 | TabletPlace: every place seat has its own MENU prompt. C8: "No prompts" | FoodTablets.luau:9-11, 160-162 keep both prompts, so the two sections contradict each other | F1-10 |
| :457-458 | SeatServe hands the first glass over "through Eat.pick" | SeatServe.luau:215-221: a player gets it through Eat.handPick, as a Tool | X18-04 |
| :482-484 | Kit.TabletPlaces is "the duplicate to drop at the merge" | Already gone (grep) | X18-04 |
| :512 C1 | Each place spot "names its Seat" | After SWITCH the spots stay at the old seat | F1-01 |
| :542, :721 C1/C6 | Scrap spot, capacity 12; EmptyScrap posts when full | No Scrap spot or scrap dish is ever laid | F1-17 |
| :546 C1 | A diner's head is a target: eat on yourself, feed another | Eat.luau:166-167: no Eat or Feed row | X18-01 |
| :564-565 C2 | "Act stays for NPC-free legacy callers until B removes it" | Act is still wired and accepts calls from any client | F1-04 |
| :585 C2 | Eat and Feed acts | No server row; the client branches are dead | F2-13, F1-41 |
| :590 C2 | Dip | Unreachable for players since picks became tools | F2-36 |
| :597, :602 C2 | TABLE_ACTS include Feed; "Eat, Swig and Toast with a drink need no table" | Eat and Feed are refused (Eat.luau:166-167) | X18-01 |
| :606-610 C2 | HandAim at SendRate; the server drops targets sooner than 1/SendRate | Matches, but the two gates are equal | F2-06 |
| :625-626 C2 | Remotes.Tablet goes to Eat.onTablet (B4's FoodTablets) | Nothing registers or fires it | F1-10, F1-10 |
| :641 C3 | Eat is the one writer of HeldItem/HeldKind | CelebHeld.luau:52-53 writes both, for photocards and for NPC coupes (Bars.server.luau:284). :200-201 names only the photocard | X18-01 (the writers themselves: pass 16) |
| :648-653 C3 | Each bite is "the Hand remote's Eat or Feed, or the Act remote's bite" | A bite is the tool's Use on Remotes.Tools (Eat.luau:53-55) | X18-01 |
| :662-663 C3 | "Standing: food goes back to HeldFrom (Return); a drink stays held" | Brief 37 answer 76 (37-food-tools.md:163): "only picked tools come along". Bottles go back (answer 24, F1-14); a hand-held grill piece is stranded (F1-11) | X18-01 |
| :676-677 C4 | encodeGrill and decodeGrill replicate the grill's state | decodeGrill has no reader | F2-03 |
| :678-679 C4 | Stew.step returns ClearPot once | Not true across encode and decode | F2-27 |
| :685-694 C5 | A swig is a whole drink of its own | A beer swig weighs 5x a poured beer | F1-12 |
| :697-699 C5 | "Each 180 s without a drink drops a level"; the tracker writes TipsyLevel | Kit.luau:11644 DecayPeriod = 30 and :11648 SettlePeriod = 90. The tracker also writes TipsyDropAt and TipsyShots | X18-04 |
| :700-701 C5 | NPC drinks fire the same Drink event | Nothing fires it for NPCs | F6-26 |
| :719-720, :748 C6 | ReplaceWater's Fill reset is EatDrinks.jobDone | The ids never match | F1-03 |
| :739-749 C6 | FoodBus.trayForJob for SwapGrate and ReplaceWater | Life never calls it | F4-34 |
| :752-756 C7 | CHEF counts once per piece | It counts per lift | F1-06 |
| :761-762 C7 | "ProfileRules has no debit today; it needs a spill rule" | ProfileRules.luau:31 and :522-525 already have the Spill rule | X18-04 |
| :778-779 C8 | mayOrder for an Assigned table is `isMember` | Tables.luau:359-373, 482-499: orderOf also refuses a member seated at another grill table while their place is held | X18-03 |
| :780-786 C8 | The tablet device, Remotes.Tablet, and the tablet's attributes GrillKey, Place, Class, TableNumber, Screen | The device and remote aren't wired. FoodTablets.luau:12-15 also writes OrderLine | F1-10; X18-03 (OrderLine) |
| :787-793 C8 | Open anchors with tabletStand; SetDown ledges | No SetDown/DalbitSetDown anywhere. FoodDevices.tabletStand (:161) has no caller. Kit.tabletPlace writes no Class | F1-10 |
| :794 C8 | Open table menu via Kit.Food.Open.Menu | Kit.luau:12334-12341: Kit.Food.Open has no Menu key | X18-03 |
| (no section) | Brief 37's tools | Not documented anywhere in the file: Remotes.Tools/ToolsResult and their acts (ToolServer.luau:8-23); ServerStorage.DalbitCarried/DalbitDropped and Workspace.DalbitDrops; ToolAttr, Gear, ToolGrip, HeldFullSize/At (Kit.luau:11833-11881); StowFood (written at Emotes.server.luau:279, read at ToolServer.luau:304-305); FoodBus.collectEmpty (FoodBus.luau:83-87); HANDS FULL at Max 10 | X18-01 |

Checked and conforming:
- the C1 spot list (:510-514: Scrap, Bottle, Bowl, Stand, Ledge correctly "still to write");
- C1 occupancy and glow (:549-550);
- Tables/TabletPlace registry calls; ServiceLift (:94-104); FoodBus fields (:135-158);
- MenuServer.follow/keepMove; Toast and ToastDone (:190-193); Item 22 TableDetail; Eat.give (C3).

### studio/Workspace.README.lua, by section

| Contract | Claim | What the code does | Finding ID |
|---|---|---|---|
| §9 :1419-1420 | SkyCycle blends by the camera's height across the stair and lifts | The band reaches normal main-floor camera heights | F9-16 |
| §13 :1637 | Every grill's ember bed flickers | Lower-floor grill tables carry no tag | F13-06 |
| §14 :2365-2367 | MusicState is "the one reader of a music player's state for client and server" | No runtime require. ClubLifeMusic.luau:72-95 and DjGear.client.luau:293-294 read the attributes themselves | X18-07 |
| §14 :2492-2493 | ServerStorage.DalbitClub.Event says the club event is on | The house reads SkySync's Event | F4-14 |
| §14 :2674 | The booth never holds a fourth | The guest-set fallback can put a fourth there | F7-28 |
| §14 :2686 | GuestSetEnded fires | Nothing listens to it | F7-37 |
| §14 :2899 | "the 23 staff" | Kit.luau:8846-8908 lists 24 (recounted) | F4-54 |
| §15 :3356-3359 | HudText's face is GothamSSm Medium; sizes Chip 14, Label 12, Title 56, Message 18 | Kit.luau:243-244 uses Montserrat Medium; :378 adds ControlTextSize 24; HudText.luau:15 | X18-09 |
| §15 :3406-3407 | IsInGroup is asked once per player, and a failure is retried every 30 s | SkyStaff.luau:111-118, 134-137 uses IsInGroupAsync, retried every Staff.retry, and later requests ask again | X18-09 |
| §15 :3452-3453 | Each control has its own limit, "for MUSIC its zone" | Sky.server.luau:826-833 keys MUSIC by zone and verb | X18-09 |
| §15 :3647 vs §14 :2811 | The speed label shows "1.5×" (§15) and "1.5X" (§14) | DanceHudRules.luau:139-148 draws "1.5X", so the README contradicts itself | X18-09 |
| §15 :3656 | "an anim dance only" reports Playing | The default dances never put food away | F6-03 |
| §17 :3839-3840 | Rerun the clearance check, then build | Nothing fails on the checks or runs them | F13-19 |
| §17 :3863-3866 | KitPalette holds "the frozen swatches" | Not table.freeze'd | F12-05 |
| §17 :3869-3870 | Snapshot "proves two builds identical" | Attributes, tags and most non-part instances aren't hashed | F13-05 |
| §17 :4074 | "only literals are 0, +/-1, halving and doubling" | Stray literals remain | F13-09 |
| §17 item 7 | The BuildRoot fallback; the sun-corridor, plate-gap and taxi checks | The fallback the user said goes is still there; the gap check has no threshold; taxi clearance is measured on the wrong path | F13-14, F13-21, F13-18 |
| §22 :4733-4735 | The service car serves 150 and 151 | Kit.luau:7517 adds GARDEN (181), and §22's own :4991 says 181 too | X18-08 |
| §22 :4736-4740 | Server scripts: Lifts, Dispatch, LiftBuild, ServiceLift, LiftServer | 13 modules; LiftGeometry, LiftRules, LiftTypes, LiftBodies, LiftConfig, LiftParts and ServiceBuild are unlisted | X18-08 |
| §22 :4741-4749 | Client: LiftClient, Rumble and LiftGui ("the HUD's pure layout and glyphs' bars") | LiftGui.luau:4: "The HUD's own layout is LiftHudLayout's". Nine more client modules are unlisted | X18-08 |
| §22 :4939-4945 | The void net uses "the nearest live floor" | It uses the car's bank's floors (Lifts.luau:739) | X18-08 |
| §22 :5058-5064 | The list of offline lift tests | tests/ also holds liftbuild.luau, liftnames, liftread, liftrules and runtime.luau | X18-08 |
| §29 :5650-5652 | Stored value { v, music, ambience, effects, reduceMotion } | LeftHanded is also stored (SettingsRules.luau:126, 146-148; tests/settings.luau:124) | X18-09 |
| §29 :5697-5699 | "all six" edge discs | Seven (Kit.luau:226 plus :11400) | X18-09 (EdgeSlot's header: F6-11) |
| §30 :5876-5877, :6005-6006 | Player names show as typed | Against brief 36 answer 26 | F6-18 |
| §31 :6155-6157 | "The panel lists the table's open orders" | It lists the player's own tickets there (YOUR ORDERS) | X18-02 |
| §31 :6167-6170 | The list shows whole rows | It is sized in pre-card item rows | F2-16 |
| §31 :6210-6211 | HandServer makes and checks Tablet | Tablet is dead | F1-10 |
| §31 :6223-6225 | A head click eats, a phone taps itself, another diner is fed | All removed by brief 37 | F2-13 |
| §31 :6228-6230 | Food goes back when you stand; Eat owns HeldItem, HeldKind, SipAt and Held | Answer 76 says picked tools come along; CelebHeld also writes HeldKind | X18-02 |
| §31 :6230-6231 | The toast takes T, or LeftAlt and a click | LeftAlt is unreachable | F2-38 |
| §31 :6240-6242 | Water puts out a flare-up and thins the stew | douse and stewWater have no caller | F1-13 |
| §31 :6242-6243 | Burnt pieces and stems go in the scrap dish | No dish is laid | F1-17 |
| §31 (absent) | — | Not mentioned: the hotbar, HANDS FULL, drop and TAKE, respawn, Use/PutBack/Mix/Fold/Grill/Scrap, StowFood, kept meals | X18-02 |
| §31 :6261-6263 | Events: MealComplete, GiftDelivered, ToastDone, EatCall | Also Spill, Drink and Chaser (FoodMeals.luau:127-135; EatDrinkWorld.luau:51) | X18-02 |

Checked and conforming, per inventories:
- §20, §23 (13b); §28 (6b); §32 (6d);
- §31's Grills, Detail, Setting, Places and Moving paragraphs (1a/1b).

Not raised: the README has no section on the tipsy level machine (6d). Tipsy.luau's header is the current contract.

### Module headers, by system

| Header | Claim | What the code does | Finding ID |
|---|---|---|---|
| Food server: Setting.luau:28-30, 76-81, 82-83 | Moves, offers, the SWITCH limiter | Stale in three places | F1-26 |
| FoodMeals.luau:48-52 | CHEF counts once per piece | Counts per lift | F1-06 |
| FoodGrill.luau:220 | The entry goes to "whose plate it is on" | Goes to the taker's seat | F1-20 |
| FoodHooks.luau:135-137 | The CHECK re-press retries | Unreachable | F1-29 |
| FoodState.luau:2-19 | Writer list | Three or four writers | F1-34 |
| FoodState.luau:28-30 | A tablet record keeps "its note (FoodModels.note's)" | No note is written | F2-29 (another site) |
| Tables.luau:107-109, TableItems.luau:53-54, other food files | `Inst = any` because the offline luau-analyze has no Roblox definitions | The gate runs luau-lsp with them | F1-35, F1-64 |
| Eat.luau:24-25, 40-45, 55-57, 678 | NPC eat/feed/pour; onTablet | No callers | F1-41, F1-10 |
| HandServer.luau:10, 20, 226 | Stand-ins "until B4's land"; an NPC diner lookup | Dead; it looks in Players only | F1-10 |
| ToolActs.luau:19-20, ToolServer.luau:15, ToolIntent.luau:14 | Scrap into the scrap dish | No dish exists | F1-17 |
| FoodTray.luau:37-38 | The tray keeps its pieces | Stale | known (b2.md open item) |
| Food client: HandClient :41, :101; HandTarget :10-11; HandIntent :5-7; HandOutline | Head and mouth targeting | Dead | F2-13 |
| HandTools header | Pick-up clink the first time per Tool | Keyed by name | F2-12 |
| ToolAnimPlayer | Loaded once per Animator | Weak-keyed cache | F2-34 |
| HandScene | Fallback to the nearest table | Unbounded | F2-10 |
| DalbitFood/Scope | — | Duplicate of DalbitShared.Scope | F2-14 |
| MenuLayout header; Kit Card.PictureHeight | Whole rows | Pre-card rows | F2-16 |
| MenuGlyphs; MenuChrome.chip | Live-looking contracts | Dead | F2-44 |
| FoodClient :28-29 | LeftAlt toast | Unreachable | F2-38 |
| FoodPot :4-5, :23-24 | Bubbles the client animates | No animator | F2-26 |
| Stew :24 | ClearPot once | Not across encode | F2-27 |
| HotbarRingPath :2-3; Interact :22 | Test path; limiter signature | Stale | F2-46 |
| PlaceWorldText; FoodModels.note/setNote | Live API | Dead | F2-29 |
| TableItems header | The one writer | FoodLay:209 | F1-53 |
| Bars/profile: MoonRequests.luau:2-4 | One request per gap | Only exact repeats are dropped | F3-02 |
| StoreRetry header; Profile.server.luau:421-422 | Used by settings and profile; "tried again" | Unused; tried once | F12-02, F3-01 |
| Bars.server header | Tower "elsewhere" branch | Unreachable | F3-05 |
| Profile/Displays and player `.server` headers, "RunContext Legacy" | — | Correct per their meta.json | see Corrections |
| NPCs: LifeController header | Each step runs in a pcall | Half the pass runs outside one | F4-13 |
| Life.server :92, :98 | Event folder attribute; count "written each pass" | Reads SkySync; written on change | F4-14, F4-53 |
| LifeState; LifeLinks; dropLate; LifeWarm; Machine.handle | Writers; "nil where absent"; "stand where they are" | Several writers; hard-required; the walks continue | F4-18, F4-20, F4-15, F4-53 |
| SeatPrompts.server :6, :42; SeatPrompt :2-3; Claims | Who writes Claims | Wrong | F4-26 |
| Staff.luau:9-13; Kitchen header (drop) | The bill drop; the batch | Wrong | F4-31, F4-03 |
| HouseLooks :8-9; NpcWalk :120-122, :154 | Uniforms; ray budget | Stale | F4-55 |
| Celeb: CelebRuntime :630-631 | The party waits for the club to give the body back | It doesn't wait | F4-44 |
| CelebRules press; 6b2 interfaces 9 (Card_); CelebRuntime visit key | — | Diverges | F5-04, F5-06, F5-08 |
| Player: EdgeSlot :2-5, HudLines :108, EdgeDisc :116-118 | Six discs; CanvasGroup; look via HudLook | Stale | F6-11 |
| LoadingScreen; Settings.server "unsaved for the next" | — | Diverges | F6-08, F6-09 |
| SprintNames, EmoteNames, SeatPoseNames | Their users | Wrong | F6-17 |
| TipsyTracker :19-20, TipsyLook :7-8, Tipsy :37-38 | NPCs drink | Nothing fires for NPCs | F6-26 |
| Updraft.client.luau:24 | "LocalScript" | A Script with RunContext Client | F6-35 (only this part stands) |
| DancePlay.luau:26, :99 | "DancePlay.label … is its label text ("1.5×")" | Only tests call it; the panel uses DanceHudRules.timesText | X18-13 |
| Club: ClubLifeTrip; GuestSet/ClubLifeGuest | Booth repair; GuestSetEnded | — | F7-01, F7-37 |
| RaveRig :22-23, HaloShow, ClubBlastsWire, GlassHold; RaveRig :49; ClubNames :18-20 | — | Stale | F7-39, F7-13, F7-14 |
| DjGear :3; DjPlan (FNV-1a); DanceBounce; DanceHud :2 and DanceHudDance :2 ("README section 17"); ClubNames | — | Diverge | F7-22, F7-41, F7-32, F7-42, F7-27 |
| Lifts: LiftBuild :5-7, Lifts :900-901, Dispatch :33-36; LiftParts :556 | — | Stale | F8-07, F8-06 |
| LiftHud :20-26; LiftNames :22 | — | Dead paths and names | F8-08, F8-11 |
| Sky and shared: Banner.client; PanelWidth | — | — | F9-02, F9-06 |
| StoreRetry, PathFind, Limiter; DalbitShared/HudLayout :23-24; KitPalette :3; CityLights | Users; frozen; weak keys | — | F12-02, F12-03, F12-05, F9-20 |
| Sound and streets: Footsteps :65; StreetStream :6-8 / Streets.server :13-18; Streets.server :57, :356-358; StreetSignal :3; StreetAmbience :14; Playlists | — | — | F10-01, F11-02, F11-05, F11-03, F11-04, F10-07, F10-02 |
| MusicState.luau:5 | "on a client it is there only while streamed in" | The playlist players are non-spatial children of a Default-mode model (10s; Likely) | X18-07 |
| Build/context: Ambient.client :89-90, :428-429; ClubRig :29; Build5o :14-16 | — | — | F13-03, F13-01, F13-32 |
| Build/init.luau:10 | "Mirror of studio/build/Build.luau" | That file doesn't exist; this one is Build/init.luau | X18-13 |
| export_luau.py header; npc_approaches.py:72 ("not on main yet") | — | — | F13-33; X18-13 |
| Gates: run_suites.py:2; code_quality_test.py:4, :46-48; screen_text_test.py:4 | — | — | F14-17, F14-09, F14-03, F14-06 |

### Kit comments (studio/build/Kit.luau)

| Contract | Claim | What the code does | Finding ID |
|---|---|---|---|
| :1372-1373 | "SkyPanel names `attribute` and `remote` too (it can't require Kit)" | SkyPanel.client.luau:65 requires Kit; :58 and :68 read Panel.StaffAttribute and Panel.Remote (Kit.luau:7676-7677) | X18-11 |
| :1384-1385 | Staff.gap applies per control, "for MUSIC its zone" | Keyed by zone and verb (Sky.server.luau:830-833) | X18-11 |
| :6481-6489 | The pair comment | Says nothing of line of sight | F6-02 |
| :7609-7610 | LiftBuild stamps a landing display "Hall<Ways[dir]>" | LiftBuild.luau:439-441 writes one Halls list | X18-11 |
| :8381-8384, :8405-8406 | Read from Kit.Celeb.Held / Kit.Food.Setting "once 6b2 / 6b1 is on main" | Both are on main; the copies remain | X18-11 |
| :9457-9463 | ArriveLimit: "each at its longest" | Lifts wait twice | F4-05 |
| :10335 | Bubble parts the client animates | No animator | F2-26 |
| :10478-10480 | The TabletNote over the rows (FoodModels.note) | No note is written | F2-29 |
| :11134-11139 | Set into Kit.Food.Tipsy "without replacing it" | :11613 replaces the table, and :11726-11727 define the names again | X18-11 |
| :12739 | "interfaces.md on b2-food" | It is on main | X18-11 |
| :12745-12747 | The star prompts "never fight" other prompts | Their keys clash | F5-12 (Stack "default look": known S2) |
| :827 | The taxi routes keep 300 from the plate | False on the flown path | F13-18 |
| Card.PictureHeight; Kit.Npc.JobCooldown | — | — | F2-16; F4-04 |

### docs/ops/rules.md, gates.md, plan.md citations

| Contract | Claim | What the code does | Finding ID |
|---|---|---|---|
| rules.md:162 | `Hand.luau:172-184` | Hand.REMOTE is at :179-191 | X18-10 |
| rules.md:165 | `HandServer.luau:87-98` | remote() is at :110-121 | X18-10 |
| rules.md:173-174 | `Sky.server.luau:1105-1123`, checks in the order type, ok, gap, staff, refused | The file is 1,007 lines. The handler is at :932-974 and checks staff at :941 before the gap at :953; refused is checked at apply (:901) | X18-10 |
| rules.md:179 | `Lifts.luau:1487-1522` | Lifts.service is at :1209 (typed) | X18-10 |
| rules.md:184 | `FoodWire.luau:42-48` (DrinkDeps) | :71 | X18-10 |
| rules.md:205 | `LifeCelebParty.luau:64` uses the typeof form | The typeof alias is at :76 | X18-10 |
| rules.md:213 | `Food.server.luau:102-110` (FoodState.new) | :161 | X18-10 |
| gates.md:67 | A missing tool: `brew install luau selene stylua` | The gate checks luau-lsp, rojo, selene and stylua (code_quality_test.py:641-643) | X18-05 |
| gates.md:77-79 | `--allow-raise` "only with the director's yes" | CLAUDE.md:63 and :68, rules.md:122 and :127 and code_quality_test.py:64-65 all say only the user may accept a raise | X18-05 |
| gates.md:180-184 | Snapshot's blind spots | The list is incomplete | F13-05 |
| plan.md: the solid exemption; "cmp to prove unchanged" | — | — | F13-23, F13-25 |

### CLAUDE.md

| Contract | Claim | What the code does | Finding ID |
|---|---|---|---|
| :57 | "The code-quality gate enforces it" | It enforces a narrow subset | F14-01, F14-02 |
| :79-80 | "Per file, the gate runs luau-lsp analyze …" | It runs batches (code_quality_test.py:28-31) | X18-05 |
| :113 | "Data and build (Edit time; never run at server start)" | Sky.server.luau:184 requires the Context constructor at start | X18-06 |
| :138 | The food contract is interfaces.md | It has no brief 37 section | X18-01 |

### Builder and handoff state files

| Contract | Claim | What the code does | Finding ID |
|---|---|---|---|
| b2.md:32 | "Scrap" is among the features live on main | Unreachable | F1-17 |
| b1.md:353 | Kit.Seats.BodyFolders is unread at runtime | Read through Kit.Npc.BodyFolders and Kit.ClubLife.BodyFolders (Kit.luau:9757-9758; CastFilter.luau:110) | X18-12 |
| b5.md:33 | LiftDisplays' `seen` stays a weak cache | Strong, and dropped on leave (LiftDisplays.luau:270-274) | X18-12 |
| b5.md:121-122 | "Sky.server.luau:133 reads Context.Finish.NightGlow" | SkyValues.luau:180 reads it | X18-06 |
| b6.md:148 | build_anims reads Kit on the old path | anims/sources.py:10 uses kit_source.kit_text | X18-12 |
| DIRECTOR-HANDOFF.md:100 | Brief 22 item 47 is an unassigned bug | CounterSeats numbers the counter (Setting.luau:117, 905-912) | X18-12 |
| DIRECTOR-HANDOFF.md:116-118 | Baseline totals (0 of 235 strict, 1,294 literals, 4,978 analyze diagnostics) | Today's baseline per the 14 inventory: 563 of 658 strict, 308 literals, 85 diagnostics | X18-05 |

## Findings

### X18-01  interfaces.md, the food system's named contract, never documents brief 37's tools, and its held-state sections still describe the pre-tool hand
- Severity: Medium
- Angle: Design
- Confidence: Confirmed
- Where: docs/detail-notes/6b/interfaces.md:170-201 (Remotes, Held items), :203-207 (Events), :546 (C1 targets), :597, :602 (C2 checks), :641, :648-653, :662-663 (C3). Code it should describe:
  - studio/services/ReplicatedStorage/DalbitFood/ToolNames.luau:67-76;
  - studio/services/ServerScriptService/DalbitFood/ToolServer.luau:8-23, 128-129, 304-305;
  - studio/build/Kit.luau:11833-11881;
  - studio/player/Emotes.server.luau:279;
  - studio/npc/FoodBus.luau:83-87;
  - FoodMeals.luau:19-24, 170-176;
  - studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau:52-53;
  - DalbitBars/Bars.server.luau:284.
- Scenario: CLAUDE.md:138 and README §31 (:6018-6019) name this file as the contract that every food builder and peer system builds against. A maintainer or a peer system (b1's NPCs, Celeb, Bars, Emotes, Profile) reading it would find the following.
  - **No section for the brief 37 protocol.** Missing are:
    - Remotes.Tools (seq, act: Use, PutBack, Grill, Scrap, Fold, Mix, Equip, Drop), its gaps and access checks, and Remotes.ToolsResult;
    - ServerStorage.DalbitCarried and DalbitDropped, and Workspace.DalbitDrops;
    - the Tool attributes (ToolItem, ToolKind, ToolBitesLeft/Total, ToolFill, ToolEmpty, ToolMealKey, Gear, ToolGrip, HeldFullSize/At);
    - the cross-system StowFood attribute, which Emotes.server writes and ToolServer obeys;
    - FoodBus.collectEmpty, which Life's servers call;
    - HANDS FULL at Kit.Food.Tools.Max.
  - **Held items (:196-199)** says HeldKind is Glass/Bottle/Food/Card and "food is a pair of chopsticks and a morsel". The code uses Hand.ITEM kinds, a per-item utensil and a Tool's copy.
  - **C1 :546 and C2 :597/:602** still list the head as an eat/feed target and Feed as a table act.
  - **C3 :648-653** makes each bite "the Hand remote's Eat or Feed, or the Act remote's bite". In the code a bite is the tool's Use.
  - **C3 :662** says "Standing: food goes back to HeldFrom (Return)". Brief 37 answer 76 says "only picked tools come along".
  - **C3 :641** names Eat "the one writer" of HeldItem/HeldKind. CelebHeld writes both for photocards and for NPCs' tower coupes, and :200-201 names only the photocard.
  - **Events :204-206** gives MealComplete as (items, bites, checked), fired as the sitting ends. The code adds `chef` and `left`, and holds the event while a tool from the meal is carried (answers 79-80). ProfileRules reads `left` (ProfileRules.luau:482).

  Someone extending the food protocol from this document would add to Remotes.Hand or Act, the two paths brief 37 retired. F1-04 shows the Act path is still an exploit surface. They would not learn that the Tools remote, its acts or its limits exist.
- Evidence: the contract, interfaces.md:662:
  ```
  - Standing: food goes back to HeldFrom (Return); a drink stays held anywhere, so ECLIPSE's dance reads `HeldKind` in
  ```
  The code, ToolServer.luau:129 and Eat.luau:167:
  ```
  	local tools, result = remote(ToolNames.REMOTE.Tools), remote(ToolNames.REMOTE.ToolsResult)
  -- EatDrinks'; Dip and Wrap EatFood's. Eat and Feed have no row (brief 37 answers 7, 8): a bite is the tool's Use. A
  ```
  A grep of interfaces.md for "ToolsResult", "Carried", "StowFood" or "hotbar" finds nothing.
- Fix direction: Add a C9 "Tools" section covering the remotes, acts and checks, the folders, the attributes, StowFood's writer and reader, collectEmpty and kept meals. Rewrite Held items, C1's targets, C2's act list and C3 (writers, bites, standing) to brief 37, and mark Act and Grill legacy until they go.
- Related: F1-04, F1-11, F1-14, F1-41, F2-36, F2-13, F1-10 (the code halves); 1d and 2a handoff notes; pass 16 (the HeldKind writers).

### X18-02  README §31 FOOD LOOP describes the hand-and-head loop brief 37 replaced; food tools are never mentioned
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/Workspace.README.lua:6016-6263 (whole section), :6155-6157, :6228-6230, :6261-6263
- Scenario: §31 is the README's whole food section, and it points readers to interfaces.md. In 248 lines it never mentions food tools, the hotbar, HANDS FULL (10), dropping and TAKE, tools kept through a respawn, Use/PutBack/Mix/Fold/Grill/Scrap, the StowFood hand-off with emotes and dances, or kept meals. The only "Tool" hits are the ToolRest. The rest of the "Eating" paragraph (F2-13 already covers the head click and feeding) has two more stale claims:
  - it says food goes back to the table when you stand, but answer 76 says picked tools come along;
  - it says Eat owns HeldItem, HeldKind and SipAt, but CelebHeld also writes HeldKind.

  "The panel lists the table's open orders" is also wrong: the panel lists the player's own tickets there (YOUR ORDERS). Events leaves out Spill, Drink and Chaser.
- Evidence: README:6228-6229 against brief 37 answer 76 (docs/prompts/37-food-tools.md:163):
  ```
               folds into a wrap. Food goes back to the table when you stand;
               a drink stays in your hand (Eat on the server owns HeldItem,
  76. **Standing up:** food left on the table's spots stays there; only picked tools come along.
  ```
- Fix direction: Add a "Tools" paragraph to §31 from brief 37 and ToolServer's header. Replace "Eating" with the tool's Use, and list every ServerStorage.DalbitFood event.
- Related: F2-13 (:6223-6225), F2-38 (:6230-6231), F1-13 (:6240-6242), F2-16 (:6167-6170), F1-10 (:6210-6211), X18-01, F1-17.

### X18-03  interfaces.md's order-cap and table-access rules contradict item 46, Tables.mayOrder and Kit
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: docs/detail-notes/6b/interfaces.md:109-124, :778-779, :781-783, :794-796; FoodMeals.luau:285-328; Tables.luau:359-373, 482-499; FoodTablets.luau:12-15; Kit.luau:12334-12341
- Scenario:
  - **Caps.** "Open items and the order caps" (:110-117) says an item is open "until its tray is delivered … a delivered ticket frees its items", that gifts are not counted, and that `seated` is the occupied seats. The same file's item 46 (:795-796) says delivery doesn't free an item. FoodMeals.openAt adds every delivered entry not yet finished (TableHolds over Tables/<key>, gifts included) and counts an Open table as Kit.Food.Open.CapDiners diners. A maintainer tuning the caps from :109-124 has the wrong model; this counting is the gap F1-02's gift flood uses.
  - **mayOrder.** C8 :778 says mayOrder for an Assigned table is `isMember`. Tables.mayOrder also refuses a member seated at another grill table while their place is held there (orderOf, the lost-orders fix). The Tables header says so; interfaces.md doesn't.
  - **Tablet attributes.** C8 :781-783 lists the tablet's attributes without OrderLine, which FoodTablets writes and TabletScreenClient draws.
  - **Open table menu.** C8 :794 promises an Open-table menu via `Kit.Food.Open.Menu`. That key doesn't exist, and nothing filters GRILL and SETS.
- Evidence: interfaces.md:112, :795-796 and FoodMeals.luau:309:
  ```
    its share of its order's basket (FoodRules.basketOf), and a delivered ticket frees its items. `player` is the
  - Item 46 (B): the limits count what the table holds: an item counts from its order until it's eaten, emptied or
    cleared. Delivery doesn't free it. An emptied plate or glass frees it before a server takes it.
  		local mine = openItems(player, key) + heldMine
  ```
- Fix direction: Rewrite the caps section to item 46's rule, copy Tables.mayOrder's rule into C8, add OrderLine, and mark the Open-table menu as not built.
- Related: F1-02, F1-10 (C8's device and prompts), F2-29 (:422's tablet note).

### X18-04  interfaces.md's module listings and values have drifted: MenuLayout, the order bar, Grill.ATTR, Tables.plane, Order, SeatServe, the tipsy decay and C7's spill rule
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: docs/detail-notes/6b/interfaces.md:3, :12, :21-30, :44, :171-172, :179, :457-458, :482-484, :697-699, :761-762
- Scenario: A peer coding against these listings calls functions and reads fields that don't exist, or uses the wrong numbers.
  - **MenuLayout (:21-30).** The file gives new(V, measure) with sendW, buttonW, countW, groupW, textX, textW, toW, targetW, counterW, barH, ordersBoxH, chipWidth, orderW(join), name(name, tag) and title(giftsOn, where). None of these exist. The real signature is `new(V, measure, trackH, cardH)` (MenuLayout.luau:85; fields :53-66).
  - **Order bar (:179).** "ORDER, CHECK, then JOIN … ORDER takes the rest" is wrong: ORDER spans the bar, and CHECK and JOIN sit in halves under it (OrderBar.luau:6-7).
  - **Grill.ATTR (:12).** The file lists eight names. Grill.luau:92-122 has 17 piece attributes and 8 grill attributes.
  - **Tables.plane (:44).** The file gives CFrame and radius. It returns four values (Tables.luau:319-329).
  - **Order (:171-172).** The file gives Order as (key, basket). It also carries the client's seq, and the server answers on Order with (seq, taken) (MenuServer.luau:11-15).
  - **SeatServe (:457-458).** The file says the first glass is handed over "through Eat.pick". A player gets it through Eat.handPick, as a Tool (SeatServe.luau:215-221).
  - **C5 decay (:699).** "Each 180 s without a drink drops a level" is wrong. DecayPeriod is 30 (the user: "one level wears off in 30 s"), and shots below TIPSY settle after SettlePeriod 90. C5 also leaves out the tracker's TipsyDropAt and TipsyShots.
  - **C7 spill rule (:761-762).** "ProfileRules has no debit today" is stale: ProfileRules.luau:31 and :522-525 have the Spill rule.
  - **Kit.TabletPlaces (:482-484).** The file calls it "the duplicate to drop at the merge"; it is already gone.
  - **Header (:3).** It still says the file was never merged to main.
- Evidence: interfaces.md:699 against Kit.luau:11644, and interfaces.md:22 against MenuLayout.luau:85:
  ```
    Each 180 s without a drink drops a level.
  	DecayPeriod = 30,
    ReferenceHeight. new(V, measure(text, "Chip" | "Label")) -> the panel's boxes (innerW, rowW, cellW, sendW, buttonW,
  function MenuLayout.new(V: any, measure: Measure, trackH: (rows: number) -> number, cardH: number): Layout
  ```
- Fix direction: Replace these listings with pointers to the module headers, which are current (MenuLayout, OrderBar, Tables, SeatServe, Tipsy), or regenerate them from the headers.
- Related: 2b handoff (MenuLayout, order bar); F2-29.

### X18-05  The gate docs disagree with the gate: gates.md lets the director approve --allow-raise and names the wrong tools; CLAUDE.md still says the analyze runs per file
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: docs/ops/gates.md:66-67, :77-79; CLAUDE.md:63, :68, :79-80; docs/ops/rules.md:122, :127; studio/gates/tests/code_quality_test.py:28-31, :64-65, :641-643, :646-651; docs/DIRECTOR-HANDOFF.md:116-118
- Scenario:
  - **--allow-raise.** gates.md, the gate's procedure page, says `--allow-raise` may be used "with the director's yes". CLAUDE.md :63 lists running `--allow-raise` as gate tampering, and CLAUDE.md :68, rules.md :127, the gate's own header and its TAMPER_RULE all say only the user can accept a raise. A director following gates.md breaks the user's rule and trips the gate's tamper warning.
  - **Install line.** gates.md:67 tells a missing-tool failure to run `brew install luau selene stylua`. The gate checks luau-lsp, rojo, selene and stylua, and CLAUDE.md says luau-lsp has no Homebrew formula.
  - **Per file.** CLAUDE.md:79-80 says luau-lsp runs per file; it runs in batches.
  - **Baselines.** DIRECTOR-HANDOFF:116-118's baseline totals are the bef91b48 numbers. Per the 14 inventory, today's are 563 of 658 strict, 308 literals and 85 diagnostics.
- Evidence: gates.md:77-79 against code_quality_test.py:64-65:
  ```
  rose keeps its old value and fails. `--allow-raise` (with `--rebaseline` only)
  records a rise, and a new file that isn't strict; use it only with the
  director's yes. Regenerate `roblox.yml` (`selene generate-roblox-std`) only in
  --allow-raise (only with --rebaseline) records the tree as it is, raises and non-strict new files included. Only the
  user may accept a raise (CLAUDE.md "Gate tampering is forbidden"), so every run with it prints a GATE TAMPERING
  ```
- Fix direction: Make gates.md say only the user accepts a raise, list the four tools, and drop the per-file wording and the stale totals.
- Related: F14-04 (the gate trusts --allow-raise), F14-01, F14-02 (CLAUDE.md:57).

### X18-06  CLAUDE.md says studio/build and studio/context never run at server start, but the sky's server requires the Edit-time Context constructor
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: CLAUDE.md:113; studio/sky/Sky.server.luau:182-184; studio/context/Context.luau:6-10; docs/builders/b5.md:121-122
- Scenario: The architecture map heads studio/build and studio/context "Edit time; never run at server start", and REVIEW_INSTRUCTIONS repeats this ("an Edit-time bug costs a rebuild"). But Sky.server requires ServerStorage.DalbitContext.Context at start, and Context's top level requires BuildRoot, Kit, ContextPlan, CityScreens and the 4,500-line DistrictPlan. A builder who treats Context, CityScreens or DistrictPlan as Edit-time-only code can break them and stop the live sky: the clock, the weather and the STAFF panel. The pure plan modules are also runtime data for Profile, Bars, Streets, Weather and the updraft (13b).
- Evidence: CLAUDE.md:113, Sky.server.luau:184, Context.luau:10:
  ```
  **Data and build (Edit time; never run at server start):**
  local Context = require(DalbitContext:WaitForChild(O.Context)) :: ContextApi
  local DP = require(script.Parent.DistrictPlan) -- the ground district: the players' reach on the tower bases
  ```
- Fix direction: State which build and context modules are runtime data (Kit, Plan, the plans) and which are constructors. The code fix, moving NightGlow into the build's values, is b5.md next step 1; that entry's "Sky.server.luau:133" citation is also stale (the read is SkyValues.luau:180).
- Related: b5.md next step 1 (the known code half); 13b handoff 1.

### X18-07  README §14 calls MusicState "the one reader" of a playlist player's state; nothing at run time reads through it
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/Workspace.README.lua:2365-2367; studio/sound/client/MusicState.luau:1-5. Readers that bypass it: studio/club/ClubLifeMusic.luau:72-95, studio/club/client/DjGear.client.luau:293-294, and DanceTempo and DancePlay (10s).
- Scenario: A maintainer changing the format of Track, TrackStart, PausedAt or NextStart would trust the README and update MusicState. That would break the four readers that parse the attributes themselves; ClubLifeMusic even uses its own copies of the names and a `(p :: Sound)` cast. MusicState has no runtime require: grep finds only Playlists' comment and SoundNames. Its header's "on a client it is there only while streamed in" is also likely wrong, because the playlist players are non-spatial children of a Default-mode model (10s; Likely).
- Evidence: README:2365-2367 and ClubLifeMusic.luau:80:
  ```
          and resume arithmetic MusicSync and Playlists share), MusicState
          (ModuleScript: the one reader of a music player's state for client
          and server: read, watch by Zone, changed), SoundNames,
  	local track, trackStart = p:GetAttribute(N.Music.Track), p:GetAttribute(N.Music.TrackStart)
  ```
- Fix direction: Call MusicState the planned reader (architecture T3, b4 step 3 ClubMusic) until the readers move to it. 10s treated the migration as planned; the present-tense contract is what misleads.
- Related: 10s inventory (Contracts; Handoff ClubLifeMusic.luau:72-95).

### X18-08  README §22's Scripts, service-floor and Gates lines describe the lift system before its split and before the Sky Garden stop
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/Workspace.README.lua:4733-4735, 4736-4750, 4939-4945, 5058-5064; studio/lifts/, studio/lifts/client/, studio/lifts/tests/; studio/build/Kit.luau:7517
- Scenario:
  - **Service floors.** The section's opening says the service car serves 150 and 151. Kit.Lifts.Service.Floors adds GARDEN (181), and the section's own "Service lift" entry (:4991) says 181 too.
  - **Server scripts.** "Scripts" lists five server modules, but there are 13: LiftGeometry, LiftRules, LiftTypes, LiftBodies, LiftConfig, LiftParts and ServiceBuild are unlisted.
  - **Client scripts.** It lists three client modules and calls LiftGui "the HUD's pure layout and glyphs' bars". The HUD layout is LiftHudLayout's, the bars became the arrow, and LiftWorld, LiftRead, LiftDoors, LiftDisplays, LiftHud, LiftPrompts, LiftRide, LiftLoad and LiftNames aren't named.
  - **Tests.** "Gates" leaves out liftbuild.luau, liftnames, liftread, liftrules and runtime.luau.
  - **Void net (Nit).** "Nearest live floor" is really the nearest of the car's bank's floors (Lifts.luau:739).
- Evidence: README:4745-4746 against LiftGui.luau:4:
  ```
                  settle) and LiftGui (the HUD's pure layout and glyphs'
                  bars, the one lift arrow (LiftGui.triangle and draw) and
  -- (studio/lifts/tests/hud.luau) measures it. The HUD's own layout is LiftHudLayout's. Three parts:
  ```
- Fix direction: List the modules by role, take the service floors from Kit.Lifts.Service.Floors, and list the test files.
- Related: F8-07; 8a and 8b handoffs.

### X18-09  README §15 and §29 give the wrong HUD font, settings store and disc count, and contradict the code on the staff MUSIC limit and the dance speed label
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/Workspace.README.lua:3356-3359, 3406-3407, 3452-3453, 3647 (against 2811), 5650-5652, 5697-5699; studio/build/Kit.luau:226, 243-244, 372-378, 1384-1385, 11400; studio/sky/Sky.server.luau:826-833; studio/sky/SkyStaff.luau:111-118, 134-137; studio/club/client/DanceHudRules.luau:139-148; studio/player/client/SettingsRules.luau:126, 146-148
- Scenario:
  - **Font (:3356-3359).** The README gives HudText's font as GothamSSm Medium with four sizes. HudFont is Montserrat Medium, and Control 24 is a fifth size.
  - **MUSIC limit (:3452-3453).** The README says MUSIC's limit is per zone. The server keys it by zone and verb, so a zone's PLAY and SKIP never wait on each other.
  - **Staff check (:3406-3407).** The README says the staff check is "Player:IsInGroup once per player". The code uses IsInGroupAsync, retries every Staff.retry, and asks again on later requests after a failure (minor).
  - **Speed label (:3647).** §15 says the label shows "1.5×". The panel shows "1.5X", as §14 :2811 says, so the README contradicts itself. Only tests call DancePlay.label, the "×" maker.
  - **Settings store (:5651-5652).** The stored value omits leftHanded and Setting_LeftHanded.
  - **Discs (:5697-5699).** "All six" discs: there are seven.
- Evidence: README:3356 and :3359 against Kit.luau:243-244:
  ```
  HudText.luau): the label font (the sign type's family, GothamSSm Medium),
  sizes (Chip 14, Label 12, Title 56, Message 18), in one of its text
  Kit.Display.HudFont = "rbxasset://fonts/families/Montserrat.json"
  Kit.Display.HudFontWeight = "Medium"
  ```
- Fix direction: Take the font, sizes, toggles and disc list from Kit.Display and Kit.Settings. State MUSIC's limit key as zone and verb (in Kit.luau:1384-1385 too), and pick one label text.
- Related: F6-11 (EdgeSlot header); F6-03 (§15 :3656); 6a, 9a and 7c handoffs.

### X18-10  rules.md's architecture patterns cite line ranges that have moved; the sky handler cited as the model lies past the end of its file and checks in a different order
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: docs/ops/rules.md:162, 165, 173-174, 179, 184, 205, 213; studio/sky/Sky.server.luau:901, 932-974
- Scenario: P1-P6 are the "model to copy" for new code, each pinned to a file and line range. Seven pins are wrong:
  - Hand.luau:172-184 → 179-191;
  - HandServer.luau:87-98 → 110-121;
  - Lifts.luau:1487-1522 → Lifts.service at 1209;
  - FoodWire.luau:42-48 → DrinkDeps at 71;
  - LifeCelebParty.luau:64 → 76;
  - Food.server.luau:102-110 → FoodState.new at 161;
  - Sky.server.luau:1105-1123 (P3's handler shape) → the handler at 932-974.

  The P3 pin lies past the end of the 1,007-line file. The handler there checks the type, `target.ok`, staff (:941) and then the per-control gap (:953), with `StaffRules.refused` at apply time (:901). P3 describes the order as "type check, target.ok, gap, staff, StaffRules.refused". A builder copying P3 copies an order the cited model doesn't use.
- Evidence: rules.md:173 against Sky.server.luau:941 and :953:
  ```
  The handler shape is the sky's request entry (`Sky.server.luau:1105-1123`: type check, `target.ok`, gap, staff,
  	if read == nil or mark(player) ~= true then
  	local applyNow, wait, control = StaffRules.press(controls[key], now, A.Staff.gap, read)
  ```
- Fix direction: Cite by function (Lifts.service, Sky.server's request handler) instead of by line range, and restate P3's order to match the code (or change the code).
- Related: 8a and 9a handoffs; F9-13 (the model's own parse-before-staff order).

### X18-11  Kit comments describe code that changed: SkyPanel's reads, MUSIC's limit key, the landing displays' Halls, "once on main" copies, the tablet note, and Tipsy's merge
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/build/Kit.luau:1372-1373, 1384-1385, 7609-7610, 8381-8384, 8405-8406, 10478-10480, 11134-11139, 12739
- Scenario:
  - **SkyPanel (:1372-1373).** "SkyPanel names attribute and remote too (it can't require Kit)": SkyPanel requires Kit (SkyPanel.client.luau:65) and reads both from the Panel configuration (:58, :68).
  - **MUSIC limit (:1384-1385).** "For MUSIC its zone": the key is zone and verb.
  - **Halls (:7609-7610).** A landing display is said to be stamped "Hall<Ways[dir]>". LiftBuild writes one Halls list (LiftBuild.luau:439-441).
  - **"Once on main" (:8381-8384, :8405-8406).** Two values are to be "read from Kit.Celeb.Held / Kit.Food.Setting once 6b2 / 6b1 is on main". Both are on main, and the copies remain.
  - **Tablet note (:10478-10480).** The comment describes a note "over the faint rows (FoodModels.note)". No note is written (F2-29).
  - **Tipsy (:11134-11139).** The block says "Set into Kit.Food.Tipsy … without replacing it", but the table literal at :11613 replaces it and defines DrinkEvent and ChaserEvent again (:11726-11727). An edit to the first pair is silently lost.
  - **Branch (:12739).** It cites "interfaces.md on b2-food".
- Evidence: Kit.luau:11135, 11613, 11726:
  ```
  -- Set into Kit.Food.Tipsy (b1's table, its rules and names) without replacing it, whichever is defined first
  Kit.Food.Tipsy = {
  	DrinkEvent = "Drink",
  ```
- Fix direction: Drop the :11134-11139 block (or move the names into the literal), read Kit.Celeb.Held and Kit.Food.Setting instead of the copies, and correct the comments.
- Related: 9a, 8b and 6d handoffs; F2-29; X18-09.

### X18-12  Builder and handoff state files list fixed items as open, and open bugs that the code has fixed
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: docs/builders/b1.md:353; docs/builders/b5.md:33; docs/builders/b6.md:148; docs/DIRECTOR-HANDOFF.md:100
- Scenario: These files are the known-items lists that reviewers and new builders start from.
  - **b1.md.** "Kit.Seats.BodyFolders [is] unread at runtime … Remove them": it is read through Kit.Npc.BodyFolders and Kit.ClubLife.BodyFolders (CastFilter.luau:110), so removing it would break the walkers' casts.
  - **b5.md.** It says LiftDisplays' `seen` "stays a weak cache"; it is strong and dropped on leave (LiftDisplays.luau:270-274).
  - **b6.md.** It lists build_anims as reading Kit on the old path; anims/sources.py:10 uses kit_source.kit_text.
  - **DIRECTOR-HANDOFF.** It lists brief 22 item 47 as an unassigned bug; CounterSeats numbers the counter across (Setting.luau:117, 905-912).
- Evidence: b1.md:353, Kit.luau:9757, CastFilter.luau:110:
  ```
  - `Kit.Seats.ClientAttribute` and `Kit.Seats.BodyFolders` are unread at runtime after NpcNames. Remove them at b6's turn.
  Kit.Npc.BodyFolders = Kit.Seats.BodyFolders
  	local names: { string }? = cfg.BodyFolders
  ```
- Fix direction: Update the four entries. b2.md:32's "Scrap" is F1-17, and the stale baseline totals are X18-05.
- Related: 4d, 8a, 8b, 13c and 1a notes.

### X18-13  Small stale header lines that no system finding covers
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/build/Build/init.luau:10; studio/player/client/DancePlay.luau:26, 99-102; plans/npc_approaches.py:72
- Scenario:
  - **Build/init.luau.** The header names its mirror as `studio/build/Build.luau`, which doesn't exist; the module is `Build/init.luau`. A mechanical sweep of all 585 "Mirror of" lines found only this one wrong.
  - **DancePlay.label.** The header calls it the speed label's text ("1.5×"), but only tests/dance.luau calls it. The panel draws "1.5X" through DanceHudRules.timesText.
  - **npc_approaches.py.** It still says the 5c3 layout is "not on main yet".
- Evidence: Build/init.luau:10 and DancePlay.luau:26:
  ```
  -- Mirror of studio/build/Build.luau in the project folder; the child modules are
  -- SpeedDefault) and no steps. DancePlay.label(value) is its label text ("1.5×").
  ```
- Fix direction: Fix the path and comments, and retire DancePlay.label with its test, or point it at timesText.
- Related: X18-09; 7c and 13c inventories.

## Corrections to system findings

- **F3-10 (the "RunContext Legacy" aside), F6-11 (the third bullet, Settings.server.luau:15) and F6-35 (TipsyTracker.server.luau:23, Updraft.server.luau:22):** these headers are correct. Each script has a sibling meta file that sets the property:
  - studio/services/ServerScriptService/DalbitProfile/Profile.meta.json and Displays.meta.json;
  - studio/player/Settings.meta.json, TipsyTracker.meta.json and Updraft.meta.json;
  - Emotes, Events, Moon, PhotoMode and Sprint, likewise.

  Each contains `{"properties": {"RunContext": "Legacy", "Disabled": false}}`, so Rojo emits these Scripts with RunContext Legacy. 9b reached the same verdict for Display.server and Display.meta.json. That Rojo applies a meta file's RunContext is tool behaviour (Likely); the meta files themselves were read directly. These parts stand:
  - F6-35's Updraft.client.luau:24: "LocalScript" is wrong, since client/Updraft.meta.json makes it a Script with RunContext Client;
  - F6-11's other three bullets;
  - F3-10's main point (not strict, literal names).

  6a's handoff note calling Display.server.luau:7 wrong is also mistaken.
- **Inventory note, not a finding:** 1b's "C8 'mayOrderAt is Tables.mayOrder' conforms" is right about the hook wiring, but C8's Assigned rule is stale (X18-03).

## Coverage

**Verified directly in the code (Read, or `grep -n`/`sed -n` with line numbers):**
- **interfaces.md, all 796 lines.** I checked it against:
  - Tables (header, plane, mayOrder, orderOf), Setting (header and API), MenuServer (header and API), MenuLayout (header, new, types), OrderBar;
  - FoodMeals (header, openAt, heldAt, MealComplete), FoodTablets (header, attribute writes), FoodModels/FoodDevices (note, tabletStand);
  - Eat (header and Eat.HAND), Hand.luau (ACT, REMOTE), HandRules TABLE_ACTS, ToolServer (header, remotes, StowFood), ToolNames, ToolActs, ToolIntent (Scrap);
  - SettingSpots (every spot write), TableItems and Spots APIs, Grill.ATTR, SeatServe handOver, Toast;
  - FoodBus (header), ServiceLift (header), CelebHeld, Bars.server, ProfileRules (Spill, `left`), Profile.server;
  - Kit.Food.Tools, Kit.Food.Tipsy (both definitions), Kit.Food.Open, the Menu caps, Kit.TabletPlaces (absent).
- **README:** §31 in full (6016-6264). §22 at 4730-4790 and 4939-4945, 4988-5077. §14 at 2360-2372, 2488-2496, 2805-2812, 2896-2902. §15 at 3352-3362, 3402-3410, 3448-3456, 3644-3656. §17 at 3832-3960 and 4074. §29 at 5646-5656 and 5694-5701. Section-citation greps for the rest.
- **Rule and process docs:** rules.md 140-225; gates.md 55-95; CLAUDE.md 55-170; DIRECTOR-HANDOFF 98-120; b1.md:353; b2.md 1-220; b5.md 33 and 112-124; b6.md 146-149; brief 37 lines 80-90 and 158-163.
- **Kit comments** at every cited line.
- **Code behind those comments:** SkyPanel, SkyStaff, the Sky.server handler, LiftBuild Halls, LiftGui/LiftHudLayout headers, MusicState, ClubLifeMusic, DjGear, DanceHudRules, DancePlay, SettingsRules, Context.luau's requires, CounterSeats, CastFilter, LiftDisplays, anims/sources.py, code_quality_test.py (header, missing_tools, TAMPER_RULE, allow-raise).
- **Mechanical sweeps across studio/:**
  - every "Mirror of" path (585 files);
  - every `.server`/`.client` header's script kind and RunContext against its meta.json;
  - every "README section N" citation against the README's section titles;
  - branch-state phrases ("on main", "until B4", "b2-food");
  - rules.md's `file:line` pins.

**Taken from inventories or system findings without re-reading the code:**
- Rows that cite a system finding ID rely on that finding's evidence and verification, notably F4a/F4b/F4c/F4d, F5a, F7a/F7b/F7c, F8a/F8b, F9a/F9b, F10a/F11a, F12a, F13a/F13b/F13c and F14a.
- Also taken as given: 13c's plan.md notes, 9a's re-ask detail for the staff check, and 10s's streaming claim for MusicState (marked Likely).

The 10s and 13b inventories exist and their contract and handoff notes are included.

**Not reached:**
- README §1-8, 10-12, 16, 18-21, 23-28, 30 and 32 beyond the cited lines (inventories report §20, §23, §28 and §32 conform).
- docs/detail-notes/6b/6b3-c4-grill.md, 6b3-c5-tipsy.md, 6b3-g-keyed-parts.md, 6b3-sounds.md; the 6b2 interfaces notes; hud-components.md; docs/ops/plan.md, build.md and TOOLING.md (inventory only).
- Module headers were not re-read file by file; they were covered through the 29 inventories plus the sweeps above.
- Kit comments were checked only where cited or found by the sweeps.
