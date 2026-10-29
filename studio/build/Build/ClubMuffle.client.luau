-- ECLIPSE's set heard through its doors (README section 14): on each client, every Interval seconds,
-- sets the club's AudioFilter cut-off and AudioFader volume (ObjectValues Filter and Fader) to the
-- Inside values while the listener (the camera, SoundService.DefaultListenerLocation) is in the club
-- box InsideMin..InsideMax, else to the Open or Closed values by the flush door's Open attribute
-- (ObjectValue Door; DoorSwing sets it; Closed until the door has streamed in to this client).
-- Nothing it sets replicates. Values come from Kit.Sound.Muffle
-- as attributes. Template (RunContext Client, disabled): Systems.Sound clones it into the muffled
-- zone. Mirror of studio/build/Build/ClubMuffle.client.luau in the project folder.
local fader, filter = script.Fader.Value, script.Filter.Value
local lo, hi = script:GetAttribute("InsideMin"), script:GetAttribute("InsideMax")
local interval = script:GetAttribute("Interval")

local function inside(p)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

while true do
	local camera = workspace.CurrentCamera
	local state = "Closed"
	if camera and inside(camera.CFrame.Position) then
		state = "Inside"
	elseif script.Door.Value and script.Door.Value:GetAttribute("Open") then
		state = "Open"
	end
	filter.Frequency = script:GetAttribute(state .. "Frequency")
	fader.Volume = script:GetAttribute(state .. "Volume")
	task.wait(interval)
end
