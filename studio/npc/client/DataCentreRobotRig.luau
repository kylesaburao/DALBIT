--!strict
-- Local shell for a streamed Humanoid. All drawings use metres, +X on the robot's
-- right and -Z forward. The only moving frames are the returned welds.
local M = require("./DataCentreRobotMotion")
local Detail = require("./DataCentreRobotDetail")
local Rig = {}

export type Kit = typeof(require(game:GetService("ReplicatedStorage").DalbitShared.Kit))
type Shop = Detail.Shop
type Swatch = Detail.Swatch
export type Hand = { wrist: Weld, roll: Weld, fingers: { Weld } }
export type Arm = { shoulder: Weld, elbow: Weld, hand: Hand }
export type Leg = { hip: Vector3, ankle: Vector3 }
export type Body = {
	model: Model,
	waist: Weld,
	neck: Weld,
	pan: Weld,
	arm: Arm,
	pelvis: Weld,
	legs: { [number]: Weld },
	boots: { [number]: Weld },
	slopes: { [number]: Vector3 },
	pivots: { [number]: Leg },
	scale: number,
}

local at, size, turn = CFrame.new, Vector3.new, CFrame.Angles
local ROUND = Enum.PartType.Cylinder
local UP = turn(0, 0, math.pi / 2)
local FRONT = turn(0, math.pi / 2, 0)
local DECOR = table.freeze({ decor = true, CastShadow = false })
local SIDES = table.freeze({ -1, 1 })
local HINGE = Vector3.one * M.RootSize
local SHOULDER_Y = M.Shoulder - M.Waist

function Rig.workshop(model: Model, kit: Kit, group: string): Shop
	local scale = kit.DataCentre.MetresPerStud
	local function part(
		parent: BasePart,
		name: string,
		cf: CFrame,
		dims: Vector3,
		finish: Swatch,
		shape: Enum.PartType?
	): (Part, Weld)
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Size = dims / scale
		if shape ~= nil then
			piece.Shape = shape
		end
		kit.finish(piece, finish, DECOR)
		piece.Anchored = false
		piece.Massless = true
		piece.CollisionGroup = group
		piece.CanQuery = false
		local link = Instance.new("Weld")
		link.C0 = cf.Rotation + cf.Position / scale
		link.Part0 = parent
		link.Part1 = piece
		link.Parent = piece
		piece.CFrame = parent.CFrame * link.C0
		piece.Parent = model
		return piece, link
	end
	return { part = part, p = kit.Palette }
end

-- Dark bearings sit proud of the sleeves. The pale race ends in a small
-- bronze axle, visible in profile from the stair.
local function hub(shop: Shop, bone: Part, side: number, width: number, diameter: number)
	local p, part = shop.p, shop.part
	local x = side * width / 2
	part(bone, "Bearing", at(x, 0, 0), size(0.025, diameter, diameter), p.Grate, ROUND)
	part(bone, "Race", at(x + side * 0.015, 0, 0), size(0.01, diameter * 0.79, diameter * 0.79), p.Stainless, ROUND)
	part(bone, "Axle", at(x + side * 0.023, 0, 0), size(0.008, diameter * 0.49, diameter * 0.49), p.Fin, ROUND)
	Detail.hub(shop, bone, side, width, diameter)
end

