--!strict
-- The glowsticks follow ECLIPSE's colour (brief 27, the user: "when inside ECLIPSE club, the glowsticks color follow
-- the club's color. Outside, they remain purple."): inside the club (ClubLife's ClubMin..ClubMax, vestibule included,
-- the zone of the crowd) every glowstick, a player's or the crowd's, takes the wash colour of ClubRig on this client,
-- the Neon stick and its PointLight alike; outside it is the stick's own colour (StickColor, StickLightColor).
-- The wash is ClubRig's one source: it writes it on ClubLife as the attribute StickWashAttribute names, on this client
-- alone (so every client's sticks follow what its own ClubRig shows), and nothing here works it out; the sticks keep
-- the last wash under the "Off" cue, and are their own colour until ClubRig has published one. Across the boundary the
-- colour blends over StickFade seconds (StickTone.step), at once with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Which sticks: every StickScan seconds, the parts named StickName in the players' characters, in the models of
-- Workspace.<CrowdFolder> (ClubDance.sticks makes them there) and on the club floor, Workspace.<ClubThrowNames.Inst.Floor>
-- (the thrown sticks, ClubThrow's). Colours are set here alone, on this client; nothing is sent to the server. Every
-- name is ClubClientNames' or ClubThrowNames'.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.StickColor. Mirror of
-- studio/club/client/StickColor.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local N = require("./ClubClientNames")
local ThrowNames = require("./ClubThrowNames")
local StickTone = require("./StickTone")
local C, G, CLASS = N.Config, N.Geometry, N.Class

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
-- an attribute of ReplicatedStorage.ClubLife: any, as attributes are (numbers, strings, colours by name)
local function cfg(name: string): any
	return life:GetAttribute(name)
end

type Stick = { part: BasePart, light: PointLight? }
local sticks: { Stick } = {}
local mixOf: { [BasePart]: number } = {} -- kept across scans, gone with the part
setmetatable(mixOf, { __mode = "k" })

local function scan()
	local name = cfg(C.StickName)
	local found: { Stick } = {}
	local function add(body: Instance)
		for _, child in body:GetChildren() do
			if child.Name == name and child:IsA(CLASS.BasePart) then
				local light = child:FindFirstChildOfClass(CLASS.PointLight) :: PointLight?
				table.insert(found, { part = child :: BasePart, light = light })
			end
		end
	end
	local crowd = workspace:FindFirstChild(cfg(C.CrowdFolder))
	if crowd ~= nil then
		for _, body in crowd:GetChildren() do
			add(body)
		end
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

-- the scan runs every StickScan seconds while this script lives
local alive = true
task.spawn(function()
	while alive do
		scan()
		task.wait(cfg(C.StickScan))
	end
end)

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

local rendered = RunService.RenderStepped:Connect(function(dt: number)
	if #sticks == 0 then
		return
	end
	local wash: Color3? = cfg(cfg(C.StickWashAttribute))
	local reduce = cfg(C.ReduceMotion)
	local calm = reduce ~= nil and player:GetAttribute(reduce) == true
	local lo, hi, fade = cfg(G.ClubMin), cfg(G.ClubMax), cfg(C.StickFade)
	local own, ownLight = cfg(C.StickColor), cfg(C.StickLightColor)
	for _, s in sticks do
		local part = s.part
		if part.Parent ~= nil then
			local inside = StickTone.inside(part.Position, lo, hi)
			local last = mixOf[part]
			local mix = StickTone.step(if last ~= nil then last elseif inside then 1 else 0, inside, dt, fade, calm)
			mixOf[part] = mix
			paint(s, mix, wash, own, ownLight)
		end
	end
end)

script.Destroying:Connect(function()
	alive = false
	rendered:Disconnect()
end)
