--!strict
-- A show venue's DJ swaps on the server (VenueStage's contract, brief 46 item 25: VenueDjs' o.swap): the route from the
-- plan's Below, the green room's door held open for a pass, and each swapping DJ's body moved each frame along the
-- route (DjSwapWalk), anchored and upright, its gait the walk track at the speed's rate with no act over it.
--
--   VenueStageSwaps.swapOf(st, cast, onStage?) -> VenueDjs.Swap?: the swaps of the venue's entry; nil (warned) when the
--       plan's route can't be built. Its frame mover is a Heartbeat connection on st.connections
-- With the clients playing the NPCs (ClubAnim.on, brief 61 item 242) no frame moves a body: each leg of the route is a
-- Path record (ClubAnim.walkLeg: the body set on the leg's start pose, then on its end pose once its time, its flat run
-- over the speed, is up; each client moves it between), and the stride loops on the Walk slot at the speed's rate.
-- No module state.
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local D = require("./ClubLifeDeps")
local DjActs = require("./VenueStageDjActs")
local DjSwapRoute = require("./DjSwapRoute")
local DjSwaps = require("./DjSwaps")
local DjSwapWalk = require("./DjSwapWalk")
local N = require("./ClubLifeNames")
local Parts = require("./VenueStageParts")
local VenueDjs = require("./VenueDjs")
local VenueRun = require("./VenueRun")
local ClubAnim = require("./ClubAnim")

local Kit, NpcBody = D.Kit, D.NpcBody
local DOOR = D.BuildNames.Doors.Attr
local C = Kit.ClubLife
local REASON = Parts.REASON
local world, facing, subscribe, waitIn = Parts.world, Parts.facing, Parts.subscribe, Parts.waitIn

type Stage = Parts.Stage
type Npc = Parts.Npc
type Point = Parts.Point
type Look = Parts.Look
type SeoulNames = Parts.SeoulNames

local VenueStageSwaps = {}

-- the swing door at the plan's hinge among the Seoul section's descendants, found once
local function findDoor(st: Stage, gate: DjSwapRoute.Gate, names: SeoulNames): Instance?
	local root = workspace:FindFirstChild(names.Root)
	local section = if root ~= nil then root:FindFirstChild(names.Models.Below) else nil
	if section ~= nil then
		local hinge = world(gate.hinge)
		for _, d in section:GetDescendants() do
			local at = d:GetAttribute(DOOR.Hinge)
			if typeof(at) == "Vector3" and (at - hinge).Magnitude <= gate.width then
				return d
			end
		end
	end
	st.warn(REASON.NoDoor)
	return nil
end

-- the door's hold and the seconds a hold takes (none with no door)
local function doorOf(door: Instance?)
	local time = 0
	if door ~= nil then
		local swing = door:GetAttribute(DOOR.SwingTime)
		time = (if type(swing) == "number" then swing else 0) + Kit.Npc.DoorSettle
	end
	return time,
		function()
			if door ~= nil then
				door:SetAttribute(DOOR.HoldOpen, true)
			end
		end,
		function()
			if door ~= nil then
				door:SetAttribute(DOOR.HoldOpen, nil)
			end
		end
end

-- a swapping DJ moved along its route, at the frame's feet; its walk ends with its record's npc.walks moved on
type Moving = { npc: Npc, mine: number, height: number, walk: DjSwapWalk.Walk, done: () -> () }

-- moves each walk under way on dt seconds; those arrived or superseded leave the list
local function moveWalks(moving: { Moving }, dt: number)
	for i = #moving, 1, -1 do
		local m = moving[i]
		local w = m.walk
		if m.npc.walks ~= m.mine or m.npc.model.Parent == nil then
			table.remove(moving, i)
		else
			local arrived = DjSwapWalk.step(w, dt)
			local feet = Kit.world(w.x, w.y, w.z)
			m.npc.model:PivotTo(facing(feet, w.yaw) + Vector3.new(0, m.height, 0))
			if arrived then
				table.remove(moving, i)
				m.done()
			end
		end
	end
end

-- the body anchored with no act, its gait for speed playing
local function startGait(npc: Npc, speed: number)
	NpcBody.setAction(npc, nil)
	NpcBody.hold(npc, true)
	local cfg = npc.cfg
	local name, rate =
		NpcBody.gait(speed, npc.humanoid.HipHeight / cfg.StrideHipHeight, npc.baseTracks[NpcBody.Track.Run] ~= nil, cfg)
	NpcBody.setBase(npc, name)
	if ClubAnim.on() then
		local id = cfg.Default[name]
		if id ~= nil and id ~= 0 then
			ClubAnim.walk(npc, id, rate)
		end
		return
	end
	local track = npc.baseTracks[name]
	if track ~= nil then
		track:AdjustSpeed(rate)
	end
end