-- Toe forward on the working side, knees bent over the boots.
local function leg(shop: Shop, anchor: BasePart, side: number): (Weld, Weld, Vector3, Leg)
	local p, part = shop.p, shop.part
	local root, pivot = part(anchor, "LiftDrive", CFrame.identity, HINGE, p.Invisible)
	local boot, lift = part(root, "AnkleSlide", CFrame.identity, HINGE, p.Invisible)
	local collar = 0.008
	local cuff = 0.013
	local heel = 0.106
	local x = side * 0.131
	local z = side * 0.09
	local hip = at(side * 0.104, -0.104, 0)
	local knee = at(x, 0.535 - M.Waist, z / 2 - 0.096)
	local ankle = at(x, 0.141 - M.Waist, z)
	local shin = knee.Position - ankle.Position
	local slope = shin / shin.Y
	local travel = slope.Magnitude * M.Lift
	local function link(a: CFrame, b: CFrame, width: number, centerY: number, ratio: number, inset: number)
		local delta = b.Position - a.Position
		local axis = CFrame.lookAt((a.Position + b.Position) / 2, b.Position, Vector3.new(0, 0, -1))
			* turn(math.pi / 2, 0, 0)
		local length = delta.Magnitude
		part(root, "Ram", axis * at(0, inset / 2, 0) * UP, size(length - inset, 0.085, 0.085), p.Grate, ROUND)
		local core = width * Detail.Core
		local endY = centerY + length * ratio / 2
		part(root, "Barrel", axis * at(0, centerY, 0) * UP, size(length * ratio, core, core), p.Grate, ROUND)
		part(
			root,
			"Collar",
			axis * at(0, endY + cuff / 2, 0) * UP,
			size(cuff, width + collar, width + collar),
			p.Fin,
			ROUND
		)
		part(root, "Piston", axis * at(0, endY + cuff + 0.026, 0) * UP, size(0.052, 0.098, 0.098), p.Stainless, ROUND)
		Detail.link(shop, root, axis, length, width, side, centerY, ratio)
	end
	link(hip, knee, 0.156, Detail.BarrelY, Detail.BarrelRatio, 0)
	link(knee, ankle, 0.132, Detail.ShinY, Detail.ShinRatio, travel + heel / 2)
	local joint = part(root, "Knee", knee, size(0.142, 0.148, 0.148), p.Hood, ROUND)
	hub(shop, joint, side, 0.142, 0.135)
	local socket = part(root, "Hip", hip, size(0.108, 0.172, 0.172), p.Grate, ROUND)
	hub(shop, socket, side, 0.108, 0.128)
	local slide = CFrame.lookAt(ankle.Position, knee.Position, Vector3.new(0, 0, -1)) * FRONT
	part(
		boot,
		"Slider",
		slide * at(travel + heel / 4, 0, 0),
		size(travel * 2 + heel / 2, 0.058, 0.058),
		p.Stainless,
		ROUND
	)
	part(boot, "HeelPivot", ankle, size(0.122, heel, heel), p.Fin, ROUND)
	local foot = at(x, -M.Waist, z) * turn(0, -side * math.rad(7), 0)
	part(boot, "Tread", foot * at(0, 0.02, -0.053), size(0.157, 0.04, 0.302), p.Hood)
	part(boot, "Heel", foot * at(0, 0.08, 0.033), size(0.141, 0.094, 0.118), p.Grate)
	part(boot, "Instep", foot * at(0, 0.078, -0.072) * turn(-0.22, 0, 0), size(0.146, 0.079, 0.193), p.Ceramic)
	part(boot, "Toe", foot * at(0, 0.048, -0.167), size(0.15, 0.068, 0.076), p.Fin, ROUND)
	Detail.foot(shop, boot, foot, side)
	return pivot, lift, slope, { hip = hip.Position, ankle = ankle.Position }
end

local function shell(shop: Shop, waist: Part)
	local p, part = shop.p, shop.part
	part(waist, "Spindle", at(0, -0.019, 0) * UP, size(0.044, 0.098, 0.098), p.Stainless, ROUND)
	part(waist, "Turntable", at(0, 0.011, 0) * UP, size(0.044, 0.196, 0.196), p.Hood, ROUND)
	part(waist, "WaistRing", at(0, 0.035, 0) * UP, size(0.018, 0.208, 0.208), p.Brass, ROUND)
	part(waist, "Core", at(0, 0.16, 0), size(0.211, 0.232, 0.158), p.Grate)
	part(waist, "Yoke", at(0, SHOULDER_Y, 0), size(0.446, 0.113, 0.113), p.Hood, ROUND)
	part(waist, "Thorax", at(0, 0.299, 0), size(0.296, 0.221, 0.199), p.Fin)
	for _, side in SIDES do
		local flank = at(side * 0.082, 0.266, -0.044) * turn(0, -side * 0.16, -side * 0.17)
		part(waist, "Rib", flank, size(0.121, 0.252, Detail.RibDepth), p.Ceramic)
		Detail.rib(shop, waist, flank, side)
		part(
			waist,
			"Clavicle",
			at(side * 0.087, 0.389, -0.023) * turn(0, 0, -side * 0.31),
			size(0.151, 0.079, 0.167),
			p.Ceramic
		)
		local rail = at(side * 0.127, 0.292, 0.095) * turn(0, 0, -side * 0.1)
		part(waist, "SpineGuard", rail, size(0.054, 0.233, 0.091), p.Ceramic)
		part(waist, "Bus", rail * at(0, 0, 0.047), size(0.013, 0.179, 0.012), p.Brass)
	end
	part(waist, "Keel", at(0, 0.285, -0.104), size(0.069, 0.204, 0.023), p.Grate)
	part(waist, "Inset", at(0, 0.303, -0.118), size(0.013, 0.116, 0.007), p.Brass)
	part(waist, "Exchanger", at(0, 0.29, 0.108), size(0.213, 0.211, 0.031), p.Hood)
	for i = -3, 3 do
		part(
			waist,
			"Louvre",
			at(0, 0.29 + i * 0.024, 0.126) * turn(-0.24, 0, 0),
			size(0.171, 0.009, 0.021),
			p.Stainless
		)
	end
	part(waist, "Terminal", at(0, 0.199, 0.128), size(0.099, 0.018, 0.022), p.Fin)
	part(waist, "FeedKey", at(-0.03, 0.199, 0.141), size(0.021, 0.012, 0.006), p.Celadon)
	part(waist, "Swivel", at(0, 0.45, 0) * UP, size(0.096, 0.099, 0.099), p.Grate, ROUND)
	part(waist, "NeckSeal", at(0, 0.485, 0) * UP, size(0.019, 0.116, 0.116), p.Stainless, ROUND)
	Detail.shell(shop, waist)
