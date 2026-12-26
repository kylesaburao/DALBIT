--!strict
-- Table sittings and the grill tables' settings (part of the food loop, Food.server).
--
--   FoodSittings.isSettingChunk(name, prefix, named) -> boolean   pure: whether a Model by this name is an empty
--       setting chunk: its name starts with prefix (Table.SettingPrefix) or is one of named (the built names that carry
--       no prefix: BuildNames.GrillTables.SobanSetting)
--   FoodSittings.ownerOf(values) -> string?   pure: the grill key a setting chunk is already marked as, from its pieces'
--       Kit.Grills.SettingOf values (the first string among them), or nil
--   FoodSittings.new(m, world, st, grill, tablets) -> FoodSittings   m: { Kit, BuildNames, Tables, Setting, FoodRules, TableItems };
--       world: FoodWorld's; st: FoodState's; grill: FoodGrill's (clearTable); tablets: FoodTablets' (placeTablet, loose, stillLoose)
--   matchSettings(building)     each grill table's empty setting registered with Setting (Setting.register): a chunk
--       whose pieces are marked Kit.Grills.SettingOf (the soban's SobanSetting) goes whole to the key they name (its
--       unmarked parts, the number plate, with it) and to no other table; else the chunk Table.SettingPrefix<x>_<y>
--       sharing its model's <x>_<y> (FoodRules.settingName); else, for a table with no setting yet (no marked chunk and
--       not Setting.registered), the nearest unmatched chunk (isSettingChunk) within Table.SettingReach; a table with
--       none of these warns
--   sittings(t)                 every Table.Tick, each table in its own pcall (an error is warned once per key and the
--       other tables go on): a grill whose seats have any occupant is sat (Setting.seat lays a place per diner); while a
--       player's place is held there (Setting.held) the sitting stays; once none has sat for Table.SittingGrace its
--       sitting ends (Setting.clear, FoodGrill.clearTable); a table not yet tried gets its tablet
--   assigned(t)                 after tablet sync and meals.step: clear loose entries at the opted-in Assigned
--       bar groups once the whole group is vacant past SittingGrace and no meal, tab or setting holds it.
-- Values: Kit.Food.Table (SettingPrefix, SettingReach, SittingGrace). Names: BuildNames.GrillTables.SobanSetting,
-- Kit.Grills.SettingOf.
local FoodState = require("./FoodState")

-- the shared state's types (FoodState's)
type State = FoodState.State

-- Instances (the building, its Models and parts), typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

export type FoodSittings = {
	matchSettings: (building: Inst) -> (),
	sittings: (t: number) -> (),
	assigned: (t: number) -> (),
}

local FoodSittingsModule = {}

