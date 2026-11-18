-- The sky car's assembled car, its modes and its client pose: a chunk studio/build/tests/sky_car_harness.luau runs on
-- build_mock_test.luau's mock once it has built the template (not a suite: studio/build/tests/sky_car.luau runs it, and
-- passes this file in its command). It gets the harness's context in one table (ctx, check, module, shared, server,
-- SkyCarNames, SkyCarRig, Kit, template, byName, one, CLASS, MOTION, SCOPE_KEY) and the harness's environment, and
-- checks, each through the harness's check:
-- (j) SkyCarBuild.car assembles a car from the template (SkyCarBuild.assemble): only Root anchored; every other part
--     Part1 of exactly one joint in the car's SkyCarNames.Joint.Folder, its chain reaching Root; each body part on a
--     Weld from Root; each rig on one Motor6D from Root named SkyCarNames.joint(rig), C0 at its RigPoint unturned (the
--     identity for a slide), its other parts welded to that base; each gas strut on its own Motor6D from Root; the
--     collision hull (SkyCarNames.Hull, each name a part of the car) collides and every other piece but the Seats does
--     not, each collidable part in its collision group (SkyCarBodies.car); no joint shares a part's name; and the joints, solved from Root (Part1 = Part0 * C0 * C1:Inverse(), the mock solves no
--     joints itself), put every part at the template's pose relative to Root, so level 0 is the built pose;
-- (k) SkyCarMotion on that car, its Root moved off by the server before the car is tracked: a step writes one CFrame,
--     Root's, at the frame's pose (RestAt raised by the hover), and no other part's; each rig's Motor6D C0 is its built
--     C0 times the level's turn or slide, so the solved car puts each rig part where the runtime's maths puts it (Root's
--     pose times the turn about RigPoint and RigAxis, or the slide, times its template pose: the doors open, a non-zero
--     level), and each gas strut on its span; a second step at the same clock writes nothing; a car tracked at its
--     departure and stepped to its flight's middle has Root on the flight's pose, its legs slid up and every rig and
--     strut where that maths puts them; a car whose Door2 joint is gone is warned and its Door2 stays put.
-- Errors on the first failure.
local h = ...
local ctx, check, module, shared, server = h.ctx, h.check, h.module, h.shared, h.server
local SkyCarNames, SkyCarRig, Kit, template = h.SkyCarNames, h.SkyCarRig, h.Kit, h.template
local byName, one, CLASS, MOTION, SCOPE_KEY = h.byName, h.one, h.CLASS, h.MOTION, h.SCOPE_KEY
local env, m, req, kit = ctx.env, ctx.methods, ctx.requireModule, ctx.kit
local Vector3 = env.Vector3
local new = env.Instance.new
local game = env.game
local P, ATTR = SkyCarNames.Part, SkyCarNames.Attr

