--!strict
-- MixVenueProbe: the run-time tests behind MixVenuePresence, one per built venue (brief 61 items 147 and 148). Roblox glue; the rules
-- are MixPresence's (the hall's music rooms), VenueAt's (a show venue's plan zone) and MixVenuePresence's (the first venue whose
-- test holds). A venue that is not built is never tested, and its plan is never read.
--   MixVenueProbe.plan(entry, say) -> unknown?   a show venue's plan module (MixVenues' show.plan, found by VenuePlans.find in
--       the shared folder), nil for a Room venue; nil, said once, when the module is missing or fails (the venue then holds nobody)
--   MixVenueProbe.new(entries, world, say, where, plans) -> (player) -> (VenueId?, boolean)   the venue the player's character
--       (its PrimaryPart) stands in, and whether the player is absent (no character or no PrimaryPart: a respawn), by entries'
--       order: a Room venue by MixLineProbe.presence over the Building's MusicRooms at the
--       venue's zone (today's hall rule, its warnings and its fallbacks unchanged), a ShowVenue venue when VenueAt.of the root's
--       position over its plan (plans, by venue id: MixVenueProbe.plan's) is its show id. Absent is true only when no venue holds the
--       player and the character has no root, so a Room venue's everyone-is-in fallback still holds an absent player in; the line
--       keeps an absent deck holder's grace (MixLinePresence). entries: the built venues
-- ModuleScript at ServerScriptService.DalbitMix.MixVenueProbe. Runtime only; the rules' tests are tests/mix_presence.luau and
-- tests/mix_venue_presence.luau, and DalbitClub's studio/club/tests/show/venue_at.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixVenueNames = require("../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenues = require("../../ReplicatedStorage/DalbitMix/MixVenues")
local MixLineProbe = require("./MixLineProbe")
local MixVenuePresence = require("./MixVenuePresence")
local VenueAt = require(ReplicatedStorage.DalbitClub.VenueAt)
local VenuePlans = require(ReplicatedStorage.DalbitClub.VenuePlans)

type Entry = MixVenues.Entry
type VenueId = MixVenueNames.VenueId
type Say = (reason: string, message: string) -> ()

local MODULE = "DalbitMix.MixVenueProbe: "
local Presence = MixVenueNames.Presence

local MixVenueProbe = {}

function MixVenueProbe.plan(entry: Entry, say: Say): unknown?
	local show = entry.show
	if show == nil then
		return nil
	end
	local plan, why = VenuePlans.find(show.plan)
	if plan == nil then
		say(
			"plan:" .. entry.id,
			MODULE .. entry.id .. "'s show plan is not readable (" .. tostring(why) .. "), so nobody counts as in it"
		)
		return nil
	end
	return plan
end

function MixVenueProbe.new(
	entries: { Entry },
	world: Instance,
	say: Say,
	where: MixLineProbe.Where,
	plans: { [VenueId]: unknown }
): (player: Player) -> (VenueId?, boolean)
	local order: { VenueId } = {}
	local byId: { [VenueId]: Entry } = {}
	local rooms: ((player: Player, zone: string) -> boolean)? = nil
	for _, entry in entries do
		table.insert(order, entry.id)
		byId[entry.id] = entry
		if entry.presence == Presence.Room and rooms == nil then
			rooms = MixLineProbe.presence(world, say, where)
		end
	end
	return function(player: Player): (VenueId?, boolean)
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		local at = MixVenuePresence.venueAt(order, function(venue: VenueId): boolean
			local entry = byId[venue]
			if entry.presence == Presence.Room then
				return rooms ~= nil and rooms(player, entry.zone)
			end
			local plan, show = plans[venue], entry.show
			if plan == nil or show == nil or root == nil then
				return false
			end
			local p = root.Position
			return VenueAt.of({ X = p.X, Y = p.Y, Z = p.Z }, plan :: VenueAt.Plan) == show.id
		end)
		return at, at == nil and root == nil
	end
end

return table.freeze(MixVenueProbe)