function FoodSittingsModule.isSettingChunk(name: string, prefix: string, named: { string }): boolean
	return string.sub(name, 1, #prefix) == prefix or table.find(named, name) ~= nil
end

function FoodSittingsModule.ownerOf(values: { any }): string?
	for _, v in values do
		if type(v) == "string" then
			return v
		end
	end
	return nil
end

type Tablets = {
	placeTablet: (string) -> (),
	loose: (string) -> { Inst },
	stillLoose: (string, Inst) -> boolean,
}

function FoodSittingsModule.new(m: any, world: any, st: State, grill: any, tablets: Tablets): FoodSittings
	local Kit, Tables, Setting, FoodRules = m.Kit, m.Tables, m.Setting, m.FoodRules
	local T = Kit.Food.Table
	-- the setting chunks built without T.SettingPrefix
	local unprefixed = { m.BuildNames.GrillTables.SobanSetting }
	local SETTING_OF = Kit.Grills.SettingOf
	-- the keys whose sittings step has failed, warned once each
	local failedKeys: { [string]: boolean } = {}

	-- the grill key a chunk's pieces are marked as (Setting.start registers those pieces under it), or nil
	local function markedOwner(chunk: Inst): string?
		local values = {}
		for _, d in chunk:GetDescendants() do
			local v = d:GetAttribute(SETTING_OF)
			if v ~= nil then
				table.insert(values, v)
			end
		end
		return FoodSittingsModule.ownerOf(values)
	end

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
		-- a chunk marked as a key's goes to that key alone: no table claims it by name or distance
		local marked: { [string]: boolean } = {}
		for _, c in chunks do
			local owner = markedOwner(c)
			if owner ~= nil then
				taken[c] = owner
				marked[owner] = true
			end
		end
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
			if model and plane and marked[key] == nil then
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
			-- a setting marked SettingOf (Setting.start) needs no chunk, and takes none from a neighbour
			if not Setting.registered(key) then
				local chunk = nearest(chunks, Tables.plane(key).Position, T.SettingReach)
				if chunk then
					taken[chunk] = key
				else
					warn("FoodSittings: no empty setting found for " .. tostring(key))
				end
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

	-- one table's sitting this tick
	local function sitting(key: string, t: number)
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

	local function sittings(t: number)
		for _, key in Tables.all() do
			xpcall(sitting, function(err: any)
				if failedKeys[key] == nil then
					failedKeys[key] = true
					warn("FoodSittings: the sitting at " .. key .. " failed; the other tables go on: " .. tostring(err))
				end
			end, key, t)
		end
	end

	local groups: { [string]: string } = {}
	for _, bar in Kit.Bars.Places do
		for _, group in bar.groups do
			if group.clearAssigned == true then
				groups[group.key] = bar.place
			end
		end
	end

	local function registered(key: string): Inst?
		if Tables.classOf(key) == Tables.CLASS.Assigned and Tables.placeOf(key) == groups[key] then
			return Tables.anchorOf(key)
		end
		return nil
	end

	-- FoodMeals has reconciled follow tickets and closed expired visits. Kept credit is outside both maps.
	local function origins(key: string): { [FoodState.Origin]: boolean }
		local _, members = FoodState.heldKeys(st)
		return members[key] or {}
	end

	-- During a handover, only origins from the vacancy protect the previous sitting. Entries
	-- first seen with the arriving party never enter that snapshot.
	local function protected(key: string, prior: FoodState.Vacancy?): boolean
		if Setting.held(key) then
			return true
		end
		for origin in origins(key) do
			if prior == nil or prior.origins[origin] then
				return true
			end
		end
		return false
	end

	local function retire(key: string, s: FoodState.TableState, anchor: Inst, prior: FoodState.Vacancy?)
		local entries: { Inst } = if prior ~= nil then prior.entries else tablets.loose(key)
		for _, entry in entries do
			if st.tables[key] ~= s or registered(key) ~= anchor or protected(key, prior) then
				break
			end
			if prior == nil and #world.occupiedSeats(key) > 0 then
				break
			end
			if tablets.stillLoose(key, entry) then
				m.TableItems.remove(entry)
			end
		end
	end

	-- Sync drops the TableState on unregister or replacement. A first loose delivery to an idle group
	-- starts its own grace. A visit held longer than grace can clear as soon as the hold ends.
	local function assigned(t: number)
		for key in groups do
			local anchor = registered(key)
			if anchor == nil then
				continue
			end
			local s = FoodState.stateOf(st, key)
			local expired = s.sat and t - s.lastSat >= T.SittingGrace
			if #world.occupiedSeats(key) > 0 then
				local prior = s.vacancy
				s.sat, s.lastSat, s.vacancy = true, t, nil
				if expired and prior ~= nil then
					retire(key, s, anchor, prior)
				end
			elseif expired and not protected(key, nil) then
				s.sat, s.vacancy = false, nil
				retire(key, s, anchor, nil)
			else
				local entries = tablets.loose(key)
				if not s.sat and #entries > 0 then
					s.sat, s.lastSat = true, t
				end
				if s.sat then
					s.vacancy = { entries = entries, origins = origins(key) }
				end
			end
		end
	end

	return {
		matchSettings = matchSettings,
		sittings = sittings,
		assigned = assigned,
	}
end

return table.freeze(FoodSittingsModule)
