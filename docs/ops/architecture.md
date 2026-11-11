# Architecture patterns (the user approved brief 33, 2026-10-31)

Open before you add a module, a remote or shared state to a system, or split or retire a file. [rules.md](rules.md)
"Architecture patterns" lists the nine patterns in one line each.

From d3's architecture proposal (`docs/reviews/architecture-proposal.md`, e4a37a42), which also holds each system's
parts (section 2.1), the owner of every cross-system fact (2.3) and the migration plan per area (4). New and changed
code follows these patterns; existing code moves to them by the migration plan, add-only.


One page. Each pattern names the file in the repo that shows it best.

**P1. A system's parts.** Names, Config, Remotes, API, State, pure Rules, thin wiring, `tests/` (table 2.1). The food
hand is the model: `Hand.luau` (names, no requires) → `HandRules.luau`, `Spots.luau` (pure) → `HandServer.luau`
(remotes, validation, limiter) → `HandClient.client.luau` over pure helpers → `tests/hand*.luau` (6b3-b2).

**P2. Names tables.** One frozen table per system, every name it owns, nothing else. Others import it; nobody retypes.
```lua
--!strict  -- studio/club/client/RaveNames.luau:1-16
RaveNames.MUSIC = "Music"
RaveNames.PREFIX = "Rave_"
```
A name another system owns is read from that system's table, never copied into yours (not `StreetNames.Inst.SkySync`).

**P3. Remotes.** Declared once with their classes; made by one idempotent creator; every handler checks types, the
pure rule, the per-player limiter, then acts.
```lua
-- 6b3-b2: ReplicatedStorage/DalbitFood/Hand.luau:172-184
Hand.REMOTE = table.freeze({ Hand = "Hand", HandResult = "HandResult", HandAim = "HandAim", Tablet = "Tablet" })
Hand.REMOTE_CLASS = table.freeze({ [Hand.REMOTE.HandAim] = "UnreliableRemoteEvent", ... })
-- 6b3-b2: ServerScriptService/DalbitFood/HandServer.luau:87-98
local function remote(name: string): Inst
	local r = remotes:FindFirstChild(name)
	if r == nil then r = Instance.new(Hand.REMOTE_CLASS[name]); r.Name = name; r.Parent = remotes end
	return r
end
local limiter = m.Interact.limiter(H.Gaps)
```
The handler shape is the sky's request entry (`Sky.server.luau:1105-1123`: type check, `target.ok`, gap, staff,
`StaffRules.refused`).

**P4. Handing state to another system: the owner's typed API (Q2).** The owner alone writes its state; another system
calls a function the owner exports, with a typed record. Reading attributes is free, with the owner's names.
```lua
-- studio/lifts/Lifts.luau:1487-1522: a narrow handle, the model to copy (add types)
function Lifts.service()
	...  serviceHandle = { floors = bank.floors, model = car.model, slots = car.slots,
		state = function() return stateOf(car) end, call = function(floor: string, dir: number?) ... end,
		send = function(floor: string) ... end, opened = bank.opened.Event }
-- 6b3-b2: DalbitFood/FoodWire.luau:42-48: dependencies passed in, typed by shape
export type DrinkDeps = { bus: { postJob: ((kind: string, key: string, spotId: string?, opts: any) -> any)? },
	playerOf: (char: Inst) -> Inst?, stewWater: (key: string) -> boolean, say: Say }
```
So the sky calls `ClubEvent`/`Crowd`, not `SetAttribute` on their folders. A build template script (DoorSwing and the
like) that others must steer gets a small module to call (Q6): the NPCs call `Doors.hold(door, on)`, and each door's
script listens to it.

**P5. Typed requires (Q5).** Siblings: `require("./X")`. Another system's module: declare its type from its fixed
location, which luau-lsp checks against the Rojo sourcemap and which never runs; find the module by names from the
owner's names table and cast it to that type. Never `:: any`.
```lua
type NpcWalk = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))     -- a type only, never run
local NpcWalk = require(npcs:WaitForChild(NpcNames.Module.NpcWalk)) :: NpcWalk
type Night = typeof(require(ReplicatedStorage.DalbitSky.NightCount))
local Night = require(sky:WaitForChild(SkyNames.Module.NightCount)) :: Night
```
I checked this with the gate's invocation (luau-lsp 1.70.1, `tools/luau/globalTypes.None.d.luau`, a
`rojo sourcemap` of `default.project.json`) on a probe file. The static path typed `NpcWalk` and reported
`Key 'thisDoesNotExist' not found in table 'NpcWalk'`. The cast typed `Night.at` and caught a wrong return type.
The same `require(folder:WaitForChild(...))` without the cast reports `Unknown require: unsupported path`, which is
why migrations reached for `:: any`. b1's `LifeCelebParty.luau:64` already uses the `typeof` form. A direct
`require` of the fixed location is not used (Q5). Always declare the `type` alias first: the inline form
`require(...) :: typeof(require(<path>))` types the module as `any` under luau-lsp, so a probe `local _g: number = X`
raises no error (b2's implementer, 2026-10-31 night), and the gate's `:: any` count can't see it.

**P6. Shared state with a named owner.** One `State` module per system, made once by the script and handed to its
modules; the header lists each field and its one writer module. No module-level mutable tables elsewhere.
```lua
-- 6b3-b2: ServerScriptService/DalbitFood/Food.server.luau:102-110
local state = FoodState.new()     -- each table's record and each player's meal; then handed to every module
```
`RaveBus.luau:2-3` and `StaffSpeech.luau` ("State: this module owns ...") show the header form.

**P7. Splitting a big file.** The file keeps its path and shrinks to a facade or thin wiring; the parts go to new
strict sibling files, each at 0 on every gate count when it lands (so the cut is a migration, not a paste), and the
baseline goes down in the same commit. Food.server on 6b3-b2 is the model (1,370 to 257 lines, twelve strict
siblings). Never rename the old file: the gate keys its baseline by path, and a rename needs a serve restart.

**P8. Lifetimes.** Every connection, Instance and callback a lifetime makes goes into its `Scope` and is cleaned once.
```lua
local scope = Scope.new()                          -- DalbitShared.Scope (from 6b3-b2's DalbitFood/Scope.luau)
local c = scope:add(signal:Connect(fn))
scope:clean()                                      -- newest first; the scope stays usable
```

**P9. Retiring a file.** Leave the file; stop requiring it. A Script that would still run gets `"Disabled": true` in its
`.meta.json`. Never make a mapped folder vanish (`docs/ops/rojo.md` "Rojo quirks").
