--!strict
-- Which show venue a point is in, pure (no Roblox API, values passed in), so the offline test
-- (studio/club/tests/venueconfig.luau) runs it; VenueHere is its thin glue over the place's Configurations.
--   VenueHereRules.rows(showVenues, defaultVenue, defaultConfig, building, site) -> { Row }
--       -- every venue with a published Configuration, ECLIPSE (defaultVenue, on defaultConfig: ClubNames.Inst.ClubLife)
--       -- first and then by id: an entry of showVenues (Kit.ShowVenues) other than the default appears with its
--       -- Names.Config (VenueAt.namedConfig) and is left out without one (ClubLifeVenue.new's same rule). Each row
--       -- carries the frame its venue's published geometry is in: the default venue's the building frame (building,
--       -- Kit.Building: ECLIPSE is in the house), every other venue's the site's (site, Kit.Site)
--   VenueHereRules.at(position, rows, boxOf, toPlate) -> string?
--       -- the id of the first row position (a world point) is in: the point taken into the row's frame (toPlate(frame,
--       -- x, y, z), BuildingFrame.worldToPlate) and ClubZone.inClubAt over the four plate corners boxOf(row.config)
--       -- returns; nil outside all of them. A corner nil (a Configuration not arrived yet) means not in that venue.
--       -- Allocates nothing
--   VenueHereRules.configName(rows, id) -> string?
--       -- the Configuration name of the row with that id
--   VenueHereRules.frameOf(rows, config) -> frame?
--       -- the frame of the row whose Configuration is named config
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHereRules. Mirror of studio/club/client/VenueHereRules.luau in the
-- project folder.
local ClubZone = require("./ClubZone")
local VenueAt = require("./VenueAt")

export type Row<F> = { id: string, config: string, frame: F }
export type Entry = VenueAt.Entry
export type Point = ClubZone.Point
export type BoxOf = (config: string) -> (Point?, Point?, Point?, Point?)
-- a world point into a frame's plate terms (BuildingFrame.worldToPlate's shape)
export type ToPlate<F> = (frame: F, x: number, y: number, z: number) -> (number, number, number)

local VenueHereRules = {}

function VenueHereRules.rows<F>(
	showVenues: { [string]: Entry },
	defaultVenue: string,
	defaultConfig: string,
	building: F,
	site: F
): { Row<F> }
	local rest: { Row<F> } = {}
	for id, entry in showVenues do
		local config = VenueAt.namedConfig(entry)
		if id ~= defaultVenue and config ~= nil then
			table.insert(rest, table.freeze({ id = id, config = config, frame = site }))
		end
	end
	table.sort(rest, function(a: Row<F>, b: Row<F>): boolean
		return a.id < b.id
	end)
	table.insert(rest, 1, table.freeze({ id = defaultVenue, config = defaultConfig, frame = building }))
	return table.freeze(rest)
end

function VenueHereRules.at<F>(position: Point, rows: { Row<F> }, boxOf: BoxOf, toPlate: ToPlate<F>): string?
	for _, row in rows do
		local clubMin, clubMax, vestMin, vestMax = boxOf(row.config)
		if clubMin ~= nil and clubMax ~= nil and vestMin ~= nil and vestMax ~= nil then
			local x, y, z = toPlate(row.frame, position.X, position.Y, position.Z)
			if ClubZone.inClubAt(x, y, z, clubMin, clubMax, vestMin, vestMax) then
				return row.id
			end
		end
	end
	return nil
end

function VenueHereRules.configName<F>(rows: { Row<F> }, id: string): string?
	for _, row in rows do
		if row.id == id then
			return row.config
		end
	end
	return nil
end

function VenueHereRules.frameOf<F>(rows: { Row<F> }, config: string): F?
	for _, row in rows do
		if row.config == config then
			return row.frame
		end
	end
	return nil
end

return table.freeze(VenueHereRules)
