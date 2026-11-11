--!strict
-- MixLineProbe: the seams of other systems that are not on every branch yet, looked for at run time so the line degrades with one
-- warning instead of failing (docs/detail-notes/61/dj-workflow.md section 5). Roblox glue; requires MixLineNames and SayOnce's type.
--   MixLineProbe.playlists(serverScriptService, zone, say) -> Playlists?   DalbitSound's Playlists as MixDecks' seam: hand(at) is
--       Playlists.hand(zone) as { key, start } (nil with no track) and whether the zone is the decks' (true while still handed),
--       release(endsAt) Playlists.release(zone, endsAt); nil, said once,
--       when the module or either function is missing (MixDecks then cannot take the hall)
--   MixLineProbe.presence(replicatedStorage, say) -> (Player) -> boolean   whether a player is in the hall: without DalbitSound's
--       RoomAt, everyone in the server counts as in the hall (said once). With it present its shape is not wired yet: the same
--       fallback and the same warning, naming it
-- ModuleScript at ServerScriptService.DalbitMix.MixLineProbe.
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")

local Path = MixLineNames.Path
export type Handed = { key: string, start: number }
export type Playlists = { hand: (at: number) -> (Handed?, boolean), release: (endsAt: number) -> () }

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
	local hand = playlists[HAND] :: (zone: string) -> (string?, number?, boolean)
	local release = playlists[RELEASE] :: (zone: string, endsAt: number) -> ()
	return {
		hand = function(_at: number): (Handed?, boolean)
			local key, start, held = hand(zone)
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

function MixLineProbe.presence(
	replicatedStorage: Instance,
	say: (reason: string, message: string) -> ()
): (player: Player) -> boolean
	local present = replicatedStorage:FindFirstChild(Path.Sound) ~= nil
		and (replicatedStorage:FindFirstChild(Path.Sound) :: Instance):FindFirstChild(Path.Room) ~= nil
	local reason = if present then "its shape is not wired here yet" else "it is missing"
	say(
		"presence",
		MODULE
			.. "DalbitSound's "
			.. Path.Room
			.. " "
			.. reason
			.. ", so every player in the server counts as in the hall"
	)
	return function(_player: Player): boolean
		return true
	end
end

return table.freeze(MixLineProbe)
