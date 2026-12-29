--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/data_centre_door.luau kit studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau studio/services/ServerScriptService/DataCentreDoors.server.luau studio/services/ReplicatedStorage/DalbitShared/DataCentreDoorClient.client.luau
-- Run the real controller scripts against an atomic model and a manual clock.
-- Character speed and the response budget below are independent test inputs.
local kitSrc, frameSrc, onFrameSrc, serverSrc, clientSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Plan = require("../../../../build/Build/DataCentreLayout")
local Layout = require("../../../../build/Build/DataCentrePartitionLayout")
local Crossings = require("../../../../build/Build/DataCentrePartitionCrossings")
local Deck = require("../../../../build/Build/DataCentreDeckLayout")
local Rooms = require("../../../../build/Build/DataCentreKitRooms")
local Ops = require("../../../../build/Build/DataCentreKitOperations")
local Suspension = require("../../../../build/Build/DataCentreKitSuspension")
local BuildNames = require("../BuildNames")
local Door = require("../DataCentreDoor")
local Scope = require("../Scope")
local Kit = Mock.kit(kitSrc)
local Names = BuildNames.OperationsDoor
local A, N = Names.Attr, Names.Name
local Frame = Mock.load(frameSrc, "BuildingFrame", {})
local OnFrame = Mock.load(onFrameSrc, "OnFrame", {
	["../Kit"] = Kit,
	["../BuildNames"] = BuildNames,
	["../BuildingFrame"] = Frame,
})
local CF = Mock.load("return CFrame", "frame", {})
local walk = 16 -- Roblox character default in studs per second
local speed = walk * Kit.Player.SprintScale
local scale = Kit.DataCentre.MetresPerStud
local now = 1800000000
local function close(a: number, b: number)
	assert(math.abs(a - b) < 1e-5, `unexpected stroke or angle {a} vs {b}`)
end

for _, width in { Plan.gallery.portal, Plan.gallery.north_portal } do
	local clear = width / scale
	local travel, radius = clear / 2 + 0.1, 0.24 -- mechanism fixture dimensions in studs
	local state = Door.new(now)
	local closed = Door.step(state, now, false)
	local closing = Door.read(closed, now)
	assert(closing ~= nil and closing < 0, "initial closing")
	for _, side in { -1, 1 } do
		assert(Door.inside(side * (clear / 2 + travel), 3, -side, clear, travel, speed), "occupied pocket")
		assert(not Door.inside(0, 3 - Plan.walkwayLevels.top / scale, 0, clear, travel, speed), "machine floor")
		assert(not Door.inside(clear * 3, 3, 0, clear, travel, speed), "remote aisle")
		local start = 24
		local lead = Door.lead(side * start, -side * walk, speed)
		assert(Door.inside(side * clear / 2, 3, side * start, clear, travel, lead), "sprint advance")
		assert(Door.lead(side * start, side * speed, speed) == 0, "departing root")
		-- Approach after the last scan. Allow a quarter second of transport.
		local t = now + 2
		local s = Door.new(t - 2)
		Door.step(s, t - 2, false)
		local open = Door.read(Door.step(s, t + Door.Scan + 0.25, true), t + Door.Scan + 0.25)
		assert(open ~= nil and open > 0, "sprint turn")
		local clearance = Door.stroke(open, t + (start - 1.5) / speed, travel, radius, false)
		close(clearance, 0)
	end
	local halfTime = now + (math.abs(closing) - now) / 2
	local dx, turn = Door.stroke(closing, halfTime, travel, radius, false)
	close(dx, travel / 2)
	close(turn * radius, -dx)
	local changed = Door.step(state, halfTime, true)
	local opening = Door.read(changed, halfTime)
	assert(opening ~= nil and opening > 0, "reopening")
	close(Door.stroke(opening, halfTime, travel, radius, false), dx)
	close(Door.stroke(closing, halfTime, travel, radius, true), 0)
	close(Door.stroke(opening, halfTime + 1, travel, radius, false), 0)
	assert(
		Door.read(changed, now + 10) == nil and Door.read("invalid", now) == nil and Door.read(nil, now) == nil,
		"expired token"
	)
	close(Door.stroke(nil, now, travel, radius, false), 0)
end
print("PASS sprint lead, reversal, belt travel and fail-open tokens")

