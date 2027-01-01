--!strict
-- The installed sound doors own room bounds. The pocket-door client owns
-- motion. Read the real leaf stroke, including holds, reversals and late
-- stream-in. The listening vestibule and its inner door are in series.
local Names = require("./Residence93Names")
local Door = require("./ResidenceDoor")
local Kit = require("./Kit")
local Proximity = require("./ProximityGate")
local Rules = require("./ResidenceMediaRules")
local A = Names.Attr
local OPEN = Kit.Sound.Muffle.Open
local SPILL = OPEN.volume / Kit.Sound.Muffle.Inside.volume
local BEHIND_WALL = 0.08 -- retain only a distant, filtered bed past an ordinary wall

type Portal = {
	sensor: BasePart,
	room: string,
	corner: Vector3,
	half: Vector3,
	leaf: BasePart,
	closed: number,
	travel: number,
}
export type Doors = { [BasePart]: Portal }
local Acoustics = {}

function Acoustics.read(sensor: BasePart): Portal?
	local room, a, b = sensor:GetAttribute(A.Room), sensor:GetAttribute(A.Corner0), sensor:GetAttribute(A.Corner1)
	local portal = sensor.Parent
	if portal == nil or type(room) ~= "string" or typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then
		return nil
	end
	-- All leaves move together through the same fraction of their travel.
	for _, model in portal:GetChildren() do
		if model:IsA("Model") and model.PrimaryPart ~= nil then
			local closed, travel = model:GetAttribute(Door.Closed), model:GetAttribute(Door.Travel)
			if typeof(closed) == "CFrame" and type(travel) == "number" then
				return {
					sensor = sensor,
					room = room,
					corner = (a + b) / 2,
					half = (b - a) / 2, -- build stamps ordered sensor-local corners
					leaf = model.PrimaryPart,
					closed = closed.Position.X,
					travel = travel,
				}
			end
		end
	end
	return nil
end

local function outside(p: Portal, point: Vector3): number
	local pos = p.sensor.CFrame:PointToObjectSpace(point) - p.corner
	local half = p.half
	return Proximity.boxDistance(pos.X, pos.Y, pos.Z, half.X, half.Y, half.Z)
end

local function stroke(p: Portal): number
	local x = p.sensor.CFrame:PointToObjectSpace(p.leaf.Position).X
	return Rules.opening(p.closed, x, p.travel)
end

-- Both sensors have the listening room key. The real sound source is in
-- the main chamber, so the nearer *bounds* identify the inner portal.
local function leak(doors: Doors, room: string, source: Vector3, ear: Vector3): number
	local inner: Portal? = nil
	local outer: Portal? = nil
	for _, p in doors do
		if p.room == room then
			if inner == nil or outside(p, source) < outside(inner, source) then
				outer, inner = inner, p
			else
				outer = p
			end
		end
	end
	if inner == nil then
		return 0
	end
	if outside(inner, ear) == 0 and (Rules.Sealed[room] == 1 or outer ~= nil or outside(inner, source) == 0) then
		return 1
	end
	if outer == nil and Rules.Sealed[room] > 1 then
		return 0
	end
	if outer ~= nil and outside(outer, ear) > 0 then
		return Rules.spill(stroke(inner), stroke(outer), (ear - outer.sensor.Position).Magnitude, OPEN.reach, SPILL)
	end
	return Rules.spill(stroke(inner), nil, (ear - inner.sensor.Position).Magnitude, OPEN.reach, SPILL)
end

function Acoustics.gain(doors: Doors, room: string, part: BasePart, ear: Vector3, rays: RaycastParams): number
	for _, p in doors do
		if p.room ~= room and outside(p, ear) == 0 then
			-- An adjacent gathering cannot spill through the common lining.
			return 0
		end
	end
	if Rules.Sealed[room] ~= nil then
		return leak(doors, room, part.Position, ear)
	end
	local hit = workspace:Raycast(ear, part.Position - ear, rays)
	return if hit ~= nil and hit.Instance ~= part then BEHIND_WALL else 1
end

return table.freeze(Acoustics)
