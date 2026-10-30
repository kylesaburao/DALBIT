-- muffle_state.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Client (Play). ClubMuffle's state at each point: the local character is stood at each plan point
-- (anchored, so it stays), waits WAIT seconds (ClubMuffle checks every Kit.Sound.Muffle.interval, listening at the
-- character's head), then reads the club set's fader Volume, filter Frequency and BassFader Volume through
-- ClubMuffle's ObjectValues, and names the state they match (Inside, Open, Closed, Above; from ClubMuffle's own
-- attributes). The character goes back to where it started at the end, unanchored.
-- Plan (x, y, z) -> world (x, z, -y); z is the floor's height (lower floor 0, the pit -2, main floor 20). The feet
-- are put on the first collidable surface a ray finds from z + PROBE_UP down, so a raised ledge or the turf is met.
-- Output: one row per point: label, head world position, fader, frequency, bass, state.
-- Parameters (edit here):
local POINTS = {
	{ "portal over pit", 176, 134, 20 },
	{ "portal over VIP", 186, 104, 20 },
	{ "east wing over club", 220, 160, 20 },
	{ "north dining", 70, 200, 20 },
	{ "pit centre", 195, 170, -2 },
	{ "club SW corner", 150, 86, 0 },
	{ "club SW high-tops", 156, 99, 0 },
	{ "vestibule", 155, 170, 0 },
	{ "HWA lounge", 115, 66, 0 },
	{ "UMBRA fireplace", 155, 60, 0 },
}
local WAIT = 0.8 -- seconds at each point before reading (Muffle.interval is 0.2)
local PROBE_UP = 8 -- studs above z the floor ray starts (it runs down 2 * PROBE_UP)
local RETURN_HOME = true
-- --------------------------------------------------------------------------------------------------------------

local Players = game:GetService("Players")

local function find()
	local sound = workspace:FindFirstChild("Dalbit") and workspace.Dalbit:FindFirstChild("Building")
		and workspace.Dalbit.Building:FindFirstChild("Sound")
	local zone = sound and sound:FindFirstChild("Sound_Eclipse")
	return zone and zone:FindFirstChild("ClubMuffle")
end
local muffle = find()
if not muffle then
	return "no Workspace.Dalbit.Building.Sound.Sound_Eclipse.ClubMuffle on this client"
end
local fader, filter, bass = muffle.Fader.Value, muffle.Filter.Value, muffle.BassFader.Value
if not (fader and filter and bass) then
	return "ClubMuffle's Fader/Filter/BassFader ObjectValues are empty"
end

local character = Players.LocalPlayer.Character
local humanoid = character and character:FindFirstChildOfClass("Humanoid")
local root = character and character:FindFirstChild("HumanoidRootPart")
if not (humanoid and root) then
	return "no character (Humanoid and HumanoidRootPart) on the local player"
end
local home = root.CFrame
humanoid.Sit = false

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { character }
params.RespectCanCollide = true

-- the state whose attributes the three values match, or "?"
local function state()
	for _, s in { "Inside", "Above", "Open", "Closed" } do
		if math.abs(fader.Volume - muffle:GetAttribute(s .. "Volume")) < 1e-3
			and math.abs(filter.Frequency - muffle:GetAttribute(s .. "Frequency")) < 0.5
			and math.abs(bass.Volume - muffle:GetAttribute(s .. "Bass")) < 1e-3 then
			return s
		end
	end
	return "?"
end

local out = { "label | head | fader freq bass | state" }
local ok, err = pcall(function()
	for _, p in POINTS do
		local label, x, y, z = p[1], p[2], p[3], p[4]
		local top = Vector3.new(x, z + PROBE_UP, -y)
		-- ask for the parts round it first (a far point may not be streamed in; pcall'd, as client support varies)
		pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(top, 2)
		end)
		local hit = workspace:Raycast(top, Vector3.new(0, -2 * PROBE_UP, 0), params)
		local floorY = hit and hit.Position.Y or z
		root.Anchored = true
		character:PivotTo(CFrame.new(x, floorY + humanoid.HipHeight + root.Size.Y / 2, -y))
		task.wait(WAIT)
		local head = character:FindFirstChild("Head")
		local hp = head and head.Position or root.Position
		table.insert(out, ("%s | %.1f,%.1f,%.1f%s | %.2f %d %.2f | %s"):format(label, hp.X, hp.Y, hp.Z,
			hit and "" or " (no floor hit)", fader.Volume, filter.Frequency, bass.Volume, state()))
	end
end)
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
if RETURN_HOME then
	character:PivotTo(home)
end
root.Anchored = false
return table.concat(out, "\n")
