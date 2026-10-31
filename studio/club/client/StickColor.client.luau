-- The glowsticks follow ECLIPSE's colour (brief 27, the user: "when inside ECLIPSE club, the glowsticks color follow
-- the club's color. Outside, they remain purple."): inside the club (ClubLife's ClubMin..ClubMax, vestibule included,
-- the zone of the crowd) every glowstick, a player's or the crowd's, takes the wash colour of ClubRig on this client,
-- the Neon stick and its PointLight alike; outside it is the stick's own colour (StickColor, StickLightColor).
-- The wash is ClubRig's one source: it writes it on ClubLife as the attribute StickWashAttribute names, on this client
-- alone (so every client's sticks follow what its own ClubRig shows), and nothing here works it out; the sticks keep
-- the last wash under the "Off" cue, and are their own colour until ClubRig has published one. Across the boundary the
-- colour blends over StickFade seconds (StickTone.step), at once with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Which sticks: every StickScan seconds, the parts named StickName in the players' characters and in the models of
-- Workspace.<CrowdFolder> (ClubDance.sticks makes them there). Colours are set here alone, on this client; nothing is
-- sent to the server.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.StickColor. Mirror of
-- studio/club/client/StickColor.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local StickTone = require(script.Parent:WaitForChild("StickTone"))
local function cfg(name: string): any
	return life:GetAttribute(name)
end

type Stick = { part: BasePart, light: PointLight? }
local sticks: { Stick } = {}
local mixOf: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any -- kept across scans, gone with the part

local function scan()
	local name = cfg("StickName")
	local found: { Stick } = {}
	local function add(body: Instance)
		for _, child in body:GetChildren() do
			if child.Name == name and child:IsA("BasePart") then
				table.insert(found, { part = child, light = child:FindFirstChildOfClass("PointLight") })
			end
		end
	end
	local crowd = workspace:FindFirstChild(cfg("CrowdFolder"))
	if crowd then
		for _, body in crowd:GetChildren() do
			add(body)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			add(p.Character)
		end
	end
	sticks = found
end

task.spawn(function()
	while true do
		scan()
		task.wait(cfg("StickScan"))
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if #sticks == 0 then
		return
	end
	local wash: Color3? = cfg(cfg("StickWashAttribute"))
	local reduce = cfg("ReduceMotion")
	local calm = reduce ~= nil and player:GetAttribute(reduce) == true
	local lo, hi, fade = cfg("ClubMin"), cfg("ClubMax"), cfg("StickFade")
	local own, ownLight = cfg("StickColor"), cfg("StickLightColor")
	for _, s in sticks do
		local part = s.part
		if part.Parent then
			local inside = StickTone.inside(part.Position, lo, hi)
			local mix = StickTone.step(mixOf[part] or (if inside then 1 else 0), inside, dt, fade, calm)
			mixOf[part] = mix
			local colour = StickTone.colour(own, wash, mix)
			if part.Color ~= colour then
				part.Color = colour
			end
			local light = s.light
			if light and light.Parent then
				local lit = StickTone.colour(ownLight, wash, mix)
				if light.Color ~= lit then
					light.Color = lit
				end
			end
		end
	end
end)
