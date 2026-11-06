--!strict
-- TEMPORARY SERVER MODULE, ReplicatedStorage.SmokeReady45Server. One released Play only; no save/settings/geometry.
-- All music mutations use the existing server Playlists API; moves target the actual rig's occupied footprint.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local SSS = game:GetService("ServerScriptService")
local Kit = require(RS.DalbitShared.Kit)
local Names = require(RS.DalbitClub.VenueNames)
local Playlists = require(SSS.DalbitSound.Playlists)
local VENUE = Kit.ShowVenues.hanmadang
local KEY = "StadiumBigRoomHouseD"
local PLAN = require(RS.DalbitShared[VENUE.Plan])
local BUILD_VERSION = "BuildVersion"
local STATE =
	{ originalPivot = nil :: CFrame?, player = nil :: Player?, originalKey = nil :: string?, originalPaused = false }
local Probe = {}
local function playerNow(): Player
	local found: Player? = Players:GetPlayers()[1]
	assert(found ~= nil, "SmokeReady45: no player")
	return found
end
function Probe.snapshot(): { [string]: any }
	local p = playerNow()
	local character = p.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	local position = if root ~= nil and root:IsA("BasePart") then root.Position else nil
	return {
		userId = p.UserId,
		serverTime = workspace:GetServerTimeNow(),
		playerPosition = if position ~= nil then { x = position.X, y = position.Y, z = position.Z } else nil,
		planVersion = PLAN.Root.version,
		track = Playlists.current(VENUE.Zone),
		paused = Playlists.paused(VENUE.Zone),
		placed = Playlists.placed(VENUE.Zone),
	}
end
function Probe.begin(): { [string]: any }
	assert(STATE.player == nil, "SmokeReady45: already begun")
	local p = playerNow()
	local character = p.Character
	assert(character ~= nil, "SmokeReady45: no character")
	STATE.player, STATE.originalPivot = p, character:GetPivot()
	STATE.originalKey, STATE.originalPaused = Playlists.current(VENUE.Zone), Playlists.paused(VENUE.Zone) == true
	return Probe.snapshot()
end
function Probe.enter(): { [string]: any }
	local p = STATE.player
	assert(p ~= nil and p.Character ~= nil, "SmokeReady45: begin first")
	local rigs = {}
	for _, rig in CS:GetTagged(Names.Tag.Rig) do
		if rig:IsA("Model") and rig:GetAttribute(Names.Attr.Venue) == VENUE.Id then
			table.insert(rigs, rig)
		end
	end
	assert(#rigs == 1, "SmokeReady45: need exactly one real stadium rig")
	local character = p.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	assert(root ~= nil and root:IsA("BasePart") and humanoid ~= nil, "SmokeReady45: incomplete character")
	local floor = PLAN.Production.Spots.Floor
	local x = floor.Centre.x + (floor.InnerR + floor.OuterR) / 2
	local z = -floor.Centre.y -- SeoulManifest.world's published plan-axis mapping.
	local y = PLAN.Root.z + floor.Z
	local height = humanoid.HipHeight + root.Size.Y / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	-- Starts near the published floor, below the roof. Require a real collision surface before moving.
	local hit = workspace:Raycast(Vector3.new(x, y + 2 * height, z), Vector3.new(0, -4 * height, 0), params)
	assert(hit ~= nil, "SmokeReady45: current published floor has no collision surface; do not guess an arrival")
	local ancestor: Instance? = rigs[1]
	local versions = {}
	while ancestor ~= nil and ancestor ~= workspace do
		local version = ancestor:GetAttribute(BUILD_VERSION)
		if version ~= nil then
			versions[ancestor:GetFullName()] = version
		end
		ancestor = ancestor.Parent
	end
	local moved = Probe.move(hit.Position + Vector3.new(0, height, 0))
	return {
		rig = rigs[1]:GetFullName(),
		actualBuildVersions = versions,
		floorHit = hit.Instance:GetFullName(),
		arrival = moved,
		source = "published Production.Spots.Floor annulus midpoint plus live server floor ray",
	}
end
function Probe.move(position: Vector3): { [string]: any }
	local p = STATE.player
	assert(p ~= nil and p.Character ~= nil, "SmokeReady45: begin first")
	p.Character:PivotTo(CFrame.new(position))
	return Probe.snapshot()
end
function Probe.pickFirst(): { [string]: any }
	Playlists.pick(VENUE.Zone, KEY)
	return { requested = KEY, zone = VENUE.Zone, snapshot = Probe.snapshot() }
end
function Probe.seek(seconds: number): { [string]: any }
	assert(seconds == seconds and math.abs(seconds) ~= math.huge, "SmokeReady45: finite seek required")
	Playlists.seek(VENUE.Zone, seconds)
	return Probe.snapshot()
end
function Probe.next(): { [string]: any }
	Playlists.skip(VENUE.Zone)
	return Probe.snapshot()
end
function Probe.restoreCharacter(): { [string]: any }
	local p, pivot = STATE.player, STATE.originalPivot
	if p ~= nil and p.Character ~= nil and pivot ~= nil then
		p.Character:PivotTo(pivot)
	end
	return Probe.snapshot()
end
function Probe.cleanup(): { [string]: any }
	Probe.restoreCharacter()
	-- Stop Play discards transient playlist/transport state. No pick/load is started during cleanup and no
	-- global preference, playlist list, geometry, setting, or source is persisted.
	return {
		cleaned = true,
		originalKey = STATE.originalKey,
		originalPaused = STATE.originalPaused,
		note = "Stop Play now; it restores original music transport state",
	}
end
export type API = typeof(Probe)
return table.freeze(Probe)
