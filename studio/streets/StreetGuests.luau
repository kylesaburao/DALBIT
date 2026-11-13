--!strict
-- The hand-off of the house's leaving guests to the street (phase 5o, b4's; brief 14 §5 and the director's call: a
-- leaving party rides down, steps out at the street floor and walks off, so nobody despawns in view). Its state (the
-- guests handed over and not yet taken, how many are on the street, whether the street runs) is private: Life (6a)
-- hands a guest's body over once its car has opened at the street; the Streets script takes the handed bodies, walks
-- them out of the hall and along the street (StreetRoute.exit, then its route) and counts each out once it removes it,
-- as a pedestrian loses its body.
--
--   StreetGuests.room(n) -- whether n more guests may be handed over: the Streets script runs (reset(true)) and at most
--                        -- Kit.Streets.GuestMax are on the street at once; with no room Life removes its party in the
--                        -- shut car, as when there is no street
--   StreetGuests.hand(npc, out?) -- hand over an NpcBody record (its model parented anywhere; Streets moves it to its
--                          -- folder) and its step out of its lift car (out: world floor points, the depart ticket's
--                          -- stepOut, walked straight first); it counts on the street until counted out
--   StreetGuests.stepOut(npc) -> { Vector3 }? -- the step out handed with npc, given once (nil after, or for none)
--   StreetGuests.take() -> { Guest } -- the guests handed over and not yet taken, in hand-over order; they are taken
--   StreetGuests.out()   -- one guest counted out: removed from the street, or gone before Streets took it
--   StreetGuests.reset(ready) -- the Streets script starts (true) or stops (false): no guest is pending or counted, no
--                             -- step out is kept, and room says whether it runs
-- Mirror of studio/streets/StreetGuests.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(script.Parent.StreetNames)
-- Kit, found at run time by StreetNames' names and typed from its static path
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

-- an NpcBody record (NpcBody's Npc), as Life hands it over: typed from what NpcBody.spawn returns, through the
-- module's static path; the expression is a type only and never runs
export type Guest = typeof(assert(
	(require(ServerScriptService.DalbitNpcs.NpcBody).spawn(nil, print, Kit.Npc)),
	N.Module.NpcBody
))

local StreetGuests = {}

local pending: { Guest } = {}
local steps: { [Guest]: { Vector3 } } = {}
local count = 0
local ready = false

function StreetGuests.room(n: number): boolean
	return ready and count + n <= Kit.Streets.GuestMax
end

function StreetGuests.hand(npc: Guest, out: { Vector3 }?)
	count += 1
	table.insert(pending, npc)
	if out ~= nil then
		steps[npc] = out
	else
		steps[npc] = nil
	end
end

function StreetGuests.stepOut(npc: Guest): { Vector3 }?
	local out = steps[npc]
	steps[npc] = nil
	return out
end

function StreetGuests.take(): { Guest }
	local taken = pending
	pending = {}
	return taken
end

function StreetGuests.out()
	count = math.max(count - 1, 0)
end

function StreetGuests.reset(on: boolean)
	ready = on
	pending = {}
	steps = {}
	count = 0
end

return table.freeze(StreetGuests)
