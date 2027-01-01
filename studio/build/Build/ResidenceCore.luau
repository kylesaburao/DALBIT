--!strict
-- A01 in upper GUST metres. build(parent) makes parent.LiftLobby in
-- construction space. House plate +y follows +U, +x follows -V. Keep
-- the six car wells open behind the landing leaves. LiftBanks finds
-- their model on installation, tags the leaves and fits the controls.
-- buildPortals(stage) builds only the two automatic end doors in the
-- same construction frame. The pocket linings and tracks stay in CoreShell.
local N = require("./ResidenceNative")
local Walls = require("./Walls")
local Motion = require("./ResidenceDoorsPlan")
local Door = require("../ResidenceDoor")

local Kit, P, L = N.Kit, N.P, N.Plan
local C, S = L.Core, N.MetresPerStud
local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish
local DECOR = table.freeze({ decor = true })
local HANDS = table.freeze({ -1, 1 })
local Core = {
	portals = "SlidingPortals",
	stile = "PortalStile",
	leaf = "PortalLeaf",
}

-- The portal section sets the depth of the outer oak skin. Carry the
-- vertical rhythm past the balcony, breaking only over the sliding leaves.
local SKIN = C.halfU - C.portalLeafOuterU
local U, V = C.halfU - SKIN, C.halfV - SKIN
local GAP = D.SEAM_W * S / 2
local POCKET = C.portalHalfV * 2
local RAIL = (C.portalTop + C.corridorTop) / 2
local FACE = C.corridorHalfV
local BACK = FACE + Plan.LOBBY_WALL * S
local HEAD = L.Arrival + Plan.LIFT_DOOR_H * S
local HALF_DOOR = Plan.LIFT_DOOR * S / 2
local FRAME = D.LIFT_FRAME_W * S
local OAK = "OakStrip"
local FOOT = "PocketFoot"

local function cladding(shell: Instance, hand: number)
	-- Long faces return over the end boards. The dark substrate shows
	-- through the open joints while the corner itself remains closed.
	local count = math.round(2 * C.halfU / C.stripPitch)
	for i = 1, count do
		local a = (i - 1) * C.stripPitch - C.halfU
		local left = if i == 1 then a else a + GAP / 2
		local right = if i == count then C.halfU else a + C.stripPitch - GAP / 2
		N.box(shell, OAK, left, hand * V, C.stripBottom, right, hand * C.halfV, C.stripTop, P.Oak, DECOR)
	end
	local function endBoard(a: number, b: number, bottom: number, top: number)
		N.box(shell, OAK, hand * U, a, bottom, hand * C.halfU, b, top, P.Oak, DECOR)
	end
	local courses = math.round(C.halfV / C.stripPitch)
	for _, side in HANDS do
		for i = 1, courses do
			local start = (i - 1) * C.stripPitch
			local a = side * (start + GAP / 2)
			local b = side * (if i == courses then V else start + C.stripPitch - GAP / 2)
			if start < POCKET then
				endBoard(a, b, C.stripBottom, L.Ring.bottom)
				endBoard(a, b, C.corridorTop, C.stripTop)
			else
				endBoard(a, b, C.stripBottom, C.stripTop)
			end
		end
	end
end

-- The guide sits inside the bronze header. Leave the pocket's mouth
-- open at the end of each lining for the brass jamb.
local function portal(shell: Instance, hand: number)
	local inner, outer = hand * C.portalLeafInnerU, hand * C.portalLeafOuterU
	local wall = hand * C.portalInnerU
	for _, side in HANDS do
		local edge, stop = side * C.portalHalfV, side * POCKET
		local stile = edge + side * FRAME
		N.box(shell, "PocketReturn", wall, stop, L.Arrival, outer, side * FACE, C.corridorTop, P.Charcoal)
		N.box(shell, "PocketLining", wall, stile, L.Arrival, inner, stop, C.portalTop, P.Oak)
	end
	N.box(shell, "PortalTrack", wall, -POCKET, C.portalTop, outer, POCKET, RAIL, P.Fin)
	N.box(shell, "PortalHead", wall, -POCKET, RAIL, hand * C.halfU, POCKET, C.corridorTop, P.Brass)
	N.box(shell, "Threshold", wall, -POCKET, L.Ring.bottom, hand * C.halfU, POCKET, L.Arrival, P.Stone)
end

