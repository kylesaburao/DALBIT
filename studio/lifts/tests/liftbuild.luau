-- Offline build of the lifts (studio/lifts/LiftBuild.luau) on build_mock_test's mock of the Roblox API, with the real Kit
-- and Plan: the six passenger cars, the service car (brief 22 B1) and every landing for the floors 150 and 151 (the
-- mock has no context, so no G or 181), then checks on the service car and runs studio/gates/joints.luau (joints and
-- coplanar faces) on Workspace.DalbitLifts, which the Building's gate never sees. Run from the repo root:
--     python3 studio/lifts/tests/liftbuild.py
-- The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context table and a chunk
-- returning { Lifts, LiftBuild, joints } sources. Prints one line per check, the part counts and the gate's report, and
-- errors when a check or the gate fails.
local ctx, SRC = ...
local env, methods, requireModule, kit = ctx.env, ctx.methods, ctx.requireModule, ctx.kit
local srcs = assert(loadstring(SRC))()
local game = env.game

-- the services LiftBuild reads: CollectionService's AddTag as tags on the mock's instances
local CollectionService = { AddTag = function(_, inst, tag)
	inst.__tags[tag] = true
end }
local services = { GetService = function(_, name)
	if name == "CollectionService" then
		return CollectionService
	end
	return methods.GetService(game, name)
end }
local function load(name: string)
	local f = assert(loadstring(srcs[name], name))
	-- no script: Lifts returns its pure part
	setfenv(f, setmetatable({ script = nil, game = services }, { __index = env }))
	return f()
end
local Lifts = load("Lifts")
local LiftBuild = load("LiftBuild")
local Kit = requireModule(kit.Kit)
local Plan, L, D = Kit.Plan, Kit.Lifts, Kit.Detail
local S = L.Service

