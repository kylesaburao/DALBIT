--!strict
-- A01 in upper GUST metres. build(parent) makes parent.LiftLobby in
-- construction space. House plate +y follows +U, +x follows -V. Keep
-- the six car wells open behind the landing leaves. LiftBanks finds
-- their model on installation, tags the leaves and fits the controls.
local N = require("./ResidenceNative")
local Walls = require("./Walls")

local Kit, P, L = N.Kit, N.P, N.Plan
local C, S = L.Core, N.MetresPerStud
local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish
local DECOR = table.freeze({ decor = true })
local HANDS = table.freeze({ -1, 1 })
local Core = {}

-- The portal section sets the depth of the outer oak skin. Carry the
-- vertical rhythm past the balcony, breaking only over the sliding leaves.
local SKIN = C.halfU - C.portalLeafOuterU
local U, V = C.halfU - SKIN, C.halfV - SKIN
local GAP = D.SEAM_W * S / 2
local POCKET = C.portalHalfV * 2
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

-- Paired sliding panels park in the returns. Each bronze leading edge
-- stops at the clear line. The guide sits inside the bronze header.
local function portal(shell: Instance, moving: Instance, hand: number)
	local inner, outer = hand * C.portalLeafInnerU, hand * C.portalLeafOuterU
	local wall = hand * C.portalInnerU
	for _, side in HANDS do
		local edge, stop = side * C.portalHalfV, side * POCKET
		local stile = edge + side * FRAME
		N.box(moving, "PortalStile", inner, edge, L.Arrival, outer, stile, C.portalTop, P.Brass)
		N.box(moving, "PortalLeaf", inner, stile, L.Arrival, outer, stop, C.portalTop, P.Fin)
		N.box(shell, "PocketReturn", wall, stop, L.Arrival, outer, side * FACE, C.corridorTop, P.Charcoal)
		N.box(shell, "PocketLining", wall, stile, L.Arrival, inner, stop, C.portalTop, P.Oak)
	end
	local rail = (C.portalTop + C.corridorTop) / 2
	N.box(shell, "PortalTrack", wall, -POCKET, C.portalTop, outer, POCKET, rail, P.Fin)
	N.box(shell, "PortalHead", wall, -POCKET, rail, hand * C.halfU, POCKET, C.corridorTop, P.Brass)
	N.box(shell, "Threshold", wall, -POCKET, L.Ring.bottom, hand * C.halfU, POCKET, L.Arrival, P.Stone)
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
	local moving = N.model(lobby, "SlidingPortals")
	N.box(shell, "Plinth", -C.halfU, -C.halfV, 0, C.halfU, C.halfV, C.baseTop, P.BlackStone)
	N.box(shell, "PlinthReveal", -C.halfU, -C.halfV, C.baseTop, C.halfU, C.halfV, C.stripBottom, P.Fin)
	N.box(shell, "SolidBase", -U, -V, C.stripBottom, U, V, L.Ring.bottom, P.Charcoal)
	N.box(shell, "Crown", -C.halfU, -C.halfV, C.stripTop, C.halfU, C.halfV, L.Ceiling, P.Fin)
	N.box(shell, "Cap", -C.halfU, -C.halfV, L.Ceiling, C.halfU, C.halfV, L.RoofTop, P.Charcoal)
	passage(shell, fittings)
	for _, side in HANDS do
		cladding(shell, side)
		portal(shell, moving, side)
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
