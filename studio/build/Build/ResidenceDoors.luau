--!strict
-- Edit-only pocket doors in the empty Residence.Doors group. The sensor
-- supplies the local frame after placement. The client moves each complete
-- leaf from its authored closed pose along that frame's right vector.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceDoorsPlan")
local Door = require("../ResidenceDoor")
local P, K, SCALE = N.P, N.Kit, N.MetresPerStud
local DECOR = table.freeze({ decor = true })
local SIDES = table.freeze({ -1, 1 })
local SKIN = 2 * Plan.gap
local RAIL = K.Detail.BRASS_LINE * SCALE
local WAIST = K.Plan.COUNTER_Z * SCALE
local PULL = 0.32 -- vertical grip above the waist band
local STILE = 0.14 -- broadest leading edge, on a full-width panel
type Leaf = Plan.Leaf
type Opening = Plan.Opening

-- The walnut stile contains a dark recessed finger pull with a narrow
-- brass lip. The oak fields stand proud on either face. All relief lies
-- within the reserved track even on the thinnest stacking panels.
local function panel(model: Model, o: Opening, leaf: Leaf, yaw: number): BasePart
	local direction = math.sign(leaf.travel)
	local function box(name: string, x: number, z: number, y: number, w: number, d: number, h: number, finish: N.Finish)
		local along, across = leaf.x + direction * x, leaf.offset + z
		local u = o.u + o.du * along - o.dv * across
		local v = o.v + o.dv * along + o.du * across
		return N.boxAt(model, name, u, v, y, w, d, h, yaw, finish, DECOR)
	end
	local bottom, top = Plan.bottom, Plan.top
	local core = leaf.depth - 2 * SKIN
	assert(core > 0, "ResidenceDoors: track too narrow for panel faces")
	local slab = box("Walnut", 0, 0, (bottom + top) / 2, leaf.width, core, top - bottom, P.Walnut)
	local stile = math.min(STILE, leaf.width / 3)
	local margin = stile / 2
	local left = -leaf.width / 2 + (if leaf.leading then stile else margin)
	local right = leaf.width / 2 - margin
	local mid, width = (left + right) / 2, right - left
	for _, side in SIDES do
		local face = side * (core + SKIN) / 2
		local lo, hi = bottom + RAIL, top - RAIL
		box("KickPanel", mid, face, (lo + WAIST) / 2, width, SKIN, WAIST - lo, P.Oak)
		box("Stringing", mid, face, WAIST + SKIN, width, SKIN, 2 * SKIN, P.Brass)
		local upper = WAIST + 2 * SKIN
		box("OakPanel", mid, face, (upper + hi) / 2, width, SKIN, hi - upper, P.Oak)
		if leaf.leading then
			local centre = left - stile / 2
			local span = stile * 2 / 3
			local lip = span / 4
			local grip = WAIST + PULL / 2
			local inset = SKIN / 2
			box("PullWell", centre, side * (core + inset) / 2, grip, span, inset, PULL, P.Fin)
			box("PullLip", centre + (span - lip) / 2, side * (core + 3 * inset) / 2, grip, lip, inset, PULL, P.Brass)
		end
	end
	return slab
end

-- Black reveals run up the receiving jambs and meet the overhead track.
-- A single-wing door keeps its strike jamb in plain oak.
local function reveals(portal: Model, o: Opening, yaw: number)
	local gap = Plan.gap
	local head = Rooms.doorHead
	local depth = 0
	for _, leaf in o.leaves do
		depth = math.max(depth, 2 * math.abs(leaf.offset) + leaf.depth + gap)
	end
	N.boxAt(portal, "Track", o.u, o.v, head - gap / 2, o.width, depth, gap, yaw, P.Fin, DECOR)
	local h = head - gap - Plan.bottom
	for _, leaf in o.leaves do
		if leaf.leading then
			local x = math.sign(leaf.travel) * (o.width - gap) / 2
			N.boxAt(
				portal,
				"Slot",
				o.u + x * o.du,
				o.v + x * o.dv,
				Plan.bottom + h / 2,
				gap,
				depth,
				h,
				yaw,
				P.Black,
				DECOR
			)
		end
	end
end

local SENSOR = "Sensor"
local function name(index: number): string
	return `Pocket{index}`
end

local function leafName(index: number): string
	return `Leaf{index}`
end

local function build(parent: Instance)
	for i, o in Plan.make() do
		local portal, flush = K.chunk(name(if i >= Plan.guestIndex then i + 1 else i))
		local yaw = math.deg(math.atan2(o.dv, o.du))
		local head = Rooms.doorHead
		local sensor =
			N.boxAt(portal, SENSOR, o.u, o.v, head / 2, o.width, Door.Depth * SCALE, head, yaw, P.Invisible, DECOR)
		sensor.CanQuery = false
		portal.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		portal.PrimaryPart = sensor
		reveals(portal, o, yaw)
		for j, leaf in o.leaves do
			local model = N.model(portal, leafName(j))
			local primary = panel(model, o, leaf, yaw)
			model.PrimaryPart = primary
			model:SetAttribute(Door.Closed, sensor.CFrame:ToObjectSpace(primary.CFrame))
			model:SetAttribute(Door.Travel, leaf.travel / SCALE)
		end
		portal:AddTag(Door.Tag)
		flush(parent)
	end
end

return table.freeze({ build = build, name = name, leafName = leafName, sensorName = SENSOR })