local passed, failed = 0, {}
local function check(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- the build, as Lifts.start makes it for these floors
local live = { L.LOWER, L.MAIN }
local doors = Lifts.doors(Plan)
local shafts = {}
for i, door in doors do
	shafts[i] = Lifts.shaft(Plan, door, L)
end
local banks = Lifts.banks(Plan, L, live)
local spec = banks[#banks]
assert(spec.service, "liftbuild: no service bank for 150 and 151")
local serviceDoors, serviceShaft = Lifts.serviceDoors(Plan, L), Lifts.serviceShaft(Plan, L)
local built = LiftBuild.build(env.workspace, live, doors, shafts,
	{ floors = spec.floors, doors = serviceDoors, shaft = serviceShaft })
local folder = built.folder
local car = built.service.car

-- a part's plan box { x0, y0, z0, x1, y1, z1 } (its world axis-aligned bounds)
local function bounds(p): { number }
	local c, s, r = p.CFrame.Position, p.Size, p.CFrame
	local function ext(k: string): number
		return math.abs(r.RightVector[k]) * s.X / 2 + math.abs(r.UpVector[k]) * s.Y / 2
			+ math.abs(r.LookVector[k]) * s.Z / 2
	end
	local ex, ey, ez = ext("X"), ext("Y"), ext("Z")
	return { c.X - ex, -(c.Z + ez), c.Y - ey, c.X + ex, -(c.Z - ez), c.Y + ey }
end
local EPS = 1e-6
local function inside(b: { number }, r: { number }, z0: number, z1: number): boolean
	return b[1] >= r[1] - EPS and b[2] >= r[2] - EPS and b[4] <= r[3] + EPS and b[5] <= r[4] + EPS
		and b[3] >= z0 - EPS and b[6] <= z1 + EPS
end
local function parts(model): { any }
	local out = {}
	for _, p in methods.GetDescendants(model) do
		if ctx.BASEPART[p.ClassName] then
			table.insert(out, p)
		end
	end
	return out
end

local z = L.Floors[L.MAIN].z
local zBase, zRoof = z - L.CarFloorT, z + L.CarH + L.CarCeilingT
local carParts = parts(car.model)
local FITTINGS = { Rack = true, Blanket = true, Lamp = true, Bumper = true, CarPanel = true, Button = true }
local function fitting(name: string): boolean
	for prefix in FITTINGS do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

check("the service car stands in SVC_LIFT less the gap, from its floor slab to its roof", function()
	for _, p in carParts do
		assert(inside(bounds(p), serviceShaft.outer, zBase, zRoof), p.Name .. " outside the car's box")
	end
end)

check("its fittings (rack, blankets, lamp, bumper, panel) stand in the cab, inside its walls", function()
	for _, p in carParts do
		if fitting(p.Name) then
			assert(inside(bounds(p), serviceShaft.inner, z - S.Rib.h, zRoof), p.Name .. " outside the cab")
		end
	end
end)

check("a gate per door wall, each with its stiffeners: tagged, rising DoorH + COPLANAR_SET, at its own floors only", function()
	local up = S.DoorH + D.COPLANAR_SET
	local seen = {}
	for _, p in carParts do
		if p.Name == "CarDoor" or p.Name == "GateRib" then
			assert(p.__tags[L.LeafTag], p.Name .. " not tagged " .. L.LeafTag)
			assert(p:GetAttribute("LiftCar") == S.CarName, p.Name .. ": LiftCar")
			assert(p:GetAttribute("LiftFloor") == nil, p.Name .. ": a car's part carries no LiftFloor")
			local slide = p:GetAttribute("LiftSlide")
			assert(math.abs(slide.X) < EPS and math.abs(slide.Z) < EPS and math.abs(slide.Y - up) < EPS,
				p.Name .. " does not rise DoorH + COPLANAR_SET")
			local b = bounds(p)
			local serves = p:GetAttribute("LiftServes")
			-- the north wall's (y over the cab's inner face) meets 150's landing, the west wall's 151's
			local wall = if b[2] >= serviceShaft.inner[4] - EPS then "north" elseif b[4] <= serviceShaft.inner[1] + EPS
				then "west" else "?"
			assert(serves == (if wall == "north" then L.LOWER elseif wall == "west" then L.MAIN else nil),
				p.Name .. " in the " .. wall .. " wall serves " .. tostring(serves))
			seen[serves .. p.Name] = (seen[serves .. p.Name] or 0) + 1
		end
	end
	for _, key in live do
		assert(seen[key .. "CarDoor"] == 1, "one gate onto " .. key)
		assert(seen[key .. "GateRib"] == S.GateRib.n, S.GateRib.n .. " stiffeners onto " .. key)
	end
	assert(#car.doorways == 2, "a doorway per door wall")
	for _, way in car.doorways do
		assert(#way.leaves == 1 and way.leaves[1].Name == "CarDoor", "a doorway's colliding leaf is its gate")
	end
end)

check("the rack's slots: Service.RackSlots places on the shelves' tops", function()
	assert(#car.slots == S.RackSlots, #car.slots .. " slots")
	for _, slot in car.slots do
		assert(slot.part.Name == "RackShelf" and slot.at.Parent == slot.part, "a slot on its shelf")
		local top = slot.part.CFrame.Position.Y + slot.part.Size.Y / 2
		local p = slot.part.CFrame * CFrame.new(slot.at.Position)
		assert(math.abs(p.Position.Y - top) < EPS, "a slot on its shelf's top face")
	end
end)

check("the car panel: a button per floor of the bank, and open and close", function()
	local n = 0
	for _ in car.buttons.floors do
		n += 1
	end
	assert(n == #spec.floors, n .. " floor buttons")
	assert(car.buttons.open and car.buttons.close, "the door buttons")
end)

check("the service landings: a call panel beside each door, one button (up on 150, down on 151), on the wall's face", function()
	for _, key in live do
		local door, landing = serviceDoors[key], S.Landings[key]
		local panel = built.service.landings[key].panel
		assert(#panel.buttons == 1, key .. ": one way")
		assert(panel.part.__tags[L.CallTag], key .. ": tagged " .. L.CallTag)
		local b = bounds(panel.part)
		local u0, u1 = if door.axis == "x" then b[1] else b[2], if door.axis == "x" then b[4] else b[5]
		local v0, v1 = if door.axis == "x" then b[2] else b[1], if door.axis == "x" then b[5] else b[4]
		local face = door.face + door.inward * landing.clad
		local back = if door.inward > 0 then u0 else u1
		assert(math.abs(back - face) < EPS, key .. ": its back on the wall's face")
		if landing.side > 0 then
			assert(v0 >= door.a1 + landing.trim + S.CallGap - EPS, key .. ": clear of the door's trim")
		else
			assert(v1 <= door.a0 - landing.trim - S.CallGap + EPS, key .. ": clear of the door's trim")
		end
	end
end)

local total = #parts(folder)
local service = #carParts
local landings = 0
for _, key in live do
	landings += #parts(methods.FindFirstChild(folder, S.CarName .. "Landing_" .. key))
end
print(string.format("Lifts: %d parts; the service car %d, its landings %d", total, service, landings))

-- the joints and coplanar gate on the whole lifts folder: shut, then with the service car's gates raised (open, as
-- the clients pose them: LiftSlide on their shut place)
local function gateRun(pose: string)
	local gate = assert(loadstring(srcs.joints, "joints"))
	setfenv(gate, setmetatable({ require = requireModule, _G = { gateRoots = { folder } } }, { __index = env }))
	local report = gate()
	print(report)
	check("joints gate on Workspace.DalbitLifts, " .. pose, function()
		assert(string.find(report, "PASS", 1, true) and not string.find(report, "FAIL", 1, true), "the gate failed")
	end)
end
gateRun("the doors shut")
for _, p in carParts do
	local slide = p:GetAttribute("LiftSlide")
	if slide then
		p.CFrame = p.CFrame + slide
	end
end
gateRun("the service car's gates raised")

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftbuild checks failed: " .. table.concat(failed, "; "))
end
