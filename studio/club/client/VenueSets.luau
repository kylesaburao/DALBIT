--!strict
-- A client script's per-venue pieces and which venue they serve (brief 46 item 42): pure (no Roblox API, values passed
-- in), so the offline test (studio/club/tests/venuesets.luau) drives it; ClubShake and DanceBounce are the glue.
--   VenueSets.new(build, spawn, warn, reason) -> Sets<T>
--       -- one T per venue, built lazily on the first get. build(id) may yield, so it runs in spawn (task.spawn's
--       -- contract); an error in it is warned once (warn(reason, "<id>: <error>"), a ClubWarn) and not tried again
--   sets.get(id) -> T?
--       -- the venue's T, nil until it is built and for good after a failure. Never yields, and allocates nothing once
--       -- the venue has been asked for, so a per-frame caller may use it
--   VenueSets.entered(last, here, default) -> boolean
--       -- whether here (a venue id or nil) is a venue other than default that last was not: a venue whose pieces rest
--       -- while the player is away (default's run wherever the player is) starts afresh then
--   VenueSets.scanVenue(here, default) -> string
--       -- the venue whose bodies the local player needs: the one it is in (here, nil outside them all), else default
--   VenueSets.scanned(venue, bodyVenue) -> boolean
--       -- whether a body standing in bodyVenue (nil outside them all) belongs to venue
--   VenueSets.hardOf(entry, party) -> { string }
--       -- the venue's hard set: the Party list its entry's Lists.Hard names (a Kit.ShowVenues entry, Kit.Sound.Party);
--       -- empty with no such list
--   VenueSets.eventOf(storage, crowd, attribute, warnOnce) -> boolean
--       -- whether a venue's own event is on: the attribute (VenueCrowdRules.eventAttribute's) on
--       -- storage.<crowd.folder>.<crowd.name> (ReplicatedStorage and Kit.ShowCrowd in the place), the sky server's
--       -- Configuration. Not there yet: false, warned once (warnOnce, a ClubWarn). No yield and no allocation once found
-- State: each Sets' own built values; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueSets. Mirror of studio/club/client/VenueSets.luau in the project
-- folder.
export type Sets<T> = { get: (id: string) -> T? }
export type Warn = (reason: string, detail: string?) -> ()
-- the part of a Kit.ShowVenues entry hardOf reads
export type Entry = { Lists: { Hard: string? } }

-- what eventOf reads: an Instance in the place, a stand-in offline
export type Found = {
	FindFirstChild: (self: any, name: string) -> any,
	GetAttribute: (self: any, name: string) -> any,
}
-- the part of Kit.ShowCrowd eventOf reads
export type Crowd = { folder: string, name: string }

local NONE: { string } = table.freeze({})

local VenueSets = {}

function VenueSets.new<T>(build: (id: string) -> T, spawn: (() -> ()) -> (), warn: Warn, reason: string): Sets<T>
	local built: { [string]: T } = {}
	local asked: { [string]: boolean } = {}
	return table.freeze({
		get = function(id: string): T?
			if asked[id] == nil then
				asked[id] = true
				spawn(function()
					local ok, made = pcall(build, id)
					if ok then
						built[id] = made
					else
						warn(reason, id .. ": " .. tostring(made))
					end
				end)
			end
			return built[id]
		end,
	})
end

function VenueSets.entered(last: string?, here: string?, default: string): boolean
	return here ~= nil and here ~= last and here ~= default
end

function VenueSets.scanVenue(here: string?, default: string): string
	return if here ~= nil then here else default
end

function VenueSets.scanned(venue: string, bodyVenue: string?): boolean
	return bodyVenue == venue
end

function VenueSets.hardOf(entry: Entry, party: { [string]: { string } }): { string }
	local key = entry.Lists.Hard
	local list = if key ~= nil then party[key] else nil
	return if list ~= nil then list else NONE
end

function VenueSets.eventOf(storage: Found, crowd: Crowd, attribute: string, warnOnce: Warn): boolean
	local folder = storage:FindFirstChild(crowd.folder)
	local config = if folder ~= nil then folder:FindFirstChild(crowd.name) else nil
	if config == nil then
		warnOnce("the venue's event Configuration is not there, so its event reads as off", attribute)
		return false
	end
	return config:GetAttribute(attribute) == true
end

return table.freeze(VenueSets)
