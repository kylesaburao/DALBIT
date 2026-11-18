--!strict
-- The PlayKit's named teleport (brief 70 item 2): put a player at one of the place's own named spots, so a Play run
-- stops writing a position and an unseat by hand. The keys are the sky staff panel's teleports (SkySync.Panel's
-- Teleports: Moonlight's floors, the Hanmadang stops, the Seoul towers' lobbies and sky decks), each landing the one the
-- staff teleport uses (SkyStaff): a floor's FloorLanding.teleport, an ExtraTeleports entry's, or SkyTeleports' Seoul
-- landing. A teleport is not undone: the position is not restored, so PlayKit.close() leaves the player where they are.
-- In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitGo).go("G")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitGo).go("G", player)
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitGo).to(x, y, z)
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitGo).list()
--
--   PlayKitGo.go(key, player?, opts?) -> string   teleports `player` (default: the first player) to the spot `key` names:
--                                  JSON { key, pos, streamed } with pos the character root's position read back on the
--                                  server after the move and streamed whether the stream request finished in time.
--                                  Errors on an unknown key (naming the known ones) or a player with no character
--   PlayKitGo.to(x, y, z, player?, opts?) -> string   the same for a world point, the floor the root stands on: JSON
--                                  { pos, streamed }
--   PlayKitGo.list(opts?) -> string   JSON { keys }: the keys go() takes
-- Each teleport sets the Humanoid's Sit false and destroys a SeatWeld if seated, waits one frame, stands the root on
-- the point (PivotTo, HipHeight and half the root over it), zeroes its velocity, then calls
-- player:RequestStreamAroundAsync at the point, waited for at most NAMES.StreamWaitS seconds (a failure or a timeout is
-- streamed = false and goes on). Every entry calls PlayKitGuard.assertPlay first; opts.maxChars is passed to
-- PlayKitJson. Test: the rules are tests/playkit_sky_go_rules.luau's; this glue is proved by a Play run. ModuleScript
-- at ServerStorage.DalbitPlayKit.PlayKitGo. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitGo.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local SkyNames = require(ReplicatedStorage.DalbitSky.SkyNames)
local PlayKitGoRules = require("./PlayKitGoRules")
local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")

-- types only, from their fixed places
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
type SkyTeleportsApi = typeof(require(ServerScriptService.DalbitSky.SkyTeleports))

export type Options = { maxChars: number? }

-- the names the kit finds that neither SkyNames nor PlayKitNames holds, and the bound on a stream request
local NAMES = table.freeze({
	DalbitSky = "DalbitSky",
	SkyTeleports = "SkyTeleports",
	Teleports = "Teleports", -- SkySync.Panel's attribute listing the keys
	SeatWeld = "SeatWeld",
	StreamWaitS = 5, -- seconds a go waits for its stream request before it goes on
})

