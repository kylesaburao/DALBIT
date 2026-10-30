-- clubrig_bursts.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Client (Play). ECLIPSE's light rig on the current club track: counts the rising edges of the Rig
-- model's Burst attribute (ClubRig's club signal, written every frame on the client; a burst is a drop or a peak)
-- over SECONDS, with the time Burst is on and the Drop count's rise, and returns bursts a minute (5c1's gate: about
-- 5), with the club player's Track attribute and TimePosition at the start and end (a track change in the window is
-- flagged). The Rig model streams in whole (Atomic) only near the club: with MOVE_TO_CLUB the character is stood in
-- the pit first (and left there).
-- MODE "run": blocks for SECONDS. execute_luau's own time limit is not known: start at 20 s and lengthen; sum
--   several windows for a whole track.
-- MODE "start" / "read": counts in a background thread into ReplicatedStorage.__b3Bursts (a client-only
--   Configuration) for SECONDS; "read" returns the result once Done (or the count so far) and destroys it. Whether a
--   thread spawned from execute_luau outlives the call is not known: if "read" shows Elapsed not rising, use "run".
-- Parameters (edit here):
local MODE = "run" -- "run" | "start" | "read"
local SECONDS = 20
local MOVE_TO_CLUB = true
local PIT = Vector3.new(195, 1.5, -170) -- the pit's centre, a root's height over its floor (Y -2)
-- --------------------------------------------------------------------------------------------------------------

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NAME = "__b3Bursts"

local function report(c)
	local elapsed = c:GetAttribute("Elapsed") or 0
	return ("bursts %d in %.1f s = %.2f/min; on %.0f%% of frames; drops +%d; track %s@%.1f -> %s@%.1f%s; %s"):format(
		c:GetAttribute("Bursts") or 0, elapsed,
		elapsed > 0 and (c:GetAttribute("Bursts") or 0) * 60 / elapsed or 0,
		100 * (c:GetAttribute("OnFrames") or 0) / math.max(1, c:GetAttribute("Frames") or 0),
		c:GetAttribute("Drops") or 0, tostring(c:GetAttribute("Track0")), c:GetAttribute("Pos0") or -1,
		tostring(c:GetAttribute("Track1")), c:GetAttribute("Pos1") or -1,
		c:GetAttribute("Track0") ~= c:GetAttribute("Track1") and " (TRACK CHANGED)" or "",
		c:GetAttribute("Done") and "done" or "running")
end

if MODE == "read" then
	local c = ReplicatedStorage:FindFirstChild(NAME)
	if not c then
		return "no " .. NAME
	end
	local line = report(c)
	if c:GetAttribute("Done") then
		c:Destroy()
	end
	return line
end

local sound = workspace:FindFirstChild("Dalbit") and workspace.Dalbit:FindFirstChild("Building")
	and workspace.Dalbit.Building:FindFirstChild("Sound")
local club = sound and sound:FindFirstChild("Sound_Eclipse") and sound.Sound_Eclipse:FindFirstChild("MusicEclipse")
if not club then
	return "no Sound_Eclipse.MusicEclipse on this client"
end

if MOVE_TO_CLUB then
	local character = Players.LocalPlayer.Character
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Sit = false
		end
		character:PivotTo(CFrame.new(PIT))
	end
end

-- the Rig: the Model named Rig holding the ClubRig script (as ClubShake finds it)
local function findRig()
	for _, d in workspace.Dalbit.Building:GetDescendants() do
		if d.Name == "ClubRig" and d.Parent and d.Parent:IsA("Model") and d.Parent.Name == "Rig" then
			return d.Parent
		end
	end
	return nil
end
local rig
local w0 = os.clock()
repeat
	rig = findRig()
	if not rig then
		task.wait(0.5)
	end
until rig or os.clock() - w0 > 10
if not rig then
	return "no Rig model streamed in after 10 s (is the character near the club?)"
end

local old = ReplicatedStorage:FindFirstChild(NAME)
if old then
	old:Destroy()
end
local c = Instance.new("Configuration")
c.Name = NAME
c.Parent = ReplicatedStorage

local function count()
	local bursts, frames, on = 0, 0, 0
	local was = rig:GetAttribute("Burst") == true
	local drops0 = rig:GetAttribute("Drop") or 0
	c:SetAttribute("Track0", club:GetAttribute("Track"))
	c:SetAttribute("Pos0", club.TimePosition)
	local t0 = os.clock()
	while os.clock() - t0 < SECONDS do
		task.wait()
		local b = rig:GetAttribute("Burst") == true
		if b and not was then
			bursts += 1
		end
		was = b
		frames += 1
		if b then
			on += 1
		end
		c:SetAttribute("Bursts", bursts)
		c:SetAttribute("Frames", frames)
		c:SetAttribute("OnFrames", on)
		c:SetAttribute("Elapsed", os.clock() - t0)
		if not rig.Parent then
			c:SetAttribute("Error", "the Rig streamed out")
			break
		end
	end
	c:SetAttribute("Drops", (rig:GetAttribute("Drop") or 0) - drops0)
	c:SetAttribute("Track1", club:GetAttribute("Track"))
	c:SetAttribute("Pos1", club.TimePosition)
	c:SetAttribute("Done", true)
end

if MODE == "start" then
	task.spawn(count)
	return "counting for " .. SECONDS .. " s into ReplicatedStorage." .. NAME .. "; read with MODE \"read\""
end
count()
local line = report(c) .. (c:GetAttribute("Error") and ("; " .. c:GetAttribute("Error")) or "")
c:Destroy()
return line
