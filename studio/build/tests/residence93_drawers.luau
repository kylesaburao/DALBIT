--!strict
-- Run the bundle in residence93_suites.luau. Use the shared selection
-- and activation ray against the fitted bedroom, at three body scales.
local Mock = require("../../context/tests/seoul_mock")
local Names = require("../Build/Residence93Names")
local intersects = require("./residence93_views").intersects
local vector = Mock.load("return Vector3.new", "axes", {})
local A = Names.Attr

local function check(suites: Instance, sightSource: string, reach: number)
	local sight = Mock.load(sightSource, "Residence93Sight", { Residence93Names = Names })
	local body, human = Mock.new("Model"), Mock.new("Humanoid")
	human.Parent = body
	body.FindFirstChildOfClass = function(_, class: string)
		assert(class == "Humanoid", class)
		return human
	end
	local raycast = Mock.workspace.Raycast
	local crossings, checks = 0, 0
	for _, seat in suites:GetDescendants() do
		if not seat:IsA("Seat") or seat:GetAttribute(A.Kind) ~= Names.Pose.Sleep then
			continue
		end
		local bed = assert(seat.Parent, seat.Name)
		local candidates = {}
		local pull: BasePart? = nil
		for _, part in bed:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			if part.CanCollide then
				table.insert(candidates, part)
			end
			if part:GetAttribute(A.Kind) == Names.Slide.Drawer then
				if
					pull == nil
					or (pull.Position - seat.Position).Magnitude > (part.Position - seat.Position).Magnitude
				then
					pull = part
				end
			end
		end
		local key = assert(pull, "bedside drawer")
		local link = key:FindFirstChild(Names.Ref.Target)
		assert(link and link:IsA("ObjectValue") and link.Value, "drawer link")
		local drawer = link.Value
		local by = key.CFrame:VectorToWorldSpace(key:GetAttribute(A.Travel) :: Vector3)
		local extra: BasePart? = nil
		Mock.workspace.Raycast = function(
			_,
			origin: Vector3,
			delta: Vector3,
			ray: RaycastParams
		): { Instance: BasePart }?
			local skip = ray.FilterDescendantsInstances
			assert(ray.RespectCanCollide and table.find(skip, drawer) and table.find(skip, body), "ray contract")
			for _, p in candidates do
				if
					not table.find(skip, p)
					and not p:IsDescendantOf(drawer)
					and intersects(p, origin, origin + delta)
				then
					return { Instance = p }
				end
			end
			if extra ~= nil and not table.find(skip, extra) then
				return { Instance = extra }
			end
			return nil
		end
		human.SeatPart, seat.Occupant = seat, human
		for _, scale in { 0.85, 1, 1.1 } do
			local origin = seat.Position + vector(0, seat.Size.Y / 2 + 1.5 * scale, 0)
			for _, phase in { 0, 0.5, 1 } do
				local delta = key.Position + by * phase - origin
				assert(delta.Magnitude <= reach and sight.clear(body, origin, delta, key, drawer), key:GetFullName())
				checks += 1
				if intersects(seat, origin, origin + delta) then
					crossings += 1
					seat.Occupant = nil
					assert(not sight.clear(body, origin, delta, key, drawer), "unoccupied support")
					seat.Occupant = human
					extra = Mock.new("Part")
					assert(not sight.clear(body, origin, delta, key, drawer), "wall beyond support")
					extra = nil
					for _, other in bed:GetChildren() do
						if other:IsA("Seat") and other ~= seat then
							extra = other
							assert(not sight.clear(body, origin, delta, key, drawer), "neighbour blocks")
							extra = nil
						end
					end
				end
			end
		end
		seat.Occupant, human.SeatPart = nil, nil
	end
	Mock.workspace.Raycast = raycast
	assert(checks == 90 and crossings >= 10, "all ten bedsides and low-body seat crossings")
	print("PASS drawer sightlines and occupied support crossings", checks, crossings)
end

return table.freeze({ check = check })
