# Release check: the clean Play run before publishing

Open when the place is about to be published: after 6a and 5o are on main and built in the place, and b1's 5o
close is done (its backups deleted, `LiftStub` gone). A Sonnet subagent of the place holder runs sessions 1 and 2
in DALBIT (placeId `104997607967276`); the user starts session 2's clients and does section 4. The gates
themselves are in [gates.md](gates.md); the lift and district mechanics in b1's
`docs/detail-notes/5o/place-runbook.md` §9.

## 0. Before Play (Edit)

1. The runner works for the holder of the place slot ([place.md](place.md)): Play mode affects every session.
2. `list_roblox_studios`; pick DALBIT by placeId (TestPlace and TestPlace2 are open too). `get_studio_state` is
   Edit.
3. Snapshot rows of `Workspace.Dalbit.Building` and `Workspace.DalbitContext` equal `studio/snapshots/building.sums`
   and `context.sums` ([gates.md](gates.md), "Snapshots"). A mismatch: stop and report (an unsaved or wrong place).
4. Read and record: `workspace.StreamingEnabled` (true), `workspace.FallenPartsDestroyHeight` (equal to
   `require(game.ServerStorage.DalbitContext.ContextPlan).FALL_Z`), and, each in a `pcall`,
   `game.SoundService.DefaultListenerLocation` (Character), `game.SoundService.AcousticSimulationEnabled` (true),
   `game.TextChatService.ChatVersion` (TextChatService: the `/sky` commands need it). What `execute_luau` can't read,
   try with `inspect_instance`, else list it for the user (section 4).

Conventions: world = (plan x, height, -plan y). Heights: lower floor 0, stair landing 10, main floor 20; G and 181 from
`Kit.Lifts.Floors[key].z` (server). Client calls are `execute_luau` with datamodel Client, server calls with Server.
Move the character on the plate by a client `PivotTo` to 4 above the floor; **reach G and 181 only by riding**: the
ride streams the destination in (`RequestStreamAroundAsync`), a long teleport does not.

## 1. Session 1: one player (Play, the owner)

`start_stop_play` to start; wait 60 s (the house fills at server start).

### 1.1 At the spawn

1. **Console**: `get_console_output`. Pass: no errors from our scripts (DalbitNpcs, DalbitLifts, DalbitSky,
   DalbitSound, DalbitClub, DalbitStreets, the district's and the Building's scripts); no "Failed to load
   animation" (the 6a and 6e ids are group-owned: they load only in a place of the DALBIT group); no track "didn't
   load". The `rbxassetid://203785492` lines are Studio's. List every Life or ClubLife "set onto" warning with its
   reason (allowed, but reported).
2. **Spawn**: the root stands on the main floor in the lift lobby, about plan (68, 138), height about 23.
3. **NPCs (server)**:
   ```lua
   local K = require(game.ServerStorage.DalbitBuild.Kit).Npc
   local staff, n = {}, { staff = 0, guests = 0, seated = 0, moved = 0 }
   for _, e in K.Staff do staff[e.name] = true end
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
   n.ceiling = math.max(K.ThinFloor, K.Cap - #game.Players:GetPlayers() * K.ThinPerPlayer)
   n.crowd = #workspace.DalbitCrowd:GetChildren()
   return n
   ```
   Pass: staff equals `#K.Staff`; guests at most the ceiling and at least `K.ThinFloor`; at least half the guests
   seated; at least one NPC moved; the crowd is ECLIPSE's 12 dancers and Hina. Roots off the plate are fine (parties
   ride up from G); a root under `FALL_Z` is a fail.
