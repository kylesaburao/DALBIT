-- ECLIPSE's set heard through its doors (README section 14): on each client, every Interval seconds,
-- sets the club's AudioFilter cut-off and AudioFader volume (ObjectValues Filter and Fader), and the
-- volume of its bass path's fader (BassFader: the set's bass alone at HWA and UMBRA), by where the
-- listener is: the Inside values in the club box InsideMin..InsideMax (Kit.clubBox: the club and
-- its vestibule, from the dance pit's floor to the lower ceiling); the Above values over the box's
-- top (the main floor and the portal, a slab away); else, on the lower floor, the Open values while a
-- door on the listener's side of the club is open, or the Closed values. The doors are the
-- ObjectValues named Door (the flush door, to HWA) and Door_<name> (UMBRA's bookcase); DoorSwing
-- publishes each one's Open attribute, and its Hinge attribute says which of the box's faces it is
-- in, so a door serves the listeners beyond that face. A door not yet streamed in reads as closed.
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

local function inside(p)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

-- whether p and q both lie beyond one of the box's side faces
local function sameSide(p, q)
	return (p.X < lo.X and q.X < lo.X) or (p.X > hi.X and q.X > hi.X) or (p.Z < lo.Z and q.Z < lo.Z)
		or (p.Z > hi.Z and q.Z > hi.Z)
end

local function doorOpen(p)
	for _, ref in script:GetChildren() do
		local door = ref:IsA("ObjectValue") and ref.Name:match("^Door") and ref.Value
		local hinge = door and door:GetAttribute("Hinge")
		if hinge and door:GetAttribute("Open") and sameSide(p, hinge) then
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