end

-- A deep circular well inside a split ceramic crown. The off-axis iris
-- faces the optical tags. The temple carries the smaller ranging slit.
local function cowl(shop: Shop, head: Part)
	local p, part = shop.p, shop.part
	local function disk(name: string, x: number, z: number, thickness: number, diameter: number, finish: Swatch)
		part(head, name, at(x, 0, z) * FRONT, size(thickness, diameter, diameter), finish, ROUND)
	end
	disk("Occiput", 0, 0.086, 0.053, 0.204, p.Fin)
	disk("Cover", 0, 0.057, 0.067, 0.262, p.Ceramic)
	disk("CowlSeal", 0, 0.017, 0.022, 0.252, p.Grate)
	disk("Crown", 0, -0.029, 0.071, 0.282, p.Ceramic)
	disk("Bezel", 0, -0.067, 0.012, 0.246, p.Grate)
	disk("Visor", 0, -0.073, 0.011, 0.226, p.Hood)
	for _, side in SIDES do
		local cheek = at(side * 0.13, -0.029, 0.016) * turn(0, 0, -side * 0.27)
		part(head, "Temple", cheek, size(0.032, 0.098, 0.101), p.Fin, ROUND)
		part(head, "Receiver", cheek * at(side * 0.018, 0, 0), size(0.013, 0.071, 0.071), p.Ceramic, ROUND)
		part(head, "Slit", cheek * at(side * 0.026, 0, 0), size(0.005, 0.011, 0.051), p.Grate)
	end
	local x = -M.LensOffset
	disk("Objective", x, -0.081, 0.019, 0.115, p.Grate)
	disk("Iris", x, -0.09, 0.01, 0.089, p.Celadon)
	disk("Baffle", x, -0.096, 0.009, 0.072, p.Hood)
	disk("Diffuser", x, -0.101, 0.008, 0.057, p.Glow)
	disk("Lens", x, -0.106, 0.005, 0.038, p.Ceramic)
	part(head, "Rangefinder", at(0.059, 0.006, -0.081), size(0.04, 0.015, 0.01), p.Stainless)
	Detail.cowl(shop, head)
end

local function hand(shop: Shop, forearm: Part): Hand
	local p, part = shop.p, shop.part
	local bearing, pitch = part(forearm, "Wrist", at(0, -M.Fore, 0), size(0.081, 0.079, 0.079), p.Grate, ROUND)
	local palm, roll = part(bearing, "Palm", CFrame.identity, HINGE, p.Hood)
	part(palm, "Cuff", at(0, -0.034, 0) * UP, size(0.031, 0.091, 0.091), p.Stainless, ROUND)
	part(palm, "Clamp", at(0, -0.063, 0), size(0.097, 0.048, 0.076), p.Grate)
	local fingers: { Weld } = {}
	for i = -1, 1 do
		local side = if i == 0 then -1 else 1
		local digit, hinge =
			part(palm, "Knuckle", at(side * M.Knuckle, -M.Palm, i * M.Spacing), size(0.03, 0.022, 0.022), p.Fin)
		table.insert(fingers, hinge)
		part(digit, "Finger", at(0, -M.Finger / 2, 0), size(0.021, M.Finger, 0.019), p.Grate)
		local pad = at(0, -M.Finger, 0) * turn(0, 0, -side * math.rad(23)) * at(0, -M.Tip / 2, 0)
		part(digit, "Pad", pad, size(M.PadWidth, M.Tip, 0.02), p.Hood)
		part(digit, "Insert", pad * at(side * M.PadWidth / 2, 0, 0), size(M.Insert, 0.026, 0.014), p.Celadon)
		Detail.finger(shop, digit, side, pad)
	end
	Detail.hand(shop, palm)
	return { wrist = pitch, roll = roll, fingers = fingers }
