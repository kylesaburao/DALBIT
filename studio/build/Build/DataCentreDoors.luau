--!strict
-- Both GUST gallery portals are built fully open. The stationary header and
-- guides travel with the building. Each leaf carries its own trucks and clamp.
local N = require("./DataCentreNative")
local Door = require("../BuildNames").OperationsDoor
local Circulation = require("./Circulation")
local D = require("./DataCentreKitDoors")
local S = require("./DataCentreKitSuspension")
local K = require("./DataCentreKitRooms")
local O = require("./DataCentreKitOperations")
local CEILING = require("./DataCentreSuspension").Ceiling
local P, Kit, Plan, SCALE = N.P, N.Kit, N.Plan, N.MetresPerStud
local MID, FLOOR = Plan.gallery_origin[2], Plan.walkwayLevels.top
local BOTH = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local TRIM = table.freeze({ decor = true, CastShadow = false })
local SOFFIT = CEILING - FLOOR
local CAP = D.DriveLift + 0.12
local BELT_BACK = D.DriveCenter - D.BeltDepth / 2
local CARRIER_FACE = D.CarrierBack + D.CarrierDepth
local ROLLER = D.TrackRise + D.RollerRadius
local ARM = ROLLER + 0.025
local LANE = D.Lane
local T = S.PortalDepth

local function frame(m: Model, side: number, clear: number)
	local y = MID + side * S.GlassEnd
	local jamb = S.jamb(side)
	local head = FLOOR + K.Lintel
	local transom = N.boxAt(m, "Transom", 0, y, (CEILING + head) / 2, clear, T, CEILING - head, 0, P.Grate)
	for _, face in BOTH do
		local outside = face == side
		local depth = if outside then T / 2 else D.Hood
		local lift = if outside then (head + CEILING) / 2 else FLOOR + (SOFFIT + CAP) / 2
		local sign = Circulation.sign(
			m,
			"Header",
			"x",
			0,
			0,
			1,
			0,
			clear / SCALE,
			"나래   N A R A E",
			(if outside then 0.26 else 0.11) / SCALE,
			{ plate = P.Hood, color = P.Ceramic, light = Kit.Detail.WORDMARK_LIGHT }
		)
		sign.CFrame = N.cf(0, y + face * (depth + Kit.Detail.SIGN_T * SCALE / 2), lift, if face > 0 then 0 else 180)
	end

	local trim = N.model(m, "EntryLight")
	trim.WorldPivot = CFrame.identity
	local half = (clear + jamb) / (2 * SCALE)
	Kit.trimRun(
		trim,
		"EntryTrim",
		{ { -half, 0, 0 }, { -half, 0, K.Lintel / SCALE }, { half, 0, K.Lintel / SCALE }, { half, 0, 0 } },
		{ 0, 1, 0 },
		0.04 / SCALE,
		0.024 / SCALE,
		P.Glow,
		DECOR
	)
	trim:PivotTo(N.cf(0, y + side * (T + 0.024) / 2, FLOOR))
	for _, s in BOTH do
		local start = clear / 2 + jamb
		N.boxAt(m, "Jamb", s * (start - jamb / 2), y, (FLOOR + CEILING) / 2, jamb, T, CEILING - FLOOR, 0, P.Stainless)
		local plate = y + side * (T / 2 + O.Bead)
		N.boxAt(m, "Strike", s * (start + O.Bead), plate, FLOOR + 1.15, 0.16, 2 * O.Bead, 0.319, 0, P.Grate, TRIM)
		N.boxAt(
			m,
			"SightLine",
			s * (start + O.Bead),
			plate + side * (O.Bead + O.Piping / 2),
			FLOOR + 1.217,
			0.109,
			O.Piping,
			0.023,
			0,
			P.Ceramic,
			TRIM
		)
	end
	return transom
end

local function plane(side: number, depth: number): number
	return MID + side * (S.GlassEnd - depth)
end

-- Hardware stays walk-through even on a late stream or loss of motion.
-- Round stock has the same U,H diameter and spins about its depth axis.
local function hardware(m: Model, side: number)
	return function(
		name: string,
		u: number,
		d: number,
		h: number,
		w: number,
		t: number,
		height: number,
		finish: N.Finish,
		round: boolean?
	)
		local v = plane(side, d)
		local part = N.boxAt(
			m,
			name,
			u,
			v,
			FLOOR + h,
			if round then t else w,
			if round then w else t,
			height,
			if round then 90 else 0,
			finish,
			TRIM
		) :: Part
		if round then
			part.Shape = Enum.PartType.Cylinder
		end
		part.CanQuery = false
		return part
	end
