--!strict
-- The glowsticks follow their venue's colour (brief 27, the user: "when inside ECLIPSE club, the glowsticks color follow
-- the club's color. Outside, they remain purple."; brief 46 item 51 for the stadium). Which venue: the one the player's
-- root is in (VenueHere.at, StickTone.source). In a venue with no ClubRig (the stadium) its own Configuration gives the
-- box, the wash (VenueStickWash, RigStadium's) and a crowd folder scanned beside ECLIPSE's; anywhere else every value
-- is ClubLife's, ECLIPSE's alone, as below. Inside the club (ClubLife's ClubMin..ClubMax, vestibule included,
-- the zone of the crowd: a plate box, each stick's position taken into the venue's plate by VenueHere.toPlate) every
-- glowstick, a player's or the crowd's, takes the wash colour of ClubRig on this client, the Neon stick and its
-- PointLight alike; outside it is the stick's own colour (StickColor, StickLightColor).
-- The wash is ClubRig's one source: it writes it on ClubLife as the attribute StickWashAttribute names, on this client
-- alone (so every client's sticks follow what its own ClubRig shows), and nothing here works it out; the sticks keep
-- the last wash under the "Off" cue, and are their own colour until ClubRig has published one. Across the boundary the
-- colour blends over StickFade seconds (StickTone.step), at once with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Which sticks: a thrown stick, ClubThrow's, is registered the moment it lands in the club floor folder,
-- Workspace.<ClubThrowNames.Inst.Floor> (ChildAdded on the folder, hooked again whenever the folder is made), and painted
-- in that handler at StickTone.birth's mix, the mix a held stick settles at where it is, so it shows the club's colour
-- from its first frame; a light that arrives after its stick is painted as it arrives. Every StickScan seconds a scan
-- finds the rest: the parts named StickName in the players' characters, in the models of Workspace.<CrowdFolder>
-- (ClubDance.sticks makes them there) and on the club floor; a stick first seen by the scan starts at birth's mix too.
-- Colours are set here alone, on this client; nothing is sent to the server. Every name is ClubClientNames' or
-- ClubThrowNames'. Every connection is dropped when this script is destroyed.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.StickColor. Mirror of
-- studio/club/client/StickColor.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local ThrowNames = require("./ClubThrowNames")
local StickTone = require("./StickTone")
local VenueHere = require("./VenueHere")
local VenueNames = require("./VenueNames")
local C, G, CLASS = N.Config, N.Geometry, N.Class

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
-- an attribute of ReplicatedStorage.ClubLife: any, as attributes are (numbers, strings, colours by name)
local function cfg(name: string): any
	return life:GetAttribute(name)
end

-- an attribute of a venue's Configuration: any, as cfg's
local function attrOf(config: Instance, name: string): any
	return config:GetAttribute(name)
end

local function configOf(id: string): Instance?
	return VenueHere.config(id)
end

-- the Configuration whose box and wash the sticks read now (the header's); nothing allocated, so a frame may ask
local function venueConfig(): Instance
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(N.Character.RootPart) else nil
	local here = if root ~= nil and root:IsA(CLASS.BasePart) then VenueHere.at((root :: BasePart).Position) else nil
	return StickTone.source(here, VenueNames.Default, life :: Instance, configOf)
end

type Stick = { part: BasePart, light: PointLight? }
local sticks: { Stick } = {}
local mixOf: { [BasePart]: number } = {} -- kept across scans, gone with the part
setmetatable(mixOf, { __mode = "k" })

-- the stick record for child, or nil when child is not a stick
local function stickOf(child: Instance, name: string): Stick?
	if child.Name ~= name or not child:IsA(CLASS.BasePart) then
		return nil
	end
	local light = child:FindFirstChildOfClass(CLASS.PointLight) :: PointLight?
	return { part = child :: BasePart, light = light }
end

local function scan()
	local name = cfg(C.StickName)
	local found: { Stick } = {}
	local function add(body: Instance)
		for _, child in body:GetChildren() do
			local s = stickOf(child, name)
			if s ~= nil then
				table.insert(found, s)
			end
		end
	end
	local function addCrowd(folder: string)
		local crowd = workspace:FindFirstChild(folder)
		if crowd ~= nil then
			for _, body in crowd:GetChildren() do
				add(body)
			end
		end
	end
	addCrowd(cfg(C.CrowdFolder))
	local venue = venueConfig()
	if venue ~= life then
		addCrowd(attrOf(venue, C.CrowdFolder))
	end
	local floor = workspace:FindFirstChild(ThrowNames.Inst.Floor)
	if floor ~= nil then
		add(floor)
	end
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character ~= nil then
			add(character)
		end
	end
	sticks = found
end

-- one stick's colour and its light's at this frame's mix
local function paint(s: Stick, mix: number, wash: Color3?, own: Color3, ownLight: Color3)
	local part = s.part
	local colour = StickTone.colour(own, wash, mix)
	if part.Color ~= colour then
		part.Color = colour
	end
	local light = s.light
	if light ~= nil and light.Parent ~= nil then
		local lit = StickTone.colour(ownLight, wash, mix)
		if light.Color ~= lit then
			light.Color = lit
		end
	end
end

-- one stick painted now, outside the frame loop: a new stick at birth's mix, a known one at its own
local function paintNow(s: Stick)
	local part = s.part
	local mix = mixOf[part]
	local venue = venueConfig()
	if mix == nil then
		local x, y, z = VenueHere.toPlate(venue, part.Position)
		mix = StickTone.birth(StickTone.insideAt(x, y, z, attrOf(venue, G.ClubMin), attrOf(venue, G.ClubMax)))
		mixOf[part] = mix
	end
	paint(s, mix, attrOf(venue, cfg(C.StickWashAttribute)), cfg(C.StickColor), cfg(C.StickLightColor))
end

-- a stick's light that arrives after the stick: one wait per stick, dropped when the light comes, at each scan once
-- the stick is gone, and with the script
local lightWaits: { [Stick]: RBXScriptConnection } = {}
local function awaitLight(s: Stick)
	local hook: RBXScriptConnection
	hook = s.part.ChildAdded:Connect(function(child: Instance)
		if child:IsA(CLASS.PointLight) then
			hook:Disconnect()
			lightWaits[s] = nil
			s.light = child :: PointLight
			paintNow(s)
		end
	end)
	lightWaits[s] = hook
end

local function dropGoneWaits()
	for s, hook in lightWaits do
		if s.part.Parent == nil then
			hook:Disconnect()
			lightWaits[s] = nil
		end
	end
end

-- a stick that has just arrived: painted at once, then kept for the frame loop until the next scan (one already known,
-- moved here, stays with the scan)
local function register(child: Instance)
	local s = stickOf(child, cfg(C.StickName))
	if s == nil or mixOf[s.part] ~= nil then
		return
	end
	paintNow(s)
	table.insert(sticks, s)
	if s.light == nil then
		awaitLight(s)
	end
end

-- the club floor folder: its sticks as they land (and any it already holds when it appears)
local floorAdded: RBXScriptConnection? = nil
local function hookFloor(folder: Instance)
	if floorAdded ~= nil then
		floorAdded:Disconnect()
	end
	floorAdded = folder.ChildAdded:Connect(register)
	for _, child in folder:GetChildren() do
		register(child)
	end
end

local existingFloor = workspace:FindFirstChild(ThrowNames.Inst.Floor)
if existingFloor ~= nil then
	hookFloor(existingFloor)
end
local floorMade = workspace.ChildAdded:Connect(function(child: Instance)
	if child.Name == ThrowNames.Inst.Floor and child:IsA(ThrowNames.Class.Folder) then
		hookFloor(child)
	end
end)

-- the scan runs every StickScan seconds while this script lives
local alive = true
task.spawn(function()
	while alive do
		scan()
		dropGoneWaits()
		task.wait(cfg(C.StickScan))
	end
end)

local rendered = RunService.RenderStepped:Connect(function(dt: number)
	if #sticks == 0 then
		return
	end
	local venue = venueConfig()
	local wash: Color3? = attrOf(venue, cfg(C.StickWashAttribute))
	local reduce = cfg(C.ReduceMotion)
	local calm = reduce ~= nil and player:GetAttribute(reduce) == true
	local lo, hi, fade = attrOf(venue, G.ClubMin), attrOf(venue, G.ClubMax), cfg(C.StickFade)
	local own, ownLight = cfg(C.StickColor), cfg(C.StickLightColor)
	for _, s in sticks do
		local part = s.part
		if part.Parent ~= nil then
			local x, y, z = VenueHere.toPlate(venue, part.Position)
			local inside = StickTone.insideAt(x, y, z, lo, hi)
			local last = mixOf[part]
			local mix = if last ~= nil then StickTone.step(last, inside, dt, fade, calm) else StickTone.birth(inside)
			mixOf[part] = mix
			paint(s, mix, wash, own, ownLight)
		end
	end
end)

script.Destroying:Connect(function()
	alive = false
	rendered:Disconnect()
	floorMade:Disconnect()
	if floorAdded ~= nil then
		floorAdded:Disconnect()
	end
	for _, hook in lightWaits do
		hook:Disconnect()
	end
	table.clear(lightWaits)
end)
