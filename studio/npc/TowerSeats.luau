--!strict
-- A few generated GUST and SkyGate seat volumes lie entirely inside the
-- visible seat board. At registration, expose their own contact faces.
-- Only upright, fixed, invisible Seats on these original mounts qualify.
-- The visible furniture, claims, seat identity and native touch stay intact.
-- Tests in tests/tower_seats.luau use the generated tower rows.
local GUST, SKY = "Gust", "SkyGate"
local GARDEN, TERRACE = "garden_fit-", "terrace-"
local STONE = table.freeze({ ["detail-16-1-0"] = true, ["detail-16-3-0"] = true, ["detail-16-5-0"] = true })
local DECK = table.freeze({
	["2-6-1"] = true,
	["2-6-2"] = true,
	["2-6-4"] = true,
	["3-4-1"] = true,
	["3-4-3"] = true,
	["3-4-4"] = true,
})
-- Studs from each generated contact face to its host surface. The
-- tolerance accommodates the plan's millistud rounding in rotated frames.
local STONE_DEPTH, DECK_DEPTH, EPSILON = 0.08, 0.24, 0.002

type Names = typeof(require(game.ServerStorage.DalbitContext.SeoulNames))
export type Restore = () -> ()

local function source(tower: Instance, name: string): string
	return "towers." .. tower.Name .. "." .. string.gsub(name, "-", ".")
end

local function fixed(seat: Seat): boolean
	if not seat.Anchored or seat.AssemblyRootPart ~= seat or #seat:GetJoints() > 0 then
		return false
	end
	for _, part in seat:GetConnectedParts(true) do
		if part ~= seat then
			return false
		end
	end
	return true
end

local function buried(seat: Seat, cap: Part, expected: number): number?
	local up = cap.CFrame.UpVector
	local half = cap.Size / 2
	-- The stone boards use a rolled local frame. Either way the top is level.
	local rise = if math.abs(up.Y) > 1 - EPSILON
		then half.Y
		elseif math.abs(cap.CFrame.LookVector.Y) > 1 - EPSILON then half.Z
		else nil
	if rise == nil then
		return nil
	end
	local depth = cap.Position.Y + rise - (seat.Position.Y + seat.Size.Y / 2)
	if math.abs(depth - expected) > EPSILON then
		return nil
	end
	local relative = cap.CFrame:ToObjectSpace(seat.CFrame)
	local size = seat.Size / 2
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = relative * Vector3.new(x * size.X, y * size.Y, z * size.Z)
				if
					math.abs(corner.X) > half.X + EPSILON
					or math.abs(corner.Y) > half.Y + EPSILON
					or math.abs(corner.Z) > half.Z + EPSILON
				then
					return nil
				end
			end
		end
	end
	return depth
end

local function expose(root: Instance, seat: Seat, names: Names, clearance: number): Restore?
	if
		root.Name ~= names.Root
		or seat.Transparency ~= 1
		or not seat.CanTouch
		or not seat.CanCollide
		or seat.Occupant ~= nil
		or seat.Disabled
		or seat.CFrame.UpVector.Y < 1 - EPSILON
	then
		return nil
	end
	local group = seat.Parent
	local tower = if group then group.Parent else nil
	local section = if tower then tower.Parent else nil
	if not group or not tower or not section or section.Name ~= names.Models.Towers or section.Parent ~= root then
		return nil
	end
	local id = names.Attr.SourceObjectId
	if seat:GetAttribute(id) ~= source(tower, group.Name) then
		return nil
	end
	local mount: Instance?
	local expected: number?
	if tower.Name == GUST and STONE[group.Name] then
		mount, expected = group, STONE_DEPTH
	elseif tower.Name == SKY and string.sub(group.Name, 1, #GARDEN) == GARDEN then
		local suffix = string.sub(group.Name, #GARDEN + 1)
		if DECK[suffix] then
			mount, expected = tower:FindFirstChild(TERRACE .. suffix), DECK_DEPTH
		end
	end
	if not mount or expected == nil or not fixed(seat) then
		return nil
	end
	local capId = source(tower, mount.Name)
	for _, cap in mount:GetChildren() do
		if
			cap:IsA("Part")
			and cap.Shape == Enum.PartType.Block
			and cap.CanCollide
			and cap.Anchored
			and cap.Transparency == 0
			and cap:GetAttribute(id) == capId
		then
			local depth = buried(seat, cap, expected)
			if depth ~= nil then
				local original = seat.CFrame
				seat.CFrame = original * CFrame.new(0, depth + clearance, 0)
				local installed = seat.CFrame
				return function()
					if seat.CFrame == installed and seat.Occupant == nil and seat.Anchored then
						seat.CFrame = original
					end
				end
			end
		end
	end
	return nil
end

return table.freeze({ expose = expose })
