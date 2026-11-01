--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the rave's values, read from ReplicatedStorage.ClubLife's attributes.
--   RaveParams.params(attrs)    -- the rave's values from ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Rave,
--                               -- published as Rave_<Name> and Rave_<Level>_<Name>), or nil until every one is there
--   RaveParams.hardSet(list)    -- the hard tracks' keys (a comma-joined list) as a set
-- ClubRave re-exports both. Pure: plain tables in, plain tables out.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveParams. Mirror of studio/club/client/RaveParams.luau in the project
-- folder.
local N = require("./RaveNames")

local RaveParams = {}

-- a record of published values by name (a level's, the cones', the cones' level's): any, as they are attributes, each
-- its own kind (numbers, strings, colours, and the lists and sets made from them)
export type Values = { [string]: any }
-- the rave's values: the shared ones by name, plus levels (Rave and Event, each its values with looks, a list, and
-- fixtures, a set), clubAccents, clubFixtures, hard (sets and lists from the shared lists) and cones (the cones' shared
-- values with momentShapes and Enabled, and their levels: Club, Rave and Event)
export type Params = Values

local LIST_PATTERN = "[^" .. N.LIST_SEP .. "]+"

function RaveParams.hardSet(list: string): { [string]: boolean }
	local set = {}
	for key in string.gmatch(list, LIST_PATTERN) do
		set[key] = true
	end
	return set
end

-- copies prefix..key for every key into `into`; false when any is missing
local function readKeys(attrs: Values, prefix: string, keys: { string }, into: Values): boolean
	for _, k in keys do
		local v = attrs[prefix .. k]
		if v == nil then
			return false
		end
		into[k] = v
	end
	return true
end

-- a published list split into its entries, or nil when any entry is not in `known`
local function readList(list: string, known: { [string]: boolean }): { string }?
	local entries = string.split(list, N.LIST_SEP)
	for _, entry in entries do
		if not known[entry] then
			return nil
		end
	end
	return entries
end

-- the lasers' values at Rave and Event, or nil
local function laserLevels(attrs: Values): { [string]: Values }?
	local levels = {}
	for _, level in { N.RAVE, N.EVENT } do
		local L: Values = {}
		if not readKeys(attrs, N.PREFIX .. level .. N.LEVEL_SEP, N.LEVEL_KEYS, L) then
			return nil
		end
		L.looks = readList(L.Looks, N.LASER_LOOKS)
		if L.looks == nil then
			return nil
		end
		L.fixtures = RaveParams.hardSet(L.AccentFixtures)
		if not (N.ACCENTS[L.Accent] and N.ACCENTS[L.DropAccent]) then
			return nil
		end
		levels[level] = L
	end
	return levels
end

-- the cones' values (shared and at Club, Rave and Event), or nil
local function coneValues(attrs: Values): Values?
	local C: Values = { levels = {}, Enabled = attrs[N.CONE_PREFIX .. N.CONE_ENABLED] == true }
	if not readKeys(attrs, N.CONE_PREFIX, N.CONE_SHARED, C) then
		return nil
	end
	if not N.CAP_MODES[C.CapMode] then
		return nil
	end
	C.momentShapes = readList(C.MomentShapes, N.MOMENT_SHAPES)
	if C.momentShapes == nil then
		return nil
	end
	for _, level in { N.CLUB, N.RAVE, N.EVENT } do
		local L: Values = {}
		if not readKeys(attrs, N.CONE_PREFIX .. level .. N.LEVEL_SEP, N.CONE_LEVEL, L) then
			return nil
		end
		L.looks = readList(L.Looks, N.LASER_LOOKS)
		if L.looks == nil then
			return nil
		end
		C.levels[level] = L
	end
	return C
end

function RaveParams.params(attrs: Values): Params?
	local P: Params = {}
	if not readKeys(attrs, N.PREFIX, N.SHARED_KEYS, P) then
		return nil
	end
	local levels = laserLevels(attrs)
	if levels == nil then
		return nil
	end
	P.levels = levels
	P.clubAccents = readList(P.ClubAccents, N.ACCENTS)
	if P.clubAccents == nil then
		return nil
	end
	P.clubFixtures = RaveParams.hardSet(P.ClubFixtures)
	local cones = coneValues(attrs)
	if cones == nil then
		return nil
	end
	P.cones = cones
	if not N.CLUB_LASER[P.ClubLaserColor] then
		return nil
	end
	P.hard = RaveParams.hardSet(P.Hard)
	return P
end

return table.freeze(RaveParams)