-- the clients' play: the walk from points[from] on to points[upto] as Path legs (the header), done called on arrival;
-- a later walk or the body's removal (npc.walks moved on) ends it where it is
local function clientWalk(npc: Npc, points: { Point }, from: number, upto: number, speed: number, done: () -> ())
	local mine = npc.walks
	local look: Vector3? = nil
	local last = Kit.world(points[from].x, points[from].y, points[from].z)
	for leg = from + 1, upto do
		local p = points[leg]
		local feet = Kit.world(p.x, p.y, p.z)
		local run = Vector3.new(feet.X - last.X, 0, feet.Z - last.Z)
		if run.Magnitude > 0 then
			look = run.Unit
		end
		local seconds = if speed > 0 then run.Magnitude / speed else 0
		if look ~= nil and seconds > 0 then
			ClubAnim.walkLeg(npc, last, feet, look, seconds)
			task.wait(seconds)
			if npc.walks ~= mine or npc.model.Parent == nil then
				return
			end
		end
		last = feet
	end
	if look ~= nil then
		ClubAnim.land(npc, last, look)
	end
	ClubAnim.stop(npc, ClubAnim.names().Slot.Walk, C.Fade)
	done()
end

-- a swap walk's adapters and the door's: VenueDjs' o.swap
local function swapAdapters(st: Stage, holdDoor, releaseDoor): DjSwaps.Adapters<Npc>
	local moving: { Moving } = {}
	table.insert(
		st.connections,
		RunService.Heartbeat:Connect(function(dt: number)
			moveWalks(moving, dt)
		end)
	)
	return {
		speedOf = function(npc: Npc): number
			if npc.missing == true then
				return st.cfg.WalkSpeed
			end
			return NpcBody.walkSpeed(npc, npc.humanoid.WalkSpeed)
		end,
		walk = function(npc: Npc, points: { Point }, from: number, upto: number, speed: number, done: () -> ())
			if npc.missing == true then
				done()
				return
			end
			npc.walks += 1
			local mine = npc.walks
			task.spawn(function()
				waitIn(npc)
				if npc.walks == mine and ClubAnim.on() then
					DjActs.markRole(npc, false)
					startGait(npc, speed)
					clientWalk(npc, points, from, upto, speed, done)
				elseif npc.walks == mine then
					DjActs.markRole(npc, false)
					startGait(npc, speed)
					table.insert(moving, {
						npc = npc,
						mine = mine,
						height = NpcBody.rootHeight(npc),
						walk = DjSwapWalk.new(points, from, upto, speed),
						done = done,
					})
				end
			end)
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		settle = function(npc: Npc, yaw: number)
			if npc.missing ~= true then
				DjActs.settleDj(st, npc)
				npc.model:PivotTo(facing(npc.root.Position, yaw))
			end
		end,
		pickAct = function(npc: Npc, others: { Npc })
			if npc.missing == true or npc.isHead == true then
				return -- the DJ playing keeps its DjLoops act
			end
			local used: { [string]: boolean } = {}
			for _, other in others do
				if other.actName ~= nil then
					used[other.actName] = true
				end
			end
			DjActs.setAct(st, npc, DjActs.drawAct(st, npc, C.Dances, used))
		end,
		holdDoor = holdDoor,
		releaseDoor = releaseDoor,
		warn = function(message: string)
			st.warn(message)
		end,
	}
end

-- the number the entry's Geometry.Base names in its plan, 0 when none
local function baseOf(st: Stage): number
	local g = st.entry.Geometry
	local base = if g ~= nil and g.Base ~= nil then VenueRun.find(st.plan, g.Base) else nil
	return if type(base) == "number" then base else 0
end

-- the swaps of the venue's entry: nil (warned) when the plan's route can't be built
function VenueStageSwaps.swapOf(st: Stage, cast: VenueRun.Cast<Look>, onStage: number?): VenueDjs.Swap<Npc>?
	local context = ServerStorage:FindFirstChild(N.Module.DalbitContext)
	local module = if context ~= nil then context:FindFirstChild(DjSwapRoute.PLAN.Names) else nil
	if module == nil or not module:IsA(N.Class.ModuleScript) then
		st.warn(REASON.NoRoute, DjSwapRoute.PLAN.Names)
		return nil
	end
	local ok, loaded = pcall(require, module :: ModuleScript)
	if not ok then
		st.warn(REASON.NoRoute, tostring(loaded))
		return nil
	end
	local names = loaded :: SeoulNames
	local route, why = DjSwapRoute.fromPlan(VenueRun.find(st.plan, { DjSwapRoute.PLAN.Below }), names.Rows, {
		base = baseOf(st),
		spots = 1 + #cast.Hype - (if onStage ~= nil then onStage else 1 + #cast.Hype),
		spacing = C.SpotSpacing,
		inset = C.AgentRadius,
		body = C.StandRoom / 2,
		standStep = C.StandStep,
		agentHeight = C.AgentHeight,
	})
	if route == nil then
		st.warn(REASON.NoRoute, tostring(why))
		return nil
	end
	local doorTime, holdDoor, releaseDoor = doorOf(findDoor(st, route.gate, names))
	return {
		route = route,
		doorTime = doorTime,
		clock = subscribe(st.dance.onClock),
		adapters = swapAdapters(st, holdDoor, releaseDoor),
	}
end

return table.freeze(VenueStageSwaps)
