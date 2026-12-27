--!strict
-- The lifts' body queries (phase 5o; Lifts' header has the contract): who stands in a box, who is aboard a car's Cab, a
-- character's Humanoid and root, standing a character on a floor, plan x, y and z of a world point, and the one shared
-- step that places a player anywhere (place: freed first from whatever holds it, then stood). The runtime (Lifts) asks
-- the queries (Lifts.start excludes the lifts' own parts); any server system places through place (the DJ line's
-- MixLineStand, the updraft's set-down, the paired dance's joiner).
--   LiftBodies.landing(floor, level)             -- floor `floor`'s landing (FloorLanding.Landing): a Kit.Lifts floor's
--                                                -- own (FloorLanding.of: the Building's floors on Kit.Building, G on
--                                                -- Kit.GroundHall or the site by Kit.Arrival), a park lift stop's
--                                                -- (Kit.Lifts.Park.Stops) on Park.Frame at its level, any other (a
--                                                -- tower bank's) on the site at its level
--   LiftBodies.planXY(v, floor), planZ(v, floor) -- a world point's plan x and y, and its plan z, on floor `floor`:
--                                                -- through its landing's frame
--   LiftBodies.carry(from, to, cf)               -- cf, on landing from's floor, carried to landing to's: the same place
--                                                -- relative to the floor (a ride's move); a straight rise between two
--                                                -- landings of the same turn (FloorLanding.sameTurn)
--   LiftBodies.turnOf(from, to)                  -- that move as a CFrame where the two landings' frames turn apart
--                                                -- (FloorLanding.cframe's), nil where it is a straight rise
--   LiftBodies.carryCar(model, from, to)         -- a car's Model carried so, its leaves' LiftSlide (world offsets)
--                                                -- turned with it where the move turns (LiftParts.turnSlides)
--   LiftBodies.sample uses LiftFrame.sample to convert one world position per rescue pass
--   LiftBodies.localXY(v, frame, floor)          -- a world point's plan x and y on floor `floor` (planXY) in a bank's
--                                                -- frame (LiftFrame.toLocal)
--   LiftBodies.exclude(instances)                -- the box queries leave out these and their descendants
--   LiftBodies.rootsIn(cf, size)                 -- the root parts of characters in the box: model -> root
--   LiftBodies.bodiesIn(cf, size)                -- the characters any of whose parts are in the box: model -> root
--   LiftBodies.inside(part, p)                   -- whether world point p is inside part's box
--   LiftBodies.rootOf(model?)                    -- a character's Humanoid and root part (either nil)
--   LiftBodies.aboardIn(cab, shaft, floor, carZ, frame, roster?)
--                                                -- everyone aboard a car (its Cab, its footprint in its bank's frame,
--                                                -- the floor it stands at, that floor's level, that frame)
--                                                -- roster only for one synchronous scan, otherwise read afresh
--   LiftBodies.stand(model, root, cf)            -- a character stood at cf on a floor, still, the place streamed in (a
--                                                -- failed streaming request warned once per message)
--   LiftBodies.place(who, cf, keep?, guard?)             -- the one step that moves a player or character anywhere: freed first
--       from whatever holds it, then stood at cf as stand does (LiftHolds.look, its contract; the wait Kit.Lifts.FreeSeconds).
--       who: a Player (their character) or a character Model. keep: the holder doing the placing, whose own hold stays.
--       A Seat (sitting, or a joint or constraint from one of its parts to an anchored part outside it, each found by
--       BasePart:GetJoints; a carried prop's weld to an unanchored part moves with it and stays) is let go of here; a Lift
--       or Dance hold by its owner's Hold.free. Each Heartbeat it looks again and moves the character once nothing holds
--       it, or places it anyway at the wait's end. A free character moves within the call. A later place of the same
--       character replaces one still waiting. Not moved, warned once per reason: no living character, or a hold whose
--       owner gave no free
--       With a guard, check the same live body and reservation before every release or stand.
--       Report exactly once, including supersession, and never force a still-held body through a timeout.
--   LiftBodies.holdBy(holder, hold)              -- the owner of a Lift or Dance hold names it: hold.holds(model) whether
--       it holds the character, hold.free(model) lets go (nil: it cannot, and place leaves the character where it is).
--       Lifts.start names the Lift hold (a player the lifts carry, let go by forgetting them); Emotes the Dance hold
--   LiftBodies.Holder                            -- LiftHolds.Holder: Free, Seat, Lift, Dance, Gone
-- Types: Holder (LiftHolds.HolderName), Hold.
-- State: the overlap's filter, the holds named through holdBy and each character's latest place (its token), all
-- LiftBodies' own.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftBodies. Mirror of studio/lifts/LiftBodies.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local LiftFrame = require("./LiftFrame")
local LiftGeometry = require("./LiftGeometry")
local LiftHolds = require("./LiftHolds")
local LiftParts = require("./LiftParts")
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type BuildingFrameApi = typeof(require(ServerStorage.DalbitBuild.BuildingFrame))
local build = ServerStorage:WaitForChild(N.Module.Build)
local Kit = require(build:WaitForChild(N.Module.Kit)) :: KitApi
local BuildingFrame = require(build:WaitForChild(N.Module.BuildingFrame)) :: BuildingFrameApi
-- a lift floor's landing (Kit's sibling)
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local FloorLanding = require(build:WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi

local L = Kit.Lifts

local LiftBodies = {}

-- a floor's landing (FloorLanding.Landing's shape)
export type Landing = typeof(FloorLanding.site(Kit, 0))

-- each Kit.Lifts floor's landing, read once (Kit's are fixed for the server's life)
local LANDINGS: { [string]: Landing } = {}
for key in L.Floors do
	LANDINGS[key] = FloorLanding.of(Kit, key)
end
table.freeze(LANDINGS)
-- the frame the park lift's stops stand on (Kit.Lifts.Park: each stop's level is its built cab floor's, passed in)
local PARK_FRAME = Kit.Frames[L.Park.Frame]

function LiftBodies.landing(floor: string, level: number): Landing
	local own = LANDINGS[floor]
	if own ~= nil then
		return own
	end
	return if L.Park.Stops[floor] ~= nil then { frame = PARK_FRAME, z = level } else FloorLanding.site(Kit, level)
end

-- plan x, y and z of a world point on floor `floor`, through its landing's frame
local function planOf(v: Vector3, floor: string): (number, number, number)
	local own = LANDINGS[floor]
	local frame = if own ~= nil then own.frame elseif L.Park.Stops[floor] ~= nil then PARK_FRAME else Kit.Site
	return BuildingFrame.toPlate(frame, v)
end

function LiftBodies.turnOf(from: Landing, to: Landing): CFrame?
	if FloorLanding.sameTurn(from, to) then
		return nil
	end
	return FloorLanding.cframe(to, Kit.Y0) * FloorLanding.cframe(from, Kit.Y0):Inverse()
end

function LiftBodies.carry(from: Landing, to: Landing, cf: CFrame): CFrame
	local turn = LiftBodies.turnOf(from, to)
	if turn == nil then
		return cf + Vector3.new(0, FloorLanding.height(to) - FloorLanding.height(from), 0)
	end
	return turn * cf
end

function LiftBodies.carryCar(model: Model, from: Landing, to: Landing)
	model:PivotTo(LiftBodies.carry(from, to, model:GetPivot()))
	local turn = LiftBodies.turnOf(from, to)
	if turn ~= nil then
		LiftParts.turnSlides(model, turn)
	end
end
function LiftBodies.planXY(v: Vector3, floor: string): LiftGeometry.Point
	local x, y = planOf(v, floor)
	return { x, y }
end
function LiftBodies.planZ(v: Vector3, floor: string): number
	local _, _, z = planOf(v, floor)
	return z
end
export type Plate = typeof(Kit.Site)
function LiftBodies.sample(
	samples: LiftFrame.Samples<Plate>,
	plate: Plate,
	frame: LiftFrame.Frame,
	v: Vector3
): (LiftGeometry.Point, number)
	return LiftFrame.sample(samples, plate, frame, v, BuildingFrame.toPlate)
end

function LiftBodies.localXY(v: Vector3, frame: LiftFrame.Frame, floor: string): LiftGeometry.Point
	return LiftFrame.toLocal(frame, LiftBodies.planXY(v, floor))
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = false
function LiftBodies.exclude(instances: { Instance })
	overlap.FilterDescendantsInstances = instances
end

-- a character's Humanoid and root part, either nil when it has none
function LiftBodies.rootOf(model: Model?): (Humanoid?, BasePart?)
	if model == nil then
		return nil, nil
	end
	local humanoid = model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid?
	return humanoid, if humanoid ~= nil then humanoid.RootPart else nil
end

-- the root parts of characters (players and NPCs: any model with a Humanoid) in the box cf, size; model -> root
local function rootsFrom(parts: { BasePart }): { [Model]: BasePart }
	local out = {}
	for _, part in parts do
		local model = part.Parent
		local humanoid = if model ~= nil then model:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid? else nil
		if humanoid ~= nil and humanoid.RootPart == part then
			out[model :: Model] = part
		end
	end
	return out
end

function LiftBodies.rootsIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	return rootsFrom(workspace:GetPartBoundsInBox(cf, size, overlap))
end

-- whether world point p is inside part's box
function LiftBodies.inside(part: BasePart, p: Vector3): boolean
	local q = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	return math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z
end

-- the characters (models with a Humanoid) any of whose parts are in the box cf, size (an accessory's handle included):
-- model -> its root
local function bodiesFrom(parts: { BasePart }): { [Model]: BasePart }
	local out = {}
	for _, part in parts do
		local model = part:FindFirstAncestorWhichIsA(N.Class.Model)
		while model ~= nil and model:FindFirstChildOfClass(N.Class.Humanoid) == nil do
			model = model:FindFirstAncestorWhichIsA(N.Class.Model)
		end
		local _, root = LiftBodies.rootOf(model :: Model?)
		if model ~= nil and root ~= nil then
			out[model :: Model] = root
		end
	end
	return out
end

function LiftBodies.bodiesIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	return bodiesFrom(workspace:GetPartBoundsInBox(cf, size, overlap))
end

-- everyone aboard the car whose Cab is cab, shaft its footprint (Lifts.shaft's or Lifts.serviceShaft's, in its bank's
-- frame's local plan numbers), standing at floor `floor`, level carZ: model -> root. A player by Lifts.aboard (any part
-- of them in the Cab, or their root over its floor within AboardReach: mid-jump); an NPC by its root in the Cab
function LiftBodies.aboardIn(
	cab: BasePart,
	shaft: LiftGeometry.Cab,
	floor: string,
	carZ: number,
	frame: LiftFrame.Frame,
	roster: { Player }?
): { [Model]: BasePart }
	local out: { [Model]: BasePart } = {}
	local parts = workspace:GetPartBoundsInBox(cab.CFrame, cab.Size, overlap)
	for model, root in rootsFrom(parts) do
		if Players:GetPlayerFromCharacter(model) == nil then
			out[model] = root
		end
	end
	local touching = bodiesFrom(parts)
	local players = if roster ~= nil then roster else Players:GetPlayers()
	for _, player in players do
		local model = player.Character
		local _, root = LiftBodies.rootOf(model)
		if model == nil or root == nil then
			continue
		end
		if (touching[model] :: BasePart?) ~= nil then
			out[model] = root
			continue
		end
		local x, y, z = planOf(root.Position, floor)
		if LiftGeometry.aboard(shaft, false, LiftFrame.toLocal(frame, { x, y }), z - carZ, L.AboardReach) then
			out[model] = root
		end
	end
	return out
end

local say = SayOnce.new(warn)
local MODULE = "DalbitLifts.LiftBodies: "

-- streams the place around at in for player; a failed request is warned once per message (the body stands all the same)
local function streamAround(player: Player, at: Vector3)
	local ok, err = pcall(player.RequestStreamAroundAsync, player, at)
	if not ok then
		local msg = tostring(err)
		say(msg, MODULE .. "a stand's streaming request failed: " .. msg)
	end
end

-- stands a character (model, root) at cf, a CFrame on a floor: its root HipHeight and half its height over it (as the
-- staff teleport stands it), still; and streams the place in for its player
function LiftBodies.stand(model: Model, root: BasePart, cf: CFrame)
	local humanoid = LiftBodies.rootOf(model)
	local lift = (if humanoid ~= nil then humanoid.HipHeight else 0) + root.Size.Y / 2
	model:PivotTo((cf + Vector3.new(0, lift, 0)) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	local player = Players:GetPlayerFromCharacter(model)
	if player ~= nil then
		task.spawn(streamAround, player, cf.Position)
	end
end

-- ---------------------------------------------------------------- placing: free, then stand
export type Holder = LiftHolds.HolderName
export type Hold = { holds: (model: Model) -> boolean, free: ((model: Model) -> ())? }
local Holder = LiftHolds.Holder
local Step = LiftHolds.Step
LiftBodies.Holder = Holder

-- the Roblox classes place finds a hold by, written once here; a no-collision pair only stops two parts touching, so
-- it holds nothing
local CLASS = table.freeze({
	Player = "Player",
	JointInstance = "JointInstance",
	WeldConstraint = "WeldConstraint",
	Constraint = "Constraint",
})
local NOT_HOLDS = table.freeze({ NoCollisionConstraint = true })

-- the holds their owners name (holdBy)
local holds: { [Holder]: Hold } = {}
-- each character's latest place; an older one still waiting stops
local placing: { [Model]: {} } = {}

function LiftBodies.holdBy(holder: Holder, hold: Hold)
	holds[holder] = hold
end

local function heldBy(holder: Holder, model: Model): boolean
	local hold = holds[holder]
	return hold ~= nil and hold.holds(model)
end

-- the parts a joint or constraint joins
local function ends(hold: Instance): (Instance?, Instance?)
	if hold:IsA(CLASS.JointInstance) or hold:IsA(CLASS.WeldConstraint) then
		local j = hold :: WeldConstraint
		return j.Part0, j.Part1
	elseif hold:IsA(CLASS.Constraint) then
		local c = hold :: Constraint
		return if c.Attachment0 ~= nil then c.Attachment0.Parent else nil,
			if c.Attachment1 ~= nil then c.Attachment1.Parent else nil
	end
	return nil, nil
end

-- an end that pins the character: an anchored part outside it
local function pins(model: Model, other: Instance?): boolean
	return other ~= nil
		and other:IsA(N.Class.BasePart)
		and (other :: BasePart).Anchored
		and not other:IsDescendantOf(model)
end

local GONE: LiftHolds.Body =
	table.freeze({ alive = false, riding = false, dancing = false, sitting = false, joints = {} })

-- what holds the character now: whether it lives, its owners' holds, its sitting, and each joint of its parts with
-- whether it pins the character in place
local function bodyOf(model: Model, humanoid: Humanoid?): LiftHolds.Body
	if humanoid == nil or humanoid.RootPart == nil or humanoid.Health <= 0 or model.Parent == nil then
		return GONE
	end
	local joints: { LiftHolds.Joint<Instance> } = {}
	local seen: { [Instance]: boolean } = {}
	for _, part in model:GetDescendants() do
		if part:IsA(N.Class.BasePart) then
			for _, hold in (part :: BasePart):GetJoints() do
				if seen[hold] == nil and NOT_HOLDS[hold.ClassName] == nil then
					seen[hold] = true
					local a, b = ends(hold)
					table.insert(joints, { joint = hold, holds = pins(model, a) or pins(model, b) })
				end
			end
		end
	end
	return {
		alive = true,
		riding = heldBy(Holder.Lift, model),
		dancing = heldBy(Holder.Dance, model),
		sitting = humanoid.Sit or humanoid.SeatPart ~= nil,
		joints = joints,
	}
end

-- lets go of the plan's hold: a seat's here, a lift's or a dance's by its owner; false when its owner gave no free
local function free(model: Model, humanoid: Humanoid?, plan: LiftHolds.Plan): boolean
	if plan.holder == Holder.Seat then
		for _, hold in plan.release do
			(hold :: Instance):Destroy()
		end
		if plan.unsit and humanoid ~= nil then
			humanoid.Sit = false
		end
		return true
	end
	local hold = holds[plan.holder]
	local letGo = if hold ~= nil then hold.free else nil
	if letGo == nil then
		return false
	end
	letGo(model)
	return true
end

export type Placement = { valid: () -> boolean, done: (stood: boolean) -> () }
function LiftBodies.place(who: Player | Model, cf: CFrame, keep: Holder?, guard: Placement?)
	local function finish(stood: boolean)
		if guard ~= nil then
			guard.done(stood)
		end
	end
	local model: Model? = if who:IsA(CLASS.Player) then (who :: Player).Character else who :: Model
	if model == nil then
		local plan = LiftHolds.look(GONE, keep, 0, L.FreeSeconds)
		say(plan.step, MODULE .. tostring(plan.reason))
		finish(false)
		return
	end
	local humanoid, root = LiftBodies.rootOf(model)
	local token = {}
	placing[model] = token
	local started = os.clock()
	local function step()
		if placing[model] ~= token then
			finish(false)
			return -- a later place took over
		end
		if guard ~= nil then
			local current, part = LiftBodies.rootOf(model)
			if current ~= humanoid or part ~= root or not guard.valid() then
				placing[model] = nil
				finish(false)
				return
			end
		end
		local plan = LiftHolds.look(bodyOf(model, humanoid), keep, os.clock() - started, L.FreeSeconds)
		if plan.step == Step.Free then
			if free(model, humanoid, plan) then
				RunService.Heartbeat:Once(step)
				return
			end
			placing[model] = nil
			say(plan.holder, MODULE .. "a character to place is held by its " .. plan.holder .. ", which cannot let go")
			finish(false)
			return
		elseif plan.step == Step.Skip or root == nil then
			placing[model] = nil
			say(Step.Skip, MODULE .. tostring(plan.reason))
			finish(false)
			return
		elseif plan.step == Step.GiveUp and guard ~= nil then
			placing[model] = nil
			say(plan.step, MODULE .. "guarded placement still held")
			finish(false)
			return
		elseif plan.step == Step.GiveUp then
			free(model, humanoid, plan)
			say(plan.step, MODULE .. tostring(plan.reason))
		end
		placing[model] = nil
		LiftBodies.stand(model, root, cf)
		finish(true)
	end
	step()
end

return LiftBodies
