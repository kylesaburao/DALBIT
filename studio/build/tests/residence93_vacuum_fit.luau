--!strict
-- Run the bundle command in residence93.luau. Check each bridge against
-- the actual solid wall toe and both directions of travel against the
-- furnished apartment. residence93_fit checks the main lanes and turns.
local Drive = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Round = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuumRound")
local Service = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService")
local Floor = require("../Build/ResidenceFloorsPlan")
type Native = typeof(require("../Build/ResidenceNative"))
type Box = { x: number, y: number, w: number, d: number }
local WALLS: { [string]: string } = table.freeze({
	LibraryWalk = "Ink",
	GardenWalk = "SalonTrack",
	SouthGallery = "ArtWall",
	WestWalk = "East01",
})

local function backing(root: Instance, n: Native, slot: Instance)
	local fit = assert(root:FindFirstChild("Fitout"))
	local walls = assert(fit:FindFirstChild("Architecture"))
	local wall = assert(walls:FindFirstChild(WALLS[slot.Name]))
	local bridge = slot:FindFirstChild("Bridge")
	assert(bridge and bridge:IsA("Part"), slot.Name .. " square back")
	local tol = n.Kit.Detail.JOINT_TOL
	for _, toe in wall:GetChildren() do
		if toe.Name ~= "Toe" or not toe:IsA("BasePart") or not toe.CanCollide then
			continue
		end
		local cf = bridge.CFrame:ToObjectSpace(toe.CFrame)
		local pos = cf.Position
		if math.abs(pos.Z) + bridge.Size.Z / 2 > toe.Size.X / 2 then
			continue
		end
		local gap = -pos.X - (bridge.Size.X + toe.Size.Z) / 2
		assert(math.abs(cf.RightVector.X) < 1e-6 and math.abs(gap) < tol, slot.Name .. " back")
		assert(math.abs(pos.Y) + bridge.Size.Y / 2 <= toe.Size.Y / 2 + tol, slot.Name .. " foot")
		print("Vacuum wall, back gap (m)", slot.Name, wall.Name, gap * n.MetresPerStud)
		return
	end
	error(slot.Name .. " missing full-width backing")
end

local function project(frame: CFrame, scale: number, p: BasePart): (Box, number, number)
	local cf = frame:ToObjectSpace(p.CFrame)
	local pos, x, y, z = cf.Position * scale, cf.RightVector, cf.UpVector, cf.LookVector
	local half = p.Size * (scale / 2)
	local function span(a: number, b: number, c: number): number
		return math.abs(a) * half.X + math.abs(b) * half.Y + math.abs(c) * half.Z
	end
	local h = span(x.Y, y.Y, z.Y)
	return { x = pos.X, y = -pos.Z, w = span(x.X, y.X, z.X), d = span(x.Z, y.Z, z.Z) }, pos.Y - h, pos.Y + h
end

local function survey(root: Instance, n: Native, route: Drive.Route): ({ Box }, { Box })
	local scale = n.MetresPerStud
	local tol = n.Kit.Detail.JOINT_TOL * scale
	local frame = n.cf(route.u, route.v, 0, math.deg(route.yaw))
	local structure = assert(root:FindFirstChild(Drive.Frame))
	local floor = assert(structure:FindFirstChild(Drive.Floor))
	local support: { Box } = {}
	for _, p in floor:GetChildren() do
		if p:IsA("Part") and p.CanCollide then
			local b, _, top = project(frame, scale, p)
			if math.abs(top) <= tol then
				table.insert(support, b)
			end
		end
	end
	local dock = route.dock
	local service = assert(root:FindFirstChild(Service.Root))
	local pads = assert(service:FindFirstChild(Drive.Docks))
	local slot = assert(pads:FindFirstChild(route.name))
	backing(root, n, slot)
	local stock: { Box } = {}
	for _, part in slot:GetChildren() do
		assert(part:IsA("BasePart"))
		local box, lo, hi = project(frame, scale, part)
		assert(lo >= Floor.top - tol and hi <= Drive.Height, "charger height")
		table.insert(stock, box)
	end
	local left = math.min(dock.x, dock.entry - Drive.TurnRadius) - Drive.Reach
	local right = math.max(dock.x, dock.entry + Drive.TurnRadius) + Drive.Reach
	local nearby: { Box } = {}
	for _, p in root:GetDescendants() do
		if not p:IsA("BasePart") or (not p.CanCollide and p.Transparency == 1) or p:IsDescendantOf(slot) then
			continue
		end
		local b, lo, hi = project(frame, scale, p)
		if lo >= Drive.Height or hi <= Floor.top + tol or b.x + b.w < left or b.x - b.w > right then
			continue
		end
		if b.y - b.d <= dock.y + Drive.Reach and b.y + b.d >= -Drive.RightExtent then
			for _, shoe in stock do
				local dx = math.abs(shoe.x - b.x) - shoe.w - b.w
				local dy = math.abs(shoe.y - b.y) - shoe.d - b.d
				assert(math.max(dx, dy) >= -tol, route.name .. " overlaps " .. p:GetFullName())
			end
			table.insert(nearby, b)
		end
	end
	return nearby, support
