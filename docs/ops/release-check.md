# Release check: the clean Play run before publishing

Open when the place is about to be published: after 6a and 5o are on main and built in the place, and b1's 5o
close is done (its `*_Pre5o` backups deleted, `LiftStub` gone). A Sonnet subagent of the place holder runs session 1
(one Play run over the route) in MOONLIGHT (placeId `104997607967276`, picked by placeId, never by instance id); the user
starts session 2's clients and does section 4. The gates themselves are in [gates.md](gates.md); the place's build
steps and its lean Play run are in b1's `docs/detail-notes/5o/place-runbook.md` (§6), 6a's in
`docs/detail-notes/6a/runbook.md`; section 5 below holds the longer 5o checks, which are not part of the release gate.

## 0. Before Play (Edit)

1. The runner works for the holder of the place slot ([place.md](place.md)): Play mode affects every session.
2. `list_roblox_studios`; pick MOONLIGHT by placeId (TestPlace and TestPlace2 are open too). `get_studio_state` is
   Edit.
3. Snapshot rows of `Workspace.Dalbit.Building` equal `studio/snapshots/building.sums` ([gates.md](gates.md),
   "Snapshots"). The Building's rows do not see the lift leaves' lock or tags, so 5o's rebuild leaves them equal.
   `context.sums` is not compared (the Context is rebuilt with the Sky Garden), and the district and the garden have no
   `.sums`. A mismatch: stop and report (an unsaved or wrong place).
