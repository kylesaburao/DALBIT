# Pass 15: Remote inventory and trust

The game has 34 RemoteEvents (one of them unreliable) and no RemoteFunction. It also has 15 server BindableEvents, 2 command-bar BindableFunctions, 10 staff TextChatCommands and 10 families of server-side ProximityPrompts. Every client-to-server handler checks argument types before use, and none can take the server down. The rule breaks are missing rate limits and legacy paths, and they are almost all system findings already: of the 20 client-to-server remotes, 11 are gaps, 2 are client-trusted legacy paths and 1 is dead. Three defects are visible only across systems:
- The server treats Tool equip events as trusted state, but the client drives them, and they have no limiter (X15-01).
- The shared DalbitFood.Remotes folder has two owners and two Kit names (X15-02).
- 13 server-to-client remotes have no server sink (X15-03).

## Inventory

Path abbreviations:
- SF = `studio/services/ServerScriptService/DalbitFood`
- RF = `studio/services/ReplicatedStorage/DalbitFood`
- SP = `studio/services/ServerScriptService/DalbitProfile`
- SB = `.../DalbitBars`
- SC = `.../DalbitCeleb`
- Kit = `studio/build/Kit.luau`

Other paths are under `studio/`. "engine" in the reach column means the engine's own MaxActivationDistance check, with no server re-check.

**Food: MENU (ReplicatedStorage.DalbitFood.Remotes)**

| Remote | Class | Owner (names table / creator file:line) | Direction | Payload | Server handler (file:line) | Type checks | Range / ownership / reach checks | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| OpenMenu | RemoteEvent | Kit.Food.Menu.RemoteOpen (Kit:10554) / SF/MenuServer.luau:95-105 | S→C | key?, place, where, from? | none (fired at MenuServer.luau:186-200) | n/a | n/a | n/a | sound | X15-03 |
| Order | RemoteEvent | RemoteOrder (Kit:10556) / MenuServer.luau:105 | C→S; S→C answer | (key, basket, seq) / (seq, taken) | MenuServer.luau:257-271 | key a string of 1..MaxKeyLength (SF/MenuRules.luau:81-86); basket a table of known item keys to whole counts ≥1 (RF/MenuData.luau:605-620); seq echoed only if whole | mayOrderAt, place, unlocks, MaxPerItem/Lines/Order, open-item caps | OrderGap per player (MenuRules.luau:168-189), forgotten on leave (MenuServer:310) | sound | F1-30, F1-54 (answers and refusals, not trust) |
| Check | RemoteEvent | RemoteCheck / MenuServer.luau:105 | C→S | (key) | MenuServer.luau:272-279 | key | mayCheckAt | CheckGap | sound | F1-09, F1-29 (correctness) |
| Orders | RemoteEvent | RemoteOrders / MenuServer.luau:105 | S→C | key, orders, checked, open | none (showOrders :204-215) | n/a | n/a | n/a | sound | X15-03 |
| Gifts | RemoteEvent | RemoteGifts / MenuServer.luau:106 | S→C | on, targets | none (showGifts :218-226) | n/a | n/a | n/a | sound | F1-37 (efficiency), X15-03 |
| Gift | RemoteEvent | RemoteGift / MenuServer.luau:106 | C→S | (toKey, itemKey) | MenuServer.luau:283-308 → SF/FoodHooks.luau:171-196 | key; itemKey a string, through MenuRules.basket | place, unlock, not a refill; the giver is seated elsewhere and the target table is occupied; **no per-target cap** | GiftGap 5 s per giver | gap | F1-02 |
| GiftResult | RemoteEvent | RemoteGiftResult / MenuServer.luau:106 | S→C | sent, reason? | none | n/a | n/a | n/a | sound | X15-03 |

