--!strict
-- The table's stew pot (phase 6b3-C; brief 22 item 43: "stew pot 8 spoonfuls for the table"; "stew boils down on its
-- burner, losing a spoonful a minute. When it runs dry the pot scorches dark, a server takes it away, and it can be
-- reordered"; water: "thinning the stew (a splash brings it back and adds 2 spoonfuls)"). Pure Luau: no Roblox API,
-- no requires; time is passed in and every number is cfg (Kit.Food.Stew).
--
-- State is analytic: a pot stores its level (spoonfuls, a real number) as of `at`, and whether it sits on its burner.
-- On the burner the level falls 1 every cfg.LossEvery seconds; off it, it holds. The spoonfuls a diner can take are
-- the level rounded up (a pot part-way into boiling off its eighth still serves eight). Taking a spoonful takes 1;
-- water adds cfg.WaterAdds, capped at cfg.Spoonfuls. At level 0 on the burner the pot is scorched (whether boiled dry
-- or eaten to the bottom), and stays so: water does not bring it back. Off the burner an emptied pot is Empty. Both
-- want clearing: the caller posts the ClearPot job (Stew.step reports it once).
--
--   Stew.new(now, cfg)              -- a full pot on its burner
--   Stew.level(pot, now, cfg)       -- the level now, 0..cfg.Spoonfuls
--   Stew.spoons(pot, now, cfg)      -- the whole spoonfuls a diner can take now
--   Stew.fill(pot, now, cfg)        -- 0..1: level over a full pot, for the pot's look
--   Stew.state(pot, now, cfg)       -- STATE.Simmering | Off | Empty | Scorched
--   Stew.scorchAt(pot, cfg)         -- when it scorches if left on its burner (nil off it); the caller may schedule
--   Stew.spoon(pot, now, cfg)       -- take a spoonful: true, or false and a REASON (Empty, Scorched)
--   Stew.water(pot, now, cfg)       -- a splash: true, or false and REASON.Scorched
--   Stew.setBurner(pot, on, now, cfg) -- on or off its burner
--   Stew.needsClear(pot, now, cfg)  -- Empty or Scorched: the ClearPot job is due
--   Stew.step(pot, now, cfg)        -- { Event }: ClearPot once, the first time the pot needs clearing
--   Stew.encode(pot), Stew.decode(attrs) -- the pot as Part attributes (names in Stew.ATTR)
local Stew = {}

Stew.STATE = table.freeze({ Simmering = "simmering", Off = "off", Empty = "empty", Scorched = "scorched" })
Stew.REASON = table.freeze({ Empty = "empty", Scorched = "scorched" })
Stew.EVENT = table.freeze({ ClearPot = "clearPot" })
Stew.ATTR = table.freeze({ Level = "StewLevel", At = "StewAt", On = "StewOn", Scorched = "StewScorched" })

export type Config = { Spoonfuls: number, LossEvery: number, WaterAdds: number }
export type Pot = {
	level: number, -- spoonfuls as of at
	at: number,
	on: boolean, -- on its burner
	scorched: boolean, -- scorched as of at (it stays so)
	clearRaised: boolean, -- Stew.step has reported ClearPot
}
export type Event = { kind: string, at: number }

local STATE, REASON = Stew.STATE, Stew.REASON
local EPSILON = 1e-9 -- a level tolerance: a spoonful taken from a level of exactly n leaves n - 1

function Stew.new(now: number, cfg: Config): Pot
	return { level = cfg.Spoonfuls, at = now, on = true, scorched = false, clearRaised = false }
end

function Stew.scorchAt(pot: Pot, cfg: Config): number?
	if pot.scorched then
		return pot.at
	elseif not pot.on then
		return nil
	end
	return pot.at + pot.level * cfg.LossEvery
end

local function isScorched(pot: Pot, now: number, cfg: Config): boolean
	local at = Stew.scorchAt(pot, cfg)
	return at ~= nil and now >= at
end

function Stew.level(pot: Pot, now: number, cfg: Config): number
	if pot.scorched or not pot.on then
		return pot.level
	end
	return math.max(0, pot.level - math.max(0, now - pot.at) / cfg.LossEvery)
end

function Stew.spoons(pot: Pot, now: number, cfg: Config): number
	if isScorched(pot, now, cfg) then
		return 0
	end
	return math.max(0, math.ceil(Stew.level(pot, now, cfg) - EPSILON))
end

function Stew.fill(pot: Pot, now: number, cfg: Config): number
	return Stew.level(pot, now, cfg) / cfg.Spoonfuls
end

function Stew.state(pot: Pot, now: number, cfg: Config): string
	if isScorched(pot, now, cfg) then
		return STATE.Scorched
	elseif pot.on then
		return STATE.Simmering
	end
	return if pot.level <= EPSILON then STATE.Empty else STATE.Off
end

-- the pot's level and scorch banked as of now
local function bank(pot: Pot, now: number, cfg: Config)
	local scorched = isScorched(pot, now, cfg)
	pot.level = Stew.level(pot, now, cfg)
	if scorched and not pot.scorched then
		pot.level = 0
		pot.scorched = true
	end
	pot.at = math.max(pot.at, now)
end

function Stew.spoon(pot: Pot, now: number, cfg: Config): (boolean, string?)
	bank(pot, now, cfg)
	if pot.scorched then
		return false, REASON.Scorched
	elseif Stew.spoons(pot, now, cfg) < 1 then
		return false, REASON.Empty
	end
	pot.level = math.max(0, pot.level - 1)
	if pot.on and pot.level <= EPSILON then
		pot.level, pot.scorched = 0, true
	end
	return true, nil
end

function Stew.water(pot: Pot, now: number, cfg: Config): (boolean, string?)
	bank(pot, now, cfg)
	if pot.scorched then
		return false, REASON.Scorched
	end
	pot.level = math.min(cfg.Spoonfuls, pot.level + cfg.WaterAdds)
	return true, nil
end

function Stew.setBurner(pot: Pot, on: boolean, now: number, cfg: Config)
	bank(pot, now, cfg)
	pot.on = on
	if on and not pot.scorched and pot.level <= EPSILON then
		pot.level, pot.scorched = 0, true
	end
end

function Stew.needsClear(pot: Pot, now: number, cfg: Config): boolean
	local state = Stew.state(pot, now, cfg)
	return state == STATE.Scorched or state == STATE.Empty
end

function Stew.step(pot: Pot, now: number, cfg: Config): { Event }
	if pot.clearRaised or not Stew.needsClear(pot, now, cfg) then
		return {}
	end
	pot.clearRaised = true
	local at = Stew.scorchAt(pot, cfg)
	return { { kind = Stew.EVENT.ClearPot, at = if at ~= nil then math.min(at, now) else now } }
end

function Stew.encode(pot: Pot): { [string]: any }
	local A = Stew.ATTR
	return { [A.Level] = pot.level, [A.At] = pot.at, [A.On] = pot.on, [A.Scorched] = pot.scorched }
end

function Stew.decode(attrs: { [string]: any }): Pot?
	local A = Stew.ATTR
	local level, at = attrs[A.Level], attrs[A.At]
	if type(level) ~= "number" or type(at) ~= "number" then
		return nil
	end
	return {
		level = level,
		at = at,
		on = attrs[A.On] == true,
		scorched = attrs[A.Scorched] == true,
		clearRaised = false,
	}
end

return Stew