-- Reserve the original full stroke and section first. Only the brass
-- noses use the whole guide depth. The relief lives inside both skins.
local CLEAR = Motion.gap
local WIDTH = C.portalHalfV
local MID = (C.portalLeafInnerU + C.portalLeafOuterU) / 2
local DEPTH = (C.portalLeafOuterU - C.portalLeafInnerU) / 2
local BED = DEPTH - SKIN
local LOW, HIGH = L.Arrival + CLEAR, C.portalTop - CLEAR
local BAND = L.Arrival + Plan.COUNTER_Z * S
local LIP = D.WELT_D * S
local END = WIDTH - CLEAR
local TRIM = table.freeze({ decor = true, CastShadow = false })

-- Two oak fields separated by a walnut lock rail. Its ceramic boss
-- seats in a stepped bronze bezel, with the same profile facing the hall.
local function finishFace(model: Model, u: number, side: number, normal: number)
	local function panel(name: string, v0: number, v1: number, lo: number, hi: number, depth: number, finish: N.Finish)
		local seat, front = u + normal * BED, u + normal * (BED + depth)
		N.box(model, name, seat, side * v0, lo, front, side * v1, hi, finish, TRIM)
	end
	local first, last = FRAME + GAP, END - FRAME
	local toe, cap = LOW + 2 * FRAME, HIGH - FRAME
	local rail = C.stripPitch / 2
	local lo, hi = BAND - rail, BAND + rail
	local count = math.round((last - first) / C.stripPitch)
	local pitch = (last - first) / count
	for i = 1, count do
		local a, b = first + (i - 1) * pitch + GAP / 2, first + i * pitch - GAP / 2
		panel(OAK, a, b, toe + GAP, lo - GAP, 2 * LIP, P.Oak)
		panel(OAK, a, b, hi + GAP, cap - GAP, 2 * LIP, P.Oak)
	end
	panel("Heel", last, END, LOW, HIGH, 2 * LIP, P.Walnut)
	panel("Shoe", first, last, LOW, toe, 2 * LIP, P.Fin)
	panel("CapRail", first, last, cap, HIGH, 2 * LIP, P.Walnut)
	panel("CrossRail", first, last, lo + GAP, hi - GAP, LIP, P.Walnut)
	panel("LowerFillet", first, last, lo, lo + GAP, 2 * LIP, P.Brass)
	panel("UpperFillet", first, last, hi - GAP, hi, 2 * LIP, P.Brass)
	local v = side * (first + pitch / 2)
	local function disc(name: string, step: number, radius: number, finish: N.Finish)
		local start = u + normal * (BED + step * LIP)
		N.tube(model, name, start, v, BAND, start + normal * LIP, v, BAND, radius, finish, TRIM)
	end
	disc("Bezel", 1, FRAME, P.Brass)
	disc("Recess", 2, FRAME - GAP, P.Fin)
	disc("Boss", 3, FRAME - 2 * GAP, P.Celadon)
end

local function slidingLeaf(door: Model, sensor: BasePart, hand: number, side: number)
	local m = N.model(door, if side < 0 then "Left" else "Right")
	local u = hand * MID
	local root = N.box(m, Core.leaf, u - BED, side * FRAME, LOW, u + BED, side * END, HIGH, P.Fin, DECOR)
	N.box(m, Core.stile, u - DEPTH, side * CLEAR, LOW, u + DEPTH, side * FRAME, HIGH, P.Brass, DECOR)
	N.box(m, "Seal", u - BED, 0, LOW, u + BED, side * CLEAR, HIGH, P.Charcoal, TRIM)
	for _, normal in HANDS do
		finishFace(m, u, side, normal)
	end
	m.PrimaryPart = root
	m:SetAttribute(Door.Closed, sensor.CFrame:ToObjectSpace(root.CFrame))
	m:SetAttribute(Door.Travel, side * WIDTH / S)
end

-- Continue the oak cladding over the outside of the empty pocket.
-- The inner jamb closes the reveal even when the stile is at the seam.
local function cheek(door: Model, hand: number, side: number)
	local wall, inner = hand * C.portalInnerU, hand * C.portalLeafInnerU
	local edge = side * WIDTH
	N.box(door, "PocketJamb", wall, edge, L.Arrival, inner, edge + side * FRAME, C.portalTop, P.Brass, TRIM)
	local start, finish = hand * (C.portalLeafOuterU + CLEAR), hand * C.halfU
	local count = math.round(WIDTH / C.stripPitch)
	for i = 1, count do
		local a = edge + side * (i - 1) * C.stripPitch
		local b = edge + side * (i * C.stripPitch - GAP / 2)
		N.box(door, OAK, start, if i == 1 then a else a + side * GAP / 2, L.Arrival, finish, b, RAIL, P.Oak, TRIM)
	end