4. Read and record: `workspace.StreamingEnabled` (true), `workspace.FallenPartsDestroyHeight` (equal to
   `require(game.ServerStorage.DalbitContext.ContextPlan).FALL_Z`), and, each in a `pcall`,
   `game.SoundService.DefaultListenerLocation` (Character), `game.SoundService.AcousticSimulationEnabled` (true),
   `game.TextChatService.ChatVersion` (TextChatService: the `/sky` commands need it),
   `game.StarterPlayer.EnableMouseLockOption` (false: Shift is Sprint's). What `execute_luau` can't read,
   try with `inspect_instance`, else list it for the user (section 4).
5. **The scripts and leftovers.** `ServerScriptService` holds `DalbitClub`, `DalbitLifts`, `DalbitNpcs`, `DalbitPlayer`,
   `DalbitSky`, `DalbitSound` and `DalbitStreets`; `ReplicatedStorage` holds `DalbitClub`, `DalbitLifts`, `DalbitNpcs`,
   `DalbitPlayer`, `DalbitSky` and `DalbitSound` (`default.project.json`);
   `ReplicatedStorage.DalbitLifts` holds only `LiftClient` and `Rumble`; `ServerStorage` holds no `*_Pre5o` backup. `workspace.DalbitContext.SkyGarden` and `workspace.DalbitDistrict` exist.
6. **The part total is under the cap** ([rules.md](rules.md), "The part cap"): the BaseParts under
   `workspace.Dalbit.Building`, `workspace.DalbitContext` and `workspace.DalbitDistrict`, summed, with the count per
   root recorded.
7. **The music's metadata (offline, from the repo root on main).** The cues test
   ([adding-music.md](adding-music.md), section 4) ends `ALL PASS`:


       python3 studio/gates/luau_bundle.py studio/club/tests/cues.luau kit \
         docs/detail-notes/eclipse-cues/cues.md ls:docs/detail-notes/eclipse-cues studio/npc/tests/kit.luau

   It checks every show venue's lists (Kit.ShowVenues, through VenueLists) for logs and cues.md sections; a hand cue
   map or tempo belongs on ECLIPSE's tracks only, and one on another venue's key fails.
   A failure: stop and report (the save waits for the fix). Report each `WARN` line for the user: an ECLIPSE track with
   no cue map ships on the light rig's loudness detector, so it ships only by the user's choice.
8. **The show numerics came from the plain interpreter (offline, from the repo root on main).** A delivery's final
   numerics generation and proofs run on it, because native `%` differs from the VM's once its operand passes 2^53, so a
   difference is caught before anything ships. This ends `PASS`:


       python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py --check --plain

   The delivery's own steps are `generate_numerics.py --plain` and `sh studio/club/tests/show/eclipse_proofs.sh --plain <ref>`
   against its base ([the procedure](../detail-notes/45-precomputed-shows/README.md#generation-and-required-validation)).
   A failure: stop and report (the save waits for the plain generation).

Conventions: world = (plan x, height, -plan y). Heights: lower floor 0, stair landing 10, main floor 20; every lift floor's
level (G, 150, 151, 181) is `Kit.Lifts.Floors[key].z` (server). Client calls are `execute_luau` with datamodel Client, server calls with Server.
Move the character on the plate by a client `PivotTo` to 4 above the floor; **reach G and 181 only by riding**: the
ride streams the destination in (`RequestStreamAroundAsync`), a long teleport does not.

## 1. Session 1: one player (Play, the owner)

`start_stop_play` to start; wait 60 s (the house fills at server start).

### 1.1 At the spawn

1. **Console**: `get_console_output`. Pass: no errors from our scripts (DalbitNpcs, DalbitLifts, DalbitSky,
   DalbitSound, DalbitClub, DalbitStreets, the district's and the Building's scripts); no "Failed to load
   animation" (the 6a and 6e ids are group-owned: they load only in a place of the DALBIT group); no track "didn't
   load". The `rbxassetid://203785492` lines are Studio's. List every Life, ClubLife or Streets "set onto" warning
   with its reason (allowed, but reported).
2. **Spawn**: the root stands on the main floor in the lift lobby, about plan (68, 138), height about 23.
3. **The house's NPCs (server)**: bodies are named by their look (HouseLooks), not by the roster, so the staff are
   told by the look names of `HouseLooks.STAFF`.
   ```lua
   local K = require(game.ServerStorage.DalbitBuild.Kit)
   local HL = require(game.ServerScriptService.DalbitNpcs.HouseLooks)
   local N = K.Npc
   local staff, n = {}, { staff = 0, guests = 0, seated = 0, moved = 0 }
   for _, pool in HL.STAFF do for _, look in pool do staff[look.name] = true end end
   for _, e in N.Staff do staff[e.name] = true end -- a post with no look pool: named by its roster entry
   local before = {}
   for _, m in workspace.DalbitHouse:GetChildren() do before[m] = m:GetPivot().Position end
   task.wait(10)
   for m, p in before do
     local h = m.Parent and m:FindFirstChildOfClass("Humanoid")
     if h then
       if staff[m.Name] then n.staff += 1 else n.guests += 1; if h.SeatPart then n.seated += 1 end end
       if (m:GetPivot().Position - p).Magnitude > 2 then n.moved += 1 end
     end
   end
   n.ceiling = math.max(N.ThinFloor, N.Cap - #game.Players:GetPlayers() * N.ThinPerPlayer)
   n.crowd, n.crowdWant = #workspace.DalbitCrowd:GetChildren(), K.ClubLife.Dancers + 1
   return n
   ```
   Pass: staff equals `#K.Npc.Staff`; guests at most the ceiling (the house's seats can only lower it) and at least
   `Npc.ThinFloor`; at least half the guests seated; at least one NPC moved; the crowd equals `crowdWant` (ECLIPSE's
   dancers and Hina). Roots off the plate are fine (parties ride up from G); a root under `FALL_Z` is a fail.
4. **Persistent streaming (client)**: the BaseParts under `workspace.DalbitContext`, less those under its `SkyGarden`,
   equal the server's count of the same parts (the towers, OwnTower and the Taxis are Persistent; the garden's
   sub-models are Atomic and stream by distance). Record the client's BaseParts under `workspace.DalbitDistrict`
   (n0: the Persistent OwnTowerPodium only, far under the server's count).
5. **The sky panel (client)**: `LocalPlayer:GetAttribute("SkyStaff")` is true and `PlayerGui.SkyPanel` exists (the
   Studio player is the owner; if not, report it and skip 6).
6. Fire `game.ReplicatedStorage.SkySync.Request:FireServer("Cue", "Night")`. Pass: the server's
   `ReplicatedStorage.SkySync` Cue reads Night; after 25 s the client's `Lighting.ClockTime` equals
   `SkySync.Keys.Night:GetAttribute("ClockTime")` and holds. Then `("RainCue", "On")`: RainStart is set.
   Then `("Cue", "Cycle")` and `("RainCue", "Auto")`: Cue Cycle, CycleStart unchanged.
   Then the staff teleport: `("Teleport", key)` for each key of `SkySync.Panel`'s `Teleports` (G, 150, 151, 181),
   each after the last one's fade has come back in. Pass: each lands in that floor's lift lobby, the character's root
   over `Kit.Lifts.Floors[key].teleport` (plan 61.5, 134 at the floor's level), with the screen faded out and back;
   fired again while the player's `LiftCar` attribute is set (standing in a car), it is refused: no fade and no move.
7. **The NPC lift rides (server)**: start a watcher that counts the rides no player is in, by whether they start at the
   street floor (a party arriving) or end at it (a party leaving); 1.4 reads it.
   ```lua
   local street = require(game.ServerStorage.DalbitBuild.Kit).Npc.StreetFloor
   local S = game.ServerStorage
   S:SetAttribute("RelUp", 0); S:SetAttribute("RelDown", 0)
   for _, car in game.ReplicatedStorage.DalbitLifts.Cars:GetChildren() do
     car:GetAttributeChangedSignal("Riding"):Connect(function()
       if not car:GetAttribute("Riding") then return end
       task.wait(0.3) -- the ride's other attributes and the riders' LiftCar settle
       for _, p in game.Players:GetPlayers() do if p:GetAttribute("LiftCar") == car.Name then return end end
       local key = if car:GetAttribute("RideFrom") == street then "RelUp" elseif car:GetAttribute("RideTo") == street then "RelDown" else nil
       if key then S:SetAttribute(key, S:GetAttribute(key) + 1) end
     end)
   end
   return "watching"
   ```

### 1.2 The route

At each stop: `PivotTo`, wait 3 s, then read the music on the client:
```lua
local sync = game.ReplicatedStorage.SoundSync
local out = {}
for _, p in game:GetService("CollectionService"):GetTagged(sync:GetAttribute("Tag")) do
  local f = p.Parent:FindFirstChild(p.Name .. "Fader")
  local off = p.TimePosition - (workspace:GetServerTimeNow() - (p:GetAttribute("TrackStart") or 0))
  table.insert(out, string.format("%s %s playing %s off %.2f", p.Parent.Name,
    f and string.format("%.2f", f.Volume) or "-", tostring(p.IsPlaying), off))
end
return table.concat(out, "\n")
```
Pass at every plate stop: the stop's zone fader reads 1 and every other 0 (one music source per spot); every tagged
player plays with `off` within SoundSync's Tolerance. NPCs: at least one `DalbitHouse` NPC streamed in within 40
studs at each stop marked N (`DalbitCrowd` in ECLIPSE).

| # | Stop | Plan (x, y) | Floor | Fader at 1 | N |
|---|---|---|---|---|---|
| 1 | Hall | (68, 100), then (68, 30) | 20 | Sound_Dj | |
| 2 | North dining | (86, 200) | 20 | Sound_Dining | N |
| 3 | South dining | (125, 60) | 20 | Sound_Dining | N |
| 4 | Core-side dining | (121, 155) | 20 | Sound_Dj | N |
| 5 | East wing | (220, 120) | 20 | Sound_Dining | N |
| 6 | Portal | (172, 120) | 20 | Sound_Dj | |
| 7 | Terrace | (162, 64) | 20 | Sound_Dj | N |
| 8 | Kitchen | (20, 150) | 20 | Sound_Dj | N |
| 9 | Restrooms (main) | (22, 92) | 20 | Sound_Dj | |
| 10 | Stair: top, landing, foot | (56, 96), (68, 57), (82, 100) | 20, 10, 0 | Dj, then Hwa, then Hwa | |
| 11 | HWA lower, by the cross | (98, 135) | 0 | Sound_Hwa | N |
| 12 | Glass bar | (78, 22) | 0 | Sound_Hwa | N |
| 13 | Communal grill | (60, 190) | 0 | Sound_Hwa | N |
| 14 | Bar lounge | (115, 75) | 0 | Sound_Hwa | N |
| 15 | North private room | (83, 212) | 0 | Sound_Hwa | |
| 16 | West private room | (20, 151) | 0 | Sound_Hwa | |
| 17 | Restrooms (lower) | (40, 60) | 0 | Sound_Hwa | |
| 18 | UMBRA | (190, 45) | 0 | Sound_Umbra | N |
| 19 | ECLIPSE, the pit | (195, 170) | 0 | Sound_Eclipse | N |
| 20 | Lower lift lobby | (68, 134) | 0 | Sound_Hwa | |

The stair (10): walk it with `character_navigation` top to landing to foot, reading the root after each move
(it can stop short); the Dj and Hwa faders sum to 1 all the way.

### 1.3 The lifts and the outdoors: 150 to G, 181, 150, 151

The user's route for the 5o run (brief 15 §5): ride G, 181, 150, 151 with the HUD, walk the street at G and the Sky
Garden at 181, and check the console. The player starts it at the lower lift lobby (route stop 20), so the first ride
is 150 to G.

A ride (client, from a lift lobby):
1. Step to the nearest call panel: the `ProximityPrompt` under `workspace.DalbitLifts` nearest the root; `PivotTo` 4
   studs from it toward the lobby's centre; `prompt:InputHoldBegin()`, wait its `HoldDuration`, `InputHoldEnd()`
   (fallback: `user_keyboard_input` E).
2. Poll `game.ReplicatedStorage.DalbitLifts.Cars` for a car with `Floor` this floor and `DoorState` Open; `PivotTo`
   into its `Cab` (`workspace.DalbitLifts[car]:FindFirstChild("Cab", true)`).
3. Wait for `LocalPlayer:GetAttribute("LiftCar")` to name the car; `PlayerGui.LiftHud.Enabled` is true.
4. `game.ReplicatedStorage.DalbitLifts.LiftRequest:FireServer(carName, "Floor", dest)`, with `carName` the car's
   name as a string (the server ignores an Instance).

Pass: DoorState goes Closing, Closed, and `Riding` true with `RideTo` dest; the doors open at dest about
`RideDuration` after `RideT0` (`Kit.Lifts.RideFar` for a far ride, `RideNear` between 150 and 151); the root rises or
falls by exactly `Floors[dest].z - Floors[here].z` (server Kit, within 0.5); the HUD shows inside and hides once the
root has stepped out into the lobby; no console error from DalbitLifts. The camera rumble is felt, not measured: the
user feels it in 2.2.

1. **150 to G, then the street.** At G, wait 10 s, then on the client: the BaseParts under `workspace.DalbitDistrict`
   (n1) far above n0; a ray down from the root hits the lobby floor; the root's height holds for 10 s; the Humanoid
   alive and not respawned. Walk from the G hall out onto the plaza and the boulevard's sidewalk and back
   (`character_navigation`); at each stop the ray down hits paving and the root stays above `FALL_Z`. The cars move: a
   car under `workspace.DalbitDistrict.Traffic` has another pivot 2 s later (client). The street's NPCs (server):
   ```lua
   local before = {}
   for _, m in workspace[require(game.ServerStorage.DalbitBuild.Kit).Streets.Folder]:GetChildren() do
     if m:FindFirstChildOfClass("Humanoid") then before[m] = m:GetPivot().Position end
   end
   task.wait(10)
   local n, moved = 0, 0
   for m, p in before do
     n += 1
     if m.Parent and (m:GetPivot().Position - p).Magnitude > 2 then moved += 1 end
   end
   return n .. " bodies, " .. moved .. " moved"
   ```
   Pass: at least one body and at least one moved (walkers have bodies only near a player; the keepers stand still).
2. **G to 181, then the garden.** At 181: the client's BaseParts under `workspace.DalbitContext.SkyGarden` are near the
   server's; the ray down hits the paving; the root holds. Walk out along the axis walk and back
   (`character_navigation`); nothing falls or goes missing near the player.
3. **181 to 150, then 150 to 151.** Back at the spawn's lobby on 151. Fader checks are for the plate only: at G and 181
   the floor weight puts Hwa or Dj at 1 with their emitters far out of hearing.

### 1.4 Close session 1

1. `get_console_output` again (as 1.1.1); NPC census again (1.1.3): no NPC root under `FALL_Z`, the crowd still
   `crowdWant`. Read the lift watcher (1.1.7): `game.ServerStorage:GetAttribute("RelUp")` and `("RelDown")` are each at
   least 1 (parties came up from G and left down to it; if the run was shorter than `Kit.Npc.Venues.Hwa.stay`'s upper
   bound, report RelDown as open).
2. Stop Play (`start_stop_play`); `get_studio_state` is Edit.

## 2. Session 2: two players (the user starts it)

Deferred to live play (the user's call): this release checks these in the published game, not in Studio. The
sprint and the lift doors and call prompts are checked in a one-player Play run instead.

1. Ask the user: Test > Clients and Servers, 2 players, Start. Wait for both characters.
2. `list_roblox_studios` again: the server and each client may list as their own instance with the same placeId.
   Identify each by `game:GetService("RunService"):IsServer()` and `Players.LocalPlayer.Name` (Player1, Player2).
   Where a client can't be reached, read its mirror on the server (`LiftCar`, root positions, SkySync, the tagged
   players' `TrackStart`) or ask the user to read the value in that window's command bar.
3. Neither test player is staff (negative user ids): no `PlayerGui.SkyPanel` and no `SkyStaff` on either. A
   forged `SkySync.Request:FireServer("Cue", "Night")` from a client changes nothing.
4. Sprint (each client): hold Shift and the character runs faster (`Humanoid.WalkSpeed` is the base times
   `Kit.Player.SprintScale`, read on the client), returns to the base on release, and does nothing while typing in chat.

### 2.1 Seat reserve and thinning (6a)

The reserve: every zone keeps `Kit.Npc.FreeTablesFloor` tables free for players, and players' tables send NPC
parties home (they pay and walk out). The thinning: NPC guests are `Cap` less `ThinPerPlayer` per player, never
under `ThinFloor`.
1. Server census (1.1.3) 3 minutes after the second join. Pass: guests at most the two-player ceiling.
2. Free tables (server): the zones' tables as the house sees them (`SeatGroups`, `Claims`, `Seating`):
   ```lua
   local D = game.ServerScriptService.DalbitNpcs
   local SG, Claims, Seating = require(D.SeatGroups), require(D.Claims), require(D.Seating)
   local N = require(game.ServerStorage.DalbitBuild.Kit).Npc
   local out = {}
   for zone, s in Seating.stats(SG.view(SG.scan(workspace.Dalbit.Building, N), game.Players:GetPlayers(), nil, N)) do
     table.insert(out, string.format("%s tables %d free %d npc %d need %d", zone, s.tables, s.freeTables, s.npcTables,
       Seating.required(s.tables, N)))
   end
   table.sort(out)
   return table.concat(out, "\n")
   ```
   Pass: each zone's free count is at least its `need`.
3. Pick a zone whose free count equals its `need` and that has an NPC table (`SG.scan` groups: `g.zone`, `g.seats`; a
   table is free when no seat has an `Occupant` and `Claims.isFree(seat)`); sit Player1 and Player2 at free tables of it
   (server: `seat:Sit(character.Humanoid)`). Pass within 3 minutes: one NPC party there stands (its guests' `SeatPart`
   nil) and walks out by the lift lobby, nobody vanishes in view, no NPC sits at either player's table. Watch
   for a server bringing the tablet to a seated player (the Visit; note it, not gated). Stand both players up
   (`Humanoid.Sit = false`). If no zone is at its floor, report the eviction as unread (6a's runbook item 14 has the
   census).

### 2.2 A shared ride

Both players at the main floor's lift lobby; Player1 calls (1.3 step 1); both `PivotTo` into the opened car; Player1
fires `LiftRequest(car, "Floor", "150")`. Pass: both players' `LiftCar` name the car during the ride, both roots
move by `Floors["150"].z - Floors["151"].z`, the doors open `RideDuration` (the near ride, `Kit.Lifts.RideNear`)
after `RideT0`, both HUDs show inside and hide outside (the user looks at a window the agent can't reach), and the
user feels the camera rumble. A second call from the other bank's panel sends that bank's car. A player standing in
the door line while the doors close: DoorState goes back to Opening, at most `Kit.Lifts.ReopenLimit` times per closing.

### 2.3 Synced music

On each client run 1.2's music read at about the same time. Pass: on both, every tagged player has the same
`Track` attribute per zone and `off` within SoundSync's Tolerance (both measured against the one server clock).

### 2.4 Synced sky

1. Cycle: read `Lighting.ClockTime` on client A, then B, then A. Pass: B's value lies between A's two (the same
   day, the same clock).
2. Held: on the server set `ReplicatedStorage.SkySync`'s Cue to Sunset (it eases 20 s); after 25 s read on both
   clients `Lighting.ClockTime` and the lit floors:
   ```lua
   local n = 0
   for _, d in workspace.DalbitContext:GetDescendants() do
     if d:IsA("BasePart") and d.Name == "Lit" and d.Transparency < 1 then n += 1 end
   end
   return string.format("%.3f %d", game.Lighting.ClockTime, n)
   ```
   Pass: the same ClockTime (`SkySync.Keys.Sunset`'s) and lit counts within a few of each other (a floor line whose
   switch hour falls on the eased ClockTime can round differently on each client; time-of-day.md). Set Cue back to
   Cycle.
3. Console on the server and both clients: as 1.1.1. Then the user stops the test; `get_studio_state` is Edit.

## 3. After Play and the report

1. Edit: the Building's rows still equal `building.sums` (section 0 step 3); no Play-only folder saved
   (`Workspace.DalbitHouse`, `DalbitCrowd`, `DalbitLifts` and `DalbitStreets` absent in Edit).
2. Report to the holder: one line per check (pass or fail with the numbers read), the part count per root against the
   cap, the "set onto" warnings, n0 and n1, the lift watcher's two counts, and anything left for the user. The runner
   fixes nothing.

## 4. The user's publish checklist

The place is already live (6e), so this is an update: Publish overwrites it.

1. The release check passed, its section 0 steps 7 (the music's metadata) and 8 (the show numerics) included; Studio in
   Edit; no Play running.
2. ServerStorage holds `DalbitBuild`, `DalbitContext`, `DalbitAnims` and `__Rojo_SessionLock` (the director's Rojo
   stays connected; it is harmless in the file). Any `Building_*`, `DalbitBuild_*` or `*_Pre5o` backup, or the
   5c1 backups (listed in `docs/STATE.md`), is a leftover: b1 deletes its own; the others go only with your yes.
3. Settings:

   | Setting | Value | Who |
   |---|---|---|
   | Workspace.StreamingEnabled | true | already set (5a) |
   | ModelStreamingMode | the towers, OwnTower and the podium Persistent; district models, Traffic, the Sky Garden's sub-models, the lift cars and ECLIPSE's Rig Atomic; the district's Ground plates Default | set by the constructors at build time; nothing by hand |
   | Workspace.FallenPartsDestroyHeight | `ContextPlan.FALL_Z` (under the street) | b1 sets (`Build5o.settings()`); you confirm Properties reads `FALL_Z`, and set it only if b1's write was refused |
   | Workspace.StreamingTargetRadius, StreamingMinRadius | defaults | already set; you read both from Properties for the record |
   | Workspace.StreamOutBehavior, StreamingIntegrityMode | defaults | already set |
   | SoundService.DefaultListenerLocation | Character | already set (5d) |
   | SoundService.AcousticSimulationEnabled | true | already set (5d) |
   | StarterPlayer.EnableMouseLockOption | false (Shift sprints; no Shift Lock) | already set (the user's choice) |
   | Lighting | the frozen golden hour | unchanged; the sky's day runs on the clients |
   | Game Settings > Avatar | R15 | unchanged; confirm |
   | Ownership | the DALBIT group (the 6e and 6a animations are group-owned) | confirm |
   | Security | Allow Copying, HTTP requests, API services, third-party teleports and sales off | confirm |
   | The spawn | one SpawnLocation, LobbySpawn on 151 | unchanged |

4. **Save first**: File > Save (Ctrl+S). Studio's file is saved only by you.
5. Then File > Publish to Roblox.
6. Re-check the maturity questionnaire against what shipped since the last publish (UMBRA's card table and chips,
   6a's NPCs in catalog clothing, 5o's shops, street and Sky Garden).
7. After publishing: join the live game, press F9 for errors and audio or animation load failures, ride a lift
   to G and to 181 and walk a few rooms.

## 5. The longer 5o checks (the district, the Sky Garden, the lifts, the sound and the sky)

The long list that 5o's lean place gate (DECISIONS 5o-29) leaves out. It is not part of the release gate (sections 0 to
3): the director asks for a check here only when a fault points at it. Each is a Sonnet subagent's work in MOONLIGHT; the
place holder reads the results with the report (section 3). The place's build steps are in
`docs/detail-notes/5o/place-runbook.md`.

### 5.1 Studio-only looks and counts (Edit)

Move the editor camera first, wait, then capture at the same position (TOOLING, phase 5b: local lights render from
the editor camera): `workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, target); task.wait(2.5)`, then
`screen_capture` with the same camera. World = (plan x, GROUND_Z + z, -plan y) on the ground (`ContextPlan.GROUND_Z`);
(plan x, z, -plan y) elsewhere. Each is a look for the holder and the director, kept as a capture only where it shows a fault.
1. **Car wedge slopes**: the six car types' nose and tail wedges slope the right way (Traffic, parked at t = 0).
2. **Awnings**: the shophouse awnings' pitch and their ends against the facades.
3. **Sign legibility**: Korean over English on the brass, painted and fabric signs at street distance; the few
   backlit boxes (about one shop in four) at Kit.Glow.
4. **Glass behind glass in the shops**: Roblox draws no transparent part behind a Glass part (TOOLING): the six
   enterable shops' fridges, cases and goods seen through the shopfront glass.
5. **The noodle steam**: the noodle bar's (`DistrictPlan.SHOPS`, kind "noodle bar") pot steam's look.
6. **The jeongja roof**: the hips, the giwa rows and the apex cap (Sky Garden, plan (136, 56)).
7. **The lobby pavilions against each tower's face**: the six near towers' street lobbies (NW, NE-a, NE-b on their
   south faces, E on its west face, SE and SW on their north faces) meet their tower's face flush.
8. **Dragon Garden's crown posts and spine collars** (SE, plan centre (420, -470)): the posts and collars land on
   their rings.
9. **DistrictPlan's source loads**:
   `return #game.ServerStorage.DalbitContext.DistrictPlan.Source` equals the file's bytes (`wc -c
   studio/context/DistrictPlan.luau`), and step 4's build ran from it.
10. **The sound and the day-night tags are built** (one call; the counts are `docs/detail-notes/5o-atmos/design.md`'s): in
    `DalbitDistrict`, 43 Atomic `Sound_Traffic_<i>_<j>` / `Sound_Walla_<i>_<j>` models, each with one AudioPlayer
    (`StreetTraffic` or `StreetWalla`, Volume 0.3) and 725 carriers in all; 20 `Crossing_<node>` models, each a
    `Crossing` player (Looping and AutoPlay false) and 116 carriers in all tagged `DalbitCrossing` with Node and Phase;
    `Traffic.StreetSound` Enabled with HumAsset1, HumAsset2 and CrossingTag. In `DalbitContext.SkyGarden`: `Sound_Wind`
    (`Wind`), `Sound_Water` (`GardenWater`), `Sound_Garden` (`Birds`, `Insects`, `BirdsFader`, `InsectsFader` at
    Volume 1, tagged `DayNight`, Sound "day" / "night", FadeS 8).
11. **The DayNight tags by group** (the offline mock's counts; `CollectionService:GetTagged("DayNight")`, by part name and OnAt): street, by
    kind: LampLens 382, StallLamp 4, ShelterLight 1; all day, OnAt 0: SignLight 245, ShopGlow 433, CeilingGlow 20,
    LobbyGlow 6, CanopyGlow 2 (Shophouse) and DownlightGlow 10, CoolerGlow 2, Lantern 5, LampHead 1, HoodGlow 1,
    CaseGlow 1 (the shops); garden, by kind: BollardLens 15, StepLight 6, Lantern 4, Uplight 4; and the 2 faders.

### 5.2 Play with two players

Start the two-player local test: `start_stop_play` if the MCP can start more than one client; otherwise the user starts
Test > Clients and Servers with 2 players and the holder reads the server and clients through `execute_luau`
(datamodel Server or Client). In the server, first:
- `Workspace.DalbitLifts` holds Lift1 to Lift6 and the landings of all four floors;
  `game.ReplicatedStorage.DalbitLifts.Config:GetAttribute("Floors")` is `"G,150,151,181"`.
- **The pathfinding walk** (`studio/gates/pathfinding.luau`, datamodel Server), with every swing door held open first
  (the ECLIPSE flush door, both UMBRA bookcases, the four restroom doors), waiting `SWING_TIME` plus a margin:
  ```lua
  for _, s in workspace.Dalbit.Building:GetDescendants() do
    if s:IsA("Script") and s.Name == "DoorSwing" then s.Parent:SetAttribute("HoldOpen", true) end
  end
  task.wait(require(game.ServerStorage.DalbitBuild:Clone().Kit).Detail.SWING_TIME + 1)
  return "held"
  ```
  Pass: 0 `FAIL` beyond the baseline recorded in `docs/ops/gates.md` "Walkability gate in Play mode", and both negative controls behave (open `ok`, narrowed `FAIL`).

The checks (each: the call, then the server's attributes `ReplicatedStorage.DalbitLifts.Cars.<car>` Floor, DoorState,
Calls and the characters' root Y read back):
1. **A ride from every floor to every floor**: G, 150, 151, 181, each to the other three (12 rides). Walk a player to a
   bank's call panel (`character_navigation`), press its prompt (`user_keyboard_input` E), wait for a car's DoorState
   Open, walk in, choose the floor on the HUD (`user_mouse_input`, or from the client:
   `game.ReplicatedStorage.DalbitLifts.LiftRequest:FireServer(carName, "Floor", key)`). Pass: the doors shut, the counter
   runs (`Kit.Lifts.RideFar`; `RideNear` for 150 and 151), the chime, the doors open at the destination, the rider's
   root Y is the destination's `Kit.Lifts.Floors[key].z` plus the same height above it, the HUD's floor reads the
   destination.
2. **Shared rides**: both players in one car, one picks a floor; both arrive together. A second call from the other
   bank's panel sends that bank's car.
3. **The door reopen**: a player standing in the door line while it closes: DoorState goes back to Opening, at most
   ReopenLimit times per closing.
4. **The HUD only inside**: the player attribute LiftCar is set only while the root is in a Cab, and the HUD shows
   only then (the client's PlayerGui), on both players.
5. **NPC tickets** (6a): house parties ride up from G (arrive with from) and open at their floor; departing parties
   ride down to G and walk out at the street (5o-peds' StreetGuests); no party stuck past its timeout + OpenHold.
6. **The street and the garden**: a player rides to G and walks out of the G hall onto the plaza, crosses at a signal
   and climbs to the +24 deck; another rides to 181 and walks the axis walk to the jeongja's stepping stones and the
   observation deck. On the client, the district's and the garden's models stream in near the player
   (`ModelStreamingMode` Atomic), the skyline stays (Persistent). Nobody is removed at the street
   (FallenPartsDestroyHeight). The cars move and the signals change on the clients; the walkers get bodies near the
   players.
7. **Console**: no errors from DalbitLifts, the district's client scripts, DalbitStreets or DalbitNpcs
   (`get_console_output`); the known `rbxassetid://203785492` lines are Studio's.

**Sound and sky (checks 8 and 9).** The Play agent cannot hear: each check reads the state with `execute_luau`
(datamodel Client, player 1, unless marked Server); its "listen" line is for the user's Play review. They need the
district and the garden built from a tree with 5o-atmos2 merged (5.1 items 10 and 11 pass). Move the player
with `game.Players.LocalPlayer.Character:PivotTo(CFrame.new(x, y + 4, z))` at the world point, then wait 3 s for
streaming. World = (plan x, GROUND_Z + z, -plan y) on the ground, (plan x, `Floors["181"].z` + z, -plan y) in the garden. Where a
level matters, paste this probe into the call (docs/ops/gates.md "Audio checks", at the head, where the place's
listener is): the mean RmsLevel over 2 s, the client copies of the
players named in `mute` under `root` at Volume 0 meanwhile (nothing replicates):
```lua
local function level(root, mute)
  local saved = {}
  for _, d in root:GetDescendants() do
    if d:IsA("AudioPlayer") and table.find(mute, d.Name) then saved[d] = d.Volume; d.Volume = 0 end
  end
  local head = game.Players.LocalPlayer.Character.Head
  local l, a, w = Instance.new("AudioListener"), Instance.new("AudioAnalyzer"), Instance.new("Wire")
  l.Parent = head; a.Parent = head; w.SourceInstance = l; w.TargetInstance = a; w.Parent = a
  task.wait(0.5)
  local sum = 0
  for _ = 1, 20 do task.wait(0.1); sum += a.RmsLevel end
  l:Destroy(); a:Destroy()
  for p, v in saved do p.Volume = v end
  return sum / 20
end
```
A staff sky jump: `game.ReplicatedStorage.SkySync.Request:FireServer("Cue", cue)` (the sky panel's remote). If
`SkySync:GetAttribute("Cue")` is not `cue` 1 s later (Studio's test players have negative UserIds, so
`LocalPlayer:GetAttribute("SkyStaff")` stays unset), set it on the Server: `SkySync:SetAttribute("Cue", cue)`. Wait
30 s after a jump (the sky eases 20 s, the garden's faders 8 s more).

8. **Sound.**
   1. *Cells stream.* On the boulevard's north sidewalk, plan (200, -154): fewer than 43 `Sound_Traffic_*` /
      `Sound_Walla_*` models are present, each player IsPlaying at its Edit Volume, every Wire in them with both
      SourceInstance and TargetInstance set. Move to plan (900, 700) and recount. Pass: the set changes, no Wire
      lacks an end, no Wire or audio warning in `get_console_output`.
   2. *Traffic and walla by place.* `level(workspace.DalbitDistrict, {"StreetWalla", "Hum1", "Hum2", "Crossing"})`
      (traffic) and `{"StreetTraffic", "Hum1", "Hum2", "Crossing"}` (walla) at the sidewalk and on the stone plaza at
      plan (150, -20), over 120 studs (Traffic's far) from every street's centre line. Pass: traffic at the plaza under
      half the sidewalk's; walla over 0 at both, at the sunken market's floor (170, -87, z -14) and the transit stop
      (38, -149). Listen: the traffic bed along the street fading off it; no seam between cells.
   3. *Crossing beeps.* At plan (120, -160), node BVxSS's north curb: `local T = workspace.DalbitDistrict.Traffic`,
      `SIG = require(T.CarModel).signals(require(T.DistrictPlan))`,
      `ph = SIG.phases[c:GetAttribute("Phase")]` for a carrier `c` of `Crossing_BVxSS`; every 0.05 s from 2 s
      before that phase's start to 2 s after its amber (about 22 s)
      read `require(T.CarModel).phase(SIG, SIG.offsets.BVxSS, ph, workspace:GetServerTimeNow())` and
      `Crossing_BVxSS.Crossing`'s IsPlaying and TimePosition; a start is IsPlaying turning true or TimePosition
      dropping. Pass: no start in "red"; 12 ± 1 in "green" (one a CrossingSteady, 1 s), 12 ± 1 in "amber" (2 x
      TRAFFIC.flash_hz a second for 6 s); player 2 the same in the same cycle. Listen: the stand-in tone, its 0.8 s
      against the flash's 0.5 s beat.
   4. *Car hums.* `Traffic.StreetSound.Hum1` and `Hum2` IsPlaying, Looping, at the HumVolume1 / HumVolume2
      attributes; a `HumEmitter` on the PrimaryPart of each of the 40 car models (those with a Loop attribute), and
      some of their positions move over 1 s. On the sidewalk, `level(workspace.DalbitDistrict, {"StreetTraffic",
      "StreetWalla", "Crossing"})` 10 times. Pass: the largest over twice the smallest, as cars pass. Listen: a hum
      with each car, the two takes, none from far cars.
   5. *Wind and water.* `SkyGarden.Sound_Wind.Wind` and `Sound_Water.GardenWater` IsPlaying (0.4, 0.2). Pass: on the
      deck, plan (20, 120), `level(workspace.DalbitContext.SkyGarden, {"GardenWater", "Birds", "Insects"})` over 0;
      beside the pool, plan (124, 88), `{"Wind", "Birds", "Insects"}` over 0. Listen: wind on the deck, water by the
      pool and the stones.
   6. *Birds by day, insects by night.* On the deck, `Sound_Garden.BirdsFader` and `InsectsFader` Volume against
      `game.Lighting.ClockTime`: Birds 1 and Insects 0 from 6 (Sun.rise) to 18 (Sun.set), the reverse otherwise.
      Jump to "Night" (to "Noon" first if ClockTime is 18 or more or under 6), reading both every 2 s for 30 s, then
      to "Noon" the same. Pass: each eases through values
      between 0 and 1 to Birds 0 and Insects 1 at ClockTime 19.25, then back at 12. Stay at Noon for check 9.
   7. *Lift hum and chime.* Inside a car (check 1), one call: the probe's listener and analyzer, then
      `LiftRequest:FireServer(carName, "Floor", key)`, then every 0.1 s for 25 s the Riding attribute of
      `ReplicatedStorage.DalbitLifts.Cars[car]`,
      `workspace.DalbitLifts[car].Cab.Hum.IsPlaying`, `.Chime.IsPlaying` and RmsLevel. Pass: Hum plays while Riding
      (its first 0.2 s aside) and never else; Chime plays within 0.5 s of Riding ending; the level riding is above
      the second before. If the client never sees Hum play, read it on the Server. Listen: the chime against
      LiftDing.
9. **Day and night lights (DayNight, SkyLit).** Each reading is this call, which returns each tagged part's name with
   "ok" when its state matches SkyLit's at this ClockTime (a part with a light: the light's Enabled; one without:
   Neon), else "WRONG":
   ```lua
   local RS = game.ReplicatedStorage
   local v = require(RS.DalbitSky.SkyRead)(RS.SkySync)
   local DN, hours, t = v.DayNight, require(RS.DalbitSky.SkyLit)(v.Sun), game.Lighting.ClockTime
   local n = {}
   for _, p in game:GetService("CollectionService"):GetTagged(DN.tag) do
     if p:IsA("BasePart") then
       local l = p:FindFirstChildWhichIsA("Light")
       local at = p:GetAttribute(DN.attribute) or (l and DN.kinds[l.Name])
       local on = if l then l.Enabled else p.Material == Enum.Material.Neon
       local k = p.Name .. (hours.lit(at, t) == on and " ok" or " WRONG")
       n[k] = (n[k] or 0) + 1
     end
   end
   local s = {}
   for k, c in n do table.insert(s, k .. " " .. c) end
   return string.format("ClockTime %.2f: ", t) .. table.concat(s, ", ")
   ```
   1. *Street at Noon* (the sidewalk, then the plaza). Pass: no WRONG; LampLens, StallLamp and ShelterLight off, a
      LampLens's Material `DN.Off.Material` (Glass) and Color `DN.Off.Color`; the all-day parts (OnAt 0: SignLight,
      ShopGlow, the lobbies, the hall, the canopy, the shops) on. Look: the lenses dark, the shops lit.
   2. *Street at Night* (jump to "Night", 30 s). Pass: no WRONG; everything on, a LampLens Neon in its own colour.
   3. *Garden arriving at Night*: only now move to the deck, plan (20, 120), so its parts stream in after the jump.
      Pass: BollardLens, StepLight, Lantern and Uplight on at once, no WRONG. Then jump to "Noon": all four off.
   4. *Back to the cycle*: jump to "Cycle". Pass: `SkySync` Cue "Cycle", ClockTime differs between two reads 5 s
      apart, and the reading has no WRONG.
