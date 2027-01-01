--!strict
-- Run the bundle command in residence93.luau. Check each fitted approach
-- against low trim, door panels, planters and loose furniture. The main
-- fit test checks every lane and turn. The charging hardware is checked
-- independently by residence93_vacuum_docks.
local Drive = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuum")
local Round = require("../../services/ReplicatedStorage/DalbitShared/ResidenceVacuumRound")
local Service = require("../../services/ReplicatedStorage/DalbitShared/ResidenceService")
local Floor = require("../Build/ResidenceFloorsPlan")
type Native = typeof(require("../Build/ResidenceNative"))

local function obstacles(root: Instance, n: Native, route: Drive.Route): { Drive.Obstacle }
	local scale = n.MetresPerStud
	local frame = n.cf(route.u, route.v, 0, math.deg(route.yaw))
	local dock = route.dock
	local service = root:FindFirstChild(Service.Root)
	local pads = if service ~= nil then service:FindFirstChild(Drive.Docks) else nil
	local nearby: { Drive.Obstacle } = {}
	for _, p in root:GetDescendants() do
		if not p:IsA("BasePart") or (not p.CanCollide and p.Transparency == 1) or (pads and p:IsDescendantOf(pads)) then
			continue
		end
		local cf = frame:ToObjectSpace(p.CFrame)
		local pos, x, y, z = cf.Position * scale, cf.RightVector, cf.UpVector, cf.LookVector
		local half = p.Size * (scale / 2)
		local function span(a: number, b: number, c: number): number
			return math.abs(a) * half.X + math.abs(b) * half.Y + math.abs(c) * half.Z
		end
		local h = span(x.Y, y.Y, z.Y)
		if pos.Y - h >= Drive.Height or pos.Y + h <= Floor.top + n.Kit.Detail.JOINT_TOL * scale then
			continue
		end
		local w, d = span(x.X, y.X, z.X), span(x.Z, y.Z, z.Z)
		local feed = (dock.y + Drive.RightExtent) * math.abs(math.cos(dock.yaw) / math.sin(dock.yaw))
		if math.abs(pos.X - dock.x) <= w + feed + Drive.Reach and -pos.Z - d <= dock.y + Drive.Reach then
			table.insert(nearby, { x = pos.X, y = -pos.Z, w = w, d = d })
		end
	end
	return nearby
end

local function check(root: Instance, n: Native)
	local lanes = math.round((Drive.RightExtent + Drive.HalfWidth - 2 * Drive.Reach) / Drive.Pitch) + 1
	local dt = Drive.Pitch / Drive.Speed / 8
	for i, route in Drive.Routes do
		local blocks = obstacles(root, n, route)
		for index = 0, lanes - 1 do
			local state = Round.new(i)
			local start = Service.Cycle * index + state.start
			assert(Round.available(state, blocks), route.name .. " dock")
			for tick = 0, math.floor(Service.Quiet / dt) do
				assert(Round.step(state, start + dt * tick, dt, blocks), route.name .. " dock approach")
				if state.phase == Round.Phase.Sweep then
					break
				end
			end
			assert(state.phase == Round.Phase.Sweep, "missed pass")
		end
	end
	print("PASS vacuum charger access from every lane", lanes * #Drive.Routes)
end

return table.freeze({ check = check })