end

function Core.buildPortals(stage: Instance): Model
	assert(
		not stage:IsDescendantOf(game) and not stage:FindFirstChild(Core.portals),
		"ResidenceCore: detached stage required"
	)
	local moving, flush = Kit.chunk(Core.portals)
	local height = C.portalTop - L.Arrival
	for _, hand in HANDS do
		local door = N.model(moving, if hand < 0 then "West" else "East")
		local sensor = N.boxAt(
			door,
			"Sensor",
			hand * MID,
			0,
			L.Arrival + height / 2,
			2 * WIDTH,
			Door.Depth * S,
			height,
			90,
			P.Invisible,
			DECOR
		)
		sensor.CanQuery = false
		door.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		door.PrimaryPart = sensor
		for _, side in HANDS do
			cheek(door, hand, side)
			slidingLeaf(door, sensor, hand, side)
		end
		door:AddTag(Door.Tag)
	end
	return flush(stage)
end

-- The wells start below the cab floors and rise through the arrival
-- ceiling. Each web runs between the exact edges of neighbouring shafts.
local function shafts(shell: Instance, side: number)
	local endV = math.abs(C.bankV[1]) + C.liftHalfV
	local start = -U
	local function web(a: number, b: number)
		N.box(shell, "ShaftWeb", a, side * BACK, L.Ring.bottom, b, side * endV, C.stripTop, P.Charcoal)
	end
	for _, mid in C.bankU do
		web(start, mid - C.liftHalfU)
		start = mid + C.liftHalfU
	end
	web(start, U)
	N.box(shell, "ShaftBack", -U, side * endV, L.Ring.bottom, U, side * V, C.stripTop, P.Charcoal)
	N.box(shell, "ShaftApron", -U, side * FACE, L.Ring.bottom, U, side * BACK, L.Arrival, P.BlackStone)
	N.box(shell, "ShaftLintel", -U, side * FACE, HEAD, U, side * BACK, C.stripTop, F.LiftHeadInfill)
	local a = -U
	for _, mid in C.bankU do
		N.box(shell, "ShaftJamb", a, side * FACE, L.Arrival, mid - HALF_DOOR, side * BACK, HEAD, F.LobbyWall)
		a = mid + HALF_DOOR
	end
	N.box(shell, "EndJamb", a, side * FACE, L.Arrival, U, side * BACK, HEAD, F.LobbyWall)
end

