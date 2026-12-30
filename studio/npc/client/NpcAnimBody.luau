--!strict
-- One NPC body as this client's runner plays it (brief 61 item 242): the glue between a tagged model
-- (NpcAnimNames.Tag.Body) and the runner's pure parts. It reads the model's slot attributes (NpcAnimNames.SlotAttr) as
-- they change, decodes them (NpcAnimRecord) into the Act, Over, Pose and Shot slots (NpcAnimSlotRun), the Walk slot's
-- loop into the base track (NpcAnimBase) and the Path slot into the body's walk (NpcAnimPathRun), and loads every track
-- once on the body's own Humanoid.Animator (so AnimationPlayed fires there for the scripts that watch it: the bounce, the
-- thrown stick).
--   NpcAnimBody.new(model, env) -> Body?  -- the body's runner; nil (warned) when the model has no Humanoid, Animator
--                                         -- or root. env: kit (Kit.Npc: Default, Fade, Drive and the gait's values),
--                                         -- beat (the beat lock, NpcAnimLock, or nil), jump (NpcAnimSlotRun's deps.jump)
--                                         -- and warnOnce (a ClubWarn)
--   NpcAnimBody.step(body, now)           -- each frame (Heartbeat): the slots on now (NpcAnimSlotRun.Now: server,
--                                         -- ListenerClock.now(), and heard, the music of the body's venue as
--                                         -- VenueHeard reads it; the caller's, reused), then the base track:
--                                         -- none under a live Act, Sit while the Humanoid sits, else the gait from
--                                         -- the root's flat speed (the walk's own while a Path walk runs, the
--                                         -- anchored root's velocity being 0)
--   NpcAnimBody.move(body, server)        -- each frame (RenderStepped): pivots an anchored body along its Path walk
--                                         -- (feet pose to pivot as NpcBody.enter does: up HipHeight plus half the
--                                         -- root's height, turned by the yaw), the end once, then holds it
--   NpcAnimBody.venue(body) -> string?    -- the body's NpcAnimNames.Attr.Venue (whose music its Music records are on)
--   NpcAnimBody.destroy(body)             -- the body streamed out or the runner stopped: its watches go, its tracks
--                                         -- stop and are destroyed
-- A malformed record warns once per slot (warnOnce, a ClubWarn) and stops that slot; a Music record on a body with no
-- venue (it waits for a song it can't hear) and a Path not on the Server clock (left to the server) warn once; a track
-- that does not load warns
-- once per id and plays nothing in its place.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimBody.
local RunService = game:GetService("RunService")
local Idle = require("./DataCentreWorkIdle")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimPlace = require("./NpcAnimPlace")
local NpcGait = require("./NpcGait")
local NpcAnimSlotRun = require("./NpcAnimSlotRun")
local NpcAnimBase = require("./NpcAnimBase")
local NpcAnimPathRun = require("./NpcAnimPathRun")
local NpcAnimLock = require("./NpcAnimLock")

local NpcAnimBody = {}

local NAMES = table.freeze({
	AssetPrefix = "rbxassetid://",
	Root = "HumanoidRootPart",
	Humanoid = "Humanoid", -- a class name (FindFirstChildOfClass)
	Animator = "Animator", -- a class name (FindFirstChildOfClass)
	BasePart = "BasePart", -- a class name (IsA)
})
local SLOT, ATTR = NpcAnimNames.Slot, NpcAnimNames.SlotAttr
-- the slots that play a record of their own (Walk feeds the base, Path the walk, Seed nothing here)
local PLAYED = table.freeze({ SLOT.Act, SLOT.Over, SLOT.Pose, SLOT.Shot })
local MOVING = table.freeze({ [NpcGait.Track.Walk] = true, [NpcGait.Track.Run] = true })

export type Warn = (reason: string, detail: string?) -> ()

export type Env = { kit: NpcAnimBase.Cfg, beat: NpcAnimLock.Lock?, jump: number, loadWait: number, warnOnce: Warn }

export type Body = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	animator: Animator,
	tracks: { [number]: AnimationTrack }, -- by animation id
	failed: { [number]: boolean }, -- the ids that did not load
	slots: { [string]: NpcAnimSlotRun.Run },
	base: NpcAnimBase.Base,
	walkId: number?,
	workTime: number?,
	path: NpcAnimPathRun.Run,
	venueName: string?,
	watches: { RBXScriptConnection }, -- its attribute watches
	kit: NpcAnimBase.Cfg,
	warnOnce: Warn,
}

-- Enum.AnimationPriority by name, built once
local priorities: { [string]: Enum.AnimationPriority } = {}
for _, item in Enum.AnimationPriority:GetEnumItems() do
	priorities[item.Name] = item :: Enum.AnimationPriority
end

export type Load = (id: number) -> AnimationTrack?

-- the loader of a body's tracks: each id loaded once on animator into tracks; nil (warned once per id) when it does not
-- load
local function loader(
	animator: Animator,
	tracks: { [number]: AnimationTrack },
	failed: { [number]: boolean },
	warnOnce: Warn
): Load
	return function(id: number): AnimationTrack?
		local known: AnimationTrack? = tracks[id]
		if known ~= nil or failed[id] then
			return known
		end
		local anim = Instance.new("Animation")
		anim.AnimationId = NAMES.AssetPrefix .. id
		local ok, track = pcall(animator.LoadAnimation, animator, anim)
		if not ok then
			warnOnce("a track did not load", tostring(id) .. ": " .. tostring(track))
			failed[id] = true
			return nil
		end
		tracks[id] = track
		return track
	end
end

local function setup(track: AnimationTrack, rec: NpcAnimSlotRun.Rec)
	track.Looped = rec.looped
	local name = rec.priority
	local priority = if type(name) == "string" then priorities[name] else nil
	if priority ~= nil then
		track.Priority = priority
	end
end

-- the slot's record from its attribute: the decoded record, nil when absent; a malformed one warns and reads as absent
local function recordOf(body: Body, slot: string): NpcAnimRecord.Record?
	local text = body.model:GetAttribute(ATTR[slot])
	if type(text) ~= "string" then
		return nil
	end
	local rec = NpcAnimRecord.decode(text)
	if rec == nil then
		body.warnOnce("a malformed record: the slot stops", slot .. ": " .. text)
	elseif rec.clock == NpcAnimNames.Clock.Music and body.venueName == nil then
		body.warnOnce("a Music record on a body with no venue waits for a song it can't hear", body.model.Name)
	end
	return rec
end

local function pathOf(body: Body): NpcAnimRecord.PathRecord?
	local text = body.model:GetAttribute(ATTR[SLOT.Path])
	if type(text) ~= "string" then
		return nil
	end
	local path = NpcAnimRecord.decodePath(text)
	if path == nil then
		body.warnOnce("a malformed path: the body stays where the server put it", text)
	elseif path.clock ~= NpcAnimNames.Clock.Server then
		body.warnOnce("a path not on the Server clock: the body stays where the server put it", text)
		return nil
	end
	return path
end

local function readWalk(body: Body)
	local rec = recordOf(body, SLOT.Walk)
	body.walkId = if rec ~= nil then rec.id else nil
end

local function readVenue(body: Body)
	local venue = body.model:GetAttribute(NpcAnimNames.Attr.Venue)
	body.venueName = if type(venue) == "string" then venue else nil
end

-- reads every slot now and again on each change, the watches in the body's scope
local function watch(body: Body)
	local model, watches = body.model, body.watches
	readVenue(body)
	for _, slot in PLAYED do
		local run = body.slots[slot]
		local function read()
			NpcAnimSlotRun.set(run, recordOf(body, slot))
		end
		read()
		table.insert(watches, model:GetAttributeChangedSignal(ATTR[slot]):Connect(read))
	end
	local function readPath()
		NpcAnimPathRun.set(body.path, pathOf(body))
	end
	readWalk(body)
	readPath()
	table.insert(
		watches,
		model:GetAttributeChangedSignal(ATTR[SLOT.Walk]):Connect(function()
			readWalk(body)
		end)
	)
	table.insert(watches, model:GetAttributeChangedSignal(ATTR[SLOT.Path]):Connect(readPath))
	table.insert(
		watches,
		model:GetAttributeChangedSignal(NpcAnimNames.Attr.Venue):Connect(function()
			readVenue(body)
		end)
	)
end

local function slotsOf(load: Load, env: Env): { [string]: NpcAnimSlotRun.Run }
	local deps: NpcAnimSlotRun.Deps = {
		startsIn = NpcAnimPlace.startsIn,
		at = NpcAnimPlace.at,
		music = NpcAnimNames.Clock.Music,
		load = load,
		setup = setup,
		lock = env.beat,
		fade = env.kit.Fade,
		jump = env.jump,
		loadWait = env.loadWait,
		warnOnce = env.warnOnce,
	}
	local slots = {}
	for _, slot in PLAYED do
		slots[slot] = NpcAnimSlotRun.new(deps, slot == SLOT.Shot)
	end
	return slots
end

local function baseOf(load: Load, kit: NpcAnimBase.Cfg, proceduralIdle: boolean): NpcAnimBase.Base
	return NpcAnimBase.new({
		gait = NpcGait.gait,
		names = NpcGait.Track,
		cfg = kit,
		load = function(id: number, name: string): AnimationTrack?
			if proceduralIdle and name == NpcGait.Track.Idle then
				return nil
			end
			local track = load(id)
			if track ~= nil then
				track.Looped = true
				track.Priority = if MOVING[name] then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Idle
			end
			return track
		end,
	})
end

-- Atomic R15 rigs arrive complete. Bind once and write after Animator,
-- only between gestures and walks. The body owns the connection.
type Joint = Motor6D | AnimationConstraint
local function rotate(joint: Joint, angle: number, yaw: number)
	local transform = CFrame.fromEulerAnglesYXZ(angle, yaw, 0)
	if joint:IsA("Motor6D") then
		joint.Transform = transform
		return
	end
	(joint :: AnimationConstraint).Transform = transform
end

local function workIdle(body: Body, phase: number): boolean
	local joints: { [string]: Joint } = {}
	for _, joint in body.model:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			joints[joint.Name] = joint
		end
	end
	local waist, neck = joints.Waist, joints.Neck
	local left, right = joints.LeftShoulder, joints.RightShoulder
	local lBend, rBend = joints.LeftElbow, joints.RightElbow
	if not (waist and neck and left and right and lBend and rBend) then
		body.warnOnce("incomplete R15 rig: work idle unavailable", body.model.Name)
		return false
	end
	local cue: Idle.Cue? = nil
	local function readBeat()
		local value = body.model:GetAttribute(Idle.Beat)
		cue = if type(value) == "string" then Idle.decode(value) else nil
		if value ~= nil and cue == nil then
			body.warnOnce("malformed work beat", body.model.Name)
		end
	end
	readBeat()
	table.insert(body.watches, body.model:GetAttributeChangedSignal(Idle.Beat):Connect(readBeat))
	table.insert(
		body.watches,
		RunService.PreSimulation:Connect(function()
			local now = body.workTime
			if
				now == nil
				or not Idle.active(
					NpcAnimBase.playing(body.base) == NpcGait.Track.Idle,
					NpcAnimSlotRun.live(body.slots[SLOT.Shot])
				)
			then
				return
			end
			local lean, look, arm, bend, rightBend = Idle.angles(now, phase)
			local dip, turn, nod, glance, leftLift, rightLift, leftFlex, rightFlex = Idle.offsets(now, cue)
			rotate(waist, lean + dip, turn)
			rotate(neck, look + nod, glance)
			rotate(left, arm + leftLift, 0)
			rotate(right, arm + rightLift, 0)
			rotate(lBend, bend + leftFlex, 0)
			rotate(rBend, rightBend + rightFlex, 0)
		end)
	)
	return true
end

function NpcAnimBody.new(model: Model, env: Env): Body?
	local kit, warnOnce = env.kit, env.warnOnce
	local humanoid = model:FindFirstChildOfClass(NAMES.Humanoid) :: Humanoid?
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(NAMES.Animator) :: Animator? else nil
	local root = model:FindFirstChild(NAMES.Root)
	if humanoid == nil or animator == nil or root == nil or not root:IsA(NAMES.BasePart) then
		warnOnce("a body with no Humanoid, Animator or root: not played", model:GetFullName())
		return nil
	end
	local tracks, failed = {}, {}
	local load = loader(animator, tracks, failed, warnOnce)
	local phase = model:GetAttribute(Idle.Attribute)
	local body: Body = {
		model = model,
		humanoid = humanoid,
		root = root :: BasePart,
		animator = animator,
		tracks = tracks,
		failed = failed,
		slots = slotsOf(load, env),
		base = baseOf(load, kit, type(phase) == "number"),
		walkId = nil,
		path = NpcAnimPathRun.new(NpcAnimPlace.pathAt),
		venueName = nil,
		watches = {},
		kit = kit,
		warnOnce = warnOnce,
	}
	if type(phase) == "number" and not workIdle(body, phase) then
		body.base = baseOf(load, kit, false)
	end
	watch(body)
	return body
end

function NpcAnimBody.venue(body: Body): string?
	return body.venueName
end

function NpcAnimBody.step(body: Body, now: NpcAnimSlotRun.Now)
	local server = now.server
	body.workTime = server
	for _, slot in PLAYED do
		NpcAnimSlotRun.step(body.slots[slot], now)
	end
	local walking = NpcAnimPathRun.speed(body.path, server)
	local v = body.root.AssemblyLinearVelocity
	local speed = if walking ~= nil then walking else Vector3.new(v.X, 0, v.Z).Magnitude
	local humanoid = body.humanoid
	NpcAnimBase.step(
		body.base,
		NpcAnimSlotRun.live(body.slots[SLOT.Act]),
		humanoid.Sit,
		speed,
		humanoid.HipHeight / body.kit.StrideHipHeight,
		body.walkId
	)
end

function NpcAnimBody.move(body: Body, server: number)
	local pose = NpcAnimPathRun.step(body.path, server)
	if pose == nil then
		return
	end
	local lift = body.humanoid.HipHeight + body.root.Size.Y / 2
	body.model:PivotTo(CFrame.new(pose.x, pose.y + lift, pose.z) * CFrame.fromEulerAnglesYXZ(0, pose.yaw, 0))
end

function NpcAnimBody.destroy(body: Body)
	for _, c in body.watches do
		c:Disconnect()
	end
	table.clear(body.watches)
	for _, track in body.tracks do
		track:Stop(0)
		track:Destroy()
	end
	table.clear(body.tracks)
end

return table.freeze(NpcAnimBody)
