-- club_level.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Client (Play). The club set's level at world points, by the audio-check method (docs/TOOLING.md,
-- "Audio checks"; 5b): every other sound is muted on this client (AudioPlayer and Sound Volume 0, local, not
-- replicated); a hidden anchored part __b3Listener carries an AudioListener wired to an AudioAnalyzer, and a second
-- AudioAnalyzer is wired off the club's AudioPlayer (Sound_Eclipse.MusicEclipse) to normalise by the track's own
-- level. At each point: move the part there (and, with MOVE_CHARACTER, the character's head to it, so ClubMuffle
-- picks the state for that point; the character's parts are made AudioCanCollide false meanwhile), SETTLE s, then
-- AVERAGE s of Heartbeat samples: level = mean(listener RMS) / mean(source RMS), dB = 20 log10(level), relative to
-- the first point. At the end every muted volume still at 0 is put back (one the server changed meanwhile, as a
-- playlist's new track sets its Volume, is left as the server set it), the character's parts and position are
-- restored, and every __b3 instance is destroyed.
-- World points: listener (head) positions; the pit's floor is Y -2, the lower floor 0, the main floor 20 (a head
-- about 4.5 above the floor).
-- Output: one row per point: label, mean listener RMS, mean source RMS, ratio, dB vs the first, ClubMuffle's fader.
-- Parameters (edit here):
local POINTS = {
	{ "pit centre (reference)", Vector3.new(195, 2.5, -170) },
	{ "SW corner", Vector3.new(150, 5, -86) },
	{ "SW high-tops", Vector3.new(156, 5, -99) },
	{ "SW toward pit", Vector3.new(160, 5, -120) },
	{ "portal over pit", Vector3.new(176, 26, -134) },
	{ "portal over VIP", Vector3.new(186, 26, -104) },
}
local AVERAGE = 2.5 -- seconds averaged per point
local SETTLE = 0.6 -- seconds after a move before averaging (ClubMuffle's interval is 0.2)
local MOVE_CHARACTER = true
local HEAD_ABOVE_ROOT = 1.5 -- studs from the HumanoidRootPart's centre to the head's (R15 default)
-- --------------------------------------------------------------------------------------------------------------

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local zone = workspace:FindFirstChild("Dalbit") and workspace.Dalbit:FindFirstChild("Building")
	and workspace.Dalbit.Building:FindFirstChild("Sound") and workspace.Dalbit.Building.Sound:FindFirstChild("Sound_Eclipse")
local club = zone and zone:FindFirstChild("MusicEclipse")
if not (club and club:IsA("AudioPlayer")) then
	return "no Sound_Eclipse.MusicEclipse AudioPlayer on this client"
end
local muffle = zone:FindFirstChild("ClubMuffle")
local clubFader = muffle and muffle:FindFirstChild("Fader") and muffle.Fader.Value

-- mute everything else, keeping what was there; run again after every move, as streaming brings in new sounds
local muted = {}
local function mute()
	for _, root in { workspace, SoundService } do
		for _, d in root:GetDescendants() do
			if (d:IsA("AudioPlayer") or d:IsA("Sound")) and d ~= club and d.Volume ~= 0 and muted[d] == nil then
				muted[d] = d.Volume
				d.Volume = 0
			end
		end
	end
end
mute()

local made = {}
local function new(class, name, parent)
	local i = Instance.new(class)
	i.Name = "__b3" .. name
	i.Parent = parent
	table.insert(made, i)
	return i
end
local function wire(from, to, parent)
	local w = new("Wire", "Wire", parent)
	w.SourceInstance = from
	w.TargetInstance = to
end

local part = Instance.new("Part")
part.Name = "__b3Listener"
part.Size = Vector3.new(0.5, 0.5, 0.5)
part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
part.AudioCanCollide = false
part.Transparency = 1
part.CFrame = CFrame.new(POINTS[1][2])
part.Parent = workspace
table.insert(made, part)
local listener = new("AudioListener", "AudioListener", part)
local heard = new("AudioAnalyzer", "Heard", part)
local source = new("AudioAnalyzer", "Source", part)
wire(listener, heard, part)
wire(club, source, part)

local character = Players.LocalPlayer.Character
local humanoid = character and character:FindFirstChildOfClass("Humanoid")
local root = character and character:FindFirstChild("HumanoidRootPart")
local home = root and root.CFrame
local audioCollide = {}
if MOVE_CHARACTER and humanoid and root then
	humanoid.Sit = false
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			audioCollide[d] = d.AudioCanCollide
			d.AudioCanCollide = false
		end
	end
end

local out = { "label | listenerRMS sourceRMS ratio | dB vs first | clubFader" }
local ok, err = pcall(function()
	local t0 = os.clock()
	while not (club.IsPlaying and club.IsReady) and os.clock() - t0 < 5 do
		task.wait(0.1)
	end
	if not club.IsPlaying then
		error("the club's player isn't playing on this client")
	end
	local first
	for _, p in POINTS do
		local label, at = p[1], p[2]
		part.CFrame = CFrame.new(at)
		if MOVE_CHARACTER and root then
			root.Anchored = true
			character:PivotTo(CFrame.new(at - Vector3.new(0, HEAD_ABOVE_ROOT, 0)))
		end
		task.wait(SETTLE)
		mute()
		local sumH, sumS, n = 0, 0, 0
		local start = os.clock()
		while os.clock() - start < AVERAGE do
			RunService.Heartbeat:Wait()
			sumH += heard.RmsLevel
			sumS += source.RmsLevel
			n += 1
		end
		local h, s = sumH / n, sumS / n
		local ratio = if s > 0 then h / s else 0
		first = first or ratio
		local db = if ratio > 0 and first > 0 then ("%+.1f"):format(20 * math.log10(ratio / first)) else "-inf"
		table.insert(out, ("%s | %.4f %.4f %.4f | %s | %s"):format(label, h, s, ratio, db,
			clubFader and ("%.2f"):format(clubFader.Volume) or "?"))
	end
end)
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end

-- restore and clean up
local restored, kept = 0, 0
for inst, volume in muted do
	if inst.Parent and inst.Volume == 0 then
		inst.Volume = volume
		restored += 1
	else
		kept += 1
	end
end
for d, v in audioCollide do
	if d.Parent then
		d.AudioCanCollide = v
	end
end
if MOVE_CHARACTER and root then
	character:PivotTo(home)
	root.Anchored = false
end
for i = #made, 1, -1 do
	made[i]:Destroy()
end
table.insert(out, ("restored %d volumes (%d changed meanwhile, left); __b3 instances destroyed"):format(restored, kept))
return table.concat(out, "\n")
