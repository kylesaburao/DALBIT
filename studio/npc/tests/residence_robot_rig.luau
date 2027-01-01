--!strict
-- python3 studio/gates/luau_bundle.py studio/npc/tests/residence_robot_rig.luau kit \
--     studio/npc/client/DataCentreRobotDetail.luau studio/npc/client/DataCentreRobotRig.luau \
--     studio/npc/client/ResidenceRobotRig.luau studio/npc/client/ResidenceRobotClient.client.luau
-- Resolve the actual weld chain from the anchored root, with the same
-- bindings used for an installed, partly streamed residence.
local kitSource, detail, shell, rigSource, client = ...
local Mock = require("../../context/tests/seoul_mock")
local Staff = require("../../services/ReplicatedStorage/DalbitShared/ResidenceStaff")
local Service = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService")
local Kit = Mock.kit(kitSource)
local Motion = require("../client/DataCentreRobotMotion")
local M = Kit.DataCentre.MetresPerStud
local modules = {
	["../DalbitShared/ResidenceStaff"] = Staff,
	["../DalbitShared/ResidenceService"] = Service,
	["../DalbitShared/Residence93Names"] = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names"),
	["../DalbitShared/Scope"] = require("../../services/ReplicatedStorage/DalbitShared/Scope"),
	["../DalbitShared/Kit"] = Kit,
	DataCentreRobotMotion = Motion,
	ResidenceRobotMotion = require("../client/ResidenceRobotMotion"),
} :: { [string]: unknown }
local prelude = [[
CFrame.identity = CFrame.new()
Vector3.one = Vector3.new(1,1,1)
local cf, v = getmetatable(CFrame.identity), getmetatable(Vector3.one)
local get, getv = cf.__index, v.__index
function v.Cross(a,b)
 return Vector3.new(a.Y*b.Z-a.Z*b.Y,a.Z*b.X-a.X*b.Z,a.X*b.Y-a.Y*b.X)
end
function v.Dot(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
v.__index = function(a,k) return rawget(v,k) or getv(a,k) end
v.__unm = function(a) return a * -1 end
cf.__index = function(a,k)
 if k=="Rotation" then return CFrame.new(-a.Position)*a end
 return get(a,k)
end
cf.__add = function(a,b) return CFrame.new(b)*a end
function cf.PointToWorldSpace(a,p) return a*p end
function CFrame.fromAxisAngle(axis,angle)
 local function rotate(p)
  return p*math.cos(angle)+axis:Cross(p)*math.sin(angle)+axis*axis:Dot(p)*(1-math.cos(angle))
 end
 local a,b,c = rotate(Vector3.xAxis),rotate(Vector3.yAxis),rotate(Vector3.zAxis)
 local frame = CFrame.new()
 frame.R={a.X,b.X,c.X,a.Y,b.Y,c.Y,a.Z,b.Z,c.Z}
 return frame
end
local create = Instance.new
Instance.new = function(name)
 local obj = create(name)
 if obj:IsA("BasePart") then obj.CFrame = CFrame.identity end
 return obj
end
return {v=Vector3.new,cf=CFrame.new}
]]
local axes = Mock.load(prelude, "Axes", {})
local v, cf = axes.v, axes.cf
modules.DataCentreRobotDetail = Mock.load(detail, "DataCentreRobotDetail", modules)
modules.DataCentreRobotRig = Mock.load(shell, "DataCentreRobotRig", modules)
modules.ResidenceRobotRig = Mock.load(rigSource, "ResidenceRobotRig", modules)
local run, watch = Mock.new("RunService"), Mock.workspace
run.Parent = Mock.game
local players = Mock.new("Players")
players.Parent = Mock.game
local roster: { { Character: Model } } = {}
players.GetPlayers = function()
	return roster
end
local function signal()
	local handler: (() -> ())? = nil
	return {
		Connect = function(_, f)
			handler = f
			return {
				Disconnect = function()
					handler = nil
				end,
			}
		end,
		fire = function()
			assert(handler, "missing listener")()
		end,
	}
end
local destroy = signal()
run.Heartbeat = signal()
local function group(parent: Instance, name: string)
	local result = Mock.new("Model")
	result.Name, result.Parent = name, parent
	return result
end
local site = Kit.GroundHall
local origin = cf(site.siteX, Kit.Residence.GroundY, -site.siteY) * Kit.yaw(site.yaw)
local ready, prepared = false, 0
local function waypoint(a: Staff.Pose, b: Staff.Pose): { Staff.Point }?
	-- Retain a direct span for the occupied-crossing check.
	if a.u < -18 and b.u > -18 then
		return nil
	end
	local x, y = b.u - a.u, b.v - a.v
	local side = Staff.Margin / math.sqrt(x * x + y * y)
	return { { u = (a.u + b.u) / 2 - y * side, v = (a.v + b.v) / 2 + x * side } }
end
modules["../DalbitShared/ResidenceRobotPaths"] = {
	origin = function()
		return origin
	end,
	provider = function(): Staff.Provider?
		if not ready then
			return nil
		end
		prepared += 1
		return waypoint
	end,
}
local function at(u: number, height: number, v0: number)
	return origin * cf(u / M, height / M, -v0 / M)
end
local function part(parent: Instance, name: string, u: number, y: number, z: number, dims: Vector3)
	local p = Mock.new("Part")
	p.Name, p.Size, p.CFrame, p.Parent = name, dims / M, at(u, y, z), parent
	return p
end
local home = group(group(watch, Kit.WorldRoots.Dalbit), Kit.Residence.Root)
local fit = group(home, "Fitout")
local east = group(fit, "East")
local tray = group(group(group(east, "Conservatory"), "Garden"), "ReflectingTray")
part(tray, "StillWater", 42.26, 0.151, 5.51, v(6.246, 0.22, 3.296))
local tableModel = group(group(group(east, "HallCorners"), "NorthWalk"), "LacquerTable")
part(tableModel, "Centre", -12.86, 0.4, 21.1, v(2.38, 0.04, 0.77))
local dry = group(group(group(fit, "Wellness"), "Plant"), "DryPlant")
part(dry, "Pivot", -57.726, 1.48, 1.89, v(0.028, 0.036, 0.036))
part(dry, "Hub", -56.165, 0.84, -3.225, v(0.07, 0.075, 0.075))
local docks = group(home, Service.Root)
local now, present = 0, true
watch.GetServerTimeNow = function()
	return now
end
watch.Raycast = function(_, p)
	return if present then { Position = v(p.X, Kit.Residence.GroundY + 0.006 / M, p.Z) } else nil
end
modules.Destroy = destroy
Mock.load([[
local RaycastParams = {new = function() return {} end}
script.Destroying = require("./Destroy")
]] .. client, "ResidenceRobotClient", modules)
local function world(p: BasePart): CFrame
	if p.Anchored then
		return p.CFrame
	end
	local weld = p:FindFirstChild("Weld")
	assert(weld and weld:IsA("Weld") and weld.Part0, p.Name)
	return world(weld.Part0) * weld.C0
end
local tip = { Skim = "NetRim", Dust = "Tuft", Dial = "Probe" }
local SKIM_HEIGHT = 0.252 -- centre of the rim just below the test tray surface
local minimum = math.huge
local function treadClearance(treads: { BasePart })
	local left, right = world(treads[1]), world(treads[2])
	local function projection(p: BasePart, frame: CFrame, axis: Vector3): number
		return (math.abs(frame.RightVector:Dot(axis)) * p.Size.X + math.abs(frame.LookVector:Dot(axis)) * p.Size.Z) / 2
	end
	local clearance = -math.huge
	for _, axis in { left.RightVector, right.RightVector, left.LookVector, right.LookVector } do
		local width = projection(treads[1], left, axis) + projection(treads[2], right, axis)
		clearance = math.max(clearance, (math.abs((left.Position - right.Position):Dot(axis)) - width) * M)
	end
	minimum = math.min(minimum, clearance)
	assert(clearance > 0, `overlapping treads {clearance} m at {now}`)
end
-- Each appliance bay is occupied when its worker first streams in.
local avatar = group(watch, "Visitor")
local root = part(avatar, "Root", 0, 1, 0, v(0.5, 0.5, 0.5))
avatar.PrimaryPart = root
roster[1] = { Character = avatar }
for index, round in Staff.rounds do
	local epoch = (index - 1) * Service.Cycle
	local name, base = round.name, round.home
	local dock = group(docks, name)
	part(dock, "ChargingPlate", base.u, 0.006 + Staff.Terminal, base.v, v(0.1, 0.1, 0.1))
	root.CFrame = at(base.u, 1, base.v)
	watch.CurrentCamera = { CFrame = at(base.u, 2, base.v) }
	now = epoch
	run.Heartbeat.fire()
	local worker = assert(watch:FindFirstChild(name), name)
	local terminal = assert(worker:FindFirstChild("Terminal"), name)
	local offset = (at(base.u, 0.006, base.v) * Kit.yaw(math.deg(base.yaw))):PointToObjectSpace(
		world(terminal).Position
	) * M
	assert(math.abs(offset.Y - Staff.Terminal) < 1e-5, "charging height")
	assert(math.abs(offset.Z + terminal.Size.Z * M / 2 - Staff.Contact) < 1e-5, "terminal face")
	local parts, treads = 0, {}
	for _, p in worker:GetChildren() do
		assert(p:IsA("BasePart") and not p.CanQuery and not p.CanTouch and not p.CanCollide, p.Name)
		parts += 1
		if p.Name == "Tread" then
			assert(
				math.abs((world(p).Position.Y - Kit.Residence.GroundY - p.Size.Y / 2) * M - 0.006) < 1e-5,
				"boot above deck"
			)
			table.insert(treads, p)
		end
	end
	assert(#treads == 2 and worker:FindFirstChild("Iris"), "NARAE shell")
	now = epoch + round.starts[1] + round.route[1].time / (2 * round.route[1].count)
	run.Heartbeat.fire()
	local heels = {}
	for _, p in worker:GetChildren() do
		if p.Name == "Tread" then
			table.insert(heels, (world(p).Position.Y - Kit.Residence.GroundY - p.Size.Y / 2) * M - 0.006)
		end
	end
	table.sort(heels)
	assert(math.abs(heels[1]) < 1e-5 and math.abs(heels[2] - Motion.Lift) < 1e-5, "grounded gait")
	ready = true
	local sampled: { [string]: boolean } = {}
	for _, leg in round.route do
		local a, b = leg.a, leg.b
		if leg.task == nil then
			for tick = 0, leg.count * 10 do
				local t = tick / (leg.count * 10)
				local u, z = a.u + t * (b.u - a.u), a.v + t * (b.v - a.v)
				watch.CurrentCamera = { CFrame = at(u, 2, z) }
				now = epoch + round.starts[1] + leg.start + leg.time * t
				run.Heartbeat.fire()
				treadClearance(treads)
				if
					t == 0.5
					and not leg.launch
					and not leg.arrive
					and math.sqrt((b.u - a.u) ^ 2 + (b.v - a.v) ^ 2) >= 4 * Staff.Stride
				then
					local path = waypoint(a, b)
					local pos = origin:PointToObjectSpace(worker.PrimaryPart.Position) * M
					local deviation = math.sqrt((pos.X - u) ^ 2 + (pos.Z + z) ^ 2)
					local expected = if index == 1 or path == nil then 0 else Staff.Margin
					assert(
						math.abs(deviation - expected) < 1e-5,
						"native walk switched during a round or missing on acquisition"
					)
				end
			end
		end
		if leg.task and not sampled[leg.task] then
			sampled[leg.task] = true
			watch.CurrentCamera = { CFrame = at(leg.a.u, 2, leg.a.v) }
			now = epoch + round.starts[1] + leg.start + leg.time * (if leg.task == "Skim" then 0.3 else 0.2)
			if leg.task == "Dust" then
				now += leg.time * 0.25
			end
			run.Heartbeat.fire()
			local tool = assert(worker:FindFirstChild(tip[round.tool]), name)
			local contact = world(tool)
			local measured = origin:PointToObjectSpace(contact.Position) * M
			local h = if leg.task == "Skim" then SKIM_HEIGHT elseif leg.task == "Dust" then 0.4385 else 1.48
			if leg.task == "Valve" then
				h = 0.84 + tool.Size.X * M / 2 * math.cos(0.92)
			end
			assert(math.abs(measured.Y - h) < 1e-5, `{name} contact height {measured.Y}`)
			print(name, parts, "parts, contact height", leg.task, measured.Y)
		end
	end
	present = false
	now += 1
	run.Heartbeat.fire()
	assert(worker.Parent == nil, "shell without streamed floor")
	present = true
	now = epoch + Service.Cycle - Service.Quiet
	run.Heartbeat.fire()
end
assert(prepared == 1, "repeat native preparation")
print("Minimum walking tread gap in metres", minimum)

-- The housekeeper crosses a stationary visitor on schedule, dusts
-- the first table and returns to the contacts on the same shell.
local function encounter(round: Staff.Round, inspect: (Staff.Segment) -> number?): number
	for _, leg in round.route do
		local t = inspect(leg)
		if t then
			return round.starts[1] + leg.start + leg.time * t
		end
	end
	error(round.name .. " missed fixture")
end
local cleaner = Staff.rounds[2]
local crossing = Service.Cycle * 3
	+ encounter(cleaner, function(leg)
		return if leg.a.u < -18 and leg.b.u > -18 and leg.a.v > 0 then (-18 - leg.a.u) / (leg.b.u - leg.a.u) else nil
	end)
root.CFrame = at(-18, 1, 22.52)
watch.CurrentCamera = { CFrame = at(-18, 2, 22.52) }
local function tick(time: number)
	now = time
	run.Heartbeat.fire()
	local person = assert(watch:FindFirstChild("Housekeeper"))
	return person, origin:PointToObjectSpace(person.PrimaryPart.Position) * M
end
local worker, start = tick(crossing - 4)
local previous = start
local witnessed: Vector3? = nil
for step = -119, 60 do
	local current, pos = tick(crossing + step / 30)
	assert(current == worker and pos.X > previous.X, "stopped for visitor")
	if step == 0 then
		local visitor = origin:PointToObjectSpace(root.Position) * M
		assert(math.abs(pos.X - visitor.X) < 1e-5 and math.abs(pos.Z - visitor.Z) < Motion.Lift, "diverted crossing")
		witnessed = pos
	end
	previous = pos
end
local touched = false
local brush = assert(worker:FindFirstChild("Tuft"))
for step = 61, 30 * 26 do
	local current, pos = tick(crossing + step / 30)
	assert(current == worker and (pos - previous).Magnitude <= 0.055, "snap after crossing")
	if math.abs((world(brush).Position.Y - Kit.Residence.GroundY) * M - 0.4385) < 1e-5 then
		touched = true
	end
	previous = pos
end
assert(touched and previous.X > -18, "missed table after crossing")
local due = Service.Cycle * 3 + cleaner.starts[1] + cleaner.length
for step = 261, math.ceil((due - crossing + 1) * 10) do
	watch.CurrentCamera = { CFrame = at(previous.X, 2, -previous.Z) }
	local current, pos = tick(crossing + step / 10)
	assert(current == worker and (pos - previous).Magnitude <= 0.16, "skipped return")
	previous = pos
end
assert(math.abs(previous.X - cleaner.home.u) < 1e-5 and math.abs(previous.Z + cleaner.home.v) < 1e-5, "late dock")
local terminal = world(assert(worker:FindFirstChild("Terminal")))
local socket = at(cleaner.home.u, Staff.Terminal + 0.006, cleaner.home.v)
assert(math.abs(terminal.Position.Y - socket.Position.Y) < 1e-5, "missed charging plate")
-- An observer may first acquire the worker during that crossing.
present = false
now += 1
run.Heartbeat.fire()
present = true
watch.CurrentCamera = { CFrame = at(-18, 2, 22.52) }
local _, acquired = tick(crossing + Service.Cycle)
assert(witnessed ~= nil and (acquired - witnessed).Magnitude < 1e-5, "occupied crossing changed on stream-in")
print("PASS occupied housekeeper crossing, stream-in and return")

-- Mid-skim acquisition. A visitor under the net must not interrupt
-- the stroke or delay the next scheduled return.
root.CFrame = at(43.21, 1, 6.72)
watch.CurrentCamera = { CFrame = at(43.21, 2, 6.72) }
local cycle = Service.Cycle * 5
local garden = Staff.rounds[1]
local skim = cycle + encounter(garden, function(leg)
	return if leg.task == "Skim" then 0.3 else nil
end)
now = skim
run.Heartbeat.fire()
local gardener = assert(watch:FindFirstChild("Gardener"))
local waist = gardener.PrimaryPart
local function gardenFrame()
	local before = waist.Position
	now += 1 / 30
	run.Heartbeat.fire()
	assert(gardener.Parent == watch and (waist.Position - before).Magnitude * M < 0.055, "skipped gardener step")
end
local rims = {}
for _, child in gardener:GetChildren() do
	if child.Name == "NetRim" then
		table.insert(rims, child)
	end
end
assert(#rims == 2, "skimmer")
for _, rim in rims do
	local h = (world(rim).Position.Y - Kit.Residence.GroundY) * M
	assert(math.abs(h - SKIM_HEIGHT) < 1e-5, "missed water with visitor")
end
local contact = world(rims[1]).Position
gardenFrame()
assert((world(rims[1]).Position - contact).Magnitude > 0, "net held for visitor")
local finish = cycle + garden.starts[1] + garden.length
for _ = 1, math.ceil((finish + 1 - now) * 30) do
	gardenFrame()
end
local parked = origin:PointToObjectSpace(waist.Position) * M
assert(math.abs(parked.X - garden.home.u) < 1e-5 and math.abs(parked.Z + garden.home.v) < 1e-5, "late garden dock")
local plate = world(assert(gardener:FindFirstChild("Terminal")))
assert(math.abs((plate.Position.Y - Kit.Residence.GroundY) * M - Staff.Terminal - 0.006) < 1e-5, "charger")

-- Staff stay in their own lanes as a visitor crosses the east walk.
present = false
now += 1
run.Heartbeat.fire()
present = true
watch.CurrentCamera = { CFrame = at(48, 2, 6) }
local passing = math.huge
for step = 188 * 30, 223 * 30 do
	local elapsed = step / 30
	now = Service.Cycle * 6 + elapsed
	root.CFrame = at(46.52 + math.clamp(3 * (elapsed - 211), 0, 3.2), 1, 6.5)
	run.Heartbeat.fire()
	local cleanerRoot = assert(watch:FindFirstChild("Housekeeper")).PrimaryPart
	local gardenerRoot = assert(watch:FindFirstChild("Gardener")).PrimaryPart
	local a = origin:PointToObjectSpace(cleanerRoot.Position) * M
	local b = origin:PointToObjectSpace(gardenerRoot.Position) * M
	passing = math.min(passing, math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2))
end
assert(passing > Staff.Width, `attendant approach {passing} m`)
print("Closest waist distance on the east walk", passing)
destroy.fire()
for _, round in Staff.rounds do
	assert(watch:FindFirstChild(round.name) == nil, "orphaned attendant")
end
print("PASS three nonblocking NARAE shells, tool contacts, charging registration and streaming cleanup")