-- Independent approach fixtures in portal coordinates. A diagonal run
-- starts on the transverse link, outside the edge of the straight walk.
local aperture = 2 * Layout.HalfClear / scale
-- Reference measurements from Portal.blend, independent of the builder.
local overrun, pitch = 0.008 / scale, 0.035 / scale
local pocket = { clear = aperture, travel = aperture / 2 + overrun, enclosed = true, single = false }
local storey = Plan.walkwayLevels.top / scale
local crossX, crossZ = 2.5 / scale, 5.5 / scale
local distance = math.sqrt(crossX ^ 2 + crossZ ^ 2)
local across, toward = speed * crossX / distance, speed * crossZ / distance
for _, side in { -1, 1 } do
	local z, vz = side * crossZ, -side * toward
	assert(Door.approach(pocket, crossX, 3, z, -across, vz, speed), "diagonal misses the lead")
	assert(not Door.approach(pocket, crossX, 3, z, across, vz, speed), "diagonal misses the opening")
	assert(not Door.approach(pocket, crossX, 3, z, 0, vz, speed), "passing beside a pocket")
	assert(not Door.approach(pocket, 0, 3 + side * storey, z, 0, vz, speed), "other floor")
	assert(Door.approach(pocket, side * aperture / 2, 3, 0, 0, 0, speed), "occupied jamb")
end
print("PASS enclosed aperture, diagonal link, covered pockets and floor isolation")

-- The nearest seats to each end are the boundary cases. Use a conservative
-- lane inset to allow for sliding hardware inside the glass line.
local dispatchX = Plan.gallery.passage / 2 + Rooms.ChairDepth / 2 + Ops.BackDepth
local lastDesk = (Rooms.DeskCount - 1) * Rooms.DispatchPitch / 2 + Rooms.DispatchSeat
local lastCouch = Rooms.SetteeOffset + Rooms.SetteeWidth / 2
for _, seat in { { dispatchX, lastDesk }, { Rooms.SetteeX, lastCouch } } do
	local z = (Suspension.GlassEnd - Suspension.PortalDepth - seat[2]) / scale
	local width = Plan.gallery.north_portal / scale
	assert(
		not Door.inside(seat[1] / scale, 3, z, width, width / 2, Door.lead(z, 0, speed)),
		"stationary seat holds door"
	)
end

local function signal()
	local set: { [() -> ()]: boolean } = {}
	return {
		Connect = function(_, fn)
			set[fn] = true
			return {
				Disconnect = function()
					set[fn] = nil
				end,
			}
		end,
		fire = function(_, ...)
			for fn in set do
				(fn :: (...unknown) -> ())(...)
			end
		end,
		idle = function()
			return next(set) == nil
		end,
	}
end
local function timer()
	local cb: (() -> ())? = nil
	local due = 0
	return {
		delay = function(dt: number, f: () -> ())
			assert(cb == nil, "duplicate pending task")
			cb = f
			due = now + dt
			return f
		end,
		cancel = function(f)
			assert(cb == f, "cancelled wrong task")
			cb = nil
		end,
		step = function()
			local f = cb
			if f ~= nil and due <= now then
				cb = nil
				f()
			end
		end,
		idle = function()
			return cb == nil
		end,
	}
end
local function model(name: string, pivot: CFrame, parent: Instance)
	local m = Mock.new("Model")
	m.Name, m.Parent, m.WorldPivot = name, parent, pivot
	m.PrimaryPart = Mock.new("Part")
	m.PrimaryPart.Parent = m
	m.PrimaryPart.CFrame = pivot
	m.GetPivot = function()
		return m.WorldPivot
	end
	m.PivotTo = function(_, cf)
		m.WorldPivot = cf
	end
	return m
end
local root = Mock.new("Folder")
local portal = model(N.SouthPortal, CF.new(5, 3, 8) * Kit.yaw(30), root)
local clear = Plan.gallery.portal / scale
local travel, radius = clear / 2 + 0.1, 0.24
portal:SetAttribute(A.Clear, clear)
portal:SetAttribute(A.Travel, travel)
portal:SetAttribute(A.Radius, radius)
local function attach(name: string, x: number, y: number)
	local cf = CF.new(x, y, 0)
	local m = model(name, portal.WorldPivot * cf, portal)
	m:SetAttribute(A.Open, cf)
	return m
