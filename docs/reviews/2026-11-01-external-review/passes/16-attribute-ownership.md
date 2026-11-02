# Pass 16: Attribute and shared-state ownership

I grouped all ~330 runtime `SetAttribute` calls by attribute name (constants resolved through the names tables and Kit). I added every runtime `AddTag`, every `Humanoid.WalkSpeed` write, every remote creation site, the Claims calls, and the property and tree writes the inventories list. About 30 attributes or trees have more than one writer module. Most are agreed handshakes (CelebHeld's change watch, PhotoHold, the Mixer and muffle wire roles, Claims' API) or are already system findings. The five new findings (a sixth is X15-02) are cross-system gaps:
- a stale tidy key after a table move (X16-01);
- the held-item attributes' three writers against C3 (X16-02);
- the food client folder written by two systems (X15-02);
- owner write paths that are missing or bypassed (X16-03);
- two shared-state modules with no writer named per field (X16-04);
- two timer writes of unchanged values that no system finding covered (X16-05).

None is above Low. The costly per-tick writes are F1-52 and F2-03.

> Note from the review's editor: this pass originally carried a finding on ReplicatedStorage.DalbitFood being written by two systems (two Remotes-folder makers under two Kit names, three make rules). Pass 15 reported the same defect as X15-02, so it is reported there once; X16-03 to X16-05 were renumbered from X16-04 to X16-06.

## (a) Multi-writer attributes and shared trees

S = server, C = client (client-local), E = Edit time.

