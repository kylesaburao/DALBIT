--!strict
-- Direct Edit installation of the solid Q01 TV bay. Pass the installed
-- Residence root, BuildingFrame.cframe(Kit.Building, Kit.Y0) and an empty
-- backup outside Workspace. Only the returned function changes the place.
-- The TV mounts separately on the finished upholstery.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShell")
local Doors = require("./ResidenceDoors")
local Plan = require("./ResidenceDoorsPlan")
local Door = require("../ResidenceDoor")
local S, TOL = N.MetresPerStud, N.Kit.Detail.JOINT_TOL

local function child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), `ResidenceGuestWall: missing {parent.Name}.{name}`)
end

local function checkLeaf(portal: Model, sensor: BasePart, index: number, expected: Plan.Leaf)
	local leaf = child(portal, Doors.leafName(index))
	assert(leaf:IsA("Model") and leaf.PrimaryPart ~= nil, "ResidenceGuestWall: missing leaf pivot")
	local closed = leaf:GetAttribute(Door.Closed)
	local travel = leaf:GetAttribute(Door.Travel)
	assert(typeof(closed) == "CFrame" and type(travel) == "number", "ResidenceGuestWall: missing door records")
	local actual = sensor.CFrame:ToObjectSpace(leaf.PrimaryPart.CFrame)
	assert(
		(actual.Position - closed.Position).Magnitude <= TOL
			and math.abs(closed.Position.X - expected.x / S) <= TOL
			and math.abs(closed.Position.Z + expected.offset / S) <= TOL
			and math.abs(travel - expected.travel / S) <= TOL,
		`ResidenceGuestWall: unexpected {leaf.Name} pose or stroke`
	)
end

local function mechanism(parent: Instance, frame: CFrame): Model
	local index, opening = Plan.guest()
	local portal = child(parent, Doors.name(index))
	assert(portal:IsA("Model") and portal:HasTag(Door.Tag), "ResidenceGuestWall: expected guest pocket")
	local sensor = assert(portal.PrimaryPart, "ResidenceGuestWall: missing sensor")
	local head = Rooms.doorHead
	local axis = frame * N.cf(opening.u, opening.v, head / 2, math.deg(math.atan2(opening.dv, opening.du)))
	local size = Vector3.new(opening.width / S, head / S, Door.Depth)
	assert(
		sensor.Name == Doors.sensorName
			and sensor.Parent == portal
			and not sensor.CanQuery
			and (sensor.Size - size).Magnitude <= TOL
			and (sensor.Position - axis.Position).Magnitude <= TOL
			and (sensor.CFrame.RightVector - axis.RightVector).Magnitude * size.X <= TOL
			and (sensor.CFrame.UpVector - axis.UpVector).Magnitude * size.Y <= TOL,
		"ResidenceGuestWall: unexpected guest sensor"
	)
	for i, leaf in opening.leaves do
		checkLeaf(portal, sensor, i, leaf)
	end
	local pieces, leaves = 0, 0
	for _, part in portal:GetDescendants() do
		if part:IsA("Model") then
			leaves += 1
		else
			assert(
				part:IsA("BasePart") and part.Anchored and not part.CanCollide and not part.Locked,
				`ResidenceGuestWall: unexpected portal child {part.Name}`
			)
			pieces += 1
		end
	end
	-- Sensor and track, plus each leaf's slot, core and five trims per side.
	assert(leaves == #opening.leaves and pieces == 2 + leaves * (2 + 2 * 5), "ResidenceGuestWall: pocket inventory")
	return portal
end

local function prepare(root: Instance, frame: CFrame, backup: Instance): () -> ()
	assert(root.Name == N.Kit.Residence.Root and #backup:GetChildren() == 0, "ResidenceGuestWall: root or backup")
	local portal = mechanism(child(root, "Doors"), frame)
	local partitions = child(child(root, "Shell"), Shell.partitions)
	local lining = child(child(child(root, "Detail"), "Walls"), Rooms.byId.Q01.id)
	local install = Shell.guest(partitions, lining, frame, backup)
	return function()
		assert(#backup:GetChildren() == 0 and portal:HasTag(Door.Tag), "ResidenceGuestWall: already installed")
		portal.Parent = backup
		portal:RemoveTag(Door.Tag)
		install()
	end
end

return table.freeze({ prepare = prepare })
