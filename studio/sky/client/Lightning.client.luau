--!strict
-- The storm's bolts (brief 34; docs/detail-notes/b5-features-design.md item 8), on each client: each time
-- ReplicatedStorage.SkySync's FlashAt changes (ServerScriptService.DalbitSky.SkyStorm writes it at every flash), the
-- flash's bolt (StormPlan.bolt from FlashAt, so every player sees the same one) shows inside the cloud deck below the
-- junction for WeatherConfig.Storm.Bolt.hold seconds, dark for one `flicker` between its two strokes; with the local
-- player's REDUCE MOTION on (the attribute SkySync's WeatherWorld ReduceMotion names) it holds without the flicker.
-- The pieces are a pool of Neon parts made once under a folder of this script's name in the current camera, so nothing
-- replicates; WeatherWorld's Origin, East, North and Height place them. The sky's own flash is SkyCycle's.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.Lightning. Mirror of studio/sky/client/Lightning.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./SkyNames")
local read = require("./SkyRead")
local StormPlan = require("./StormPlan")
local WeatherConfig = require("./WeatherConfig")

local BOLT = WeatherConfig.Storm.Bolt
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local world = read(sync)[N.Inst.WeatherWorld]
local player = Players.LocalPlayer
local connections: { RBXScriptConnection } = {}

local folder = Instance.new("Folder")
folder.Name = script.Name
folder.Parent = workspace.CurrentCamera
table.insert(
	connections,
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		folder.Parent = workspace.CurrentCamera
	end)
)

-- the pool: one part per piece of the main stroke and the branch, hidden until a bolt shows
local color = Color3.fromRGB(BOLT.color[1], BOLT.color[2], BOLT.color[3])
local pieces: { Part } = {}
for _ = 1, BOLT.segments + BOLT.branchSegments do
	local p = Instance.new("Part")
	p.Name = N.Inst.Bolt
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 1
	p.Parent = folder
	table.insert(pieces, p)
end

-- a plan offset from the deck's top centre as a world point
local function point(q: StormPlan.Point): Vector3
	return world.Origin + world.East * q.x + world.North * q.y + Vector3.yAxis * q.z
end

local shownAt: number? = nil -- the FlashAt of the bolt showing
local lit = false -- whether its parts are lit now
local function light(on: boolean)
	if on ~= lit then
		lit = on
		for _, p in pieces do
			p.Transparency = if on then 0 else 1
		end
	end
end

local function place(at: number)
	for i, piece in StormPlan.bolt(at, BOLT, world.Height) do
		local a, b = point(piece.a), point(piece.b)
		local p = pieces[i]
		p.Size = Vector3.new(BOLT.width, BOLT.width, (b - a).Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	shownAt = at
end

if world == nil then
	warn("Lightning: SkySync has no " .. N.Inst.WeatherWorld .. "; no bolts")
else
	table.insert(
		connections,
		sync:GetAttributeChangedSignal(N.Attr.FlashAt):Connect(function()
			local at = sync:GetAttribute(N.Attr.FlashAt)
			if type(at) == "number" then
				place(at)
			end
		end)
	)
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local at = shownAt
			if at == nil then
				return
			end
			local dt = workspace:GetServerTimeNow() - at
			if dt >= BOLT.hold then
				shownAt = nil
				light(false)
				return
			end
			local calm = player ~= nil and player:GetAttribute(world.ReduceMotion) == true
			local gap = not calm and dt >= BOLT.flicker and dt < 2 * BOLT.flicker
			light(dt >= 0 and not gap)
		end)
	)
end

-- this script's connections and parts end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		folder:Destroy()
	end)
)
