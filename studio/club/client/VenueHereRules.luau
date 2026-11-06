--!strict
-- Which show venue a point is in, pure (no Roblox API, values passed in), so the offline test
-- (studio/club/tests/venueconfig.luau) runs it; VenueHere is its thin glue over the place's Configurations.
--   VenueHereRules.rows(showVenues, defaultVenue, defaultConfig) -> { Row }
--       -- every venue with a published Configuration, ECLIPSE (defaultVenue, on defaultConfig: ClubNames.Inst.ClubLife)
--       -- first and then by id: an entry of showVenues (Kit.ShowVenues) other than the default appears with its
--       -- Names.Config and is left out without one (ClubLifeVenue.new's same rule)
--   VenueHereRules.at(position, rows, boxOf) -> string?
--       -- the id of the first row position is in (ClubZone.inClub over the four corners boxOf(row.config) returns), nil
--       -- outside all of them. A corner nil (a Configuration not arrived yet) means not in that venue. Allocates nothing
--   VenueHereRules.configName(rows, id) -> string?
--       -- the Configuration name of the row with that id
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHereRules. Mirror of studio/club/client/VenueHereRules.luau in the
-- project folder.
local ClubZone = require("./ClubZone")

export type Row = { id: string, config: string }
-- the part of a Kit.ShowVenues entry the rows read
export type Entry = { Names: { Config: string? }? }
export type Point = ClubZone.Point
export type BoxOf = (config: string) -> (Point?, Point?, Point?, Point?)

local VenueHereRules = {}

function VenueHereRules.rows(showVenues: { [string]: Entry }, defaultVenue: string, defaultConfig: string): { Row }
	local rest: { Row } = {}
	for id, entry in showVenues do
		local names = entry.Names
		local config = if names ~= nil then names.Config else nil
		if id ~= defaultVenue and config ~= nil then
			table.insert(rest, table.freeze({ id = id, config = config }))
		end
	end
	table.sort(rest, function(a: Row, b: Row): boolean
		return a.id < b.id
	end)
	table.insert(rest, 1, table.freeze({ id = defaultVenue, config = defaultConfig }))
	return table.freeze(rest)
end

function VenueHereRules.at(position: Point, rows: { Row }, boxOf: BoxOf): string?
	for _, row in rows do
		local clubMin, clubMax, vestMin, vestMax = boxOf(row.config)
		if
			clubMin ~= nil
			and clubMax ~= nil
			and vestMin ~= nil
			and vestMax ~= nil
			and ClubZone.inClub(position, clubMin, clubMax, vestMin, vestMax)
		then
			return row.id
		end
	end
	return nil
end

function VenueHereRules.configName(rows: { Row }, id: string): string?
	for _, row in rows do
		if row.id == id then
			return row.config
		end
	end
	return nil
end

return table.freeze(VenueHereRules)