end
type Hardware = (string, number, number, number, number, number, number, N.Finish, boolean?) -> Part

-- The portal and its four moving assemblies have replicated pivots. The relative rest
-- poses remain in portal space when the building is placed on its site.
local function moving(m: Model, root: BasePart, origin: CFrame, u: number, z: number, h: number)
	local pose = CFrame.new(u / SCALE, h / SCALE, z / SCALE)
	root.PivotOffset = root.CFrame:ToObjectSpace(origin * pose)
	m.PrimaryPart = root
	m:SetAttribute(Door.Attr.Open, pose)
end

local function guide(box: Hardware, u: number)
	local t = D.ShoeDepth / 2 + D.GuidePlay
	local h = D.SillGap - D.GuidePlay
	box("Guide", u, LANE, h / 2, D.GuideLength, 2 * (t + O.Bead), h, P.Grate)
	for _, s in BOTH do
		box(
			"GuideCheek",
			u,
			LANE + s * (t + O.Bead / 2),
			h + D.GuideRise / 2,
			D.GuideLength,
			O.Bead,
			D.GuideRise,
			P.Brass
		)
	end
end

local function truck(box: Hardware, u: number)
	local radius = D.RollerRadius
	local d = D.TreadCenter + D.TreadDepth / 2
	local depth = D.CarrierBack + D.CarrierDepth / 2
	box("Roller", u, D.TreadCenter, ROLLER, radius * 2, D.TreadDepth, radius * 2, P.Stainless, true)
	box("Spindle", u, (d + D.CarrierBack) / 2, ROLLER, radius, D.CarrierBack - d, radius, P.Fin, true)
	box("Carrier", u, depth, (K.Lintel + ARM) / 2, D.CarrierWidth, D.CarrierDepth, ARM - K.Lintel, P.Grate)
	box("Hub", u, CARRIER_FACE + O.Bead / 2, ROLLER, radius, O.Bead, radius, P.Brass, true)
end

local function leaf(portal: Model, origin: CFrame, side: number, s: number, run: D.Layout)
	local m = N.model(portal, if s < 0 then Door.Name.Left else Door.Name.Right)
	local box = hardware(m, side)
	local w, stile = run.width, O.LeafStile
	local x = s * (run.travel + w / 2)
	local base, head = D.SillGap + K.Mullion, K.Lintel - K.Mullion
	local mid, high = (base + head) / 2, head - base
	local root = box("TopShoe", x, LANE, head + K.Mullion / 2, w, D.ShoeDepth, K.Mullion, P.Stainless)
	box("BottomShoe", x, LANE, base - K.Mullion / 2, w, D.ShoeDepth, K.Mullion, P.Grate)
	local edge = s * run.travel
	box("Seal", edge + s * D.Seal / 2, LANE, mid, D.Seal, K.Glass, high, P.Black)
	box("MeetingStile", edge + s * (D.Seal + stile / 2), LANE, mid, stile, D.ShoeDepth, high, P.Grate)
	box("TailStile", s * (run.extent - stile / 2), LANE, mid, stile, D.ShoeDepth, high, P.Grate)
	local pane, span = x + s * D.Seal / 2, w - 2 * stile - D.Seal
	box("GlassLeaf", pane, LANE, mid, span, K.Glass, high, P.SmokedBronze)
	local face = (K.Glass + O.Piping) / 2
	box("PushRail", pane, LANE + face, O.PullLift, span, O.Piping, O.LeafRail, P.Brass)
	box("SafetyBand", pane, LANE - face, O.PullLift + 0.145, span, O.Piping, O.LeafRail, P.Ceramic)
	local lead = edge + s * D.TruckInset
	truck(box, lead)
	truck(box, s * (run.extent - D.TruckInset))
	-- The left riser bypasses the lower strand behind it. The two jaws
	-- take opposite runs of the same belt, parting the leaves together.
	local h = D.DriveLift - s * D.PitchRadius
	box(
		"Riser",
		lead,
		D.CarrierBack + D.CarrierDepth / 2,
		(ARM + h) / 2,
		D.CarrierWidth,
		D.CarrierDepth,
		h - ARM,
		P.Stainless
	)
	box("Clamp", lead, (CARRIER_FACE + BELT_BACK) / 2, h, 0.083, BELT_BACK - CARRIER_FACE, 0.038, P.Brass)
	moving(m, root, origin, x, 0, 0)
end