4. **Persistent streaming (client)**: the BaseParts under `workspace.DalbitContext`, less those under its `SkyGarden`,
   equal `context.sums`' total less its `SkyGarden` row (the towers and OwnTower are Persistent; the garden's
   sub-models are Atomic and stream by distance). Record the client's BaseParts under `workspace.DalbitDistrict`
   (n0: the Persistent podium only, far under the server's count).
5. **The sky panel (client)**: `LocalPlayer:GetAttribute("SkyStaff")` is true and `PlayerGui.SkyPanel` exists (the
   Studio player is the owner; if not, report it and skip 6).
6. Fire `game.ReplicatedStorage.SkySync.Request:FireServer("Cue", "Night")`. Pass: the server's
   `ReplicatedStorage.SkySync` Cue reads Night; after 25 s the client's `Lighting.ClockTime` equals
   `SkySync.Keys.Night:GetAttribute("ClockTime")` and holds. Then `("RainCue", "On")`: RainStart is set.
   Then `("Cue", "Cycle")` and `("RainCue", "Auto")`: Cue Cycle, CycleStart unchanged.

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

### 1.3 The lifts: 150 to G to 181 to 151

A ride (client, from a lift lobby):
1. Step to the nearest call panel: the `ProximityPrompt` under `workspace.DalbitLifts` nearest the root; `PivotTo` 4
   studs from it toward the lobby's centre; `prompt:InputHoldBegin()`, wait its `HoldDuration`, `InputHoldEnd()`
   (fallback: `user_keyboard_input` E).
2. Poll `game.ReplicatedStorage.DalbitLifts.Cars` for a car with `Floor` this floor and `DoorState` Open; `PivotTo`
   into its `Cab` (`workspace.DalbitLifts[car]:FindFirstChild("Cab", true)`).
3. Wait for `LocalPlayer:GetAttribute("LiftCar")` to name the car; `PlayerGui.LiftHud.Enabled` is true.
4. `game.ReplicatedStorage.DalbitLifts.LiftRequest:FireServer(car, "Floor", dest)`.

Pass: DoorState goes Closing, Closed, and `Riding` true with `RideTo` dest; the doors open at dest about
`RideDuration` after `RideT0` (a far ride about 9 s); the root rises or falls by exactly
`Floors[dest].z - Floors[here].z` (server Kit, within 0.5); the HUD shows inside and hides once the root has
stepped 6 studs out into the lobby; no console error.

1. **150 to G.** At G, wait 10 s, then on the client: the BaseParts under `workspace.DalbitDistrict` (n1) far
   above n0; a ray down from the root hits the lobby floor; the root's height holds for 10 s; the Humanoid alive
   and not respawned. The cars move: a car under the district's Traffic model has another pivot 2 s later. If
   `workspace.DalbitStreets` exists, the server holds walker bodies while the player is at G.
2. **A far block.** On the server pick a `workspace.DalbitDistrict` model about 300 to 600 studs from the
   root, ray down from 200 above its pivot for its top, call `player:RequestStreamAroundAsync(top)`, then `PivotTo`
   there (client). Pass: that model's BaseParts on the client equal the server's (Atomic: all of it), the ray down
   hits, the root holds 10 s. Walk back to the G lobby (`character_navigation`, or the same stream-then-move).
3. **G to 181.** At 181: the client's BaseParts under `workspace.DalbitContext.SkyGarden` are near the server's;
   the ray down hits the paving; the root holds. Walk out 30 studs (`character_navigation`) and back. After 60 s
   at 181, record the client's district count again (n2). Pass: n2 at most n1. Parts leave only under memory
   pressure with the default StreamOutBehavior, so n2 equal to n1 is recorded, not failed; a fail is anything
   missing near the player or anything falling.
4. **181 to 151.** Back at the spawn's lobby. Fader checks are for the plate only: at G and 181 the floor weight
   puts Hwa or Dj at 1 with their emitters far out of hearing.

### 1.4 Close session 1

1. `get_console_output` again (as 1.1.1); NPC census again (1.1.3): no NPC root under `FALL_Z`, the crowd still 13.
2. Stop Play (`start_stop_play`); `get_studio_state` is Edit.

## 2. Session 2: two players (the user starts it)

1. Ask the user: Test > Clients and Servers, 2 players, Start. Wait for both characters.
2. `list_roblox_studios` again: the server and each client may list as their own instance with the same placeId.
   Identify each by `game:GetService("RunService"):IsServer()` and `Players.LocalPlayer.Name` (Player1, Player2).
   Where a client can't be reached, read its mirror on the server (`LiftCar`, root positions, SkySync, the tagged
   players' `TrackStart`) or ask the user to read the value in that window's command bar.
3. Neither test player is staff (negative user ids): no `PlayerGui.SkyPanel` and no `SkyStaff` on either. A
   forged `SkySync.Request:FireServer("Cue", "Night")` from a client changes nothing.

### 2.1 Seat reserve and thinning (6a)

The reserve: every zone keeps `Kit.Npc.FreeTablesFloor` tables free for players, and players' tables send NPC
parties home (they pay and walk out). The thinning: NPC guests are `Cap` less `ThinPerPlayer` per player, never
under `ThinFloor`.
1. Server census (1.1.3) 3 minutes after the second join. Pass: guests at most the two-player ceiling.
2. Free tables (server): in each zone folder of `Kit.Npc.Zones` under the Building (and its `Strays`), count the
   tables whose Seats all have no `Occupant`. Pass: each zone at least `FreeTablesFloor`, or all of a smaller zone's.
3. Pick a zone at exactly `FreeTablesFloor` free; sit Player1 and Player2 at two of its free tables (server:
   `seat:Sit(character.Humanoid)`). Pass within 3 minutes: one NPC party there stands (its guests' `SeatPart`
   nil) and walks out by the lift lobby, nobody vanishes in view, no NPC sits at either player's table. Watch
   for a server bringing the tablet to a seated player (the Visit; note it, not gated). Stand both players up
   (`Humanoid.Sit = false`).

### 2.2 A shared ride

Both players at the main floor's lift lobby; Player1 calls (1.3 step 1); both `PivotTo` into the opened car; Player1
fires `LiftRequest(car, "Floor", "150")`. Pass: both players' `LiftCar` name the car during the ride, both roots
move by `Floors["150"].z - Floors["151"].z`, the doors open about `RideDuration` (the near ride, about 4 s)
after `RideT0`, both HUDs show inside and hide outside (the user looks at a window the agent can't reach).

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

1. Edit: the Building and Context rows still equal their `.sums` (section 0 step 3); no Play-only folder saved
   (`DalbitHouse`, `DalbitLifts`, `DalbitStreets` absent in Edit).
2. Report to the holder: one line per check (pass or fail with the numbers read), the "set onto" warnings, n0, n1
   and n2, and anything left for the user. The runner fixes nothing.

## 4. The user's publish checklist

The place is already live (6e), so this is an update: Publish overwrites it.

1. The release check passed; Studio in Edit; no Play running.
2. ServerStorage holds `DalbitBuild`, `DalbitContext`, `DalbitAnims` and `__Rojo_SessionLock` (the director's Rojo
   stays connected; it is harmless in the file). Any `Building_*`, `DalbitBuild_*` or `*_Pre5o` backup, or the
   seven 5c1 backups (`docs/STATE.md`), is a leftover: b1 deletes its own; the others go only with your yes.
3. Settings:

   | Setting | Value | Who |
   |---|---|---|
   | Workspace.StreamingEnabled | true | already set (5a) |
   | ModelStreamingMode | the towers, OwnTower and the podium Persistent; district models, Traffic, the Sky Garden's sub-models, the lift cars and ECLIPSE's Rig Atomic; the district's Ground plates Default | set by the constructors at build time; nothing by hand |
   | Workspace.FallenPartsDestroyHeight | -2040 (`ContextPlan.FALL_Z`, under the street) | b1 sets (`Build5o.settings()`); you confirm it reads -2040 in Properties, and set it only if b1's write was refused |
   | Workspace.StreamingTargetRadius, StreamingMinRadius | defaults | already set; you read both from Properties for the record |
   | Workspace.StreamOutBehavior, StreamingIntegrityMode | defaults | already set |
   | SoundService.DefaultListenerLocation | Character | already set (5d) |
   | SoundService.AcousticSimulationEnabled | true | already set (5d) |
   | Lighting | the frozen golden hour | unchanged; the sky's day runs on the clients |
   | Game Settings > Avatar | R15 | unchanged; confirm |
   | Ownership | the DALBIT group (the 6e and 6a animations are group-owned) | confirm |
   | Security | Allow Copying, HTTP requests, API services, third-party teleports and sales off | confirm |
   | The spawn | one SpawnLocation, LobbySpawn on 151 | unchanged |

4. **Save first**: File > Save (Ctrl+S). Studio's file is saved only by you.
5. Then File > Publish to Roblox.
6. Re-check the maturity questionnaire against what shipped since the last publish (UMBRA's card table and chips,
   5o's shops and district).
7. After publishing: join the live game, press F9 for errors and audio or animation load failures, ride a lift
   once and walk a few rooms.
