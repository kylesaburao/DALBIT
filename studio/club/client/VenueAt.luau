--!strict
-- Which show venue a world point stands in, and which Configuration carries a venue's LIGHTS channels (brief 46 item 37:
-- STAFF's buttons fire at the venue the staff member stands in). Pure Luau, no Roblox API and no state: ClubLights passes
-- the staff member's root part's position, and it and PanelLights the Kit.ShowVenues values, in.
--   VenueAt.of(point, plan) -> string?
--     plan's venue id (Production.Names.Venue) when the world point lies in its Production.Spots.Zone box, ends included
--     (plan x = X, plan y = -Z, plan z = Y - Root.z); else nil
--   VenueAt.find(point, venues, plans, warn) -> string?
--     the id of the first of Kit.ShowVenues' venues with a Plan whose module (plans, VenuePlans.find) holds the point; a
--     module that isn't there goes to warn(id, why) and counts as not holding it
--   VenueAt.configFor(venues, id, default) -> string?
--     configOf of the venue named id, nil when venues doesn't hold it
--   VenueAt.configOf(entry, default) -> string
--     a Kit.ShowVenues entry's Names.Config; default (ClubLife's name) when the entry names none, as ECLIPSE's does
--   VenueAt.channels(venues, default) -> { string }
--     every venue's configOf, each once, default first, the rest in name order
-- Types: Point, Plan, Entry. Test: studio/club/tests/show/venue_at.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.VenueAt. Mirror of studio/club/client/VenueAt.luau.
export type Point = { X: number, Y: number, Z: number }
type Corner = { x: number, y: number, z: number }
export type Plan = {
	Root: { z: number },
	Production: { Names: { Venue: string }, Spots: { Zone: { Min: Corner, Max: Corner } } },
}
export type Entry = { Names: { Config: string? }? }
export type PlanEntry = { Plan: string? }

local VenueAt = {}

function VenueAt.of(point: Point, plan: Plan): string?
	local zone = plan.Production.Spots.Zone
	local lo, hi = zone.Min, zone.Max
	local x, y, z = point.X, -point.Z, point.Y - plan.Root.z
	if x < lo.x or x > hi.x or y < lo.y or y > hi.y or z < lo.z or z > hi.z then
		return nil
	end
	return plan.Production.Names.Venue
end

function VenueAt.find(
	point: Point,
	venues: { [string]: PlanEntry },
	plans: (name: string) -> (unknown?, string?),
	warn: (id: string, why: string?) -> ()
): string?
	for id, entry in venues do
		local name = entry.Plan
		if name ~= nil then
			local plan, why = plans(name)
			if plan == nil then
				warn(id, why)
			else
				local inside = VenueAt.of(point, plan :: Plan)
				if inside ~= nil then
					return inside
				end
			end
		end
	end
	return nil
end

function VenueAt.configOf(entry: Entry, default: string): string
	local names = entry.Names
	local config = if names ~= nil then names.Config else nil
	return if config ~= nil then config else default
end

function VenueAt.configFor(venues: { [string]: Entry }, id: string, default: string): string?
	local entry = venues[id]
	return if entry ~= nil then VenueAt.configOf(entry, default) else nil
end

function VenueAt.channels(venues: { [string]: Entry }, default: string): { string }
	local seen: { [string]: boolean } = { [default] = true }
	local out: { string } = {}
	for _, entry in venues do
		local config = VenueAt.configOf(entry, default)
		if seen[config] == nil then
			seen[config] = true
			table.insert(out, config)
		end
	end
	table.sort(out)
	table.insert(out, 1, default)
	return out
end

return table.freeze(VenueAt)
