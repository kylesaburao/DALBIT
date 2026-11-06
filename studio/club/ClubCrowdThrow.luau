--!strict
-- A crowd's glowstick throw on a peak, one rule for every show venue's crowd (ClubLifeDancer's and VenueDance's): on a
-- drop signal whose cue is a peak, ClubThrowConfig.NpcThrows' draw of the crowd's stick holders (ClubThrowRules.npcCount)
-- each throw one (ClubThrow.throwFrom, passed in), toward the floor's centre turned up to NpcSpread either way and rising
-- by NpcLift (ClubThrowRules.aimToward). No value here assumes a floor's height or box: only the flat line to the
-- centre is read. Pure Luau, every Roblox call passed in, so the offline test (studio/club/tests/clubthrow.luau) drives
-- it.
--
--   ClubCrowdThrow.holding(npc, stickName) -> boolean  -- npc is in the world with a stick in its hand
--   ClubCrowdThrow.onDrop(payload, o)
--       -- the drop signal's listener, o: Opts below. A payload that is no cue table throws nothing, unwarned: the
--       -- venue's music hears the same signal and says so where it reads the cue
-- Mirror of studio/club/ClubCrowdThrow.luau in the project folder.
local Config = require("./ClubThrowConfig")
local Rules = require("./ClubThrowRules")

local ClubCrowdThrow = {}

export type Npc = { [string]: any } -- NpcBody's record, loose as ClubLifeState's Npc is
export type Opts = {
	holders: () -> { Npc }, -- the crowd's stick holders now, a fresh list the throw empties as it draws
	centre: Vector3, -- what they throw toward (its X and Z)
	rng: Random,
	throwFrom: (model: Model, aim: Vector3) -> boolean,
	aim: (x: number, y: number, z: number) -> Vector3, -- Vector3.new
}

function ClubCrowdThrow.holding(npc: Npc, stickName: string): boolean
	local model = npc.model
	return model ~= nil and model.Parent ~= nil and model:FindFirstChild(stickName) ~= nil
end

function ClubCrowdThrow.onDrop(payload: unknown, o: Opts)
	if type(payload) ~= "table" then
		return
	end
	local cue = payload :: { peak: boolean? }
	if cue.peak ~= true then
		return
	end
	local rng, centre = o.rng, o.centre
	local holders = o.holders()
	local function draw(min: number, max: number): number
		return rng:NextInteger(min, max)
	end
	local n = Rules.npcCount(#holders, Config.NpcThrows.min, Config.NpcThrows.max, draw)
	for _ = 1, n do
		local npc = table.remove(holders, rng:NextInteger(1, #holders)) :: Npc
		local at: Vector3 = npc.root.Position
		local angle = rng:NextNumber(-Config.NpcSpread, Config.NpcSpread)
		local x, y, z = Rules.aimToward(at.X, at.Z, centre.X, centre.Z, angle, Config.NpcLift)
		o.throwFrom(npc.model, o.aim(x, y, z))
	end
end

return table.freeze(ClubCrowdThrow)
