--!strict
-- The grill tables' settings and sittings (part of the food loop, Food.server).
--
--   FoodSittings.isSettingChunk(name, prefix, named) -> boolean   pure: whether a Model by this name is an empty
--       setting chunk: its name starts with prefix (Table.SettingPrefix) or is one of named (the built names that carry
--       no prefix: BuildNames.GrillTables.SobanSetting)
--   FoodSittings.new(m, world, st, grill, tablets) -> FoodSittings   m: { Kit, BuildNames, Tables, Setting, FoodRules };
--       world: FoodWorld's; st: FoodState's; grill: FoodGrill's (clearTable); tablets: FoodTablets' (placeTablet)
--   matchSettings(building)     each grill table's empty setting registered with Setting (Setting.register): the chunk
--       Table.SettingPrefix<x>_<y> sharing its model's <x>_<y> (FoodRules.settingName), else the nearest unmatched
--       chunk (isSettingChunk: the soban's SobanSetting too) within Table.SettingReach; a table with neither and no
--       setting of its own (Setting.registered) warns
--   sittings(t)                 every Table.Tick: a grill whose seats have any occupant is sat (Setting.seat lays a
--       place per diner); while a player's place is held there (Setting.held) the sitting stays; once none has sat for
--       Table.SittingGrace its sitting ends (Setting.clear, FoodGrill.clearTable); a table not yet tried gets its tablet
-- Values: Kit.Food.Table (SettingPrefix, SettingReach, SittingGrace). Names: BuildNames.GrillTables.SobanSetting.
local FoodState = require("./FoodState")

-- the shared state's types (FoodState's)
type State = FoodState.State

-- Instances (the building, its Models and parts), typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

export type FoodSittings = {
	matchSettings: (building: Inst) -> (),
	sittings: (t: number) -> (),
}

local FoodSittingsModule = {}

function FoodSittingsModule.isSettingChunk(name: string, prefix: string, named: { string }): boolean
	return string.sub(name, 1, #prefix) == prefix or table.find(named, name) ~= nil
end

function FoodSittingsModule.new(m: any, world: any, st: State, grill: any, tablets: any): FoodSittings
	local Kit, Tables, Setting, FoodRules = m.Kit, m.Tables, m.Setting, m.FoodRules
	local T = Kit.Food.Table
	-- the setting chunks built without T.SettingPrefix
	local unprefixed = { m.BuildNames.GrillTables.SobanSetting }

	local function matchSettings(building: Inst)
		local chunks, byName = {}, {}
		for _, d in building:GetDescendants() do
			if d:IsA("Model") and FoodSittingsModule.isSettingChunk(d.Name, T.SettingPrefix, unprefixed) then
				table.insert(chunks, d)
				byName[d.Name] = byName[d.Name] or {}
				table.insert(byName[d.Name], d)
			end
		end
		local taken = {}
		local function nearest(list: { Inst }, at: any, reach: number): Inst?
			local best, bestD = nil, reach
			for _, c in list do
				if not taken[c] then
					local d = (c:GetBoundingBox().Position - at).Magnitude
					if d <= bestD then
						best, bestD = c, d
					end
				end
			end
			return best
		end
		-- named matches first, so a singleton's distance match never takes a named table's chunk
		local later = {}
		for _, key in Tables.all() do
			local model = Tables.modelOf(key)
			local plane = Tables.plane(key)
			if model and plane then
				local name = FoodRules.settingName(model.Name, T)
				local chunk = name and byName[name] and nearest(byName[name], plane.Position, math.huge)
				if chunk then
					taken[chunk] = key
				else
					table.insert(later, key)
				end
			end
		end
		for _, key in later do
			local chunk = nearest(chunks, Tables.plane(key).Position, T.SettingReach)
			if chunk then
				taken[chunk] = key
			elseif not Setting.registered(key) then -- a setting marked SettingOf (Setting.start) needs no chunk
				warn("FoodSittings: no empty setting found for " .. tostring(key))
			end
		end
		for chunk, key in taken do
			local parts = {}
			for _, p in chunk:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, p)
				end
			end
			Setting.register(key, parts)
		end
	end

	local function sittings(t: number)
		for _, key in Tables.all() do
			local s = FoodState.stateOf(st, key)
			local n = #world.occupiedSeats(key)
			if n > 0 then
				-- every pass while sat: a diner who sat down since gets a plate (it lays only the missing ones)
				s.sat = true
				Setting.seat(key, t)
				s.lastSat = t
			elseif s.sat and Setting.held(key) then
				-- a player's place is held while they are away (Kit.Food.Place.Hold): the sitting stays, the table is
				-- kept
				Setting.seat(key, t)
			elseif s.sat and t - s.lastSat >= T.SittingGrace then
				s.sat = false
				Setting.clear(key)
				grill.clearTable(key)
			end
			s.occupied = n
			if s.tablet == nil then
				tablets.placeTablet(key)
			end
		end
	end

	return {
		matchSettings = matchSettings,
		sittings = sittings,
	}
end

return table.freeze(FoodSittingsModule)
