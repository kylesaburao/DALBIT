--!strict
-- The hand-off of the house's leaving guests to the street (phase 5o, b4's; brief 14 §5 and the director's call: a
-- leaving party rides down, steps out at the street floor and walks off, so nobody despawns in view). One table shared
-- by its two users on the server: Life (6a) hands a guest's body over once its car has opened at the street; the
-- Streets script takes it from pending, walks it out of the hall and along the street (StreetRoute.exit, then its
-- route) and removes it once no player is near, as a pedestrian loses its body, counting it out of count.
--
--   StreetGuests.room(n) -- whether n more guests may be handed over: the Streets script runs (ready) and at most
--                        -- Kit.Streets.GuestMax are on the street at once; with no room Life removes its party in the
--                        -- shut car, as when there is no street
--   StreetGuests.hand(npc) -- hand over an NpcBody record (its model parented anywhere; Streets moves it to its folder)
--   StreetGuests.pending -- { npc }: handed over, not yet taken by Streets
--   StreetGuests.count   -- guests handed over and not yet removed
--   StreetGuests.ready   -- true while the Streets script runs (it sets it at start and clears it when destroyed)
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

local StreetGuests = { pending = {} :: { Guest }, count = 0, ready = false }

function StreetGuests.room(n: number): boolean
	return StreetGuests.ready and StreetGuests.count + n <= Kit.Streets.GuestMax
end

function StreetGuests.hand(npc: Guest)
	StreetGuests.count += 1
	table.insert(StreetGuests.pending, npc)
end

return StreetGuests