end
local left, right = attach(N.Left, -travel, 0), attach(N.Right, travel, 0)
local drive, idler = attach(N.LeftPulley, -clear, 9), attach(N.RightPulley, clear, 9)
local before = portal.WorldPivot
OnFrame.set(root, Kit.Building, Kit.Y0)
assert(portal.WorldPivot ~= before, "fixture did not move")
for _, key in { A.Open, A.Radius, A.Clear, A.Travel, A.Enclosed, A.Single, A.Stair, A.Rise, A.TurnDepth } do
	assert(table.find(OnFrame.PLACELESS, key) and OnFrame.kind(key) == nil, "portal-relative value carried twice")
end
local function offset(m): CFrame
	return portal.WorldPivot:ToObjectSpace(m.WorldPivot)
end
for _, part in { left, right, drive, idler } do
	close((part:GetAttribute(A.Open).Position - offset(part).Position).Magnitude, 0)
end
print("PASS rotated and translated Building retains all local poses")

local changed, rendered = signal(), signal()
portal.GetAttributeChangedSignal = function(_, key)
	assert(key == A.Motion, "unexpected subscription")
	return changed
end
local set = portal.SetAttribute
rawset(portal, "SetAttribute", function(_, key, value)
	assert(key == A.Motion, "unexpected write")
	set(portal, key, value)
	changed:fire()
end)
local first, second = Mock.new("Part"), Mock.new("Part")
local players = { { Character = { PrimaryPart = first } }, { Character = { PrimaryPart = second } } }
local function stand(part, x: number, z: number)
	part.CFrame = portal.WorldPivot * CF.new(x, 3, z)
	part.AssemblyLinearVelocity = Kit.world(0, 0, 0)
end
stand(first, 0, 100)
stand(second, 0, -100)
root.GetServerTimeNow = function()
	return now
end
local function run(src: string, initial: boolean)
	local added, removed, dead, clock = signal(), signal(), signal(), timer()
	local storage = {
		WaitForChild = function(_, name)
			return if name == "DalbitShared"
				then {
					WaitForChild = function(_, key)
						return key
					end,
				}
				else nil
		end,
	}
	local services = {
		ReplicatedStorage = storage,
		ServerStorage = { DalbitBuild = { Kit = "Kit" } },
		StarterPlayer = { CharacterWalkSpeed = walk },
		Players = {
			LocalPlayer = players[1],
			GetPlayers = function()
				return players
			end,
		},
		RunService = { RenderStepped = rendered },
		CollectionService = {
			GetTagged = function(_, tag)
				assert(tag == Names.Tag, "wrong tag")
				return if initial then { portal } else {}
			end,
			GetInstanceAddedSignal = function()
				return added
			end,
			GetInstanceRemovedSignal = function()
				return removed
			end,
		},
	}
	local prelude = [[
		local env=require("./Fixture")
		local game,workspace,task,script=env.game,env.root,env.clock,env.script
	]]
	Mock.load(prelude .. src, "door runtime", {
		Fixture = {
			game = {
				GetService = function(_, k)
					return services[k]
				end,
			},
			root = root,
			clock = clock,
			script = { Destroying = dead },
		},
		BuildNames = BuildNames,
		Kit = Kit,
		Scope = Scope,
		DataCentreDoor = Door,
	})
	return { clock = clock, added = added, removed = removed, dead = dead }
end
local observer = run(clientSrc, true)
assert(rendered.idle() and observer.clock.idle(), "idle without server")
local server = run(serverSrc, false)
assert(server.clock.idle(), "empty registry")
server.added:fire(portal)
local dt = Door.Scan + 0.001
local function tick(n: number)
	for _ = 1, n do
		now += dt
		server.clock.step()
		observer.clock.step()
		rendered:fire()
	end
end
local function pose(dx: number)
	close(offset(left).Position.X, -travel + dx)
	if right.Parent ~= nil then
		close(offset(right).Position.X, travel - dx)
	end
	for _, wheel in { drive, idler } do
		close(offset(wheel).RightVector.Y, math.sin(-dx / radius))
		local strand = if portal:GetAttribute(A.Enclosed) == true then -1 else 1
		close(offset(wheel).UpVector.X, strand * math.sin(dx / radius))
	end
