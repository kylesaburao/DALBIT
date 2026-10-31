-- ECLIPSE's camera shake (phase 6e), on each client, from the club signal ClubRig sets on its Rig model (Swell,
-- Beat, Drop). While the local character's root is in the club (the box ClubMin..ClubMax, not the vestibule
-- VestibuleMin..VestibuleMax) the camera takes a small turn and shift each frame: ShakeAngle degrees and ShakeMove
-- studs at full, along a wandering direction (noise at ShakeFreq per second), scaled by the strength and the pulse.
-- The strength is ShakeClub across the club, rising to ShakePit inside the dance pit's oval (PitCenter, semi-axes
-- PitRadii) and easing back over ShakeRim of the radii outside it; seated, it is ShakeClub. The pulse is the Beat
-- envelope, scaled from ShakeSwellMin at no swell to 1 at full swell, plus a jolt of ShakeDrop on each Drop that
-- falls over ShakeDropDecay seconds. The whole shake, beat pulse and drop jolt, is multiplied by the player's own
-- scale: the local player's ClubShakeScale attribute (a number the HUD's shake slider sets; unset, it is
-- ShakeSliderDefault), and 0 while the player's reduce motion setting is on (the player attribute ClubLife's
-- ReduceMotion names). The offset is taken back off before the camera's own update and laid on after it, so it
-- never accumulates; outside the club, at a scale of 0, or with no Rig streamed in, it is zero.
-- The primary DJ's drop hands-up: on each Drop, Anim_DjgHandsUp (authored for the deck spot; while its id is 0,
-- Anim_DjHandsUp; skipped while that is 0 too) plays once, locally, on the DJ in
-- Workspace.DalbitCrowd whose DjRole attribute (ClubLife's) is DjPrimary: Hina outside the club event, whoever holds
-- the deck in its B2B; when DjGear plays that DJ's drop action, the hands-up waits for the action's end (the
-- DjGearUntil attribute DjGear sets on the model, a server time), so the contact shows first. The hype DJs' drop move
-- is the server's (ClubLife, on the club's drop signal).
-- Values are ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client and the club geometry), read each frame
-- so they can be tuned live. Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubShake. Mirror of
-- studio/club/client/ClubShake.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")

local function a(name)
	return life:GetAttribute(name)
end

-- the Rig: the Model named Rig holding the ClubRig script; it streams in and out whole
local rig = nil
local lastDrop = 0
local function take(inst)
	local m = inst.Parent
	if inst.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		rig = m
		-- a new Rig's drop count starts afresh: no jolt on first sight
		lastDrop = m:GetAttribute("Drop") or 0
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

local function inBox(p, lo, hi)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

-- the primary's hands-up, its track loaded once per Animator, over the server's loops on it
local loaded = setmetatable({}, { __mode = "k" }) -- Animator -> { [animation id] = track }
local function playOn(model, id)
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not id or id == 0 or not animator then
		return
	end
	local set = loaded[animator] or {}
	loaded[animator] = set
	local track = set[id]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. id
		track = animator:LoadAnimation(anim)
		track.Looped = false
		track.Priority = Enum.AnimationPriority.Action4
		set[id] = track
	end
	track:Play()
end

local function djDrop()
	local crowd = workspace:FindFirstChild("DalbitCrowd")
	local roleName = a("DjRole")
	if not (crowd and roleName) then
		return
	end
	for _, m in crowd:GetChildren() do
		local role = m:GetAttribute(roleName)
		if role == a("DjPrimary") then
			local after = m:GetAttribute(a("DjGearUntil"))
			local wait = if type(after) == "number" then after - workspace:GetServerTimeNow() else 0
			local id = a("Anim_DjgHandsUp")
			if type(id) ~= "number" or id == 0 then
				id = a("Anim_DjHandsUp")
			end
			if wait > 0 then
				task.delay(wait, playOn, m, id)
			else
				playOn(m, id)
			end
		end
	end
end

local jolt, applied = 0, CFrame.identity
local start = os.clock()

-- before the camera's update: take last frame's offset back off
RunService:BindToRenderStep("ClubShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	if camera and applied ~= CFrame.identity then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end)

-- after the camera's update: lay this frame's offset on
RunService:BindToRenderStep("ClubShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	-- the values come with the Configuration's attributes: none yet, no shake
	if not a("ShakeDropDecay") then
		return
	end
	if rig and not rig:IsDescendantOf(workspace) then
		rig = nil
	end
	jolt *= math.exp(-dt / a("ShakeDropDecay"))
	local beat, swell = 0, 0
	if rig then
		local drop = rig:GetAttribute("Drop") or lastDrop
		if drop > lastDrop then
			jolt = 1
			djDrop()
		end
		lastDrop = drop
		beat, swell = rig:GetAttribute("Beat") or 0, rig:GetAttribute("Swell") or 0
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- the player's own scale from the HUD's shake slider
	local scale = player:GetAttribute("ClubShakeScale") or a("ShakeSliderDefault")
	-- none with reduce motion on (the player attribute ReduceMotion names, Kit.Settings)
	local calm = a("ReduceMotion")
	if calm and player:GetAttribute(calm) == true then
		scale = 0
	end
	if not (camera and rig and root and scale > 0) then
		return
	end
	local p = root.Position
	if not inBox(p, a("ClubMin"), a("ClubMax")) or inBox(p, a("VestibuleMin"), a("VestibuleMax")) then
		return
	end
	-- the strength: ShakeClub, rising to ShakePit inside the pit's oval and easing back over ShakeRim outside it
	local club = a("ShakeClub")
	local strength = club
	if not (humanoid and humanoid.SeatPart) then
		local c, r = a("PitCenter"), a("PitRadii")
		local d = math.sqrt(((p.X - c.X) / r.X) ^ 2 + ((p.Z - c.Z) / r.Y) ^ 2)
		local x = math.clamp((d - 1) / a("ShakeRim"), 0, 1)
		local w = 1 - x * x * (3 - 2 * x)
		strength = club + (a("ShakePit") - club) * w
	end
	local swellMin = a("ShakeSwellMin")
	local pulse = beat * (swellMin + (1 - swellMin) * swell) + a("ShakeDrop") * jolt
	local k = strength * pulse * scale
	if k <= 0 then
		return
	end
	-- a wandering direction: each axis its own noise track (off the lattice, where math.noise is 0; it runs about -0.5..0.5)
	local t = (os.clock() - start) * a("ShakeFreq")
	local angle, move = math.rad(a("ShakeAngle")) * k, a("ShakeMove") * k
	applied = CFrame.new(math.noise(t, 11.5) * move, math.noise(t, 23.5) * move, 0)
		* CFrame.Angles(math.noise(t, 37.5) * angle, math.noise(t, 41.5) * angle, math.noise(t, 53.5) * angle)
	camera.CFrame *= applied
end)