end

local function arm(shop: Shop, torso: Part, x: number): Arm
	local p, part = shop.p, shop.part
	local side = math.sign(x)
	local upper, shoulder = part(torso, "Shoulder", at(x, SHOULDER_Y, 0), size(0.132, 0.163, 0.163), p.Hood, ROUND)
	hub(shop, upper, side, 0.132, 0.157)
	part(upper, "Drive", at(0, -M.Upper / 2, 0) * UP, size(M.Upper, 0.074, 0.074), p.Grate, ROUND)
	local upperCore = Detail.UpperDiameter * Detail.Core
	part(
		upper,
		"Sleeve",
		at(0, Detail.SleeveY, 0) * UP,
		size(Detail.SleeveLength, upperCore, upperCore),
		p.Grate,
		ROUND
	)
	part(upper, "Seal", at(0, -0.25, 0) * UP, size(0.019, 0.112, 0.112), p.Stainless, ROUND)
	local lower, elbow = part(upper, "Elbow", at(0, -M.Upper, 0), size(0.118, 0.121, 0.121), p.Hood, ROUND)
	hub(shop, lower, side, 0.118, 0.104)
	part(lower, "Shaft", at(0, -M.Fore / 2, 0) * UP, size(M.Fore, 0.068, 0.068), p.Stainless, ROUND)
	local lowerCore = Detail.LowerDiameter * Detail.Core
	part(
		lower,
		"Gauntlet",
		at(0, Detail.GauntletY, 0) * UP,
		size(Detail.GauntletLength, lowerCore, lowerCore),
		p.Grate,
		ROUND
	)
	part(lower, "Ferrule", at(0, -0.233, 0) * UP, size(0.042, 0.102, 0.102), p.Fin, ROUND)
	part(lower, "Index", at(0, -0.257, 0) * UP, size(0.009, 0.091, 0.091), p.Brass, ROUND)
	Detail.arm(shop, upper, lower, side)
	return { shoulder = shoulder, elbow = elbow, hand = hand(shop, lower) }
end

function Rig.make(kit: Kit, root: BasePart, shoulderX: number): Body
	local model = Instance.new("Model")
	model.Name = "InspectionShell"
	local shop = Rig.workshop(model, kit, root.CollisionGroup)
	local block, pelvis =
		shop.part(root, "Pelvis", at(0, -0.089, 0), size(0.155, 0.124, Detail.PelvisDepth), shop.p.Fin)
	Detail.pelvis(shop, block)
	local boots: { [number]: Weld } = {}
	local slopes: { [number]: Vector3 } = {}
	local legs: { [number]: Weld } = {}
	local pivots: { [number]: Leg } = {}
	for _, side in SIDES do
		legs[side], boots[side], slopes[side], pivots[side] = leg(shop, root, side)
	end
	local torso, waist = shop.part(root, "Torso", CFrame.identity, HINGE, shop.p.Hood)
	shell(shop, torso)
	-- The rear tilt bracket pans with the sensor. The front of the
	-- bearing stays open for the bezel at the lowest inspection angle.
	local mount, pan = shop.part(torso, "Pan", at(0, M.Eye - M.Waist, 0), HINGE, shop.p.Invisible)
	shop.part(
		mount,
		"TiltArm",
		at(0, -0.142, 0.044) * turn(0.86, 0, 0) * UP,
		size(0.116, 0.049, 0.049),
		shop.p.Grate,
		ROUND
	)
	local head, neck = shop.part(mount, "Head", CFrame.identity, HINGE, shop.p.Hood)
	cowl(shop, head)
	local rest = arm(shop, torso, shoulderX)
	rest.shoulder.C0 *= turn(math.rad(-13), 0, math.rad(6))
	rest.elbow.C0 *= turn(math.rad(33), 0, 0)
	return {
		model = model,
		pelvis = pelvis,
		boots = boots,
		slopes = slopes,
		pivots = pivots,
		legs = legs,
		scale = kit.DataCentre.MetresPerStud,
		waist = waist,
		neck = neck,
		pan = pan,
		arm = arm(shop, torso, -shoulderX),
	}
end

return table.freeze(Rig)