end
tick(12)
pose(travel)
assert(rendered.idle(), "render loop after settle")
stand(first, 0, 14)
first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(0, walk, 0))
tick(4)
local mid = offset(left).Position.X + travel
assert(mid > 0 and mid < travel, "no mid-stroke")
observer.removed:fire(portal)
pose(0)
assert(rendered.idle() and observer.clock.idle() and changed.idle(), "stream-out leak")
observer.added:fire(portal)
pose(mid)
tick(12)
pose(0)
stand(second, 0, -3)
stand(first, 0, 100)
tick(50)
pose(0)
stand(second, 0, -100)
tick(50)
pose(travel)
observer.removed:fire(portal)
stand(first, 0, 0)
observer.added:fire(portal)
pose(0)
tick(50)
pose(0)
stand(first, 0, 100)
tick(50)
pose(travel)
now += 10 -- suppress updates as if the server controller stopped
observer.clock.step()
pose(0)
server.removed:fire(portal)
assert(server.clock.idle() and portal:GetAttribute(A.Motion) == nil, "stale controller")
server.added:fire(portal)
tick(12)
pose(travel)

-- Rebind with covered pockets and the lower belt strand driving the
-- left leaf. Both a server renewal and a late observer must ignore a
-- player crossing the stair landing parallel to the doorway's approach.
server.removed:fire(portal)
observer.removed:fire(portal)
set(portal, A.Enclosed, true)
set(portal, A.Clear, aperture)
travel, radius = pocket.travel, pitch
set(portal, A.Travel, travel)
set(portal, A.Radius, radius)
left:SetAttribute(A.Open, CF.new(-travel, 0, 0))
right:SetAttribute(A.Open, CF.new(travel, 0, 0))
for _, wheel in { drive, idler } do
	wheel:SetAttribute(A.Open, wheel:GetAttribute(A.Open) * Kit.yaw(180))
end
local landing = (Plan.landing[4] - Plan.landing[2]) / scale
stand(first, landing, 1)
first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(0, walk, 0))
server.added:fire(portal)
tick(12)
observer.added:fire(portal)
pose(travel)
tick(12)
pose(travel)

-- A short turn needs enough lead for the local player to see the same
-- mechanism as an observer, including the stroke before reaching a jamb.
local function shortTurn(start: number, z: number, pace: number, pause: number)
	local moving = false
	for i = math.ceil(start / (math.abs(pace) * dt)), 0, -1 do
		stand(first, i * pace * dt, z)
		first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(-pace, 0, 0))
		tick(1)
		local signed = Door.read(portal:GetAttribute(A.Motion), now)
		assert(signed ~= nil, "missing command at the landing")
		local remote = Door.stroke(signed, now, travel, radius, false)
		pose(remote)
		if remote > 0 and remote < travel then
			moving = true
		end
	end
	stand(first, 0, z)
	tick(pause)
	pose(0)
	assert(moving, "no observed opening on approach to turn")
	local forward = -math.sign(z) * speed
	for i = 1, math.ceil(math.abs(z) / (speed * dt)) do
		stand(first, 0, z + forward * i * dt)
		first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(0, -forward, 0))
		tick(1)
		local signed = Door.read(portal:GetAttribute(A.Motion), now)
		assert(signed ~= nil, "missing command at the crossing")
		close(Door.stroke(signed, now, travel, radius, false), 0)
		pose(0)
	end
	stand(first, landing, 1)
	tick(50)
	pose(travel)
end

-- Measured mid-aisle south of the offset lower cassette. The next
-- parallel aisle begins beyond the rack bank and must not activate it.
local lowerZ = 0.945 / scale
local nearRack = 1.35 / scale -- approach along the south edge of the same aisle
local nextAisle = 1.3 / scale
for _, side in { -1, 1 } do
	local x, vx = side * landing, -side * speed
	assert(not Door.approach(pocket, x, 3, -nextAisle, vx, 0, speed), "next aisle")
	assert(not Door.approach(pocket, x, 3 + storey, lowerZ, vx, 0, speed), "walk above")
	assert(not Door.approach(pocket, x, 3, lowerZ, -vx, 0, speed), "departing sideways")
	shortTurn(2 * landing, lowerZ, side * speed, 0)
	shortTurn(2 * landing, nearRack, side * speed, 0)
end
print("PASS lower aisle turns from both sides and adjacent aisle exclusion")

stand(first, crossX, crossZ)
first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(-across, toward, 0))
tick(4)
local diagonal = offset(left).Position.X + travel
assert(diagonal > 0 and diagonal < travel, "diagonal approach did not start opening")
pose(diagonal)
tick(12)
pose(0)
print("PASS enclosed stair exclusion, diagonal opening and reversed pulley pivots")

