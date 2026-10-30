-- ECLIPSE's set heard through its doors (README section 14): on each client, every Interval seconds,
-- sets the club's AudioFilter cut-off and AudioFader volume (ObjectValues Filter and Fader), and the
-- volume of its bass path's fader (BassFader: the set's bass alone at HWA and UMBRA), by where the
-- listener is: the Inside values in the club box InsideMin..InsideMax (Kit.clubBox: the club and
-- its vestibule, from the dance pit's floor to the lower ceiling); the Above values over the box's
-- top (the main floor and the portal, a slab away); else, on the lower floor, the Open values while a
-- door opening onto the listener's room is open, or the Closed values. The doors are the
-- ObjectValues named Door (the flush door) and Door_<name> (UMBRA's bookcase), each with the room it
-- opens onto as the box RoomMin..RoomMax (Kit.lowerRoom: HWA, UMBRA); DoorSwing publishes each door's
-- Open attribute. A door not yet streamed in reads as closed.
-- The listener is where SoundService.DefaultListenerLocation puts it: the character's head under
-- Character, else the camera (also while there's no character).
-- Nothing it sets replicates. Values come from Kit.Sound.Muffle as attributes. Template (RunContext
-- Client, disabled): Systems.Sound clones it into the muffled zone.
-- Mirror of studio/build/Build/ClubMuffle.client.luau in the project folder.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local fader, filter, bass = script.Fader.Value, script.Filter.Value, script.BassFader.Value
local lo, hi = script:GetAttribute("InsideMin"), script:GetAttribute("InsideMax")
local interval = script:GetAttribute("Interval")

local function within(p, a, b)
	return p.X >= a.X and p.X <= b.X and p.Y >= a.Y and p.Y <= b.Y and p.Z >= a.Z and p.Z <= b.Z
end

local function inside(p)
	return within(p, lo, hi)
end

-- whether a door into the club opening onto the listener's room is open
local function doorOpen(p)
	for _, ref in script:GetChildren() do
		local door = ref:IsA("ObjectValue") and ref.Name:match("^Door") and ref.Value
		local a, b = ref:GetAttribute("RoomMin"), ref:GetAttribute("RoomMax")
		if door and a and b and door:GetAttribute("Open") and within(p, a, b) then
			return true
		end
	end
	return false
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
	elseif p and doorOpen(p) then
		state = "Open"
	end
	filter.Frequency = script:GetAttribute(state .. "Frequency")
	fader.Volume = script:GetAttribute(state .. "Volume")
	bass.Volume = script:GetAttribute(state .. "Bass")
	task.wait(interval)
end
