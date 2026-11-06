--!strict
-- Which show venue a world point stands in by the venues' plans, and the one home of the rule for which Configuration a
-- Kit.ShowVenues entry names (brief 46 item 37: STAFF's buttons fire at the venue the staff member stands in). Pure Luau,
-- no Roblox API and no state: ClubLights passes the staff member's root part's position, and it and PanelLights the
-- Kit.ShowVenues values, in.
-- VenueHere answers the same question from the boxes the venues publish, for readers that follow a venue's show floor.
-- Both stay because they read different volumes: a plan's Zone needs nothing published, and a venue with no Plan (ECLIPSE)
-- has none, so here a press in ECLIPSE finds no venue and fires at ClubLife; VenueHere's boxes exclude a vestibule and hold
-- nobody until they arrive.
--   VenueAt.of(point, plan) -> string?
--     plan's venue id (Production.Names.Venue) when the world point lies in its Production.Spots.Zone box, ends included
--     (plan x = X, plan y = -Z, plan z = Y - Root.z); else nil
--   VenueAt.find(point, venues, plans, warn) -> string?
--     the id of the first of Kit.ShowVenues' venues with a Plan whose module (plans, VenuePlans.find) holds the point; a
--     module that isn't there goes to warn(id, why) and counts as not holding it
--   VenueAt.configFor(venues, id, default) -> string?
--     configOf of the venue named id, nil when venues doesn't hold it
--   VenueAt.namedConfig(entry) -> string?
--     a Kit.ShowVenues entry's own Names.Config, nil when it names none (VenueHereRules leaves such a venue out)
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

function VenueAt.namedConfig(entry: Entry): string?
	local names = entry.Names
	return if names ~= nil then names.Config else nil
end

function VenueAt.configOf(entry: Entry, default: string): string
	local config = VenueAt.namedConfig(entry)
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