-- Both principal machine-floor aisles turn east from a west-side branch.
-- Only the ground crossings get this extension, not the walk overhead.
for _, arm in Crossings.runs do
	local lane = if arm == Crossings.south then Plan.primary[1] else Plan.primary[2]
	local depth = (arm.line - lane[1]) / scale
	server.removed:fire(portal)
	set(portal, A.TurnDepth, depth)
	stand(first, 0, -depth - 1)
	server.added:fire(portal)
	tick(12)
	pose(travel)
	local gate = { clear = aperture, travel = travel, enclosed = true, single = false, turnDepth = depth }
	for _, side in { -1, 1 } do
		local x, vx = side * landing, -side * speed
		assert(not Door.approach(gate, x, 3, -depth - 1, vx, 0, speed), "outside west aisle")
		assert(not Door.approach(gate, x, 3 + storey, -arm.line / scale, vx, 0, speed), "walk overhead")
		assert(not Door.approach(gate, x, 3, -arm.line / scale, 0, 0, speed), "standing beside aisle")
		shortTurn(2 * landing, -arm.line / scale, side * walk, 18)
		shortTurn(2 * landing, -depth + 1, side * speed, 0)
	end
end
set(portal, A.TurnDepth, nil)
print("PASS inner rack approaches, both turns and aisle limits")

-- Missing hardware without a matching single-leaf declaration is a
-- partial stream. Stay parked and wait for a complete model.
server.removed:fire(portal)
observer.removed:fire(portal)
right:Destroy()
observer.added:fire(portal)
assert(changed.idle() and rendered.idle() and observer.clock.idle(), "bound an incomplete pair")
pose(0)

-- Full-width blade. The south leaf crosses the full opening and retracts
-- past the jamb. Drive the server through a reversal from the other side.
travel = aperture + overrun
set(portal, A.Travel, travel)
set(portal, A.Single, true)
left:SetAttribute(A.Open, CF.new(-travel, 0, 0))
stand(first, landing, 1)
observer.added:fire(portal)
server.added:fire(portal)
tick(12)
pose(travel)
stand(first, crossX, crossZ)
first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(-across, toward, 0))
tick(4)
local opening = offset(left).Position.X + travel
assert(opening > 0 and opening < travel, "single leaf failed to open")
observer.removed:fire(portal)
pose(0)
observer.added:fire(portal)
pose(opening)
tick(12)
pose(0)
stand(first, 0, 100)
tick(20)
local closing = Door.read(portal:GetAttribute(A.Motion), now)
assert(closing ~= nil and closing < 0 and -closing > now, "single leaf failed to close")
stand(second, crossX, -crossZ)
second.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(-across, -toward, 0))
tick(1)
local reversal = Door.stroke(closing, now, travel, radius, false)
assert(reversal > 0 and reversal < travel, "missed partial stroke")
-- Each command rounds its arrival separately. Compare stroke fractions,
-- then check both pulley angles against the new command's displacement.
local reentry = offset(left).Position.X + travel
close(reentry / travel, reversal / travel)
pose(reentry)
tick(1)
assert(offset(left).Position.X + travel < reversal, "no reversal on re-entry")
tick(12)
pose(0)
stand(second, 0, -100)
tick(50)
pose(travel)
print("PASS single full-width stroke, re-entry, streaming and incomplete pair")

local function singleRun(): Layout.Run
	for _, wall in Layout.runs do
		if Layout.single(wall) then
			return wall
		end
	end
	error("missing single-leaf crossing")
end
local south = singleRun()
local start = (Plan.gallery_origin[2] - Suspension.GlassEnd - south.gates[1].station) / scale
local west = -south.line / scale
local southGate = { clear = aperture, travel = travel, enclosed = true, single = true }
assert(not Door.approach(southGate, landing, 3, west, 0, speed, speed), "stair toward crossing")
assert(not Door.approach(southGate, landing, 3, west, 0, 0, speed), "stair at rest")
assert(not Door.approach(southGate, landing, 3 - storey, west, -speed, 0, speed), "machine aisle")
shortTurn(start, west, walk, 18)
shortTurn(start, west, speed, 0)
for _, edge in { Plan.landing[1], Plan.landing[3] } do
	shortTurn(start, west + edge / scale, speed, 0)
end
print("PASS short turn from Operations, with and without pausing, local and observer")

