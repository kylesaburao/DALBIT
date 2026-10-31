-- An NPC's body (phases 6a and 6e): builds a character from a look and runs it, shared by every NPC script on the
-- server (ClubLife's crowd, the house's customers and staff). It knows no look, place or Kit: the caller passes the
-- look's builder and a cfg table of values, and the record keeps cfg, so later calls read it from there.
--
--   NpcBody.spawn(look, build, cfg)  -- a new npc record (unparented), or nil and the error when build(look) fails
--   NpcBody.enter(npc, cf, parent)   -- parent at cf (feet), then load the base tracks
--   NpcBody.rootHeight(npc)          -- the root's height over the feet
--   NpcBody.own(npc)                 -- the server owns the root's physics (skipped while anchored)
--   NpcBody.hold(npc, anchored)      -- anchor or free the root, then own it
--   NpcBody.facing(feet, toward)     -- a CFrame at feet, upright, looking toward a point (unturned straight over it)
--   NpcBody.unseat(npc)              -- off any seat, seating disabled again
--   NpcBody.sitDown(npc, seat)       -- seat it in seat, the only time seating is enabled
--   NpcBody.loadTrack(animator, id, priority, looped) -- a loaded track, or nil (id nil or 0, or it fails to load)
--   NpcBody.loadSet(npc, names, priority, looped)     -- name -> track for the names in cfg.Anim that load
--   NpcBody.setBase(npc, name)       -- the base track (Walk, Run, Idle, Sit or nil)
--   NpcBody.gait(speed, heightScale, hasRun, cfg) -- the base track for a flat root speed and its rate (pure)
--   NpcBody.animate(npc)             -- the state animator: picks the base track from what the humanoid is doing
--   NpcBody.setAction(npc, track)    -- the action track (a dance, a DJ loop) over the base, or none
--
-- cfg: NpcScale (the whole model's scale), WalkSpeed, NpcHeft (part density over its material's own),
-- FaceResponsiveness (the facing AlignOrientation), Default (Walk, Run, Idle and Sit animation ids), Anim (name -> id),
-- Fade (seconds a track fades), MovingSpeed (above it the walk plays), WalkStride and RunStride (the speeds the
-- walk's and run's strides match at rate 1 on a rig of StrideHipHeight), StrideHipHeight (a rig's height scale is its
-- HipHeight over it), RunSpeed (above it, times the height scale, the run plays).
--
-- Walking: the walk or run plays by the root's actual flat speed, at the rate its stride matches that speed on this
-- rig (speed / (stride * height scale)), set on every animate call, so the feet keep pace whatever moves the body.
--
-- The record: name, model, humanoid, root, animator, baseTracks, align (an AlignOrientation on the root, off until
-- the caller enables it), cfg; the animator adds base, action and acting.
-- Mirror of studio/npc/NpcBody.luau in the project folder.
local NpcBody = {}

local function flat(p)
	return Vector3.new(p.X, 0, p.Z)
end

-- ---------------------------------------------------------------- animation
function NpcBody.loadTrack(animator, id, priority, looped)
	if not id or id == 0 then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(animator.LoadAnimation, animator, anim)
	if not ok then
		warn("NpcBody: cannot load animation " .. id .. ": " .. tostring(track))
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

function NpcBody.loadSet(npc, names, priority, looped)
	local out = {}
	for _, name in names do
		local t = NpcBody.loadTrack(npc.animator, npc.cfg.Anim[name], priority, looped)
		if t then
			out[name] = t
		end
	end
	return out
end

-- The state animator: the base track (Walk, Run, Idle or Sit) by what the humanoid is doing, none while an action
-- (a dance or a DJ loop) plays.
function NpcBody.setBase(npc, name)
	if npc.base == name then
		return
	end
	local cfg = npc.cfg
	if npc.base and npc.baseTracks[npc.base] then
		npc.baseTracks[npc.base]:Stop(cfg.Fade)
	end
	npc.base = name
	local t = name and npc.baseTracks[name]
	if t then
		t:Play(cfg.Fade)
	end
end

