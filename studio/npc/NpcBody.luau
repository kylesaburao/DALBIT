--!strict
-- An NPC's body (phases 6a and 6e): builds a character from a look and runs it, shared by every NPC script on the
-- server (ClubLife's crowd, the house's customers and staff). It knows no look, place or Kit: the caller passes the
-- look's builder and a cfg table of values, and the record keeps cfg, so later calls read it from there.
--
--   NpcBody.Track                    -- the base track names: Walk, Run, Idle, Sit
--   NpcBody.spawn(look, build, cfg)  -- a new npc record (unparented), or nil and the error when build(look) fails; the
--                                    -- model carries NpcAnimNames.Tag.Body and streams Atomic, and the body is
--                                    -- registered with NpcAnimSlots
--   NpcBody.enter(npc, cf, parent)   -- parent at cf (feet), then load the base tracks (the walk setWalk chose)
--   NpcBody.rootHeight(npc)          -- the root's height over the feet
--   NpcBody.own(npc)                 -- the server owns the root's physics (skipped while anchored)
--   NpcBody.hold(npc, anchored)      -- anchor or free the root, then own it
--   NpcBody.facing(feet, toward)     -- a CFrame at feet, upright, looking toward a point (unturned straight over it)
--   NpcBody.unseat(npc)              -- off any seat, seating disabled again
--   NpcBody.sitDown(npc, seat)       -- seat it in seat, the only time seating is enabled
--   NpcBody.loadTrack(animator, id, priority, looped) -- a loaded track, or nil (id nil or 0, or it fails to load)
--   NpcBody.loadSet(npc, names, priority, looped)     -- name -> track for the names in cfg.Anim that load
--   NpcBody.setBase(npc, name)       -- the base track (Walk, Run, Idle, Sit or nil)
--   NpcBody.setWalk(npc, id) -> boolean -- the Walk base track's animation: the loop id (nil: cfg.Default.Walk), loaded
--                                    -- once at Movement priority and swapped in, playing at once when the body walks;
--                                    -- before enter it is kept for enter. False when id's track does not load (id 0,
--                                    -- or a failed load, which loadTrack warns): the walk stays as it was. Switch on:
--                                    -- another loop than the default is published on the Walk slot (looped, Movement,
--                                    -- at rate 1: the client's gait sets its rate), the default clears the slot; false
--                                    -- only for id 0 (the client loads the track)
--   NpcBody.setWalkSpeed(npc, speed) -- the body's own walking speed: kept on the record and set as its WalkSpeed
--   NpcBody.walkSpeed(npc, fallback) -- the body's own walking speed, fallback when setWalkSpeed never set one
--   NpcBody.gait(speed, heightScale, hasRun, cfg) -- the base track for a flat root speed and its rate (NpcGait.gait)
--   NpcBody.animate(npc)             -- the state animator: picks the base track from what the humanoid is doing
--   NpcBody.setAction(npc, track, rec) -- the action track (a dance, a DJ loop) over the base, or none; rec (an
--                                    -- NpcAnimRecord record, optional) is read only with the switch on
--
-- The switch (NpcAnimSlots.enabled, Kit.Npc.ClientAnim): off, the server plays every track above. On, the state is
-- kept the same (base, walkTracks, walkId, action, acting) and the server plays nothing: each client runs the gait
-- from the root's velocity, Sit and HipHeight (NpcGait), setWalk publishes the Walk slot, and setAction publishes the
-- Act slot (rec when given, else a Server-clock record built from the track's animation, priority and Looped, at
-- cfg.Fade) or, for none, stops it at cfg.Fade. The same track again is nothing new, unless rec is given (republished).
--
-- cfg: NpcScale (the whole model's scale), WalkSpeed, NpcHeft (part density over its material's own),
-- FaceResponsiveness (the facing AlignOrientation), Default (Walk, Run, Idle and Sit animation ids), Anim (name -> id),
-- Fade (seconds a track fades), MovingSpeed (above it the walk plays), WalkStride and RunStride (the speeds the
-- walk's and run's strides match at rate 1 on a rig of StrideHipHeight), StrideHipHeight (a rig's height scale is its
-- HipHeight over it), RunSpeed (above it, times the height scale, the run plays), Drive (NpcDrive's tolerances).
--
-- Walking: the walk or run plays by the root's actual flat speed, at the rate its stride matches that speed on this
-- rig (speed / (stride * height scale)), set on an animate call when it differs from the track's speed by more than
-- Drive.Rate (NpcDrive.rate), so the feet keep pace whatever moves the body. A
-- walk loop setWalk swaps in is authored at the default walk's stride (WalkStride), so the same rate fits it.
--
-- The record: name, model, humanoid, root, animator, baseTracks, align (an AlignOrientation on the root, off until
-- the caller enables it), cfg; enter adds walkTracks (animation id -> loaded Walk track); setWalk adds walkId,
-- setWalkSpeed walkSpeed (NpcWalk.walkTo walks at it and puts it back after a walk); the animator adds base, action
-- and acting.
-- Mirror of studio/npc/NpcBody.luau in the project folder.
local NpcDrive = require("./NpcDrive")
local NpcGait = require("./NpcGait")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimSlots = require("./NpcAnimSlots")

type Record = NpcAnimRecord.Record

local NpcBody = {}

-- the values a body runs by (the header's cfg); a caller's cfg may carry more
export type Cfg = {
	NpcScale: number,
	WalkSpeed: number,
	NpcHeft: number,
	FaceResponsiveness: number,
	Default: { [string]: number },
	Anim: { [string]: number },
	Fade: number,
	MovingSpeed: number,
	WalkStride: number,
	RunStride: number,
	StrideHipHeight: number,
	RunSpeed: number,
	Drive: NpcDrive.Drive,
	[string]: any,
}

-- an npc record (the header); the scripts that run it add their own fields
export type Npc = {
	name: string?,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	animator: Animator,
	baseTracks: { [string]: AnimationTrack? },
	align: AlignOrientation,
	cfg: Cfg,
	walkTracks: { [number]: AnimationTrack? }?,
	walkId: number?,
	walkSpeed: number?,
	base: string?,
	action: AnimationTrack?,
	acting: boolean?,
	[string]: any,
}

local Track = NpcGait.Track
NpcBody.Track = Track
local BASE_ORDER = table.freeze({ Track.Walk, Track.Run, Track.Idle, Track.Sit })
local MOVING = table.freeze({ [Track.Walk] = true, [Track.Run] = true })

local NAMES = table.freeze({
	AssetPrefix = "rbxassetid://",
	Root = "HumanoidRootPart",
	Humanoid = "Humanoid", -- a class name (FindFirstChildOfClass)
	Animator = "Animator", -- a class name (FindFirstChildOfClass)
	SeatWeld = "SeatWeld",
	Facing = "Facing",
	AssetDigits = "%d+$", -- an AnimationId's asset id: the digits it ends with
})
local SLOT = NpcAnimNames.Slot

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

-- ---------------------------------------------------------------- animation
function NpcBody.loadTrack(
	animator: Animator,
	id: number?,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	if id == nil or id == 0 then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = NAMES.AssetPrefix .. id
	local ok, track = pcall(animator.LoadAnimation, animator, anim)
	if not ok then
		warn("NpcBody: cannot load animation " .. id .. ": " .. tostring(track))
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

-- a base track (looped): the walk and run at Movement priority, idle and sit at Idle
local function loadBase(npc: Npc, name: string, id: number?): AnimationTrack?
	local priority = if MOVING[name] then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Idle
	return NpcBody.loadTrack(npc.animator, id, priority, true)
end

function NpcBody.loadSet(
	npc: Npc,
	names: { string },
	priority: Enum.AnimationPriority,
	looped: boolean
): { [string]: AnimationTrack }
	local out = {}
	for _, name in names do
		local t = NpcBody.loadTrack(npc.animator, npc.cfg.Anim[name], priority, looped)
		if t ~= nil then
			out[name] = t
		end
	end
	return out
end

-- The state animator: the base track (Walk, Run, Idle or Sit) by what the humanoid is doing, none while an action
-- (a dance or a DJ loop) plays.
function NpcBody.setBase(npc: Npc, name: string?)
	if npc.base == name then
		return
	end
	if NpcAnimSlots.enabled() then
		npc.base = name -- the client plays it
		return
	end
	local cfg = npc.cfg
	local old = if npc.base ~= nil then npc.baseTracks[npc.base] else nil
	if old ~= nil then
		old:Stop(cfg.Fade)
	end
	npc.base = name
	local t = if name ~= nil then npc.baseTracks[name] else nil
	if t ~= nil then
		t:Play(cfg.Fade)
	end
end

-- the Walk base track becomes track, the old one handed over at once when the body is walking
local function swapWalk(npc: Npc, track: AnimationTrack)
	local old = npc.baseTracks[Track.Walk]
	if old == track then
		return
	end
	npc.baseTracks[Track.Walk] = track
	if npc.base == Track.Walk then
		if old ~= nil then
			old:Stop(npc.cfg.Fade)
		end
		track:Play(npc.cfg.Fade)
	end
end

-- switch on: the Walk slot holds a loop other than the default; nothing plays here
local function publishWalk(npc: Npc, id: number?): boolean
	local default = npc.cfg.Default[Track.Walk]
	local key = if id ~= nil then id else default
	if key == nil or key == 0 then
		return false -- no animation to publish
	end
	if key == default then
		NpcAnimSlots.stop(npc, SLOT.Walk, npc.cfg.Fade)
		return true
	end
	NpcAnimSlots.play(npc, SLOT.Walk, {
		id = key,
		clock = NpcAnimNames.Clock.Server,
		start = workspace:GetServerTimeNow(),
		rate = 1,
		looped = true,
		priority = NpcAnimNames.Priority.Movement,
		fade = npc.cfg.Fade,
	})
	return true
end

function NpcBody.setWalk(npc: Npc, id: number?): boolean
	npc.walkId = id
	if NpcAnimSlots.enabled() then
		return publishWalk(npc, id)
	end
	local tracks = npc.walkTracks
	if tracks == nil then
		return true -- not entered yet: enter loads it
	end
	local key = if id ~= nil then id else npc.cfg.Default[Track.Walk]
	if key == nil or key == 0 then
		return false -- no animation to load
	end
	local kept = tracks[key]
	if kept ~= nil then
		swapWalk(npc, kept)
		return true
	end
	local loaded = loadBase(npc, Track.Walk, key)
	if loaded == nil then
		return false
	end
	tracks[key] = loaded
	swapWalk(npc, loaded)
	return true
end

function NpcBody.setWalkSpeed(npc: Npc, speed: number)
	npc.walkSpeed = speed
	npc.humanoid.WalkSpeed = speed
end

function NpcBody.walkSpeed(npc: Npc, fallback: number): number
	local own = npc.walkSpeed
	return if own ~= nil then own else fallback
end

-- the base track for a flat root speed and the rate to play it at (NpcGait.gait, shared with each client's runner)
NpcBody.gait = NpcGait.gait

function NpcBody.animate(npc: Npc)
	if npc.acting then
		NpcBody.setBase(npc, nil)
	elseif npc.humanoid.Sit then
		NpcBody.setBase(npc, Track.Sit)
	else
		local cfg = npc.cfg
		local name, rate = NpcBody.gait(
			flat(npc.root.AssemblyLinearVelocity).Magnitude,
			npc.humanoid.HipHeight / cfg.StrideHipHeight,
			npc.baseTracks[Track.Run] ~= nil,
			cfg
		)
		NpcBody.setBase(npc, name)
		local t = npc.baseTracks[name]
		if t ~= nil and not NpcAnimSlots.enabled() then
			NpcDrive.rate(t, rate, cfg.Drive)
		end
	end
end

-- switch on: a Server-clock record of track as the action, now (nil when its animation names no asset id: warned)
local function actionRecord(npc: Npc, track: AnimationTrack): Record?
	local anim: Animation? = track.Animation
	local digits = if anim ~= nil then string.match(anim.AnimationId, NAMES.AssetDigits) else nil
	local id = if digits ~= nil then tonumber(digits) else nil
	if id == nil then
		warn("NpcBody: " .. tostring(npc.name) .. "'s action names no animation id; not published")
		return nil
	end
	return {
		id = id,
		clock = NpcAnimNames.Clock.Server,
		start = workspace:GetServerTimeNow(),
		rate = 1,
		looped = track.Looped,
		priority = track.Priority.Name,
		fade = npc.cfg.Fade,
	}
end

-- switch on: the action's state as off, the Act slot published (rec, else the track's own record) or stopped
local function publishAction(npc: Npc, track: AnimationTrack?, rec: Record?)
	if npc.action == track and rec == nil then
		return
	end
	npc.action = track
	npc.acting = track ~= nil
	if track == nil then
		NpcAnimSlots.stop(npc, SLOT.Act, npc.cfg.Fade)
	else
		local published = if rec ~= nil then rec else actionRecord(npc, track)
		if published ~= nil then
			NpcAnimSlots.play(npc, SLOT.Act, published)
		end
	end
	NpcBody.animate(npc)
end

function NpcBody.setAction(npc: Npc, track: AnimationTrack?, rec: Record?)
	if NpcAnimSlots.enabled() then
		publishAction(npc, track, rec)
		return
	end
	if npc.action == track then
		return
	end
	if npc.action ~= nil then
		npc.action:Stop(npc.cfg.Fade)
	end
	npc.action = track
	npc.acting = track ~= nil
	if track ~= nil then
		track:Play(npc.cfg.Fade)
	end
	NpcBody.animate(npc)
end

-- ---------------------------------------------------------------- bodies
function NpcBody.rootHeight(npc: Npc): number
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

function NpcBody.own(npc: Npc)
	if not npc.root.Anchored then
		pcall(npc.root.SetNetworkOwner, npc.root, nil)
	end
end

function NpcBody.hold(npc: Npc, anchored: boolean)
	npc.root.Anchored = anchored
	NpcBody.own(npc)
end

function NpcBody.facing(feet: Vector3, toward: Vector3): CFrame
	local t = Vector3.new(toward.X, feet.Y, toward.Z)
	-- toward straight above or below feet gives no way to look (lookAt from a point to itself is NaN): unturned
	if t == feet then
		return CFrame.new(feet)
	end
	return CFrame.lookAt(feet, t)
end

-- off any seat it is in, with seating disabled again (a Seat seats any Humanoid that touches it, so an NPC can sit
-- only while sitDown enables it)
function NpcBody.unseat(npc: Npc)
	local seat = npc.humanoid.SeatPart
	if seat ~= nil then
		local weld = seat:FindFirstChild(NAMES.SeatWeld)
		if weld ~= nil then
			weld:Destroy()
		end
	end
	npc.humanoid.Sit = false
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
end

-- seat it in seat deliberately, the only time seating is enabled
function NpcBody.sitDown(npc: Npc, seat: Seat)
	npc.humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	seat:Sit(npc.humanoid)
end

-- NpcHeft times each part's material density, its other properties the material's own
local function weigh(model: Model, heft: number)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local m = PhysicalProperties.new(p.Material)
			p.CustomPhysicalProperties =
				PhysicalProperties.new(m.Density * heft, m.Friction, m.Elasticity, m.FrictionWeight, m.ElasticityWeight)
		end
	end
end

-- the facing (on only while the caller enables it): root upright, turned to align.CFrame at FaceResponsiveness
local function facingAlign(root: BasePart, responsiveness: number): AlignOrientation
	local attachment = Instance.new("Attachment")
	attachment.Name = NAMES.Facing
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.Responsiveness = responsiveness
	align.Enabled = false
	align.Parent = root
	return align
end

function NpcBody.spawn(look: any, build: (any) -> any, cfg: Cfg): (Npc?, any)
	local ok, model = pcall(build, look)
	if not ok then
		return nil, model
	end
	model:ScaleTo(cfg.NpcScale)
	local humanoid = model:FindFirstChildOfClass(NAMES.Humanoid)
	local root = model:FindFirstChild(NAMES.Root)
	local animator = humanoid:FindFirstChildOfClass(NAMES.Animator)
	if animator == nil then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = cfg.WalkSpeed
	humanoid.BreakJointsOnDeath = false
	for _, s in
		{
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Dead,
			Enum.HumanoidStateType.Seated,
		}
	do
		humanoid:SetStateEnabled(s, false)
	end
	weigh(model, cfg.NpcHeft)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:AddTag(NpcAnimNames.Tag.Body)
	local npc: Npc = {
		name = look.name,
		model = model,
		humanoid = humanoid,
		root = root,
		animator = animator,
		baseTracks = {},
		align = facingAlign(root, cfg.FaceResponsiveness),
		cfg = cfg,
	}
	NpcAnimSlots.register(npc)
	return npc
end

-- parent at cf (feet), then load the base tracks (an Animator loads only in the DataModel); the engine settles the
-- rig a frame after it is parented, so nothing is anchored before then. The walk is the one setWalk chose, when it
-- chose one before this
function NpcBody.enter(npc: Npc, cf: CFrame, parent: Instance)
	npc.model:PivotTo(cf + Vector3.new(0, NpcBody.rootHeight(npc), 0))
	npc.model.Parent = parent
	task.wait()
	NpcBody.own(npc)
	for _, name in BASE_ORDER do
		npc.baseTracks[name] = loadBase(npc, name, npc.cfg.Default[name])
	end
	local walk = npc.baseTracks[Track.Walk]
	npc.walkTracks = if walk ~= nil then { [npc.cfg.Default[Track.Walk]] = walk } else {}
	if npc.walkId ~= nil and not NpcBody.setWalk(npc, npc.walkId) then
		warn("NpcBody: " .. tostring(npc.name) .. "'s chosen walk did not load; it walks the default walk")
	end
end

return NpcBody