local PlaceNames = req(m.FindFirstChild(kit, "PlaceNames"))
local CF_KIND, V3_KIND = getmetatable(env.CFrame.new()), getmetatable(Vector3.new())
local JOINT, CLASS_J = SkyCarNames.Joint, SkyCarNames.Class
-- the Roblox API SkyCarBuild and SkyCarMotion use that the mock lacks: FuzzyEq, a Model's PivotTo moving its parts
-- (as a welded assembly moves whole), a Model's unset PrimaryPart, the server clock, the signals (never fired here),
-- a Seat's Occupant (nobody), a part's Massless (false until set), its CurrentPhysicalProperties (its
-- CustomPhysicalProperties, else plastic's) and Mass (its box's volume times that density: the mock's union is a
-- box), network ownership (allowed while Root is unanchored; each SetNetworkOwner call recorded), and PhysicsService's
-- collision groups (SkyCarBodies registers them; each pair it sets recorded)
local OCCUPANT, PRIMARY, MODEL = "Occupant", "PrimaryPart", "Model"
local MASSLESS, MASS, CURRENT, CUSTOM = "Massless", "Mass", "CurrentPhysicalProperties", "CustomPhysicalProperties"
-- the engine's default material's (Plastic's) density, friction and elasticity, and both weights
local PLASTIC = { Density = 0.7, Friction = 0.3, Elasticity = 0.5, FrictionWeight = 1, ElasticityWeight = 1 }
local function current(o)
	local c = o.__props[CUSTOM]
	if c == nil then
		return PLASTIC
	end
	return { Density = c[1], Friction = c[2], Elasticity = c[3], FrictionWeight = c[4], ElasticityWeight = c[5] }
end
local owners = {}
m.CanSetNetworkOwnership = function(o)
	return o.__props.Anchored ~= true, "anchored"
end
m.SetNetworkOwner = function(o, player)
	table.insert(owners, { part = o, player = player })
end
local collisionGroups, collidable = {}, {}
m.IsCollisionGroupRegistered = function(_, name)
	return collisionGroups[name] == true
end
m.RegisterCollisionGroup = function(_, name)
	collisionGroups[name] = true
end
m.CollisionGroupSetCollidable = function(_, a, b, on)
	collidable[a .. "|" .. b] = on
end
function V3_KIND.FuzzyEq(a, b, eps)
	return math.abs(a.X - b.X) <= eps and math.abs(a.Y - b.Y) <= eps and math.abs(a.Z - b.Z) <= eps
end
function CF_KIND.FuzzyEq(a, b, eps)
	return a.p:FuzzyEq(b.p, eps) and a.rx:FuzzyEq(b.rx, eps) and a.ry:FuzzyEq(b.ry, eps) and a.rz:FuzzyEq(b.rz, eps)
end
local pivotTo = m.PivotTo
m.PivotTo = function(o, c)
	local primary = o.__props.PrimaryPart
	if o.ClassName ~= MODEL or primary == nil then
		pivotTo(o, c)
		return
	end
	local delta = c * primary.CFrame:Inverse()
	for _, d in m.GetDescendants(o) do
		if ctx.BASEPART[d.ClassName] then
			d.CFrame = delta * d.CFrame
		end
	end
end
local clock = 1000
m.GetServerTimeNow = function()
	return clock
end
local signal = {
	Connect = function()
		return { Disconnect = function() end }
	end,
}
m.AttributeChanged = signal
m.GetPropertyChangedSignal = function()
	return signal
end
local Inst = getmetatable(template)
local index, newindex = Inst.__index, Inst.__newindex
Inst.__index = function(o, k)
	if k == OCCUPANT or (k == PRIMARY and o.ClassName == MODEL) then
		return o.__props[k]
	elseif ctx.BASEPART[o.ClassName] and k == MASSLESS then
		return o.__props[k] == true
	elseif ctx.BASEPART[o.ClassName] and k == CURRENT then
		return current(o)
	elseif ctx.BASEPART[o.ClassName] and k == MASS then
		local size = o.Size
		return size.X * size.Y * size.Z * current(o).Density
	end
	return index(o, k)
end
-- each property write while recording: { o, k }
local writes = nil
Inst.__newindex = function(o, k, v)
	if writes ~= nil then
		table.insert(writes, { o = o, k = k })
	end
	return newindex(o, k, v)
end
local warned = {}
env.warn = function(...)
	table.insert(warned, table.concat({ ... }, " "))
end

local rs = m.GetService(game, "ReplicatedStorage")
local lib = new("Folder")
lib.Name = PlaceNames.Shared
lib.Parent = rs
-- the copies the harness puts in Shared beside the clients' Kit: Kit, Plan and the modules Kit requires there
local SHARED_COPIES = {
	PlaceNames.Kit,
	PlaceNames.Plan,
	PlaceNames.KitPalette,
	PlaceNames.KitHallGear,
	PlaceNames.KitStore,
	PlaceNames.KitEvents,
	PlaceNames.KitLoading,
	PlaceNames.KitStreets,
	PlaceNames.KitHallLights,
	PlaceNames.KitClientGate,
	PlaceNames.KitPlayer,
	PlaceNames.KitGrills,
	PlaceNames.KitStadiumDoors,
	PlaceNames.KitVenues,
	PlaceNames.KitVipBooths,
	PlaceNames.KitSwingDoors,
	PlaceNames.KitFood,
	PlaceNames.KitNpc,
	PlaceNames.KitEmotes,
	PlaceNames.KitProfile,
	PlaceNames.KitPhotoMode,
	PlaceNames.KitSettings,
	PlaceNames.KitDjScreens,
	PlaceNames.KitCityScreen,
	PlaceNames.KitMoonPanel,
	PlaceNames.KitParty,
	PlaceNames.KitCeleb,
}
for _, name in SHARED_COPIES do
	local found = m.FindFirstChild(kit, name)
	if found ~= nil then
		m.Clone(found).Parent = lib
	end
end
module("Scope", SCOPE_KEY, lib)
for name, key in MOTION do
	module(name, key, shared)
end
local SkyCarBuild = req(m.FindFirstChild(server, "SkyCarBuild"))
local SkyCarMotion = req(m.FindFirstChild(shared, "SkyCarMotion"))

local function nearCF(a, b)
	return a:FuzzyEq(b, 1e-6)
end
local function partsOf(model)
	local list = {}
	for _, d in m.GetDescendants(model) do
		if ctx.BASEPART[d.ClassName] then
			table.insert(list, d)
		end
	end
	return list
end

-- (j) the assembly
local tRoot = one(P.Root)
local cars = new("Folder")
cars.Parent = workspace
local rest = CFrame.new(120, 40, -35) * CFrame.Angles(0, 0.7, 0)
local built = SkyCarBuild.car(cars, "SkyCarTest", template, rest)
local model, carRoot = built.model, built.root
local carParts = partsOf(model)
local joints = m.FindFirstChild(model, JOINT.Folder)
assert(joints ~= nil and joints.ClassName == CLASS_J.Folder, "SkyCarBuild: no " .. JOINT.Folder .. " folder")
local anchoredOk = carRoot.__props.Anchored == true
for _, d in carParts do
	anchoredOk = anchoredOk and (d == carRoot or d.__props.Anchored == false)
end
check(
	anchoredOk and #carParts == #partsOf(template),
	"(j) of the car's " .. #carParts .. " parts only Root is anchored"
)

-- each part's joint (the one whose Part1 it is) and how many it has
local jointOf, jointCount = {}, {}
for _, j in m.GetChildren(joints) do
	local p1 = j.__props.Part1
	jointOf[p1] = j
	jointCount[p1] = (jointCount[p1] or 0) + 1
end
-- the rig a part sits in (its ancestor Model, a child of the car), and each gas strut's door
local function rigOf(d)
	local node = d.__props.Parent
	while node ~= nil and node ~= model do
		if node.ClassName == MODEL and node.__props.Parent == model then
			return node
		end
		node = node.__props.Parent
	end
	return nil
end
local strutDoor = {}
for _, d in P.Doors do
	for _, name in d.Struts do
		strutDoor[name] = d.name
	end
end
local function reachesRoot(d)
	for _ = 1, 3 do
		local j = jointOf[d]
		if j == nil then
			return false
		end
		d = j.__props.Part0
		if d == carRoot then
			return true
		end
	end
	return false
end
local badJoint = {}
for _, d in carParts do
	local j = jointOf[d]
	local rig = rigOf(d)
	local ok
	if d == carRoot then
		ok = j == nil
	elseif jointCount[d] ~= 1 or not reachesRoot(d) then
		ok = false
	elseif rig ~= nil then
		local motor = m.FindFirstChild(joints, SkyCarNames.joint(rig.Name))
		ok = motor ~= nil and (j == motor or (j.ClassName == CLASS_J.Weld and j.__props.Part0 == motor.__props.Part1))
	elseif strutDoor[d.Name] ~= nil then
		ok = j.ClassName == CLASS_J.Motor6D and j.Name == SkyCarNames.joint(d.Name) and j.__props.Part0 == carRoot
	else
		ok = j.ClassName == CLASS_J.Weld and j.Name == JOINT.Weld and j.__props.Part0 == carRoot
	end
	if not ok then
		table.insert(badJoint, d.Name)
	end
end
check(
	#badJoint == 0,
	"(j) every part but Root has one joint reaching Root: body parts a Weld from Root, gas struts their Motor6D, rig "
		.. "parts their rig's (bad: "
		.. table.concat(badJoint, ", ")
		.. ")"
)

local rigList = {}
for _, d in P.Doors do
	table.insert(rigList, { name = d.name, turns = true, level = "doorOpen" })
end
for i, pod in P.Pods do
	table.insert(rigList, { name = pod.name, turns = true, level = "swivels", i = i })
end
for _, leg in P.Legs do
	table.insert(rigList, { name = leg.name, turns = false, level = "legsUp" })
end
local motorsOk = true
for _, r in rigList do
	local rig = m.FindFirstChild(model, r.name)
	local motor = m.FindFirstChild(joints, SkyCarNames.joint(r.name))
	local c0 = motor ~= nil and motor.__props.C0
	local want = if r.turns then CFrame.new(rig.__attr[ATTR.RigPoint]) else CFrame.identity
	local motorCount = 0
	for _, j in m.GetChildren(joints) do
		if j.ClassName == CLASS_J.Motor6D and rigOf(j.__props.Part1) == rig then
			motorCount += 1
		end
	end
	motorsOk = motorsOk
		and motor ~= nil
		and motor.ClassName == CLASS_J.Motor6D
		and motor.__props.Part0 == carRoot
		and rigOf(motor.__props.Part1) == rig
		and motorCount == 1
		and nearCF(c0, want)
end
check(motorsOk, "(j) each of the " .. #rigList .. " rigs hangs on one Motor6D from Root, C0 at its RigPoint unturned")
-- the hull collides, the trim does not (the Seats are solid as built)
local inHull, hullBad = {}, {}
for _, name in SkyCarNames.Hull do
	inHull[name] = true
end
for _, d in carParts do
	local collides = d.CanCollide
	if d.ClassName ~= CLASS.Seat and collides ~= (inHull[d.Name] == true) then
		table.insert(hullBad, d.Name)
	end
end
check(
	#hullBad == 0 and #SkyCarBuild.hull(model) == #SkyCarNames.Hull,
	"(j) the "
		.. #SkyCarNames.Hull
		.. " hull pieces (SkyCarNames.Hull) collide and every other piece does not (bad: "
		.. table.concat(hullBad, ", ")
		.. ")"
)
-- every collidable part in its collision group (brief 69 item 73, brief 75): the shell, nozzles, leg struts and pads in
-- the underside, the cabin floor left default, every other one (the Seats, the dome, the doors) in the interior
local SkyCarBodyGroups = req(m.FindFirstChild(server, "SkyCarBodyGroups"))
local GROUPS = Kit.SkyCar.Bodies.Groups
local groupsBad, seen = {}, {}
for _, d in carParts do
	if d.CanCollide then
		local want = SkyCarBodyGroups.groupOf(d.Name, GROUPS)
		seen[if want == nil then d.Name else want] = true
		if d.__props.CollisionGroup ~= want then
			table.insert(groupsBad, d.Name)
		end
	end
end
check(
	#groupsBad == 0 and seen[GROUPS.Underside] and seen[GROUPS.Interior] and seen[P.Body.Floor],
	"(j) the underside, the interior and the default cabin floor each hold their collidable parts (bad: "
		.. table.concat(groupsBad, ", ")
		.. ")"
)
local namesOk = true
for _, j in m.GetChildren(joints) do
	namesOk = namesOk and byName[j.Name] == nil
end
check(namesOk, "(j) no joint carries a name the template's instances carry")

-- every part's CFrame solved from Root through its joint
local function solve(at)
	local out = { [carRoot] = at }
	local function place(d)
		if out[d] == nil then
			local j = jointOf[d]
			out[d] = place(j.__props.Part0) * j.__props.C0 * j.__props.C1:Inverse()
		end
		return out[d]
	end
	for _, d in carParts do
		place(d)
	end
	return out
end
local function templateRel(d)
	return tRoot.CFrame:ToObjectSpace(one(d.Name).CFrame)
end
local solved, builtOk = solve(rest), nearCF(carRoot.CFrame, rest)
for _, d in carParts do
	builtOk = builtOk and nearCF(solved[d], rest * templateRel(d)) and nearCF(d.CFrame, solved[d])
end
check(builtOk, "(j) the joints solved from Root put every part at its template pose: level 0 is the built pose")

-- (k) the server moves Root before the client tracks the car
local STATE = SkyCarNames.State
local restAt = CFrame.new(-60, 12, 80) * CFrame.Angles(0, -1.2, 0)
m.SetAttribute(model, ATTR.RestAt, restAt)
m.SetAttribute(model, ATTR.State, STATE.Docked)
carRoot.CFrame = CFrame.new(-60, 30, 80)
local lights = { groups = {}, groupOf = {}, peak = 1, clean = function() end }
local car = assert(SkyCarMotion.track(model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
writes = {}
SkyCarMotion.step(car, clock)
local stepWrites = writes
writes = nil
local rootWrites, otherParts = 0, {}
for _, w in stepWrites do
	if w.k == "CFrame" and w.o == carRoot then
		rootWrites += 1
	elseif ctx.BASEPART[w.o.ClassName] and w.k ~= "Size" and w.k ~= "Transparency" then
		table.insert(otherParts, w.o.Name .. "." .. w.k)
	end
end
local hovered = restAt.Position + Vector3.yAxis * car.levels.hover
check(
	rootWrites == 1
		and #otherParts == 0
		and car.cframe.Position:FuzzyEq(hovered, 1e-6)
		and nearCF(carRoot.CFrame, car.cframe),
	"(k) a step writes Root's CFrame once, at RestAt raised by the hover, and no other part's place (others: "
		.. table.concat(otherParts, ", ")
		.. ")"
)
check(car.levels.doorOpen > 0, "(k) the doors stand open while Docked (level " .. car.levels.doorOpen .. ")")

-- every part of a car solved from its Root through its own joints
local function solveCar(mdl, mdlRoot)
	local byPart = {}
	for _, j in m.GetChildren(m.FindFirstChild(mdl, JOINT.Folder)) do
		byPart[j.__props.Part1] = j
	end
	local out = { [mdlRoot] = mdlRoot.CFrame }
	local function place(d)
		if out[d] == nil then
			local j = byPart[d]
			out[d] = place(j.__props.Part0) * j.__props.C0 * j.__props.C1:Inverse()
		end
		return out[d]
	end
	for _, d in partsOf(mdl) do
		place(d)
	end
	return out
end
-- the parts of car c (its model mdl) that its joints, solved from Root, put off the runtime's maths at c's levels:
-- each rig part at Root times its rig's turn or slide times its template pose, each gas strut on its span; and how
-- many turning and sliding rigs stand off level 0
local function posedOff(c, mdl, mdlRoot)
	local at, s = mdlRoot.CFrame, solveCar(mdl, mdlRoot)
	local off, turned, slid = {}, 0, 0
	for _, r in rigList do
		local rig = m.FindFirstChild(mdl, r.name)
		local a = rig.__attr
		local level = c.levels[r.level]
		level = if r.i ~= nil then level[r.i] else level
		local move
		if r.turns then
			local rigPoint = a[ATTR.RigPoint]
			local deg = level * (a[ATTR.RigOpenDeg] or a[ATTR.RigRangeDeg])
			move = CFrame.new(rigPoint)
				* CFrame.fromAxisAngle(a[ATTR.RigAxis].Unit, math.rad(deg))
				* CFrame.new(-rigPoint)
		else
			move = CFrame.new(a[ATTR.RigAxis].Unit * (level * a[ATTR.RigTravel]))
		end
		if level ~= 0 then
			turned += if r.turns then 1 else 0
			slid += if r.turns then 0 else 1
		end
		for _, d in partsOf(rig) do
			if not nearCF(s[d], at * move * templateRel(d)) then
				table.insert(off, d.Name)
			end
		end
	end
	for name, doorName in strutDoor do
		local d = m.FindFirstChild(mdl, name, true)
		local a = m.FindFirstChild(mdl, doorName).__attr
		local f, t, hp = d.__attr[ATTR.StrutFrom], d.__attr[ATTR.StrutTo], a[ATTR.RigPoint]
		local ax = a[ATTR.RigAxis].Unit
		local deg = c.levels.doorOpen * a[ATTR.RigOpenDeg]
		local tx, ty, tz = SkyCarRig.turn(hp.X, hp.Y, hp.Z, ax.X, ax.Y, ax.Z, deg, t.X, t.Y, t.Z)
		local cx, cy, cz = SkyCarRig.span(f.X, f.Y, f.Z, tx, ty, tz)
		if not at:ToObjectSpace(s[d]).Position:FuzzyEq(Vector3.new(cx, cy, cz), 1e-6) then
			table.insert(off, name)
		end
	end
	return off, turned, slid
end
local posedBad, turnedDocked = posedOff(car, model, carRoot)
check(
	#posedBad == 0 and turnedDocked > 0,
	"(k) docked, each rig's C0 is its built C0 times the level's move: "
		.. turnedDocked
		.. " turned rigs off level 0 stand where the runtime's maths puts them, the struts on their spans (bad: "
		.. table.concat(posedBad, ", ")
		.. ")"
)
writes = {}
SkyCarMotion.step(car, clock)
local again = #writes
writes = nil
check(again == 0, "(k) a second step at the same clock writes nothing (" .. again .. " writes)")
SkyCarMotion.destroy(car)

-- a car in flight, tracked at its departure and stepped to its flight's middle: Root on the flight's pose, the legs
-- slid up and every rig and strut where the runtime's maths puts them
local flying = SkyCarBuild.car(cars, "SkyCarTestFlying", template, rest)
local fromPad = CFrame.lookAt(Vector3.new(0, 600, 0), Vector3.new(0, 600, -1))
local toPad = CFrame.lookAt(Vector3.new(-300, 400, -250), Vector3.new(-299, 400, -250))
for k, v in
	{
		[ATTR.From] = fromPad,
		[ATTR.To] = toPad,
		[ATTR.FromClimb] = Kit.SkyCar.Climb,
		[ATTR.ToClimb] = Kit.SkyCar.Climb,
		[ATTR.Start] = clock,
		[ATTR.RestAt] = fromPad,
		[ATTR.State] = STATE.Flying,
	}
do
	m.SetAttribute(flying.model, k, v)
end
local flyCar = assert(SkyCarMotion.track(flying.model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
local landsAt = assert(SkyCarMotion.arrivesAt(flyCar), "SkyCarMotion.arrivesAt: no flight")
SkyCarMotion.step(flyCar, (clock + landsAt) / 2)
local flyOff, flyTurned, flySlid = posedOff(flyCar, flying.model, flying.root)
check(
	#flyOff == 0
		and flyCar.levels.legsUp > 0
		and flySlid == #P.Legs
		and nearCF(flying.root.CFrame, flyCar.cframe)
		and not flyCar.cframe.Position:FuzzyEq(fromPad.Position, 1),
	string.format(
		"(k) mid-flight, Root on the flight's pose, the %d legs slid up (level %.3f) and %d turned rigs where the "
			.. "runtime's maths puts them (bad: %s)",
		flySlid,
		flyCar.levels.legsUp,
		flyTurned,
		table.concat(flyOff, ", ")
	)
)
SkyCarMotion.destroy(flyCar)

-- a car whose Door2 joint is gone: warned, and Door2 stays put
local lone = SkyCarBuild.car(cars, "SkyCarTestLone", template, rest)
local loneJoints = m.FindFirstChild(lone.model, JOINT.Folder)
local door2 = P.Doors[2].name
local gone = m.FindFirstChild(loneJoints, SkyCarNames.joint(door2))
gone.Parent = nil
m.SetAttribute(lone.model, ATTR.RestAt, restAt)
m.SetAttribute(lone.model, ATTR.State, STATE.Docked)
local before = #warned
local loneCar = assert(SkyCarMotion.track(lone.model, Kit.SkyCar, lights, clock), "SkyCarMotion.track: no car")
writes = {}
SkyCarMotion.step(loneCar, clock)
local touched = false
for _, w in writes do
	touched = touched or w.o == gone
end
writes = nil
local said = #warned > before and string.find(warned[#warned], SkyCarNames.joint(door2), 1, true) ~= nil
check(
	said
		and not touched
		and #loneCar.doors == #P.Doors - 1
		and nearCF(gone.__props.C0, CFrame.new(m.FindFirstChild(lone.model, door2).__attr[ATTR.RigPoint])),
	"(k) a car without its " .. SkyCarNames.joint(door2) .. " is warned and its " .. door2 .. " stays put"
)
SkyCarMotion.destroy(loneCar)

-- ---------------------------------------------------------------- (l) the mass, the modes and the pilot
do
	local MODE, PILOTED = SkyCarBuild.Mode, ATTR.Piloted
	local hullOf = {}
	for _, d in SkyCarBuild.hull(model) do
		hullOf[d] = true
	end
	hullOf[carRoot] = true
	local massBad, hullMass = {}, 0
	for _, d in carParts do
		if hullOf[d] then
			hullMass += d.Mass
		end
		if d.Massless == (hullOf[d] == true) then
			table.insert(massBad, d.Name)
		end
	end
	local carMass = Kit.SkyCar.Piloted.Mass
	check(
		#massBad == 0 and math.abs(hullMass - carMass) < 1e-6 * carMass,
		string.format(
			"(l) the hull and Root carry the car's whole mass, %.3f of Kit.SkyCar.Piloted.Mass %.3f, and every other "
				.. "part is Massless (bad: %s)",
			hullMass,
			carMass,
			table.concat(massBad, ", ")
		)
	)
	-- Root outranks every part for the assembly's root: the engine's ceiling, above every other part's (default 0)
	local priorityOk = carRoot.__props.RootPriority == 127
	for _, d in carParts do
		priorityOk = priorityOk and (d == carRoot or (d.__props.RootPriority or 0) < carRoot.__props.RootPriority)
	end
	check(priorityOk, "(l) Root's RootPriority is the engine's ceiling, 127, above every other part's")

	-- a car assembled Piloted: nothing anchored, the same mass
	local piloted = m.Clone(template)
	local pRoot = m.FindFirstChild(piloted, P.Root, true)
	SkyCarBuild.assemble(piloted, pRoot, MODE.Piloted)
	local pAnchored, pMass = {}, 0
	for _, d in partsOf(piloted) do
		if d.__props.Anchored ~= false then
			table.insert(pAnchored, d.Name)
		end
		pMass += if d.Massless then 0 else d.Mass
	end
	check(
		#pAnchored == 0 and math.abs(pMass - carMass) < 1e-6 * carMass,
		"(l) assembled Piloted, no part is anchored and the car's mass is the same (anchored: "
			.. table.concat(pAnchored, ", ")
			.. ")"
	)

	-- the built car switched to Piloted and back keeps every part's pose; only Root's anchoring changes
	local function poses()
		local out = {}
		for _, d in carParts do
			out[d] = d.CFrame
		end
		return out
	end
	local function sameAs(before)
		local moved = {}
		for _, d in carParts do
			if not nearCF(d.CFrame, before[d]) then
				table.insert(moved, d.Name)
			end
		end
		return moved
	end
	local function anchoredParts()
		local out = {}
		for _, d in carParts do
			if d.__props.Anchored == true then
				table.insert(out, d)
			end
		end
		return out
	end
	local before = poses()
	carRoot.AssemblyLinearVelocity = Vector3.new(3, 0, 0)
	SkyCarBuild.setMode(built, MODE.Piloted)
	local movedUp, upAnchored = sameAs(before), anchoredParts()
	local still = carRoot.AssemblyLinearVelocity:FuzzyEq(Vector3.zero, 0)
		and carRoot.AssemblyAngularVelocity:FuzzyEq(Vector3.zero, 0)
	check(
		#movedUp == 0 and #upAnchored == 0 and still,
		"(l) setMode Piloted: no part anchored, Root at rest, every part's pose kept (moved: "
			.. table.concat(movedUp, ", ")
			.. ")"
	)

	-- the pilot: the owner set and the Piloted attribute the pilot's UserId, then both back to the server
	local pilot = { UserId = 4242, Name = "Pilot" }
	SkyCarBuild.setPilot(built, pilot)
	local set = owners[#owners]
	local setOk = #owners == 1 and set.part == carRoot and set.player == pilot and model.__attr[PILOTED] == pilot.UserId
	SkyCarBuild.setPilot(built, pilot)
	local again = #owners == 2 and owners[2].player == pilot
	SkyCarBuild.setPilot(built, nil)
	local cleared = owners[#owners].player == nil and model.__attr[PILOTED] == nil
	check(
		setOk and again and cleared,
		"(l) setPilot: Root's network owner the pilot and Piloted its UserId, safe to set again, then nil gives both "
			.. "back to the server"
	)

	-- back to Anchored while piloted: the server takes the car back first, then Root alone anchored, the pose kept
	SkyCarBuild.setPilot(built, pilot)
	local calls = #owners
	SkyCarBuild.setMode(built, MODE.Anchored)
	local movedDown, downAnchored = sameAs(before), anchoredParts()
	check(
		#movedDown == 0
			and #downAnchored == 1
			and downAnchored[1] == carRoot
			and #owners == calls + 1
			and owners[#owners].player == nil
			and model.__attr[PILOTED] == nil,
		"(l) setMode Anchored: the pilot cleared, only Root anchored, every part's pose kept (moved: "
			.. table.concat(movedDown, ", ")
			.. ")"
	)

	-- an anchored car can't be piloted: warned, no owner set, no Piloted
	local warnedBefore, ownersBefore = #warned, #owners
	SkyCarBuild.setPilot(built, pilot)
	check(
		#warned == warnedBefore + 1 and #owners == ownersBefore and model.__attr[PILOTED] == nil,
		"(l) setPilot on an anchored car warns and sets no owner and no Piloted"
	)

	-- a rider's mass: Massless while seated, and on leaving exactly the parts it changed get their mass back
	local character = new(MODEL)
	local names = { "Head", "Torso", "Handle" }
	for _, name in names do
		local part = new(CLASS.Part)
		part.Name = name
		part.Parent = character
	end
	local handle = m.FindFirstChild(character, "Handle")
	handle.Massless = true
	SkyCarBuild.riderMass(character, true)
	local seatedOk = true
	for _, d in partsOf(character) do
		seatedOk = seatedOk and d.Massless and (d.__attr[ATTR.RiderMassless] == true) == (d ~= handle)
	end
	SkyCarBuild.riderMass(character, false)
	local leftOk = true
	for _, d in partsOf(character) do
		leftOk = leftOk and d.Massless == (d == handle) and d.__attr[ATTR.RiderMassless] == nil
	end
	check(
		seatedOk and leftOk,
		"(l) riderMass: a seated rider's parts Massless and marked, and on leaving only the marked parts massive again"
	)
end
