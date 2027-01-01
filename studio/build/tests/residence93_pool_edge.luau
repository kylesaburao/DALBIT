--!strict
-- Run with the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Compare a detached piece of the world-space fit-out to the fresh courses.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Pose = require("../../services/ReplicatedStorage/DalbitShared/Residence93Pose")
local vector = Mock.load("return Vector3.new", "vector", {})
type Native = typeof(require("../Build/ResidenceNative"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type Api = typeof(require("../Build/Residence93PoolEdge"))
local WATER, STEPS, TREAD = "Water", "Steps", "Tread"
local LINE, GRIP, NOSE = "Waterline", "Grip", "Nosing"
local WELLNESS, STRUCTURE, LAP = "Wellness", "Structure", "LapPool"
local BED, SOFA, TABLE = "Daybed", "Sofa", "LacquerTable"
local EVENING = "EveningTea"
type Craft = typeof(require("../Build/Residence93CraftKit"))

-- Intersect a sightline with the fitted bounds, including decorative
-- objects such as the table lanterns. A transparent sheet passes the ray.
local function blocks(p: BasePart, eye: Vector3, target: Vector3): boolean
	local a, b = p.CFrame:PointToObjectSpace(eye), p.CFrame:PointToObjectSpace(target)
	local lo, hi = 0, 1
	local function axis(start: number, stop: number, radius: number): boolean
		local delta = stop - start
		if math.abs(delta) < 1e-6 then
			return math.abs(start) <= radius
		end
		local first, last = (-radius - start) / delta, (radius - start) / delta
		lo, hi = math.max(lo, math.min(first, last)), math.min(hi, math.max(first, last))
		return lo <= hi
	end
	local h = p.Size / 2
	return axis(a.X, b.X, h.X) and axis(a.Y, b.Y, h.Y) and axis(a.Z, b.Z, h.Z)
end

local function views(spa: Instance, n: Native, c: Craft)
	local surface = c.part(c.one(spa, LAP), WATER)
	local kit = n.Kit
	local height = kit.Plan.AVATAR_H - kit.ClubLife.StrideHipHeight - kit.Profile.Display.Rig.Head.Y / 2
	local count, controls = 0, 0
	local parts = spa:GetDescendants()
	for _, seat in parts do
		if not seat:IsA("Seat") then
			continue
		end
		local frame = assert(seat.Parent, seat.Name)
		if frame.Name ~= BED and frame.Name ~= SOFA then
			continue
		end
		local court = assert(frame.Parent, frame.Name)
		local goal: Vector3
		local service: Instance
		local tilt = 0
		if frame.Name == BED then
			local pad = seat:GetAttribute(Names.Attr.LongPad)
			assert(type(pad) == "number", "unbound leg cushion")
			local pose = assert(Pose.targets(Names.Pose.Recline, 0, seat.Size.Y, pad), "recline")
			tilt = math.rad(pose.pitch)
			local x = surface.CFrame:PointToObjectSpace(seat.Position).X
			goal = surface.Position + surface.CFrame.RightVector * x + surface.CFrame.UpVector * (surface.Size.Y / 2)
			service = surface
		else
			-- The visible knob of the pot sits above the tray.
			service = if court.Name == EVENING then c.part(court, "Finial") else c.part(c.one(court, TABLE), "Knob")
			assert(service:IsA("BasePart"), "missing tea service")
			goal = service.Position
		end
		local eye = seat.Position
			+ vector(0, seat.Size.Y / 2 + height * math.cos(tilt), 0)
			- seat.CFrame.LookVector * (height * math.sin(tilt))
		assert(seat.CFrame:PointToObjectSpace(goal).Z < 0, "focus behind seat")
		for _, p in parts do
			if not p:IsA("BasePart") then
				continue
			end
			-- The freestanding towel cupboards face the aisle, behind
			-- the sofa. Seated controls belong to the frame or tea table.
			if
				p:HasTag(Names.Tag.Button)
				and (p:IsDescendantOf(frame) or (frame.Name == SOFA and p:IsDescendantOf(c.one(court, TABLE))))
			then
				assert((seat.Position - p.Position).Magnitude <= kit.Seats.Distance, "seated control reach")
				controls += 1
			end
			if p.Transparency == 0 and p ~= service and not p:IsDescendantOf(service) then
				assert(not blocks(p, eye, goal), "pool view blocked by " .. p:GetFullName())
			end
		end
		count += 1
	end
	assert(count == 13, "dry sofa and lounger places")
	print("Pool seat sightlines / attached controls checked", count, controls)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown })
	local survey = modules.Residence93FitoutSurvey :: Survey
	local api = modules.Residence93PoolEdge :: Api
	local basins = modules.Residence93StructureBasins :: typeof(require("../Build/Residence93StructureBasins"))
	local deck = modules.Residence93WellnessDeck :: typeof(require("../Build/Residence93WellnessDeck"))
	local frame = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	local c = modules.Residence93CraftKit :: typeof(require("../Build/Residence93CraftKit"))
	local k, one = n.Kit, survey.one
	local sample = Mock.new("Folder")
	sample.Name = root.Name
	local installed = one(root, survey.names.group)
	local out = k.folder(sample, survey.names.group)
	local tank = one(one(installed, STRUCTURE), "LapBasin"):Clone()
	tank.Parent = k.folder(out, STRUCTURE)
	local spa = k.folder(k.folder(out, WELLNESS), Names.Room.Spa)
	local source = one(one(installed, WELLNESS), Names.Room.Spa)
	views(source, n, c)
	local pool = one(source, LAP):Clone()
	pool.Parent = spa
	one(source, deck.bays):Clone().Parent = spa
	local water, steps = one(pool, WATER), one(pool, STEPS)
	local treads = c.parts(steps, TREAD)
	local home = assert(root.Parent, root.Name)
	root.Parent = nil
	sample.Parent = home
	local fresh = Snapshot.rows(sample, true)
	one(spa, deck.bays):Destroy()
	one(tank, basins.channel):Destroy()
	local stock = Mock.new("Folder")
	local original = basins.courses(stock)
	frame.set(stock, k.Building, k.Y0)
	for _, p in c.parts(original, basins.finish) do
		p.Parent = tank
	end
	stock:Destroy()
	for _, p in c.parts(tank, LINE) do
		k.finish(p, n.P.Ceramic)
	end
	for _, p in c.parts(steps, GRIP) do
		k.finish(p, n.P.Grate)
	end
	for _, p in c.parts(steps, NOSE) do
		k.finish(p, n.P.Stainless)
	end
	local before = Snapshot.rows(sample, true)
	local total = survey.total(before)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local plan = api.prepare(sample, total)
	assert(plan.stage.Parent == nil and Snapshot.rows(sample, true) == before and #plan.pages > 0, "detached")
	local parts, locked, seats, lights = survey.inventory(plan.stage)
	assert(seats == 1 and lights == 0, "new bench only")
	local cap = c.parts(tank, basins.finish)[1]
	cap.Parent = nil
	assert(not pcall(plan.install, backup) and #backup:GetChildren() == 0, "stale coping")
	cap.Parent = tank
	local result = plan.install(backup)
	assert(survey.total(result) == plan.after and Snapshot.rows(sample, true) == fresh, "fresh pool edge")
	assert(one(pool, WATER) == water and one(pool, STEPS) == steps and cap:IsDescendantOf(backup), "wet identity")
	for _, tread in treads do
		assert(tread.Parent == steps, "moved physics step")
	end
	assert(not pcall(api.prepare, sample, plan.after), "second install")
	api.restore(sample, backup)
	assert(cap.Parent == tank and Snapshot.rows(sample, true) == before, "edge recovery")
	sample:Destroy()
	backup:Destroy()
	root.Parent = home
	print(`PASS lap pool overflow and entry bays, {parts} parts, {locked} locked, retained water and treads`)
end
return table.freeze({ check = check })