end

-- The routes and the rectangular floor fields share their grid axes.
local function supported(fields: { Box }, s: Drive.State)
	for _, b in fields do
		if math.abs(s.x - b.x) <= b.w and math.abs(s.y - b.y) <= b.d then
			return
		end
	end
	error(`{s.route.name} missing floor at {s.x}, {s.y}`)
end

-- Measure the swept bumper and rotating brush against the furnished
-- approach. Throughout a turn the full radius must clear the furniture.
local function clearance(blocks: { Box }, s: Drive.State, x: number, y: number, yaw: number)
	local function clear(a: number, b: number, radius: number)
		for _, box in blocks do
			local dx = math.max(0, math.min(x, s.x) + a - box.x - box.w, box.x - box.w - math.max(x, s.x) - a)
			local dy = math.max(0, math.min(y, s.y) + b - box.y - box.d, box.y - box.d - math.max(y, s.y) - b)
			assert(dx * dx + dy * dy > radius * radius, s.route.name .. " approach clearance")
		end
	end
	if s.yaw ~= yaw then
		clear(0, 0, Drive.Reach)
	else
		local c, t = math.cos(yaw), math.sin(yaw)
		clear(0, 0, Drive.Body)
		clear(Drive.BrushForward * c - Drive.BrushLeft * t, Drive.BrushForward * t + Drive.BrushLeft * c, Drive.Brush)
	end
end

local function check(root: Instance, n: Native)
	local lanes = math.round((Drive.RightExtent + Drive.HalfWidth - 2 * Drive.Reach) / Drive.Pitch) + 1
	local dt = Drive.Pitch / Drive.Speed / 8
	for i, route in Drive.Routes do
		local blocks, fields = survey(root, n, route)
		local function advance(state: Round.State, now: number)
			local s = state.drive
			local x, y, yaw = s.x, s.y, s.yaw
			assert(Round.step(state, now, dt), route.name .. " " .. state.phase)
			supported(fields, state.drive)
			clearance(blocks, state.drive, x, y, yaw)
		end
		for index = 0, lanes - 1 do
			local state = Round.new(i)
			local base = Service.Cycle * index
			supported(fields, state.drive)
			for tick = 0, math.floor(Service.Quiet / dt) do
				advance(state, base + state.start + dt * tick)
				if state.phase == Round.Phase.Sweep then
					break
				end
			end
			assert(state.phase == Round.Phase.Sweep, "missed pass")
			local pass = table.clone(state.drive)
			pass.x = -pass.direction * route.limit
			local length = 2 * route.limit + math.pi * Drive.Pitch / 2
			for _ = 1, 2 * (math.ceil(length / (Drive.Speed * dt)) + 1) do
				supported(fields, pass)
				Drive.step(pass, dt)
			end
			local budget = Service.Cycle - Service.Quiet - state.recall
			for tick = 0, math.floor(budget / dt) do
				advance(state, base + state.recall + dt * tick)
				if state.phase == Round.Phase.Parked then
					break
				end
			end
			assert(state.phase == Round.Phase.Parked, "missed return")
		end
	end
	print("PASS vacuum floor, charger access and return from every lane", lanes * #Drive.Routes)
end

return table.freeze({ check = check })