-- The base track for a flat root speed and the rate to play it at: Idle at MovingSpeed or under; the run above
-- RunSpeed times heightScale (when the rig has one); else the walk. A walk or run plays at the rate its stride
-- matches speed on a rig of heightScale; Idle at its own.
function NpcBody.gait(speed, heightScale, hasRun, cfg)
	if speed <= cfg.MovingSpeed then
		return "Idle", 1
	elseif hasRun and speed > cfg.RunSpeed * heightScale then
		return "Run", speed / (cfg.RunStride * heightScale)
	end
	return "Walk", speed / (cfg.WalkStride * heightScale)
end

function NpcBody.animate(npc)
	if npc.acting then
		NpcBody.setBase(npc, nil)
	elseif npc.humanoid.Sit then
		NpcBody.setBase(npc, "Sit")
	else
		local cfg = npc.cfg
		local name, rate = NpcBody.gait(flat(npc.root.AssemblyLinearVelocity).Magnitude,
			npc.humanoid.HipHeight / cfg.StrideHipHeight, npc.baseTracks.Run ~= nil, cfg)
		NpcBody.setBase(npc, name)
		local t = npc.baseTracks[name]
		if t then
			t:AdjustSpeed(rate)
		end
	end
end

function NpcBody.setAction(npc, track)
	if npc.action == track then
		return
	end
	if npc.action then
		npc.action:Stop(npc.cfg.Fade)
	end
	npc.action = track
	npc.acting = track ~= nil
	if track then
		track:Play(npc.cfg.Fade)
	end
	NpcBody.animate(npc)
end

-- ---------------------------------------------------------------- bodies
function NpcBody.rootHeight(npc)
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

function NpcBody.own(npc)
	if not npc.root.Anchored then
		pcall(npc.root.SetNetworkOwner, npc.root, nil)
	end
end

function NpcBody.hold(npc, anchored)
	npc.root.Anchored = anchored
	NpcBody.own(npc)
end

function NpcBody.facing(feet, toward)
	local t = Vector3.new(toward.X, feet.Y, toward.Z)
	-- toward straight above or below feet gives no way to look (lookAt from a point to itself is NaN): unturned
	if t == feet then
		return CFrame.new(feet)
	end
	return CFrame.lookAt(feet, t)
end

-- off any seat it is in, with seating disabled again (a Seat seats any Humanoid that touches it, so an NPC can sit
-- only while sitDown enables it)
function NpcBody.unseat(npc)
	local seat = npc.humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	npc.humanoid.Sit = false
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
end

-- seat it in seat deliberately, the only time seating is enabled
function NpcBody.sitDown(npc, seat)
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	seat:Sit(npc.humanoid)
end

function NpcBody.spawn(look, build, cfg)
	local ok, model = pcall(build, look)
	if not ok then
		return nil, model
	end
	model:ScaleTo(cfg.NpcScale)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = cfg.WalkSpeed
	humanoid.BreakJointsOnDeath = false
	for _, s in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Seated } do
		humanoid:SetStateEnabled(s, false)
	end
	-- NpcHeft times each part's material density, its other properties the material's own
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local m = PhysicalProperties.new(p.Material)
			p.CustomPhysicalProperties = PhysicalProperties.new(m.Density * cfg.NpcHeft, m.Friction, m.Elasticity,
				m.FrictionWeight, m.ElasticityWeight)
		end
	end
	-- the facing (on only while the caller enables it): root upright, turned to align.CFrame at FaceResponsiveness
	local attachment = Instance.new("Attachment")
	attachment.Name = "Facing"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.Responsiveness = cfg.FaceResponsiveness
	align.Enabled = false
	align.Parent = root
	return { name = look.name, model = model, humanoid = humanoid, root = root, animator = animator, baseTracks = {},
		align = align, cfg = cfg }
end

-- parent at cf (feet), then load the base tracks (an Animator loads only in the DataModel); the engine settles the
-- rig a frame after it is parented, so nothing is anchored before then
function NpcBody.enter(npc, cf, parent)
	npc.model:PivotTo(cf + Vector3.new(0, NpcBody.rootHeight(npc), 0))
	npc.model.Parent = parent
	task.wait()
	NpcBody.own(npc)
	for _, name in { "Walk", "Run", "Idle", "Sit" } do
		local moving = name == "Walk" or name == "Run"
		npc.baseTracks[name] = NpcBody.loadTrack(npc.animator, npc.cfg.Default[name],
			moving and Enum.AnimationPriority.Movement or Enum.AnimationPriority.Idle, true)
	end
end

return NpcBody