-- The north-parking blade faces down the east stair. Reconstruct actual
-- tread heights from the two flights, independent of the sensor's slope.
server.removed:fire(portal)
observer.removed:fire(portal)
local flights = Deck.flights(
	Plan.landing,
	Plan.stairs,
	Plan.walkwayLevels.top,
	Kit.Plan.STAIR_RISER * scale,
	Kit.Plan.CLEAR_AISLE * scale
)
local upper, lower = flights[3], flights[4]
local stair = Crossings.stair
local axis, rest = stair.line, stair.gates[1].floor
local lengths =
	Kit.world((axis - upper.finish) / scale, (lower.start - lower.finish) / scale, (lower.start - axis) / scale)
set(portal, A.Stair, lengths)
set(portal, A.Rise, rest / scale)
portal.WorldPivot *= Kit.yaw(-90)
local function stairRoot(u: number, h: number, rate: number)
	first.CFrame = portal.WorldPivot * CF.new(0, 3 + (h - rest) / scale, (axis - u) / scale)
	first.AssemblyLinearVelocity = portal.WorldPivot:VectorToWorldSpace(Kit.world(0, rate, 0))
end
stairRoot(axis, 0, 0)
server.added:fire(portal)
observer.added:fire(portal)
tick(12)
pose(travel)
for _, h in { 0, Plan.walkwayLevels.top } do
	for _, sign in { -1, 1 } do
		stairRoot(axis + sign * scale, h, -sign * speed)
		tick(20)
		pose(travel)
	end
end
local function traverse(u: number, rate: number, pause: boolean?)
	local count = math.ceil((axis - u) / (scale * rate * dt))
	local moving = false
	for i = 0, count do
		local at = u + i * scale * rate * dt
		local f = if at < axis then upper else lower
		local step = math.clamp(math.floor(f.steps * (at - f.start) / (f.finish - f.start)), 0, f.steps)
		stairRoot(at, f.top - (f.top - f.bottom) * step / f.steps, rate)
		if pause and step == math.floor(f.steps / 2) then
			first.AssemblyLinearVelocity = Kit.world(0, 0, 0)
			tick(60)
			pose(0)
			pause = false
		end
		tick(1)
		local signed = Door.read(portal:GetAttribute(A.Motion), now)
		assert(signed ~= nil, "missing stair command")
		local remote = Door.stroke(signed, now, travel, radius, false)
		pose(remote)
		if remote > 0 and remote < travel then
			moving = true
		end
	end
	assert(moving, "stair stroke never observed")
	assert(pause ~= true, "missed the stair pause")
	pose(0)
	stairRoot(axis, rest, 0)
	tick(20)
	pose(0)
	stairRoot(axis, 0, 0)
	tick(50)
	pose(travel)
end
for _, rate in { walk, speed } do
	traverse(lower.finish, -rate)
	traverse(upper.start, rate)
end
traverse(Plan.targets.stair_east[1], -speed)
local slope = rest / (lower.finish - lower.start)
local uphill = speed / math.sqrt(1 + slope ^ 2)
traverse(lower.finish, -uphill, true)
traverse(upper.start, uphill, true)
stairRoot(lower.finish, 0, -speed)
tick(12)
pose(0)
stairRoot(lower.finish + scale, 0, 0)
tick(20)
local returning = Door.read(portal:GetAttribute(A.Motion), now)
assert(returning ~= nil and returning < 0 and -returning > now, "stair not closing after departure")
stairRoot(upper.start, upper.top, walk)
tick(1)
local back = offset(left).Position.X + travel
close(back / travel, Door.stroke(returning, now, travel, radius, false) / travel)
tick(1)
assert(offset(left).Position.X + travel < back, "stair failed to reverse")
tick(12)
pose(0)
stairRoot(axis, 0, 0)
tick(50)
pose(travel)
observer.removed:fire(portal)
stairRoot(axis, rest, 0)
observer.added:fire(portal)
pose(0)
print("PASS stair traversal, hold, reversal, occupied stream-in and floor isolation")
server.dead:fire()
pose(0)
observer.dead:fire()
for _, side in { observer, server } do
	assert(side.clock.idle() and side.added.idle() and side.removed.idle() and side.dead.idle(), "cleanup leak")
end
assert(rendered.idle() and changed.idle(), "door connection leak")
print("PASS both players, opposite approaches, stream-in, expiry and cleanup")
