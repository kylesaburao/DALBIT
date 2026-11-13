--!strict
-- Who is staff, and the staff teleport (phase 5d, brief 13 section 5 item 6; Kit.Atmosphere.Staff), for
-- ServerScriptService.DalbitSky.Sky's requests.
--   SkyStaff.start(Kit, remote, running, extra) -> Staff   (extra: the Seoul plan's targets SkyTeleports.extend added)
--     staff.mark(player): the one check, passing the place's owner (game.CreatorId when a user created it; the
--       group's owner when a group did, read once at start) and any member of the community Staff.group
--       (Player:IsInGroupAsync, kept per player for the session once it answers; a failed call passes no one, warns once
--       per player and is asked again only Staff.retry seconds after it failed (StaffRules.checkDue), so no stream of
--       requests re-asks a failing group service). On a pass it sets the player's Staff.attribute true, for their
--       client's sky panel. Yields while the group service answers; nil when it couldn't. Each joining player (and
--       those already in) is checked at start, again every Staff.retry seconds while the service fails, while they
--       stay and running() holds.
--     staff.teleport(key, player): to the target's landing, Kit.Lifts.Floors[key].teleport (that floor's lift lobby
--       floor just outside the west bank's doors), the Kit.Lifts.ExtraTeleports entry's teleport or extra's by its key, facing
--       Kit.Lifts.Teleport.toward (along plan x: on the Building's floors through the building frame, Kit.Building;
--       elsewhere the site's, Kit.world). A key with no landing warns and is refused. Refused (nothing fired) while the
--       player's Kit.Lifts.PlayerAttribute (LiftCar) is set, while their Humanoid is seated (SeatPart), without a
--       living character, or while their last teleport is still under way. Otherwise it fires `remote` back at the
--       player with (Fade, Out) and their SkyPanel fades the screen to black over Panel.TeleportFadeOut; it waits that
--       long, checks again, streams the spot in (RequestStreamAroundAsync; a failure warns and goes on), stands the
--       character's root on it (PivotTo) and fires (Fade, In) whatever happened. Yields.
--     staff.floors: the keys a teleport may name: Kit.Atmosphere.Panel.Teleports' and extra's with a landing
--       (TeleportTargets.landable; one without warns at start and is left out).
--     staff.stop(): ends its connections.
-- ModuleScript at ServerScriptService.DalbitSky.SkyStaff. Mirror of studio/sky/SkyStaff.luau in the project folder.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local LiftGeometry = require(ServerScriptService.DalbitLifts.LiftGeometry)
local TeleportTargets = require(ReplicatedStorage.DalbitSky.TeleportTargets)
local StaffRules = require("./StaffRules")
local SkyTeleports = require("./SkyTeleports")

-- Kit as passed in, typed from its fixed place (a type only; Sky requires it)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
-- the part of GroupService:GetGroupInfoAsync's answer read here
type GroupInfo = { Owner: { Id: number }? }

local SkyStaff = {}

export type Staff = {
	mark: (Player) -> boolean?,
	teleport: (string, Player) -> (),
	floors: { string },
	stop: () -> (),
}

local LIST_SEPARATOR = N.ListSeparator -- between the entries of a list Kit publishes as one string

-- the place's owner: the creating user, or the creating group's owner (none if the read fails)
local function readOwner(): number?
	if game.CreatorType == Enum.CreatorType.User then
		return game.CreatorId
	end
	local ok, info = pcall(function(): GroupInfo
		return GroupService:GetGroupInfoAsync(game.CreatorId)
	end)
	if ok and info ~= nil and info.Owner ~= nil then
		return info.Owner.Id
	end
	warn("DalbitSky: the creating group's owner couldn't be read; staff is the members of Kit.Atmosphere.Staff.group")
	return nil
end

-- the player's Humanoid and root while they may teleport: alive, not seated and not in a lift car; else nil
local function free(player: Player, liftAttribute: string): (Humanoid?, BasePart?)
	local character = player.Character
	if character == nil then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	if humanoid == nil then
		return nil, nil
	end
	local root = humanoid.RootPart
	if root == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return nil, nil
	end
	if player:GetAttribute(liftAttribute) ~= nil then
		return nil, nil
	end
	return humanoid, root
end

function SkyStaff.start(
	Kit: KitApi,
	remote: RemoteEvent,
	running: () -> boolean,
	extra: { SkyTeleports.Landing }
): Staff
	local A, L = Kit.Atmosphere, Kit.Lifts
	local ownerId = readOwner()
	-- the way a teleporter landed at key faces (Teleport.toward along plan x): on the Building's floors
	-- (LiftGeometry.onBuilding) through the building frame (Kit.Building), anywhere else the site's (Kit.world)
	local houseInto: Vector3 = BuildingFrame.toWorldVector(Kit.Building, L.Teleport.toward, 0, 0)
	local siteInto: Vector3 = Kit.world(L.Teleport.toward, 0, 0) - Kit.world(0, 0, 0)
	local function into(key: string): Vector3
		return if LiftGeometry.onBuilding(L, key) then houseInto else siteInto
	end
	-- each player's answer from the group service (true or false), kept for the session; none until it answers
	local member: { [Player]: boolean } = {}
	-- the players whose teleport is under way (from the fade out to the fade in)
	local moving: { [Player]: true } = {}
	-- each player's last failed group check (os.clock), warned of once; asked again only Staff.retry after it
	local failedAt: { [Player]: number } = {}
	local connections: { RBXScriptConnection } = {}
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			member[player] = nil
			moving[player] = nil
			failedAt[player] = nil
		end)
	)

	-- the owner, or a member of Staff.group; nil when the group service couldn't answer
	local function isStaff(player: Player): boolean?
		if player.UserId == ownerId then
			return true
		end
		local answer = member[player]
		if answer ~= nil then
			return answer
		end
		if not StaffRules.checkDue(failedAt[player], os.clock(), A.Staff.retry) then
			return nil -- failed under Staff.retry ago: not asked again yet
		end
		local ok, inGroup = pcall(function(): boolean
			return player:IsInGroupAsync(A.Staff.group)
		end)
		if not ok then
			if player.Parent ~= nil and failedAt[player] == nil then
				warn("DalbitSky: the group check for " .. player.Name .. " failed (retrying): " .. tostring(inGroup))
			end
			if player.Parent ~= nil then
				failedAt[player] = os.clock()
			end
			return nil
		end
		if player.Parent == nil then
			return inGroup -- left while it was asked: nothing to keep
		end
		member[player] = inGroup
		return inGroup
	end

	local function mark(player: Player): boolean?
		local staff = isStaff(player)
		if staff == true then
			player:SetAttribute(A.Staff.attribute, true)
		end
		return staff
	end

	local function joined(player: Player)
		while player.Parent ~= nil and running() and mark(player) == nil do
			task.wait(A.Staff.retry)
		end
	end
	table.insert(connections, Players.PlayerAdded:Connect(joined))
	for _, p in Players:GetPlayers() do
		task.spawn(joined, p)
	end

	-- fire the fade at the player's screen while they are still here
	local function fade(player: Player, way: string)
		if player.Parent ~= nil then
			remote:FireClient(player, N.Request.Fade, way)
		end
	end

	-- each target's landing by key: Moonlight's floors, the extra targets Kit placed and the Seoul plan's (extra)
	local spots: { [string]: Vector3 } = {}
	for key, f in L.Floors do
		spots[key] = f.teleport
	end
	for _, t in L.ExtraTeleports do
		if t.teleport ~= nil then
			spots[t.key] = t.teleport
		end
	end
	local keys = string.split(A.Panel.Teleports, LIST_SEPARATOR)
	for _, landing in extra do
		spots[landing.key] = landing.teleport
		table.insert(keys, landing.key)
	end
	local floors, unplaced = TeleportTargets.landable(keys, spots)
	if #unplaced > 0 then
		warn("DalbitSky: teleports with no landing are refused: " .. table.concat(unplaced, " "))
	end

	local function teleport(key: string, player: Player)
		local spot: Vector3? = spots[key]
		if spot == nil then
			warn("DalbitSky: no landing for the teleport " .. key .. "; refused")
			return
		end
		if moving[player] ~= nil or free(player, L.PlayerAttribute) == nil then
			return -- refused: already moving, or not free to move (dead, seated or riding a lift)
		end
		moving[player] = true
		fade(player, N.Fade.Out)
		task.wait(A.Panel.TeleportFadeOut)
		local streamed, why = pcall(function()
			player:RequestStreamAroundAsync(spot)
		end)
		if not streamed then
			warn("DalbitSky: streaming in " .. key .. " for " .. player.Name .. "'s teleport failed: " .. tostring(why))
		end
		local humanoid, root = free(player, L.PlayerAttribute)
		local character = player.Character
		if humanoid ~= nil and root ~= nil and character ~= nil and player.Parent ~= nil then
			-- the root stands HipHeight and half its height over the floor; the model pivots so the root lands there
			local at = CFrame.lookAt(spot, spot + into(key)) + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
			character:PivotTo(at * root.CFrame:ToObjectSpace(character:GetPivot()))
			root.AssemblyLinearVelocity = Vector3.zero
		end
		fade(player, N.Fade.In)
		moving[player] = nil
	end

	local function stop()
		for _, c in connections do
			c:Disconnect()
		end
	end

	return {
		mark = mark,
		teleport = teleport,
		floors = floors,
		stop = stop,
	}
end

return table.freeze(SkyStaff)