-- Oak-lined returns on the blank ends of each bank. The brass fillet
-- dies into the end wall and the reveals stay clear of the architrave.
local function returns(shell: Instance, side: number)
	local face, surface = side * FACE, side * (FACE - SKIN)
	local first = C.bankU[#C.bankU] + HALF_DOOR + FRAME + SKIN
	local count = math.ceil((C.portalInnerU - first) / C.stripPitch)
	local pitch = (C.portalInnerU - first) / count
	local dado = L.Arrival + C.baseTop
	for _, hand in HANDS do
		local start, stop = hand * first, hand * C.portalInnerU
		N.box(shell, "Dado", start, face, L.Arrival, stop, surface, dado, P.BlackStone)
		N.box(shell, "Fillet", start, face, dado, stop, surface, dado + GAP, P.Brass, DECOR)
		for i = 1, count do
			local a = hand * (first + (i - 1) * pitch + GAP / 2)
			local b = hand * (first + i * pitch - GAP / 2)
			N.box(shell, OAK, a, face, dado + GAP, b, surface, C.corridorTop, P.Oak, DECOR)
		end
	end
end

-- Use the house door generator in local studs, then place its leaves and
-- seam on the same mid-wall plane LiftBanks reads. Leave the wall above
-- each architrave and between cars bare for the house displays and calls.
-- wall is the lobby face at the finished sill. Its local X runs along
-- the opening, out is the sign of its LookVector towards the landing.
function Core.front(shell: Instance, lobby: Instance, wall: CFrame, out: number, opening: number)
	local half = opening / 2
	local t = Plan.LOBBY_WALL / 2
	local face = { axis = "x", a0 = -half, a1 = half, c0 = -t, c1 = t }
	local _, leaves = Walls.door(
		lobby,
		Kit.Lifts.DoorName,
		"closed",
		face,
		-half,
		half,
		-Kit.Y0,
		F.LiftDoorDark,
		{ leaves = 2, h = Plan.LIFT_DOOR_H, seam = Kit.Lifts.Seam }
	)
	local where = wall * CFrame.new(0, 0, out * t)
	for _, leaf in leaves do
		leaf.CFrame = where * leaf.CFrame
	end

	local function point(x: number, h: number): { number }
		local p = wall * Vector3.new(x, h, -out * D.LIFT_FRAME_D / 2)
		return { p.X, -p.Z, p.Y - Kit.Y0 }
	end
	local offset = half + D.LIFT_FRAME_W / 2
	local top = Plan.LIFT_DOOR_H + D.LIFT_FRAME_W / 2
	local path = { point(-offset, 0), point(-offset, top), point(offset, top), point(offset, 0) }
	local normal = wall.LookVector
	Kit.trimRun(
		shell,
		"LiftCasing",
		path,
		{ normal.X, -normal.Z, normal.Y },
		D.LIFT_FRAME_W,
		D.LIFT_FRAME_D,
		P.Brass,
		DECOR
	)
end

-- Stone thresholds meet the ring flush. Recess the two floor lights in
-- channels beside the banks and the ceiling diffusers in a central tray.
local function passage(shell: Instance, fittings: Instance)
	local line = FACE - C.stripPitch
	local floor, soffit = L.Arrival, C.corridorTop
	local seat = floor - SKIN
	local endU = C.portalInnerU
	N.box(shell, "FloorBed", -endU, -FACE, L.Ring.bottom, endU, FACE, seat, P.Charcoal)
	N.box(shell, "ArrivalStone", -endU, -line, seat, endU, line, floor, F.LiftHallFloor)
	for _, side in HANDS do
		local edge = line + GAP
		N.box(fittings, "FloorLight", -endU, side * line, seat, endU, side * edge, floor, P.Glow, DECOR)
		N.box(shell, "StoneBorder", -endU, side * edge, seat, endU, side * FACE, floor, P.BlackStone)
		N.box(shell, "CeilingReturn", -endU, side * C.portalHalfV, soffit, endU, side * FACE, soffit + SKIN, P.Oak)
		N.box(shell, FOOT, side * endU, -FACE, L.Ring.bottom, side * U, -POCKET, floor, P.Charcoal)
		N.box(shell, FOOT, side * endU, POCKET, L.Ring.bottom, side * U, FACE, floor, P.Charcoal)
		N.box(shell, "PocketCap", side * endU, -FACE, soffit, side * U, FACE, soffit + SKIN, P.Charcoal)
	end
	local pace = (C.bankU[2] - C.bankU[1]) / 2
	local count = math.round(2 * endU / pace)
	local step = 2 * endU / count
	local width = C.portalHalfV
	for i = 1, count do
		local a, b = (i - 1) * step - endU, i * step - endU
		N.box(fittings, "Diffuser", a, -width, soffit, b - GAP, width, soffit + SKIN, P.Glow, DECOR)
		N.box(shell, "DiffuserStop", b - GAP, -width, soffit, b, width, soffit + SKIN, P.Fin, DECOR)
	end
	N.box(shell, "CoreSpine", -U, -FACE, soffit + SKIN, U, FACE, C.stripTop, P.Charcoal)
end

function Core.build(parent: Instance)
	local lobby, flush = Kit.chunk(Kit.Residence.Lobby)
	local doors = N.model(lobby, Kit.Residence.Doors)
	local shell = N.model(lobby, "CoreShell")
	local fittings = N.model(lobby, "Diffusers")
	Core.buildPortals(lobby)
	N.box(shell, "Plinth", -C.halfU, -C.halfV, 0, C.halfU, C.halfV, C.baseTop, P.BlackStone)
	N.box(shell, "PlinthReveal", -C.halfU, -C.halfV, C.baseTop, C.halfU, C.halfV, C.stripBottom, P.Fin)
	N.box(shell, "SolidBase", -U, -V, C.stripBottom, U, V, L.Ring.bottom, P.Charcoal)
	N.box(shell, "Crown", -C.halfU, -C.halfV, C.stripTop, C.halfU, C.halfV, L.Ceiling, P.Fin)
	N.box(shell, "Cap", -C.halfU, -C.halfV, L.Ceiling, C.halfU, C.halfV, L.RoofTop, P.Charcoal)
	passage(shell, fittings)
	for _, side in HANDS do
		cladding(shell, side)
		portal(shell, side)
		shafts(shell, side)
		returns(shell, side)
		for _, u in C.bankU do
			Core.front(shell, doors, N.cf(u, side * FACE, L.Arrival), -side, Plan.LIFT_DOOR)
		end
	end
	Kit.structural(shell)
	flush(parent)
end

return table.freeze(Core)