local function pulley(portal: Model, origin: CFrame, side: number, u: number)
	local m = N.model(portal, if u < 0 then Door.Name.LeftPulley else Door.Name.RightPulley)
	local box = hardware(m, side)
	local w = 2 * D.PitchRadius - D.BeltThickness
	local face = D.DriveCenter + D.BeltDepth / 2
	local root = box("Sheave", u, D.DriveCenter, D.DriveLift, w, D.BeltDepth, w, P.Black, true)
	local wheel = w - D.BeltThickness
	box("Pulley", u, face + O.Bead / 2, D.DriveLift, wheel, O.Bead, wheel, P.Stainless, true)
	box("Key", u, face + 1.5 * O.Bead, D.DriveLift + wheel / 8, O.Bead, O.Bead, wheel * 0.6, P.Brass)
	moving(m, root, origin, u, side * (D.DriveCenter - LANE), D.DriveLift)
end

local function drive(box: Hardware, run: D.Layout)
	-- The backplate bears across the transom and jambs. The head casing
	-- ties its projecting ends to the soffit above each parking pocket.
	local width = 2 * run.extent
	local low, back, face = K.Lintel + 0.03, T / 2, D.TrackBack
	local rail = D.TrackRise - 0.028
	box("Backplate", 0, (back + face) / 2, (low + CAP) / 2, width, face - back, CAP - low, P.Grate)
	box("Casing", 0, (back + D.Hood) / 2, (CAP + SOFFIT) / 2, width, D.Hood - back, SOFFIT - CAP, P.Fin)
	box(
		"Track",
		0,
		(face + D.TrackFront) / 2,
		(rail + D.TrackRise) / 2,
		width - 2 * O.Bead,
		D.TrackFront - face,
		D.TrackRise - rail,
		P.Stainless
	)
	local cover = D.Hood - O.Bead
	box("Visor", 0, (face + D.Hood) / 2, CAP - O.Bead / 2, width, D.Hood - face, O.Bead, P.Stainless)
	for _, s in BOTH do
		local axle = s * run.axis
		box(
			"EndCap",
			s * (run.extent - O.Bead / 2),
			(face + cover) / 2,
			(low + CAP - O.Bead) / 2,
			O.Bead,
			cover - face,
			CAP - O.Bead - low,
			P.Fin
		)
		box(
			"Stop",
			s * (run.stop + O.Bead),
			(face + CARRIER_FACE + O.Piping) / 2,
			(low + rail) / 2,
			O.Bead * 2,
			CARRIER_FACE - face + O.Piping,
			rail - low,
			P.Black
		)
		local motor = if s < 0 then 0.078 else 0.041
		box(
			if s < 0 then "Motor" else "Tensioner",
			axle,
			face + motor / 2,
			D.DriveLift,
			0.198,
			motor,
			0.19,
			P.Stainless
		)
		box(
			"Shaft",
			axle,
			(face + motor + BELT_BACK) / 2,
			D.DriveLift,
			0.059,
			BELT_BACK - face - motor,
			0.059,
			P.Grate,
			true
		)
		box(
			"Belt",
			0,
			D.DriveCenter,
			D.DriveLift + s * D.PitchRadius,
			run.axis * 2,
			D.BeltDepth,
			D.BeltThickness,
			P.Black
		)
		guide(box, s * run.guide)
	end
	for _, s in BOTH do
		local h = if s < 0 then SOFFIT - 0.058 else CAP - O.Bead
		local d = if s < 0 then -back else D.Hood
		box("Sensor", 0, d + s * O.Bead, h, 0.256, O.Bead * 2, 0.064, P.Grate)
		box("Lens", 0, d + s * O.Bead * 2.5, h, 0.146, O.Bead, 0.036, P.Black)
	end
end

local Doors = {}
function Doors.build(parent: Model, side: number, clear: number)
	local portal = N.model(parent, if side < 0 then Door.Name.SouthPortal else Door.Name.NorthPortal)
	portal.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local fixed = N.model(portal, "Fixed")
	local transom = frame(fixed, side, clear)
	local run = D.layout(clear)
	drive(hardware(fixed, side), run)
	Kit.structural(fixed)
	local origin = N.cf(0, plane(side, LANE), FLOOR)
	transom.PivotOffset = transom.CFrame:ToObjectSpace(origin)
	portal.PrimaryPart = transom
	for _, s in BOTH do
		leaf(portal, origin, side, s, run)
		pulley(portal, origin, side, s * run.axis)
	end
	portal:SetAttribute(Door.Attr.Travel, run.travel / SCALE)
	portal:SetAttribute(Door.Attr.Clear, clear / SCALE)
	portal:SetAttribute(Door.Attr.Radius, D.PitchRadius / SCALE)
	portal:AddTag(Door.Tag)
end

return table.freeze(Doors)