local PlayKitGo = {}
PlayKitGo.NAMES = NAMES

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function child(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found == nil then
		error("PlayKitGo: no " .. parent:GetFullName() .. "." .. name, 3)
	end
	return found
end

-- every named landing by key: Moonlight's floors, Kit's ExtraTeleports and the Seoul plan's (as SkyStaff reads them)
local function landings(): { [string]: Vector3 }
	local O = SkyNames.Other
	local Kit = require(child(ServerStorage, O.DalbitBuild):FindFirstChild(O.Kit) :: ModuleScript) :: KitApi
	local FloorLanding =
		require(child(child(ServerStorage, O.DalbitBuild), O.FloorLanding) :: ModuleScript) :: FloorLandingApi
	local spots: { [string]: Vector3 } = {}
	for key in Kit.Lifts.Floors do
		spots[key] = FloorLanding.teleport(FloorLanding.of(Kit, key), Kit.Lifts.Teleport)
	end
	for _, extra in Kit.Lifts.ExtraTeleports do
		if extra.teleport ~= nil then
			spots[extra.key] = extra.teleport
		end
	end
	local sky = ServerScriptService:FindFirstChild(NAMES.DalbitSky)
	local module = if sky ~= nil then sky:FindFirstChild(NAMES.SkyTeleports) else nil
	if module ~= nil then
		local seoul = require(module :: ModuleScript) :: SkyTeleportsApi
		for _, landing in seoul.extend(Kit, table.clone(Kit.Atmosphere.Panel)) do
			spots[landing.key] = landing.teleport
		end
	end
	return spots
end

local function panelKeys(): { string }
	local sync = child(ReplicatedStorage, SkyNames.Inst.SkySync)
	local panel = child(sync, SkyNames.Inst.Panel)
	local list = panel:GetAttribute(NAMES.Teleports)
	if type(list) ~= "string" or list == "" then
		return {}
	end
	return string.split(list, SkyNames.ListSeparator)
end

local function playerOrFirst(player: Player?): Player
	local who = if player ~= nil then player else Players:GetPlayers()[1]
	if who == nil then
		error("PlayKitGo: no player", 3)
	end
	return who
end

-- the player's Humanoid and root, standing or seated
local function bodyOf(player: Player): (Humanoid, BasePart)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(SkyNames.Class.Humanoid) else nil
	local root = if character ~= nil then character:FindFirstChild(PlayKitNames.Part.Root) else nil
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		error("PlayKitGo: " .. player.Name .. " has no character root", 3)
	end
	return humanoid :: Humanoid, root
end

local function unseat(humanoid: Humanoid, root: BasePart)
	local seat = humanoid.SeatPart
	humanoid.Sit = false
	local holders: { BasePart } = { root }
	if seat ~= nil then
		table.insert(holders, seat)
	end
	for _, holder in holders do
		local weld = holder:FindFirstChild(NAMES.SeatWeld)
		if weld ~= nil then
			weld:Destroy()
		end
	end
end

-- the stream request at `spot`, waited for up to StreamWaitS; whether it finished
local function stream(player: Player, spot: Vector3): boolean
	local done, ok = false, false
	task.spawn(function()
		ok = pcall(function()
			player:RequestStreamAroundAsync(spot)
		end)
		done = true
	end)
	local deadline = os.clock() + NAMES.StreamWaitS
	while not done and os.clock() < deadline do
		task.wait()
	end
	return done and ok
end

-- stands the player's root on `spot` and returns the root's position read after the move, and whether it streamed
local function stand(player: Player, spot: Vector3): (Vector3, boolean)
	local humanoid, root = bodyOf(player)
	unseat(humanoid, root)
	task.wait()
	local character = assert(player.Character, "bodyOf found the character")
	local rise = PlayKitGoRules.rootRise(humanoid.HipHeight, root.Size.Y)
	local at = CFrame.new(spot + Vector3.new(0, rise, 0))
	character:PivotTo(at * root.CFrame:ToObjectSpace(character:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	local streamed = stream(player, spot)
	return root.Position, streamed
end

function PlayKitGo.go(key: string, player: Player?, opts: Options?): string
	PlayKitGuard.assertPlay()
	local spots = landings()
	local spot, why = PlayKitGoRules.resolve(key, spots)
	if spot == nil then
		error("PlayKitGo.go: " .. tostring(why), 2)
	end
	local pos, streamed = stand(playerOrFirst(player), spot)
	return reply({ key = key, pos = pos, streamed = streamed }, opts)
end

function PlayKitGo.to(x: number, y: number, z: number, player: Player?, opts: Options?): string
	PlayKitGuard.assertPlay()
	local pos, streamed = stand(playerOrFirst(player), Vector3.new(x, y, z))
	return reply({ pos = pos, streamed = streamed }, opts)
end

function PlayKitGo.list(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply({ keys = PlayKitGoRules.keys(panelKeys(), landings()) }, opts)
end

return table.freeze(PlayKitGo)