**Food: eat, grill, place switch (same folder)**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| Act (legacy) | RemoteEvent | Kit.Food.Eat.RemoteAct (Kit:10905) / SF/Eat.luau:426-434 | C→S | (act, key?, id?) | Eat.luau:558-572 | act in Interact.ACTS; key and id strings for pick and pour | Interact.check only: seated (pick) and Reach; no membership or access | per character per act, inside each act (SF/EatHold.luau:253; SF/EatDrinks.luau:362, 483, 520, 547, 587, 632; gaps at Kit:11174-11178) | client-trusted | F1-04 (client side F2-07) |
| Grill (legacy) | RemoteEvent | RemoteGrill (Kit:10905) / SF/FoodWorld.luau:99-105 | C→S | (action, key, arg) | SF/FoodGrill.luau:272-289 (wired at SF/Food.server.luau:172) | action is place, flip or take; key a string; arg anything (call is pcall'd) | seated at that key; any piece; no reach, carry or CHEF rules | Gaps.grill 0.3 s per player, cleared on leave (:369) | client-trusted | F1-21 |
| ToastCue | RemoteEvent | RemoteToastCue / Eat.luau:426-434 | S→all | cue time, centre, members, extra | none (fired at SF/Toast.luau:168-170) | n/a | n/a | n/a | sound | F2-23, X15-03 |
| Place (SWITCH) | RemoteEvent | Kit.Food.Place.Remote (Kit:10833) / SF/Setting.luau:1566-1571 | C→S | (SwitchAction, seat) | Setting.luau:1572-1576 → move :1518-1555 | action equality; typeof Instance; IsA Seat | Humanoid.SeatPart == seat; ofSeat; PlaceRules.free; no offer check | none | gap | F1-22 |

**Food: hand and tools**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| Hand | RemoteEvent | Hand.REMOTE (RF/Hand.luau:179-191) / SF/HandServer.luau:110-119 | C→S | (seq, act, …) per the Eat.HAND rows | HandServer.luau:313-360 (decode :245-294) | seq whole and finite; act a row (an unknown act is answered before the limiter); names 1-64 chars; finite numbers; finite Vector3; Diner a Model with a Humanoid within Reach | TABLE_ACTS through mayAct (pick access, seated access, on-foot spot reach); landing clamped into the spot (SF/EatHandWorld.luau:196-208) | Interact.limiter(Kit.Food.Hand.Gaps) per player per act; PourEnd gap 0 | gap | F1-47; F2-13 (Feed is sent but has no row); F1-48 (no tests) |
| HandResult | RemoteEvent | Hand.luau:179-191 / HandServer.luau:119 | S→C | seq, ok, reason? | none | n/a | n/a | n/a | sound | X15-03 |
| HandAim | UnreliableRemoteEvent | Hand.luau:189 / HandServer.luau:120 | C→S, relayed S→C | in: (target, lean); out: (char, target, lean, time) | HandServer.luau:363-387 | finite Vector3; finite lean (no bound on the server; clients clamp it) | HandOn; target within ArmReach of the root; relayed only within ShowRadius | 1/SendRate per player (weak-keyed lastAim) | sound | F2-06 (send rate equals the drop rate; a design issue) |
| Tablet | RemoteEvent | Hand.REMOTE.Tablet (Hand.luau:183) / HandServer.luau:120 (only creator; no other module makes a "Tablet") | C→S | (key) | HandServer.luau:389-402; nothing registers a handler | name 1-64 chars | none | Gaps.Tablet 0.5 s | dead (no sender, no registrant) | F1-10 (the 1d reviewer's report of it was merged into F1-10); F1-41's onTablet part |
| Tools | RemoteEvent | ToolNames.REMOTE (RF/ToolNames.luau:61-71) / SF/ToolServer.luau:113-129 | C→S | (seq, act, …): Use, Drop, PutBack, Grill, Scrap, Fold, Mix, Equip | ToolServer.luau:268-288, dispatch :159-222 (pcall'd) | seq whole and finite; act in ACT; validName; finite point; Equip: a Tool under the player | Place, Wrap and PourBegin access through hand.mayAct; Mix into a held glass checks only that the diner is in reach | Interact.limiter(Kit.Food.Tools.Gaps), applied after the act check | gap | F1-16, F1-47; F1-67 (Equip has no sender) |
| ToolsResult | RemoteEvent | ToolNames / ToolServer.luau:129 | S→C | seq?, ok, reason? | none | n/a | n/a | n/a | sound | X15-03 |
| food Tool Equipped / Unequipped | engine event, driven by the client (the hotbar's Humanoid:EquipTool) | SF/ToolWorld.luau:338-356 | C→S (the equip replicates) | the Tool | ToolServer.luau:290-295 → SF/ToolHold.luau:191-230 | n/a | must be the owner's carried item (store.byTool); stow rule | **none** | gap | X15-01 |
| TAKE prompt | ProximityPrompt | Kit.Food.Tools.TakeWord / SF/ToolDrop.luau:160-165 | Triggered | player | ToolDrop.luau:166-179 → SF/ToolActs.luau:542-567 | n/a | anyone may take (brief 37 answer 12); TakeReach, engine; carry gate | none | sound | F1-65 (Nit, the prompt's words) |
| tablet MENU prompt | ProximityPrompt | Kit.Food.Table.PromptName / SF/FoodTablets.luau:134-143, :160 | Triggered | player | FoodTablets.luau:162-171 → MenuServer.showMenu | n/a | the table's diner (Setting.assigned) or seated at the tablet place; within Distance + Reach | none (cheap) | sound | F1-08 (standing case) |
| seat MENU prompt | ProximityPrompt | SeatPromptTag / FoodTablets.luau:189-200 | Triggered | player | FoodTablets.luau:192-198 | n/a | seat.Occupant is the player's Humanoid, and the seat is still that key's | none | sound | |

**Food and house: server bindables**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| MealComplete | BindableEvent | Kit.Food.Table.MealEvent / SF/FoodWorld.luau:76-86, :108 (made fresh) | S→S | (player, mealId, info) | SP/Profile.server.luau:690-711; npc/HostTrail.luau:298-326 (both survive a replacement) | the consumers check types | n/a | n/a | sound | F1-32 (spec) |
| GiftDelivered | BindableEvent | T.GiftEvent / FoodWorld.luau:108 | S→S | (fromUserId, key, itemKey, players) | none (fired at SF/FoodHooks.luau:210) | n/a | n/a | n/a | dead by decision (DECISIONS b25-22, "Not hooked") | |
| Spill | BindableEvent | T.SpillEvent / SF/FoodMeals.luau:129-138 | S→S | (player, mealId, count) | Profile.server.luau:715-724 | yes | n/a | n/a | sound | |
| ToastDone | BindableEvent | Kit.Food.Eat.ToastEvent / Eat.luau:446-452 | S→S | (key, players, count, kind) | Profile.server.luau:730-747 (fired at SF/Toast.luau:199) | yes | n/a | n/a | sound | F3-04 (any seated toast pays MOON) |
| Drink / Chaser | BindableEvent | Kit.Food.Tipsy / SF/EatDrinkWorld.luau:46-63 | S→S | (model, {kind, shots, at, drink}) / (model) | player/TipsyTracker.server.luau:277-310 (found through ChildAdded :327-338) | model and number checks | n/a | n/a | sound | F6-26 |
| EatCall | BindableFunction | Kit.Food.Eat.CallName / Eat.luau:631-642 | command bar → S | (name, …) | Eat.luau:638-641 | assert Eat.CALLS[name] | server only (ServerStorage) | none | sound | |
| FoodBus.Delivered | BindableEvent (unparented) | npc/FoodBus.luau:173-198 | Life → Food, Bars | a copy of the tray | SF/Food.server.luau:191; SB/Bars.server.luau:377 | n/a | n/a | n/a | sound | F4-03 (sender side) |
| FoodBus.JobDone | BindableEvent (unparented) | FoodBus.luau:198 | Life → Food | {kind, key, spot, id} | Food.server.luau:294; FoodTablets.luau:428; Eat.luau:544 | kind and key checked | n/a | n/a | gap | F1-03 (id type) |

**MOON profile and bars**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| DalbitProfile.Request | RemoteEvent | Kit.Profile.Client.Request (Kit:8318) / SP/Profile.server.luau:140-141 (made fresh) | C→S | (action, a, b) | Profile.server.luau:541-573 | a string per action; Gift's userId is checked with `b == math.floor(b)`, which lets ±inf through (:557) | ProfileRules buy, gift, equip and canHold; the target is in the server and loaded; staff from the server-written attribute (:180-182) | only an exact repeat within RequestGap is dropped, and the key is built from the client's values (:546-551) | gap | F3-02, F5-02, F3-12 |
| DalbitProfile.State | RemoteEvent | Kit:8320 / Profile.server.luau:142-143 | S→own C | view JSON | none | n/a | n/a | n/a | sound | X15-03 |
| DalbitProfile.Toast | RemoteEvent | Kit:8322 / Profile.server.luau:144-145 | S→own C | words | none | n/a | n/a | n/a | sound | X15-03 |
| Tower PourPrompt | ProximityPrompt | Kit.Bars.Tower.Prompt / SB/Bars.server.luau:254-269 | Triggered | player | SB/Tower.luau:45-47 → pour :51-84 | n/a | owner only, once per tower | once | sound | |
| CardGranted / ToastedWith | BindableEvent | Kit.Celeb (Kit:12732-12733) / SC/Celeb.luau:82-91 | S→S | (player, starId) | Profile.server.luau:750-768 (fired at SC/CelebRuntime.luau:233, :337) | yes | once per player and star | n/a | sound | F3-14 (dropped while the profile loads) |

**NPCs and host desk**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| Party | RemoteEvent | Kit.Party.Remote (Kit:13308) / npc/HostDesk.luau:1047-1052 | C→S and S→C | (action, arg) | HostDesk.luau:898-930 (pcall'd at :1068-1072) | arg typed per verb; **action not checked before the throttle**; ids only `type == "number"` | book: desk distance; release: own booking; invite: seated at a grill, InviteGap; join and decline: inv.to == player | HostRules.throttled, keyed by player and the action value the client sent | gap | F4-01, F4-25, F4-02 |
| PartyTrail | RemoteEvent | Kit.Party.Trail.Remote (Kit:13391) / HostTrail.luau:113-122 | S→C | verb, {Vector3} | no-op sink (HostTrail.luau:366) | n/a | FireClient to the member | n/a | sound | F4-22 (spec) |
| HostLine | RemoteEvent | NpcNames.Inst.HostLine / npc/LifeSetup.luau:60-62 | S→all | (part, line?) | none (fired at LifeHost.luau:66 and StaffSpeech.luau:98) | n/a | n/a | StaffLines.allow | sound | X15-03 |
| HostCall | BindableFunction | Kit.Party.CallName / HostDesk.luau:1086-1101 | command bar → S | (name, …) | HostDesk.luau:1097-1101 | assert | server only | none | sound | |
| HostDesk.Changed | BindableEvent (unparented) | HostDesk.luau:93 | S→S | none | none (fired at :140) | n/a | n/a | n/a | dead (an extension point; header :25) | |
| DeskPrompt | ProximityPrompt | Kit.Party.DeskPrompt / HostDesk.luau:179-199 | Triggered | player | HostDesk.luau:187-196 | n/a | within PromptDistance + PromptReach | none (it only sends "desk") | sound | |
| SitPrompt | ProximityPrompt | Kit.Seats.Name / npc/SeatPrompts.server.luau:239-270 | Triggered | player | sit :154-180 (pcall'd at :248-253) | n/a | alive, unseated, offered, within Distance + Reach, clear ray | Kit.Seats.Tick per player | sound | |
| ServiceLift.Arrived | BindableEvent | lifts/ServiceLift.luau:154-155 | S→S | (ticketId, floor) | npc/LifeLinks.luau:185-195 | tonumber | n/a | n/a | sound | F4-19 (silent connect failure) |

**Celebrity visits**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| StarPrompt_Wave/Photo/Autograph/Toast | ProximityPrompt | Kit.Celeb.Prompts / SC/CelebPrompts.luau:36-65 | Triggered | player | CelebPrompts.luau:48-62 → SC/CelebRuntime.luau:412-445 | n/a | alive; within MaxActivationDistance + Reach; Toast only for playersNear at a seated star; the visit is live | Prompts.Gap 2 s per player per star | gap | F5-03 (the press table is never cleared), F5-05 |

**Player features**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| SettingsChange | RemoteEvent | Kit.Settings.Client.Remote (Kit:8162) / player/Settings.server.luau:34-41 (made fresh) | C→S | (name, value) | Settings.server.luau:151-176 | SettingsRules.check: a known name, its kind's type, finite (player/client/SettingsRules.luau:109-124) | snapped and clamped; the player's own state only | ChangeGap 0.25 s, coalesced to one pending flush; the save is debounced | sound | |
| Playing | RemoteEvent | Kit.Emotes.RemotePlaying (Kit:6499) / player/Emotes.server.luau:138-145 | C→S | (key?, pair) | Emotes.server.luau:296-307 | key on the List | a living character for a key; no seat check | **none** | gap | F6-01, F7-05, F6-03 |
| Start / Solo / Stop | RemoteEvent | Kit:6500-6502 / Emotes.server.luau:145 | S→C | (mirror, startedAt) / none / none | none | n/a | n/a | n/a | sound | X15-03 |
| Sticks | RemoteEvent | Kit:6503 / Emotes.server.luau:146 | C→S | a boolean toggle, or (Throw, Vector3) | Emotes.server.luau:519-527 (throw :484-516, toggle :444-455) | ThrowRules.verb; a Vector3, finite, longer than MinAim | toggle on: alive; throw: sticks held, alive, inside the club (ClubThrow) | throw: ThrowConfig.Gap plus ClubThrow's gap; toggle: **none** | gap | F6-01, X15-01 |
| glowsticks Tool Equipped / Unequipped | engine event, driven by the client | club/ClubStickTool.luau:130-145 | C→S (the equip replicates) | the Tool | → player/Emotes.server.luau:436-440 → player/DanceSession.luau:165-173 → club/ClubDance.luau:169-194 | n/a | the record must be the current character's | **none** | gap | X15-01 |
| Emote | RemoteEvent | Kit:6510 / Emotes.server.luau:147 | C→S | key? | Emotes.server.luau:315-335 | key on the wheel | a living character | ReportGap per start; nil (the stop) is unlimited but cheap | sound | F6-13 (UX) |
| Cheers | RemoteEvent | Kit:6511 / Emotes.server.luau:147 | C→S; reply S→C | none / Glass or Empty | Emotes.server.luau:385-412 → Eat.toast | n/a | a living character; the held kind is a drink | ReportGap, plus Eat's own toast gap | sound | |
| JOIN prompt | ProximityPrompt (one per offer) | Kit.Emotes.PairPromptName / Emotes.server.luau:222-249 | Triggered | joiner | tryJoin :207-219 → session:join | n/a | alive, unseated, within PairRange + PairSlack; no line of sight | none | gap | F6-02 |
| GustRequest | RemoteEvent | Kit.Updraft.GustRequest (Kit:13525) / player/Updraft.server.luau:114-116 | C→S | none | Updraft.server.luau:197-208 | n/a | alive only; no zone or position check | Rules.announce cooldown per player | gap | F6-04 |

**Club**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| Drop | BindableEvent | Kit.ClubLife.DropSignal / club/ClubLifeSetup.luau:101-111, :149 | S→S | {track, kind, time, peak} | ClubLifeSetup.luau:191-192; club/ClubDance.luau:276-301 (fired at ClubLifeMusic.luau:165) | the payload is a table | n/a | n/a | sound | |
| GuestSetEnded | BindableEvent | Kit.ClubLife.GuestSet.Ended / ClubLifeSetup.luau:150 | S→S | (starKey, played) | none (fired at ClubLifeGuest.luau:67) | n/a | n/a | n/a | dead | F7-37 |

**Lifts**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| LiftRequest | RemoteEvent | LiftNames.Inst.Request (lifts/client/LiftNames.luau:62) / lifts/LiftConfig.luau:62-68 | C→S | (car, Floor/Open/Close, floor?) or (car, Loaded, ride) | lifts/Lifts.luau:866-898 (connected at :1196) | car a known car's name; action and floor through LiftRules.honoured (lifts/LiftRules.luau:115-124) | aboard that car (aboardIn); the floor is one the bank serves; Loaded: the car's current wait's ride, for a player it waits on | DalbitShared.Limiter, RequestGap 0.1 s per action, forgotten on leave; Loaded taken once per ride | gap | F8-01 (OPEN has no cap) |
| call panel prompts | ProximityPrompt | Kit.Lifts.PromptText / lifts/LiftParts.luau:651-667 | Triggered | player | Lifts.luau:1045-1051 | n/a | ignored for a rider (LiftCar attribute); engine reach only | none (a repeat joins the call) | sound | |
| bank.opened | BindableEvent | Lifts.luau:1024 | S→S | (floor) | ServiceLift.luau:167-171 (fired at Lifts.luau:618) | n/a | n/a | n/a | sound | |

**Sky and STAFF**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| SkySync.Request | RemoteEvent | Kit.Atmosphere.Staff.remote (Kit:1382), SkyNames.Request / sky/Sky.server.luau:480-482 | C→S; S→C (Fade, VisitAnswer, BannerAnswer) | (attribute, value) | Sky.server.luau:932-971 (connected at :975) | both strings, no length cap | target.ok parses **before** the staff check (mark); staff checked again at apply, plus the event lock (:899-903); teleport only moves the sender; the banner is filtered (:603-620) | staff: Staff.gap 0.5 s per control, with one queued repeat; non-staff: none | gap | F9-13, F9-19, F9-01, F9-03 |
| Dalbit_<cmd> ×10 | TextChatCommand | SkyNames.Command; aliases from Kit.Atmosphere.Staff.commands, DroneConfig.Commands and LightsRow.Commands / Sky.server.luau:982-996, :1003-1007 | chat → server Triggered | (TextSource, text) | Sky.server.luau:986-993 → request | through request | through request (staff) | through request | gap | F9-14, F9-13 |

**Runtime build templates**

| Remote | Class | Owner | Direction | Payload | Server handler | Type checks | Range / ownership / reach | Rate limit | Verdict | Finding IDs |
|---|---|---|---|---|---|---|---|---|---|---|
| DoorSwing prompts | ProximityPrompt | build/Build/DoorSwing.server.luau:132-138 (a runtime template) | Triggered | the player (unused) | :133-137, swing(true) | n/a | none: any trigger opens a closed door | none | sound (harmless) | |

**Client-local (not a trust surface).**
- The ProfileState `changed` and `shopEvent` BindableEvents (player/client/ProfileState.luau:49-50) and SeatPosePlayer's `changed` (player/client/SeatPosePlayer.luau:63).
- PartyHud's client-made TablePrompt (npc/client/PartyHud.client.luau:141-167), which fires Party "table".
- MoonHud's PromptTriggered for ShopPromptTag (player/client/MoonHud.client.luau:247-255).
- HousePrompts' drawing of the custom prompts.

`studio/sound` and `studio/streets` have no remotes; their server-to-server module APIs are gated by Sky.

**Counts:**
- 34 RemoteEvents: 20 client-to-server (5 of them two-way) and 14 server-to-client only.
- 0 RemoteFunctions. A grep for RemoteFunction, InvokeServer, InvokeClient, OnServerInvoke and OnClientInvoke across `studio/` finds nothing outside the type definitions.
- 15 server BindableEvents, 2 server BindableFunctions and 3 client BindableEvents.
- Verdicts for the 20 client-to-server remotes: 6 sound, 11 gap, 2 client-trusted, 1 dead.

### Verdict on the rule "Remotes trust nothing"

The rule is in docs/ops/rules.md:83-85. It holds for types and ownership on the current paths, and fails on rate limits.

**Types: held everywhere.**
- All 20 client-to-server handlers check their arguments' types before use.
- Numbers are tested finite where they reach arithmetic (HandServer, ToolServer, SettingsRules, ThrowRules, MenuData).
- The food system's names are capped at 64 characters.
- Client positions are clamped or bounded: Place's landing into its spot, HandAim within ArmReach, and throws re-aimed by ClubThrow.

**Nothing can crash the server through a remote.**
- With no RemoteFunction, there is no InvokeClient to hang and no OnServerInvoke to yield.
- A handler error ends only its own call.
- Clients can drive two handlers into errors, and both produce log spam only. One is Party's nil or NaN action (F4-01). The other is Profile's Gift with a ±inf userId reaching GetPlayerByUserId (Speculative: it depends on how the engine casts the number).

**Ownership: held on the current paths, broken on older ones.**
- Table membership, bookings, invites and staff are records the server holds, and Sky checks staff again when it applies a request.
- The two legacy remotes still accept seat-only access (Act F1-04, Grill F1-21).
- Gifts have no per-target cap (F1-02), and Mix into a held glass skips the access check (F1-16).
- Reach and "seated" checks read the character's position, which the client owns. That is the engine's norm; F3-13 is the one grant built on it.

**Rate limits: broken.**
- Four remotes have no per-player limiter: Profile Request (F3-02), Playing and the Sticks toggle (F6-01), and the SWITCH (F1-22).
- Party's limiter is keyed by the client's own value (F4-01).
- Sky has no limit for non-staff and parses before the staff check (F9-13).
- PourEnd's gap is 0 (F1-47).
- The Tool equip channel has no limit at all (X15-01).
- At least six different limiter implementations are in use: DalbitShared.Limiter (Lifts only), Interact.limiter, MenuRules.limiter, HostRules.throttled, SettingsRules.queue and StaffRules.press. On top of those, there are ad hoc `os.clock` tables in FoodGrill, Emotes, Profile, SeatPrompts and CelebRuntime. That spread is how the gaps crept in (F12-02, F2-22).

**Other parts of the rule.**
- "Each remote is defined in one module that names it" holds for each remote, but not for the shared DalbitFood.Remotes folder (X15-02).
- The only user-typed text broadcast to other players, the staff banner, is filtered for broadcast (Sky.server.luau:603-620).

## Findings

### X15-01  The client drives Tool Equipped/Unequipped with no limit, and each flip rebuilds welded parts that every client sees (glowsticks and food tools)
- Severity: Medium
- Angle: Trust and security
- Confidence: Confirmed that the input is client-driven and has no limit: the game's own hotbar equips through a client-side Humanoid:EquipTool, so these events start on the client. Likely for the cost to other players.
- Where:
  - Client side, the shipped equip path: studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau:334-339.
  - Glowsticks: studio/club/ClubStickTool.luau:130-145 (watch) and :77-95 (report and sync) → studio/player/Emotes.server.luau:436-440 → studio/player/DanceSession.luau:165-173 → studio/club/ClubDance.luau:169-194. The last builds two stick parts in the hands, and the player's SticksAttribute is rewritten each time.
  - Food tools: studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:338-356 → ToolServer.luau:290-295 → ToolHold.luau:191-230. ToolHold welds the held copy at the hand and sets the held attributes and the hold pose; unequip tears this down.
- Scenario:
  - The glowsticks are a hotbar Tool, and the hotbar equips any Tool locally. An exploit client can therefore call `EquipTool(glowsticks)` and `UnequipTools()` in a tight loop, or alternate between two food Tools.
  - Every flip replicates to the server. For the glowsticks, ClubStickTool's Equipped/Unequipped calls `report`, which leads to `session:sticks` and then to `ClubDance.sticks`, making or destroying two stick parts in the hands.
  - For a food Tool, each Equipped runs `ToolHold.equip`, which welds the item's copy at the hand ("others see it in hand", ToolWorld's header), and each Unequipped removes it.
  - Neither path has a gap. The Tools remote's Equip act gap (0.25 s) never applies, because nothing sends that act (F1-67). F6-01's proposed fix, a gap on the Sticks toggle remote, would leave this path open. Every nearby client sees the parts and welds churn.
  - This matches F6-01's harm, as verified there: a bounded cost per flip, multiplied by the exploiter's rate.
- Evidence:
  - studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau:336 and :338: `		h:EquipTool(tool)` / `		h:UnequipTools()`
  - studio/club/ClubStickTool.luau:136-137: `	table.insert(rec.connections, tool.Equipped:Connect(resync))` / `	table.insert(rec.connections, tool.Unequipped:Connect(resync))`
  - studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:347: `		scope:add(tool.Equipped:Connect(function()`
- Fix direction: debounce the server's reaction to each player's Tool equip state, applying the settled state after a short Kit gap with the latest state winning (as SettingsRules.queue does). Do it in one shared helper used by ToolWorld.watch and ClubStickTool.watch. List Tool equips as a client input wherever remotes are inventoried.
- Related: F6-01 (its fix direction covers only the Sticks remote); F1-67; F1-47.

### X15-02  DalbitFood.Remotes has two creators, two Kit names and three conflicting rules for a name that already exists; 19 remotes from 8 modules share it, and nothing checks their names are distinct
- Severity: Low
- Angle: Design
- Confidence: Confirmed (no names collide today: the defect is latent)
- Where:
  - The folder: studio/services/ServerScriptService/DalbitFood/MenuServer.luau:89-94 (Kit.Food.Menu.RemotesName) and studio/npc/HostDesk.luau:1041-1046 (Kit.Food.Eat.RemotesName). Both keys are "Remotes", at studio/build/Kit.luau:10553 and :10904.
  - Readers use one key or the other. RF/PlaceClient.client.luau:95 and SF/FoodWorld.luau:99 use Menu's. PartyHud.client.luau:69, DeskPanel.client.luau:55, TrailClient.client.luau:40, HandClient.client.luau:98, FoodClient.client.luau:106 and Hotbar.client.luau:551 use Eat's.
  - The creators' rules for an existing name:
    - MenuServer.luau:95-104 destroys it.
    - HandServer.luau:110-117, Eat.luau:428-433, FoodWorld.luau:100-105, Setting.luau:1566-1571 and HostDesk.luau:1047-1052 adopt any child with that name, whatever its class.
    - ToolServer.luau:113-121 and HostTrail.luau:113-122 add a second child with the same name beside one of the wrong class.
  - The names come from seven tables: Kit.Food.Menu, Kit.Food.Eat, Kit.Food.Place, Kit.Party, Kit.Party.Trail, Hand.REMOTE and ToolNames.REMOTE.
- Scenario:
  - Suppose a later remote takes a name another module already uses. The creators disagree about what happens:
    - If MenuServer starts last, it silently destroys the other module's remote, and that module's handler stays connected to a dead instance.
    - If an adopting module starts last, it binds its handler to MenuServer's remote, or to one of the wrong class, which then errors on `.OnServerEvent`.
  - Nothing warns in either case. Today no names collide; I checked all 19.
  - Renaming one of the two RemotesName keys splits the folder. HostDesk would make a second folder, and PartyHud, DeskPanel and TrailClient would wait forever on `WaitForChild` with no timeout.
  - This also breaks rules.md's "Each remote is defined in one module that names it" at the folder level.
- Evidence:
  - studio/services/ServerScriptService/DalbitFood/MenuServer.luau:89: `local remotes = folder:FindFirstChild(V.RemotesName)`
  - MenuServer.luau:96-98:
    ```
    	local stale = remotes:FindFirstChild(name)
    	if stale then
    		stale:Destroy()
    ```
  - studio/npc/HostDesk.luau:1041: `	local remotes = shared:FindFirstChild(Kit.Food.Eat.RemotesName)`
- Fix direction:
  - Give the folder one owner and one Kit key. That could be MenuServer, or a small FoodRemotes module that every system registers its remotes through.
  - Use one make-remote helper with one rule: adopt a child of the matching class; otherwise warn and replace it.
  - Assert at start that the registered names are distinct.
- Related: the 4b inventory note and the reviewers' theme notes ("One folder with two Kit names"); F12-02 (shared helpers unused); X15-03.
- Pass 16 adds: the NPC system also writes into the food client folder: HostDesk puts its Rooms Configuration there (studio/npc/HostDesk.luau:1074-1077) and HostTrail its PartyTrail remote (studio/npc/HostTrail.luau:113-122).

### X15-03  13 server-to-client remotes have no server sink, so a client's FireServer on them fills the engine's queue and warns; only PartyTrail has a sink
- Severity: Low
- Angle: Error handling and observability
- Confidence: Likely. It depends on the engine queueing invocations to a remote with no OnServerEvent and warning when the queue runs out. The missing handlers are confirmed by a grep for OnServerEvent across `studio/`.
- Where:
  - OpenMenu, Orders, Gifts, GiftResult: SF/MenuServer.luau:105-107.
  - ToastCue: SF/Eat.luau:426-434.
  - HandResult: SF/HandServer.luau:119.
  - ToolsResult: SF/ToolServer.luau:129.
  - State, Toast: SP/Profile.server.luau:142-145.
  - HostLine: studio/npc/LifeSetup.luau:60-62.
  - Start, Solo, Stop: studio/player/Emotes.server.luau:144-145.
  - The intended pattern, applied once: studio/npc/HostTrail.luau:365-366.
- Scenario:
  - All 13 remotes are visible in ReplicatedStorage. An exploit client fires any of them.
  - With no OnServerEvent connected, the engine keeps the invocations for a handler that never comes. Once the queue is full, it drops them with "Remote event invocation queue exhausted … did you forget to implement OnServerEvent?" in the server's output.
  - That gives a client a way to flood the server log, burying the warnings this codebase reports once, and the queued payloads stay in memory for the server's life (the memory part is Speculative).
  - HostTrail shows the team knows the pattern ("a client's message is dropped unread") but applied it to one of the 14 server-to-client-only remotes.
- Evidence:
  - studio/npc/HostTrail.luau:365-366:
    ```
    	-- server to client only: a client's message is dropped unread
    	state.scope:add(state.remote.OnServerEvent:Connect(function() end))
    ```
  - studio/npc/LifeSetup.luau:60-62 (made, and no OnServerEvent anywhere):
    ```
    	S.hostLine = Instance.new("RemoteEvent")
    	S.hostLine.Name = N.Inst.HostLine
    	S.hostLine.Parent = S.config
    ```
- Fix direction: give every server-to-client remote a no-op (or warn-once) OnServerEvent, through the same make-remote helper X15-02 asks for.
- Related: X15-02; the 4a inventory's HostLine note.

## Corrections to system findings

- **F1-41 vs F1-10: duplicate on the dead Tablet remote.** The 1d reviewer's separate report of it was merged into F1-10. F1-41's onTablet bullet (Eat.luau:679-686, "describe callers that no longer exist … onTablet") is the same dead Remotes.Tablet. Trim it from F1-41, or give it a Related link to F1-10, so the dead remote counts once.
- **F3-02 and F5-02: one exploit path seen from both ends.** Profile's Request has no limit and passes "Hold" to Celeb.hold, and Celeb.hold rebuilds the card on the server and on every client. Keep both defect lines (the fixes differ), but cross-reference them, and don't count the exploit twice among the top findings.
- **F6-01's fix direction is incomplete.** "Put Playing and the Sticks toggle behind a per-player gap" leaves the sticks open. The glowsticks are a hotbar Tool that the client equips itself, and every Equipped/Unequipped reaches ClubDance.sticks (X15-01). Its severity stands.
- **2c inventory, Act row ("server: not traced").** The legacy Act remote is rate-limited inside each act, per character, by Interact.limiter over Kit.Food.Eat.Gaps: SF/EatHold.luau:253, SF/EatDrinks.luau:362, 483, 520, 547, 587, 632, with the pour gaps defined at studio/build/Kit.luau:11174-11178. This doesn't change F1-04, whose defect is access, not rate.
- **The pass prompt's premise that Updraft GustRequest has no limiter.** It has a per-player cooldown (`Rules.announce`, studio/player/Updraft.server.luau:203). F6-04 already says "every 1.5 s" and stands as written.

## Coverage

- **Greps over all of `studio/`** (excluding `tests/` and the generated Kit copy):
  - `Instance.new("RemoteEvent|RemoteFunction|UnreliableRemoteEvent|BindableEvent|BindableFunction")`
  - the same class names as strings, to catch helpers such as Profile's `fresh` and HandServer's class table
  - `Instance.new(` with a non-literal class
  - `OnServerEvent`, `OnServerInvoke`, `OnClientInvoke`, `OnInvoke`, `InvokeServer`, `InvokeClient`, `:Invoke(`
  - `FireServer`, `OnClientEvent`, `FireClient`/`FireAllClients` (count only)
  - `TextChatCommand`, `TextChatService`, `.Triggered`, `PromptTriggered`
  - `.Event:Connect`, `:Fire(`, `ClickDetector`
  - `RemotesName`, `FilterStringAsync`, `EquipTool`/`UnequipTools`
- **Read directly** for every handler row in the table:
  - Food: MenuServer.luau:80-120, 228-312; MenuRules.luau (tableKey, limiter); MenuData.basket; HandServer.luau:69-125, 200-402; Interact.limiter; Kit Hand, Eat and Tools Gaps and the remote names; ToolServer.luau:84-132, 155-330; Eat.luau:420-456, 536-690; FoodGrill.luau:265-295; FoodWorld.luau:76-110; Food.server.luau:165-175; Setting.luau:1515-1580; FoodTablets.luau:128-205, 275-280; ToolDrop.luau:150-185; ToolActs.luau:536-610; ToolHold.luau:191-231; ToolWorld.luau:325-360; EatHandWorld.luau:185-215; EatDrinks.luau:475-525; PourRules.ACT; Hotbar.client.luau:8-18, 325-342.
  - MOON and bars: Profile.server.luau:98-146, 180-196, 505-620, 624-772; Bars.server.luau:245-275; Tower.luau:40-90.
  - Celebrity visits: Celeb.luau:78-92; CelebPrompts.luau:36-66; CelebRuntime.luau:236-252, 408-446.
  - NPCs: HostDesk.luau:20-30, 175-200, 480-535, 890-1105; HostRules.throttled; HostTrail.luau:100-125, 298-370; LifeSetup.luau:55-67; StaffSpeech.luau:45-100; LifeHost.luau:60-68; FoodBus.luau:86-200; LifeFood.luau:245-272; SeatPrompts.server.luau:150-180, 236-272.
  - Player features: Emotes.server.luau:130-560; DanceSession.sticks; Settings.server.luau:30-45, 97-185; SettingsRules.check; Updraft.server.luau:105-215.
  - Club: ClubStickTool.luau:1-145, 178-210; ClubDance.sticks; ClubLifeSetup.luau:95-155.
  - Sky: Sky.server.luau:470-490, 600-635, 815-1010; SkyStaff.luau:95-150; StaffRules.luau:82-150, 210-240.
  - Lifts: Lifts.luau:860-900, 1040-1055; LiftConfig.luau:55-72; LiftParts.luau:640-670; LiftRules.honoured.
  - Build templates: DoorSwing.server.luau:120-142.
- **Taken from inventories without re-reading the internals:**
  - Client listener internals (located by grep only), and server rule modules: ThrowRules, ClubThrow, ProfileRules, HostDesk.book/release, DanceSession.report, CelebRuntime.toastWith, Dispatch.
  - PartyHud and DeskPanel internals, MoonRequests, and the 4a/8a line numbers for LifeLinks and the service-lift prompts.
- **Findings and notes consulted:** all 29 scopes' Remotes sections; the findings index; the handoff-triage findings; the duplicate merges; the reviewers' theme notes; the known-item docs (grepped for remote, limit and throttle).
- **Not settled by reading:**
  - Whether the engine checks ProximityPrompt distance on the server. Four handlers rely on the engine's MaxActivationDistance alone: TAKE, Pour, the lift call prompts and DoorSwing. Five re-check reach themselves.
  - The engine's queue-and-warn behaviour for a remote with no OnServerEvent (X15-03).
  - How `GetPlayerByUserId` treats ±inf.
  - Workspace.SignalBehavior (deferred or immediate) for the bindables.
