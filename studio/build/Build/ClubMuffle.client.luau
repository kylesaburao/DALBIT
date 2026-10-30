-- ECLIPSE's set heard through its doors (README section 14): on each client, every Interval seconds,
-- sets the club's AudioFilter cut-off and AudioFader volume (ObjectValues Filter and Fader) by where
-- the listener is: the Inside values in the club box InsideMin..InsideMax (Kit.clubBox: the club and
-- its vestibule, from the dance pit's floor to the lower ceiling); the Above values over the box's
-- top (the main floor and the portal, a slab away); else, on the lower floor, the Open or Closed
-- values by the flush door's Open attribute (ObjectValue Door; DoorSwing sets it; Closed until the
-- door has streamed in to this client). The listener is where SoundService.DefaultListenerLocation
-- puts it: the character's head under Character, else the camera (also while there's no character).
-- Nothing it sets replicates. Values come from Kit.Sound.Muffle as attributes. Template (RunContext
-- Client, disabled): Systems.Sound clones it into the muffled zone.
-- Mirror of studio/build/Build/ClubMuffle.client.luau in the project folder.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local fader, filter = script.Fader.Value, script.Filter.Value
local lo, hi = script:GetAttribute("InsideMin"), script:GetAttribute("InsideMax")
local interval = script:GetAttribute("Interval")

local function inside(p)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

local function listener()
	if SoundService.DefaultListenerLocation == Enum.ListenerLocation.Character then
		local character = Players.LocalPlayer.Character
		local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
		if head then
			return head.Position
		end
	end
	local camera = workspace.CurrentCamera
	return camera and camera.CFrame.Position
end

while true do
	local p = listener()
	local state = "Closed"
	if p and inside(p) then
		state = "Inside"
	elseif p and p.Y > hi.Y then
		state = "Above"
	elseif script.Door.Value and script.Door.Value:GetAttribute("Open") then
		state = "Open"
	end
	filter.Frequency = script:GetAttribute(state .. "Frequency")
	fader.Volume = script:GetAttribute(state .. "Volume")
	task.wait(interval)
end
