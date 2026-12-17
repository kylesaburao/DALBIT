--!strict
-- MixLineProbe: the seams of other systems the line looks for at run time, so it degrades with one warning instead of failing
-- (docs/detail-notes/61/dj-workflow.md section 5). Roblox glue; requires MixLineNames and MixPresence.
--   MixLineProbe.playlists(serverScriptService, zone, say) -> Playlists?   DalbitSound's Playlists as MixDecks' seam: hand(at) is
--       Playlists.hand(zone, at) as { key, start } (nil with no track) and whether the zone is the decks' (true while still handed),
--       release(endsAt) Playlists.release(zone, endsAt); nil, said once,
--       when the module or either function is missing (MixDecks then cannot take the hall)
--   MixLineProbe.presence(world, say, where) -> (Player, zone) -> boolean   whether a player's character (its PrimaryPart) is in
--       a venue's music zone (a Kit.Sound.Rooms zone: the hall's is MixConfig.Audio.HallZone), by MixPresence over the rooms the
--       Building's MusicRooms carries (reached from world, the Workspace, by where.path; its Zone_<zone> references' Floor, Rest
--       and rooms, read by RoomAt.rooms (where.rooms) from their Room<i> and RoomSize<i> attributes, and its FloorLow and
--       FloorHigh, by where.names) and RoomAt's room test (where.inside), inside the
--       Building's box (where.box). The rooms are read once, here. No character: not in. Without MusicRooms or any zone in it,
--       every player counts as in every zone (said once); a zone it doesn't carry counts every player in (said once per zone)
-- Types: Handed, Playlists, RoomNames, Where. ModuleScript at ServerScriptService.DalbitMix.MixLineProbe. Tested through
-- tests/mix_presence.luau.
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixPresence = require("./MixPresence")

local Path = MixLineNames.Path
export type Handed = { key: string, start: number }
export type Playlists = { hand: (at: number) -> (Handed?, boolean), release: (endsAt: number) -> () }
-- the MusicRooms names presence reads (BuildNames.MusicRooms)
export type RoomNames = {
	ZonePrefix: string,
	Floor: string,
	Rest: string,
	RoomPrefix: string,
	RoomSizePrefix: string,
	FloorLow: string,
	FloorHigh: string,
	Floors: { Main: string, Lower: string },
}
-- where presence looks: RoomAt's room test and its reader of a zone's rooms, the Building's box (MixPresence.building), the
-- names from the Workspace down to the Building's MusicRooms (PlaceNames.Root, PlaceNames.Building, BuildNames.Sound.Folder,
-- BuildNames.Templates.MusicRooms) and the MusicRooms names
export type Where = {
	inside: MixPresence.Inside,
	rooms: MixPresence.ReadRooms,
	box: MixPresence.Box,
	path: { string },
	names: RoomNames,
}

local MODULE = "DalbitMix.MixLineProbe: "
local HAND, RELEASE = "hand", "release"

local MixLineProbe = {}

-- the module under parent.<folder>.<name> when it is there and requires, else nil
local function moduleOf(parent: Instance, folder: string, name: string): { [string]: unknown }?
	local home = parent:FindFirstChild(folder)
	local script = if home ~= nil then home:FindFirstChild(name) else nil
	if script == nil or not script:IsA("ModuleScript") then
		return nil
	end
	local ok, loaded = pcall(require, script)
	if ok and type(loaded) == "table" then
		return loaded :: { [string]: unknown }
	end
	return nil
end

function MixLineProbe.playlists(
	serverScriptService: Instance,
	zone: string,
	say: (reason: string, message: string) -> ()
): Playlists?
	local playlists = moduleOf(serverScriptService, Path.Sound, Path.Playlists)
	if playlists == nil then
		say("playlists", MODULE .. "DalbitSound's Playlists is missing, so the players cannot take the hall")
		return nil
	end
	for _, name in { HAND, RELEASE } do
		if type(playlists[name]) ~= "function" then
			say(
				"playlists:" .. name,
				MODULE .. "Playlists." .. name .. " is missing, so the players cannot take the hall"
			)
			return nil
		end
	end
	local hand = playlists[HAND] :: (zone: string, at: number) -> (string?, number?, boolean)
	local release = playlists[RELEASE] :: (zone: string, endsAt: number) -> ()
	return {
		hand = function(at: number): (Handed?, boolean)
			local key, start, held = hand(zone, at)
			if key == nil or start == nil then
				return nil, held == true
			end
			return { key = key, start = start }, held == true
		end,
		release = function(endsAt: number)
			release(zone, endsAt)
		end,
	}
end

-- the rooms the MusicRooms instance carries, nil when it is missing or carries no zone
local function roomsOf(music: Instance, where: Where): MixPresence.Rooms?
	local names, box = where.names, where.box
	local zones: { MixPresence.Zone } = {}
	for _, ref in music:GetChildren() do
		local prefix = names.ZonePrefix
		if ref:IsA("ObjectValue") and #ref.Name > #prefix and string.sub(ref.Name, 1, #prefix) == prefix then
			local rooms = where.rooms(function(attr: string): unknown
				return ref:GetAttribute(attr)
			end, names.RoomPrefix, names.RoomSizePrefix)
			table.insert(zones, {
				name = string.sub(ref.Name, #prefix + 1),
				floor = tostring(ref:GetAttribute(names.Floor)),
				rest = ref:GetAttribute(names.Rest) == true,
				rooms = rooms,
			})
		end
	end
	local low, high = music:GetAttribute(names.FloorLow), music:GetAttribute(names.FloorHigh)
	if #zones == 0 or type(low) ~= "number" or type(high) ~= "number" then
		return nil
	end
	return { zones = zones, low = low, high = high, main = names.Floors.Main, lower = names.Floors.Lower, box = box }
end

local function everyone(_player: Player, _zone: string): boolean
	return true
end

function MixLineProbe.presence(
	world: Instance,
	say: (reason: string, message: string) -> (),
	where: Where
): (player: Player, zone: string) -> boolean
	local music: Instance? = world
	for _, name in where.path do
		music = if music ~= nil then music:FindFirstChild(name) else nil
	end
	local rooms = if music ~= nil then roomsOf(music, where) else nil
	if rooms == nil then
		say(
			"presence",
			MODULE
				.. "the Building's "
				.. table.concat(where.path, ".")
				.. " carries no music rooms, so every player in the server counts as in every music area"
		)
		return everyone
	end
	local carried: { [string]: boolean } = {}
	for _, zone in rooms.zones do
		carried[zone.name] = true
	end
	return function(player: Player, zone: string): boolean
		if not carried[zone] then
			say(
				"presence:" .. zone,
				MODULE .. "MusicRooms carries no zone " .. zone .. ", so every player in the server counts as in it"
			)
			return true
		end
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		return root ~= nil and MixPresence.zoneAt(rooms, where.inside, root.Position) == zone
	end
end

return table.freeze(MixLineProbe)