| Attribute / tree | Instance(s) | Writers (module file:line, server/client) | Owner per docs | Conflict? | Finding IDs |
|---|---|---|---|---|---|
| `Event` | ServerStorage.DalbitClub | Sky.server.luau:660-663 (S, the value at each event step); ClubLifeSetup.luau:124-126 and LifeSetup.luau:147-149 (S, `false` only when nil). Both setups also make the folder when it's missing (ClubLifeSetup.luau:117-122, LifeSetup.luau:142-146) | None. rules.md:188 names a `ClubEvent` API that doesn't exist; Life.server.luau:92 and README §14 name the attribute | No write conflict (the defaults only fill nil). The readers split: the house follows SkySync.Event, ClubLife follows the folder | F4-14, X16-03 |
| `EventDancers` | ServerStorage.DalbitClub | LifeController.luau:172 (on change), :337 (0 at teardown); LifeSetup.luau:150 (0 at init); ClubLifeSetup.luau:127-129 (0 when nil) (S) | Life (ClubLifeSetup.luau:112-113) | no | — |
| Crowd level (Kit.Npc.Crowd.attribute) | ReplicatedStorage.<Crowd.folder>.<Crowd.name> | Crowd.luau:51 (default), :66 (`Crowd.set`, validated); Sky.server.luau:584-591 (`setCrowd`, writes directly) (S) | Crowd (Crowd.luau:2-3) | The sky skips CrowdRules' check | Known: docs/builders/b5.md "Next steps" 2; Crowd.luau:3 |
| `HeldItem`, `HeldKind` | Player and NPC characters | EatWorld.luau:127-130 (S; reached from EatHold, EatHand.take :146-149, ToolHold.equip :225, EatFood); CelebHeld.luau:40-41, :52-53 (S), as Celeb's instance (Celeb.luau:167, photocards) and Bars' instance (Bars.server.luau:95, :284, NPC coupes) | interfaces.md:641 (C3): "Eat … is the one writer"; 6b2 interfaces 6 and 10 give the card to Celeb | Kept consistent only by CelebHeld's watch and its Eat.drop call. Eat itself writes two value vocabularies | F1-42, X16-02 |
| Model `Held` under the character | characters | EatHeldModel.luau:58-64 (S); Celeb.luau:159-162 (S); Bars through CelebHeld (S) | — | Same name for all three. Told apart by reference on the server and by the Card child on the client (HeldCards.client.luau:36-47) | X16-02 |
| `HoldOpen` | Swing-door targets (built at Edit time; DoorSwing.server.luau:139-156 listens) | LifeWalk.luau:86 (true); LifeVisits.luau:120, LifeController.luau:85, :317 (nil) (S) | rules.md:189 names a `Doors.hold` module that doesn't exist | Doors let go while late guests still walk through | F4-15, X16-03 |
| `WashColor` | ReplicatedStorage.ClubLife | ClubRig.client.luau:567-570 (C, every frame of a crossfade) | ClubLifeSetup publishes the tree (ClubLifeSetup.luau:56-76); the client write is sanctioned (Kit.luau:5547) | No server writer; the cost is RaveRig's per-frame re-parse | F7-11 |
| Other ClubLife attributes | ReplicatedStorage.ClubLife | ClubLifeSetup.luau:63-74; ClubLifeMusic.luau:162, 170, 179; ClubLifeB2BLoop.luau:200; ClubLights.luau:66-79 (S) | ClubLifeSetup (the tree); ClubLights' header: "the one writer of the cue" | Disjoint names | F7-08, F7-09 |
| Rig attributes | Building Lower/Eclipse Rig | ClubRig.client.luau:441, :992-995; RaveRig.client.luau:221, 231-232, 387, 588-589, 714, 824; ClubLightsRig.client.luau:129 (C); `Cue` set to "Music" at build (init.luau:3653, E) | The Own/Yield handshake | Disjoint keys | F13-01, F13-08 |
| SkySync | ReplicatedStorage.SkySync | Sky.server.luau:248-254 (`put`); SkyStorm.luau:95-96, 120, 125 (the `put` it is handed); SkyDrones.luau:44-49, 65-66, 80 (writes directly) (S) | Sky.server | One system; SkyDrones skips `put`'s name assert | F9-15 |
| `SkyStaff` | Player | SkyStaff.luau:129 (mark); Sky.server.luau:506-508 (cleared at teardown) (S) | sky | no | F9-15 |
| `Setting_<name>` | Player | Settings.server.luau:100, :145 (S); Settings.client.luau:190, :358 (C mirror; sets back an older server echo) | Settings.server; the mirror is by design | no | — |
| Kit.Emotes.SpeedAttribute | LocalPlayer | DanceHud.client.luau:86, :228 (C, writes directly) | DanceClient.setSpeed (DanceClient.luau:209-211), which nothing calls | no | X16-03 |
| TableItems entries | Workspace.DalbitFood/{Tables,Settings}/<key>/<id> | Through TableItems.add/set (TableItems.luau:96-118): Setting, SettingSpots, FoodLay, FoodGrill, FoodGrillHand, EatHeldModel, EatHandWorld, EatFoodWorld, EatDrinkWorld, CarriedItems, SeatServe.luau:196, FoodTablets, and Bars.server.luau:352-353 (another system). Directly: FoodKey and the empty tag at ToolWorld.luau:239-240, 253-254 and CarriedItems.luau:83-86; Parent at FoodLay.luau:209 and Setting.luau:1403, :1446 (S) | TableItems (TableItems.luau:2-3: "the one writer and reader of the entries") | FoodKey, Spot and Seat go stale on a move | F1-53, X16-01, X16-03 |
| Spots/<key> spot Configurations | Workspace.DalbitFood/Spots | SettingSpots.luau:136, 144, 152 (via TableItems.spot/spotsExtent); FoodTablets.luau:242 (TableItems.unspot) (S) | TableItems | SWITCH leaves the hand spots behind | F1-01 |
| Settings/<key> (Setting's live setting) | Spill entries in it | EatDrinkWorld.luau:152-155 (S, via TableItems.add) | Setting (TableItems.luau:4) | Setting's place drop (Setting.luau:1122-1129) removes only its own entries, so a spill waits on the staff wipe, which never finishes | F1-03 |
| `Humanoid.WalkSpeed` (NPCs) | NPC humanoids | NpcBody.luau:204-207 (`setWalkSpeed`), :347; NpcDrive.luau:49-52; NpcWalk.luau:620, 879, 915, 917; ClubLifeDancer.luau:157, 173; Streets.server.luau:475 (S) | NpcBody.setWalkSpeed (NpcBody.luau:22-23) | A formation leader slows to its members' pace. The direct writers rely on walkTo's fallback (NpcWalk.luau:870) | F4-08, X16-03 |
| Sizzle `AudioFader.Volume` | Grill tables' Sizzle fader | SeatResponse.server.luau:96-99 (S tween); FoodClient.client.luau:362-365, 371-374 (C, every frame) | SeatResponse | FoodClient restores with a copy of SeatResponse's rule | F2-25 |
| AmbientSmoke `ParticleEmitter.Rate` | Grill emitters | Ambient.client.luau:234; FoodClient.client.luau:359-361, 368-370 (C) | Ambient | Same as above | F2-25 |
| `ProximityPrompt.ActionText` | Swing-door prompts | Walls.luau:222 (E, "Open"); DoorWords.server.luau:20-30 (S, at start) | Kit.SwingDoors.ActionText | A sanctioned patch, done by a whole-Workspace sweep | F12-04 |
| Prompt look, reach and Enabled (client-local) | Workspace prompts | HousePrompts.client.luau:104-105, 361-362 (Style, PromptHouse); DanceHudDance.luau:266-267 (own JOIN prompt: Style, PromptOff); PlaceClient.client.luau:548-554, SeatMenuClient.client.luau:29-37, SeatClient.client.luau:52 (MaxActivationDistance, on disjoint prompt sets); LiftPrompts.luau:30-31, TowerClient.client.luau:16 (Enabled) (C) | Each creator; HousePrompts owns the look | Disjoint, and the servers never rewrite these properties (TowerClient.client.luau:3) | — |
| ReplicatedStorage.DalbitFood | The food system's client folder | Food: MenuServer.luau:79-107, Eat.luau:426-433, FoodMeat.luau:73-81, HandServer.luau:110-117, ToolServer.luau:113-122, FoodWorld.luau:99-104, Setting.luau:1566-1571. NPC: HostDesk.luau:1040-1052 (Remotes folder, Party), :1074-1077 (Rooms), HostTrail.luau:113-122 (PartyTrail) (S) | Food (CLAUDE.md map); rules P3: "made by one idempotent creator" | No name clash today; two folder makers and three make rules | F1-49, X15-02 |
| ServerStorage.DalbitFood events | Folder of BindableEvents | FoodWorld.luau:107-108; FoodMeals.luau:127-138 (`Spill`, destroyed and remade); Eat.luau:441-452; EatDrinkWorld.luau:47-62 (S) | Food | The Profile's watch re-finds a replaced event (Profile.server.luau:624-654) | — |
| Claims registry | Claims.luau:26 (`holders`) | Life: LifeSeek :103, :137; LifeWarm :82, :93; LifeClub :184, :243; LifeParties :421; LifeCelebParty :479, :765. HostDesk :383, :541, :712, :1108 (releases :328, :750). SeatPrompts.server :206, :220. ClubLife: ClubLifeSpots :93, ClubLifeDancer :259, ClubLifeSpawn :68, ClubLifeTrip :198, :344, ClubLifeSetup :157. All go through the API (S) | Claims (its API arbitrates); one module instance (ClubLifeDeps.luau:83) | The headers misname the writers | F4-24, F4-26 |
| NPC bodies' folder (Parent) | Workspace.DalbitHouse, DalbitCrowd, DalbitStreets; ServerStorage.DalbitHouseParked | LifeWalkers.luau:277 (NpcBody.enter); ClubLifeTrip.luau:156, :324 (lent body in and out); Streets.server.luau:753 (house guest handed in); LifeFood.luau:487 (parked) (S) | Each folder's maker | A lent star is driven by both the house and the club; a removed lent DJ breaks the booth | F4-44, F7-01 |
| Tag Kit.Npc.Tag (`DalbitNpc`) | NPC Models | LifeBodies.luau:200; Streets.server.luau:620, :827 (S) | Kit.luau:8745: "on every house NPC" | The streets reuse it; ClubLife's bodies carry none | — |
| Runtime additions to the Edit-built Building | Workspace.Dalbit.Building | Lifts.luau:1084-1090, 1111-1114 (leaf attributes and LeafTag, README §22); HostDesk.luau:599-691 (BookedGlow/Name/Wash), :203-224 (HostDeskPoint); SeatPrompts.server.luau:235-270 (SitPrompt on every Seat); FoodTablets.luau:186-200 (MENU prompts on tablet-place Seats); Tables.luau:589-602 (DalbitGrill Part); Ambience.luau:227 (WallaLevel); Playlists.luau:333-336 (S) | The build (b6) | Additive and disjoint | — |
| `CurrentCamera.CFrame` | client camera | PhotoCamera.client.luau:619; ClubShake.client.luau:180, :224; LiftRide.luau:58, :93 (C) | — | Ordered by render priority; photo mode and a ride can't happen together | — |
| PlayerGui LayerCollector.Enabled | client GUIs | PhotoHold.luau:26-40; owners Sprint.client.luau:219, SkyPanel.client.luau:190, LiftHud.luau:586, TipsyFx.client.luau:106, PartyHud.client.luau:211 (C) | PhotoHold's header contract (owners follow Kit.PhotoMode.Attribute) | The owners that switch their own GUI off follow it | — |
| Audio graph Wires | client audio | Mixer.client.luau:113, 128-129 (sources, group faders); TipsyMuffle.luau:89-90, 106 (targets) (C) | Mixer plus TipsyMuffleChains' roles (TipsyMuffleChains.luau:5-11) | Coordinated | F6-05, F6-32 |

## (b) Server-side writes every tick or frame on replicated state

| What | Writer file:line | Cadence | Changes how often | Finding IDs |
|---|---|---|---|---|
| Grill Part flare and grime (8 attributes on every grill, empty ones included) | FoodGrillHand.luau:115-121, from hand.step :139-149 (Food.server.luau:323) | every Food tick (0.5 s) | Only on a flare or grate event; nothing reads them | F1-52, F2-03 |
| Piece slabs' Grill.encode (17 attributes each) | FoodGrill.luau:129-133, :180-187 | every tick, per piece | On a flip, move or boost | F1-52 (the client decodes them every frame: F2-04) |
| Each dining player's Dine folder | Setting.luau:991-1105 (publishAll) | every pass, per dining player | On a seat or offer change | F1-52 |
| Stew Level/At/On/Scorched, per pot | EatFood.luau:250-253 (Food.server.luau:255-261) | every 0.5 s | On a spoonful or splash | F1-56 |
| HeldFill and the held copy's re-weld | EatHeldModel.luau:112-116 | every pour tick (0.1 s) | Every tick (a real change) | F1-38, F1-62 |
| NightCount, NightDark | Sky.server.luau:283-288, from nightStep :695-716 | at least once a second | Twice a sky cycle | F9-15 |
| SkyStaff on a staff player | SkyStaff.luau:126-131 | every staff request | Never after the first | F9-15 |
| DjHandoverAt | ClubLifeB2BLoop.luau:197-201 | every Tick while the ECLIPSE track is paused during an event | Every tick; the value means nothing then | F7-09 |
| WallaLevel (3 zones) | Ambience.luau:211-227, via LifeVisits.luau:93-95 and LifeController.luau:295 | every controller pass (1 s) | When the seated count changes | X16-05 |
| Rain and wind fader `Volume` (properties) | Ambience.luau:116-130 | every 0.5 s | Only while a shower fades | X16-05 |
| Walk stats | NpcWalk.luau:889-897 | every 5 s, unconditionally | In ServerStorage, so not replicated | — |
| Lift car state, hall lamps | Lifts.luau:678-681, 700-712 | checked every Heartbeat, written on change | — | F8-04 (the per-frame work, not the writes) |
| HandOn, HandKey | HandServer.luau:441-446 | sampled every 0.25 s, written on change | — | F1-58 (the scan) |
| Door leaves, hood and vent tweens, griddle tweens | DoorSwing.server.luau:70-75, 99-113; SeatResponse.server.luau:83-99; StreetPerformers.luau:163-184 | every frame during motion | Real motion | — |

**Rewrites whose rate a client sets:**
- Profile Request rebuilds the welded parts and table flair (F3-02).
- BOOK and RELEASE rebuild the room plates and glow (F4-25).
- Celeb.hold rebuilds the card and its living rig (F5-02).
- The Playing remote rebuilds the JOIN prompt and flips StowFood (F6-01).
- GustRequest triggers a gust (F6-04).

**Client writes every frame onto shared instances** (they don't replicate; listed for completeness):
- FoodClient: slab colours (F2-04), smoke rate and sizzle volume (F2-25).
- ClubRig: WashColor (F7-11) and the Rig signals (F13-01).
- RaveRig (F7-04).
- TrailClient strokes (F4-29).
- LiftDoors and LiftDisplays (F8-02).
- DanceBounce joints (F7-23).
- SkyCycle's Lighting (F9-08, F9-09).
- Drones (F9-10).
- SkyCeilingGlow (F13-15).
- LiftHud.luau:586 `Enabled` (a no-op when unchanged).

## (c) Shared state without a named owner per field (rules.md P6)

- **Food server:**
  - FoodState names writers, but wrongly (F1-34).
  - Setting.luau keeps about a dozen module-level tables (F1-07).
- **NPC house:** LifeState says only "Owner: the Life modules", and several fields have three or four writers (F4-18).
- **NPC host desk:** HostDesk.luau:113-129 keeps 14 module-level mutable tables beside LifeState, in a 1,150-line module (X16-04).
- **ClubLife:** ClubLifeState.luau:3 says only "Owner: the ClubLife modules". Each of these fields has two or three writers (X16-04):
  - S.primary: Booth :139, :195; Trip :146. Its split with S.djs is the cause of F7-01.
  - S.djs: Spawn :60; Trip :144, :214.
  - S.trips and S.tripSide: B2BLoop :188; Guest :128; Trip :355.
  - S.benched: B2BLoop :191; Guest :103, :108, :211.
  - S.onAir: Setup :58; Music :161.
- **Lifts:** module-level state in Lifts and ServiceLift (F8-05).
- **Sky:** all the state lives in the one 1,007-line Sky.server script (F9-05).
- **Streets:** Streets.server, 925 lines doing five jobs (F11-06).
- **Edit time:** Shophouse's module-level build state (F13-13).
- **These follow the rule:** FoodBus (each field's filling side is named), RaveBus, MenuState, MoonHudState, ProfileState, MusicState.

## Findings

### X16-01  SWITCH carries an empty glass to the new table with its old FoodKey, so the servers' tidy works the old table and takes the glass from the new one
- Severity: Low
- Angle: Correctness
- Confidence: Likely (I traced it statically from the put-back, through SWITCH, to LifeTidy; not run)
- Where: studio/services/ServerScriptService/DalbitFood/FoodLay.luau:199-210 (`relayEntry`); FoodMoves.luau:166-173 and :179-184 (the relays); ToolActs.luau:421-428 (`tagEmpty` at put-back); ToolWorld.luau:238-241; studio/npc/LifeTidy.luau:85, :137, :190
- Scenario:
  1. A player finishes a soju glass and puts it back on table A. ToolActs tags it with EmptyTag and FoodKey = A.
  2. They SWITCH to table B (item 38). placeMoved relays their own drinks to B. FoodRules.personal checks Owner and a personal class, and an empty glass keeps both. relayEntry rewrites only Pivot and Parent, so FoodKey still says A.
  3. LifeTidy groups vessels by FoodKey, so it posts the CollectEmpties job at A. A server walks to A and plays the collect act there.
  4. collectAt then consumes every vessel whose FoodKey is A, wherever it lies. The glass vanishes from table B with no server near it.
  5. If no server covers A's area, LifeTidy warns "no server covers table A", and the glass at B is never collected.
- Evidence:
  ```
  studio/services/ServerScriptService/DalbitFood/FoodLay.luau:208-209
  		TableItems.set(entry, { [A.Pivot] = TableItems.pivot(x, y, z, yaw) })
  		entry.Parent = world.tableFolder(toKey)
  studio/npc/LifeTidy.luau:137 		if e.key == done.key then
  studio/npc/LifeTidy.luau:190 		LifeJobs.postAt(KIND, key, nil, at, C.Priority.Tidy, collectAt)
  ```
- Fix direction: Have the move re-key a tagged vessel through one food helper that owns FoodKey and the tag. Alternatively, have LifeTidy take the table from the entry's folder rather than the attribute.
- Related: F1-53 (the same move leaves Spot and Seat stale; its fix wouldn't touch FoodKey), F4-35, X16-03

### X16-02  The held-item attributes have three writer modules and four name definitions, while the C3 contract names Eat the one writer
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - Contract: docs/detail-notes/6b/interfaces.md:641 and :662-664 (C3); Eat.luau:2-3.
  - Writers: EatWorld.luau:127-130; studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau:36-41 and :52-53, used as Celeb's instance (Celeb.luau:167) and as Bars' (Bars.server.luau:95, :284).
  - Name definitions: Hand.luau:159-160 (Hand.ATTR); Kit.luau:8384 (Kit.Profile.Held), :10913 (Kit.Food.Eat), :12738 (Kit.Celeb.Held).
  - Readers, each bound to a different definition: HandServer.luau:408 (Hand.ATTR); CelebHeld and HeldCards (Kit.Celeb.Held); ClubLifeDancer.luau:77 and DanceHudConfig.luau:99 (Kit.Food.Eat); the MOON panel (Kit.Profile.Held, through Kit.luau:10026-10028).
- Scenario:
  - C3 says Eat's hold module is the one writer of HeldItem and HeldKind, and that another system hands over a drink through `Eat.give`, "never by writing the attributes".
    - Bars does that for players (Bars.server.luau:110-113), but writes an NPC's coupe straight onto the attributes through its own CelebHeld.
    - Celeb writes the photocard the same way.
    - The three writers stay consistent only through CelebHeld's attribute-change watch and its call to Eat.drop.
  - That handshake depends on four tables holding the same two literals.
    - Kit.luau:8381-8383 says Kit.Profile.Held is to be read from Kit.Celeb.Held "once 6b2 is on main", and 6b2 is on main.
    - If C3's home (Hand.ATTR) were renamed alone, Celeb and Bars would keep writing the old name. CelebHeld's watch would then not fire when Eat takes the hand, and the card would stay welded beside the food.
  - C3's value list has drifted too. It says ECLIPSE's dance reads HeldKind in {Glass, Cup, Bottle}. GlassHold.wants matches only Kit.Bars.HeldKind ("Glass"), which is what DECISIONS b23-15 decided. And Eat writes two vocabularies (F1-42).
- Evidence:
  ```
  docs/detail-notes/6b/interfaces.md:641 - Eat (its hold module) is the one writer. Character attributes (`Hand.ATTR`): `HeldItem` and `HeldKind` (as today;
  studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau:52-53
  		character:SetAttribute(K.item, item)
  		character:SetAttribute(K.kind, kind)
  studio/services/ServerScriptService/DalbitBars/Bars.server.luau:284 		coupes.put(character, TW.Item, B.HeldKind)
  ```
- Fix direction: Make Eat's hold module (per C3) the one writer, with a typed put and clear that Celeb and Bars call. Keep the names in one table that the others import, and correct C3's writer and value lines.
- Related: F1-42, F5-02

### X16-03  Owner write paths are missing or bypassed across five systems: the sky, the NPCs, the streets, the club and the food tools write other owners' state directly
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - **Owners that rules.md P4 names but that don't exist:**
    - No `ClubEvent`: Sky.server.luau:660-663 writes ServerStorage.DalbitClub.Event directly, while its LIGHTS row (Sky.server.luau:784-790) already uses the pattern it skips, `ClubLights.request`.
    - No `Doors.hold`: LifeWalk.luau:86, LifeVisits.luau:120 and LifeController.luau:85, :317 write HoldOpen on the build's doors.
  - **Owner functions that exist but are bypassed:**
    - NpcBody.setWalkSpeed (NpcBody.luau:22, :204-207), by Streets.server.luau:475 and ClubLifeDancer.luau:157, :173.
    - DanceClient.setSpeed (DanceClient.luau:209-211, no caller), by DanceHud.client.luau:86, :228.
    - TableItems, "the one writer" (TableItems.luau:2-3), by ToolWorld.luau:239-240, :253-254 and CarriedItems.luau:83-86 (FoodKey and the empty tag, with two copies of the untag logic).
  - **Known, not re-reported:** the sky's crowd write (docs/builders/b5.md "Next steps" 2).
- Scenario:
  - Each direct write works only because of how its owner happens to behave today.
    - The street and club speeds survive only because NpcWalk.walkTo falls back to the live WalkSpeed for a body with no speed of its own, and puts `NpcBody.walkSpeed(npc, base)` back after each walk (NpcWalk.luau:870, :879). A street or club body that ever gets its own speed would have the direct write undone at the end of its next walk.
    - FoodKey has no owner to re-key it on a move (X16-01).
    - The club event has three writers, and its readers use two different sources (F4-14).
  - Nothing ties these writes to the owners, so the next owner change (a per-body speed, a door that counts its holders) breaks them silently.
- Evidence:
  ```
  docs/ops/rules.md:188-189 So the sky calls `ClubEvent`/`Crowd`, not `SetAttribute` on their folders. A build template script (DoorSwing and the
  like) that others must steer gets a small module to call (Q6): the NPCs call `Doors.hold(door, on)`, and each door's
  studio/sky/Sky.server.luau:662 		club:SetAttribute(CLUB.event, state.club == true)
  studio/streets/Streets.server.luau:475 				npc.humanoid.WalkSpeed = umbrellas:pace(SPEED, carries)
  ```
- Fix direction: Add the two owner modules rules.md names, or drop them from P4. Route the other writes through the owner functions that already exist, and move FoodKey and the empty tag into one food helper.
- Related: F4-14, F4-15, F4-08, X16-01

### X16-04  ClubLifeState and HostDesk keep shared state with no writer named per field (P6); ClubLife's deck index and DJ list have two writers each
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/club/ClubLifeState.luau:2-5 and :14-38 (the field list). Writers:
  - S.primary: ClubLifeBooth.luau:139, :195 and ClubLifeTrip.luau:145-146.
  - S.djs: ClubLifeSpawn.luau:60, ClubLifeTrip.luau:144, :214.
  - S.trips and S.tripSide: ClubLifeB2BLoop.luau:188, ClubLifeGuest.luau:128, ClubLifeTrip.luau:355.
  - S.benched: ClubLifeB2BLoop.luau:191, ClubLifeGuest.luau:103, :108, :211.
  - S.onAir: ClubLifeSetup.luau:58, ClubLifeMusic.luau:161.
  - Also studio/npc/HostDesk.luau:113-129: 14 module-level mutable tables in a 1,150-line module, beside LifeState.
- Scenario:
  - P6 asks for "one State module per system … the header lists each field and its one writer module. No module-level mutable tables elsewhere." ClubLifeState says only "Owner: the ClubLife modules".
  - The cost is already visible. ClubLifeBooth owns S.primary as an index into S.djs, but ClubLifeTrip removes DJs from S.djs and patches S.primary itself. Its off-by-one leaves the index past the end of the list, which kills the B2B controller (F7-01).
  - HostDesk keeps its party queue, holds, invites, bookings and seat maps as module locals, so there is no state record to hand in for tests. It is also past the ~1,000-line split rule.
- Evidence:
  ```
  studio/club/ClubLifeState.luau:3 -- start or changes while the crowd runs, in one table. Owner: the ClubLife modules of ServerScriptService.DalbitClub,
  studio/club/ClubLifeTrip.luau:144-146
  	table.remove(S.djs, booth)
  	if S.primary > booth then
  		S.primary -= 1
  studio/club/ClubLifeBooth.luau:139 	S.primary = to
  ```
- Fix direction: Name one writer per ClubLifeState field, and give S.djs and S.primary one owner function (the booth's) that removes a DJ and fixes the index together. Move HostDesk's tables into a state record that is handed to it.
- Related: F7-01, F4-18, F8-05, F1-34

### X16-05  WallaLevel and the rain and wind faders are rewritten on a timer whether or not they changed
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (whether an unchanged attribute or property write replicates is engine behaviour; the Lua work is certain, but small)
- Where: studio/sound/Ambience.luau:211-227 (`walla`: four FindFirstChild calls per zone, then SetAttribute), called per zone from studio/npc/LifeVisits.luau:93-95 on every controller pass (LifeController.luau:295; Kit.Npc.ControlTick = 1 s, Kit.luau:8729); Ambience.luau:116-130 (every Kit.Sound.Rain.interval, 0.5 s, Kit.luau:810)
- Scenario:
  - **Walla.** The house's seated count changes only as parties sit and leave. Yet every second Life pushes each zone's level through Ambience.walla, which walks down to the zone model under Workspace.Dalbit.Building.Sound and writes WallaLevel again.
  - **Rain and wind.** The rain loop writes every rain fader's and portal wind fader's Volume twice a second, all day, though the level is 0 except while a shower fades.
  - Both sit on replicated Building instances.
- Evidence:
  ```
  studio/npc/LifeVisits.luau:93-94
  	for name, level in HouseRules.walla(seated, S.seatsByZone, C) do
  		Ambience.walla(name, level)
  studio/sound/Ambience.luau:227 	model:SetAttribute(W.attribute, WallaRules.level(level))
  studio/sound/Ambience.luau:125 			fader.Volume = level
  ```
- Fix direction: Keep the last value written for each zone and fader, and write only on a change. Ambience owns both, so the check belongs there.
- Related: F1-52, F1-56, F9-15 (the same pattern elsewhere)

## Corrections to system findings

- **F1-53:** the line references are wrong. Its Where cites FoodLay.luau:280-291 for `relayEntry` and its Evidence cites FoodLay.luau:289-290, but FoodLay.luau has 238 lines. `relayEntry` is at FoodLay.luau:199-210, and the quoted lines are 208-209. The Setting.luau references (1402-1403, 1446) are correct. The finding stands; the stale FoodKey on the same move is new (X16-01).
- **F4-14, no change:** I checked the one path that could make its "actual disagreement is Speculative" concrete: a server starting inside an event night, where the sky's first step runs before ClubLife and Life have made the club folder, which `enforce` (Sky.server.luau:660-663) would skip silently. It can't happen. NightCount counts only dusks after the server's start, and night 0 is never an event (`number > 0 and number % cadence == 0`, NightCount.luau:103-105), so the first event night is the third after start.
- **Inventory rows, not findings:**
  - The 6b inventory says DanceClient.setSpeed is "called by DanceHud". Nothing calls it; DanceHud writes the attribute itself.
  - The 4b inventory calls MenuServer's remote maker idempotent. Only the folder is; each remote is destroyed and remade (MenuServer.luau:95-104).

## Coverage

- **Verified directly in the code:**
  - Every `SetAttribute(` under studio/: 329 runtime calls outside studio/build and studio/context, plus the runtime templates ClubRig.client and DoorSwing.server and Kit.luau's 7. I grouped them by resolved name and checked every name written from more than one file.
  - Every runtime `AddTag(`, every `Humanoid.WalkSpeed` assignment, every RemoteEvent `Instance.new` site, and every `Claims.claim` and `Claims.release`.
  - Writers and readers of HoldOpen, HeldItem/HeldKind (all four name definitions), FoodKey and the empty tag, `Event` and `EventDancers`, the Crowd level, `WashColor`, `Setting_*` and the dance speed.
  - The headers of the State and Bus modules, and the writers of ClubLifeState's fields.
  - The sky's `enforce` path and NightCount's start, the walla and rain loops, and the SWITCH relay path (FoodMoves, FoodLay, ToolActs, ToolWorld, LifeTidy, TidyRules).
  - The PhotoHold, Mixer and TipsyMuffleChains contracts, and the client prompt writers (PlaceClient, SeatMenuClient, SeatClient, TowerClient, LiftPrompts, HousePrompts, DanceHudDance).
- **Taken from inventories, line ranges not re-verified** (spot-checked where marked):
  - HostDesk.luau:599-691 and :203-224, SeatPrompts.server.luau:235-270, Celeb.luau:137-165 (spot-checked).
  - Setting.luau:991-1105 and :1249, Eat.luau:337-370, EatHeldModel.luau:58-64, LifeWalkers.luau:277, LiftRide.luau:58.
  - The client per-frame rows in (b), which come from their system findings.
- **Not reached:**
  - A sweep of every property assignment. I checked only WalkSpeed, ActionText, Enabled, MaxActivationDistance, Style, fader Volume, emitter Rate, camera and leaf CFrame, and Wire ends.
  - The Edit-time attribute writers in studio/build and studio/context. They are single-writer constructors per the 13a/13b inventories, and I didn't re-verify them.
  - Whether an unchanged SetAttribute or property write replicates: that is engine behaviour, so the efficiency rows are Likely.
