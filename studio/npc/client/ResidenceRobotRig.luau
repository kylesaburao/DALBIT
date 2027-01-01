--!strict
-- Dress the existing NARAE shell for one household assignment. Nothing
-- enters the data centre roster. Tooling uses the same weld factory,
-- non-query parts and metre scale as the ceramic shell.
local M = require("./DataCentreRobotMotion")
local Rig = require("./DataCentreRobotRig")
local Detail = require("./DataCentreRobotDetail")
local Motion = require("./ResidenceRobotMotion")
local Staff = require("../DalbitShared/ResidenceStaff")
type Shop = Detail.Shop
type Pose = Motion.Pose
type Slide = { weld: Weld, rest: CFrame }
type Tool = { head: Weld?, slides: { Slide } }
export type Worker = {
	body: Rig.Body,
	root: Part,
	equipment: Tool,
	display: { BasePart },
	shown: number,
}
local size, at, turn = Vector3.new, CFrame.new, CFrame.Angles
local ROUND = Enum.PartType.Cylinder
local UP = turn(0, 0, math.pi / 2)
local SHAFT = M.Palm + M.Spacing
local SIDES = table.freeze({ -1, 1 })

local function brush(shop: Shop, tip: Part)
	local part, p = shop.part, shop.p
	part(tip, "BrushSpine", at(0, 0.055, 0), size(0.19, 0.022, 0.072), p.Walnut)
	part(tip, "Crimp", at(0, 0.042, 0), size(0.185, 0.01, 0.068), p.Fin)
	for i = -6, 6 do
		local x = i * 0.014
		part(tip, "Tuft", at(x, 0.0185, 0), size(0.013, 0.037, 0.065), p.OatmealLinen)
	end
end

local function skimmer(shop: Shop, tip: Part)
	local part, p = shop.part, shop.p
	local w, d = 0.123, 0.072
	for _, sign in SIDES do
		part(tip, "NetRim", at(0, 0, sign * d), size(2 * w, 0.011, 0.011), p.Fin, ROUND)
		local edge = at(sign * w, 0, 0) * turn(0, math.pi / 2, 0)
		part(tip, "NetEnd", edge, size(2 * d, 0.011, 0.011), p.Brass, ROUND)
		part(tip, "Spider", at(sign * w / 2, 0, 0), size(w, 0.008, 0.008), p.Stainless, ROUND)
	end
	for i = -6, 6 do
		for _, sign in SIDES do
			local mesh = at(i * 0.018, -0.016, sign * d / 2) * turn(-sign * 0.42, 0, 0)
			part(tip, "Strainer", mesh, size(0.004, 0.004, d * 1.1), p.Grate)
		end
	end
	for i = -2, 2 do
		local row = at(0, -0.032 + 0.011 * math.abs(i), i * d / 3)
		part(tip, "Weft", row, size(2 * w, 0.004, 0.004), p.Stainless)
	end
end

local function tool(shop: Shop, palm: BasePart, job: Motion.Task): Tool
	local part, p = shop.part, shop.p
	local length = Motion.Length[job]
	local slides: { Slide } = {}
	local function stem(name: string, a: number, b: number, r: number, finish: typeof(p.Fin)): Weld
		local _, weld = part(palm, name, at(0, -(a + b) / 2, 0) * UP, size(b - a, 2 * r, 2 * r), finish, ROUND)
		return weld
	end
	stem("Grip", SHAFT, 0.226, 0.012, p.Grate)
	stem("Collet", 0.226, 0.251, 0.019, p.Brass)
	if job == "Dial" then
		stem("Tester", 0.251, 0.316, 0.032, p.Ceramic)
		stem("Probe", 0.316, length, 0.009, p.Stainless)
		part(palm, "Meter", at(0, -0.28, 0.031), size(0.036, 0.035, 0.009), p.Fin)
		part(palm, "MeterFace", at(0, -0.28, 0.037), size(0.026, 0.025, 0.005), p.Celadon)
		return { slides = slides }
	end
	local holder, head = part(palm, "UniversalJoint", at(0, -length, 0), size(0.01, 0.01, 0.01), p.Invisible)
	if job == "Dust" then
		stem("BrushStem", 0.251, length - 0.048, 0.012, p.Stainless)
		brush(shop, holder)
	else
		stem("Sleeve", 0.251, 0.56, 0.018, p.Fin)
		local extension = stem("Extension", 0.266, 0.58, 0.014, p.Stainless)
		local pole = stem("Pole", 0.28, length, 0.010, p.Fin)
		slides[1] = { weld = extension, rest = extension.C0 }
		slides[2] = { weld = pole, rest = pole.C0 }
		skimmer(shop, holder)
	end
	return { slides = slides, head = head }
end

local function make(kit: Rig.Kit, round: Staff.Round): Worker
	local root = Instance.new("Part")
	root.Name = round.name
	root.Size = Vector3.one * (M.RootSize / kit.DataCentre.MetresPerStud)
	kit.finish(root, kit.Palette.Invisible, { decor = true, CastShadow = false })
	root.CanQuery = false
	local body = Rig.make(kit, root, Staff.ShoulderX)
	body.model.Name = round.name
	root.Parent = body.model
	body.model.PrimaryPart = root
	local shop = Rig.workshop(body.model, kit, root.CollisionGroup)
	local palm = assert(body.arm.hand.roll.Part1, "missing tool clamp")
	local equipment = tool(shop, palm, round.tool)
	for i, digit in body.arm.hand.fingers do
		digit.C0 *= turn(0, 0, if i == 2 then -M.CLOSED else M.CLOSED)
	end
	local display: { BasePart } = {}
	for _, p in body.model:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			table.insert(display, p)
		end
	end
	return { body = body, root = root, equipment = equipment, display = display, shown = -1 }
end

local function show(worker: Worker, amount: number)
	if amount ~= worker.shown then
		for _, p in worker.display do
			p.LocalTransparencyModifier = 1 - amount
		end
		worker.shown = amount
	end
end

local function rotate(joint: Weld, pitch: number, yaw: number)
	local nextPose = turn(pitch, yaw, 0) + joint.C0.Position
	if joint.C0 ~= nextPose then
		joint.C0 = nextPose
	end
end

-- Rotate each leg around its own hip. Counter-rotate the ankle slide
-- so the complete original tread stays flat at the planted world point.
local function foot(body: Rig.Body, centre: CFrame, atFoot: Pose, side: number, lift: number)
	local pivot, m = body.pivots[side], body.scale
	local hip, ankle = pivot.hip, pivot.ankle
	local contact = at(atFoot.u, M.Waist + ankle.Y + lift, -atFoot.v) * turn(0, atFoot.yaw, 0) * at(ankle.X, 0, 0)
	local goal = centre:ToObjectSpace(contact)
	local a, b = ankle - hip, goal.Position - hip
	local axis = a:Cross(b)
	local tilt = if axis.Magnitude == 0
		then CFrame.identity
		else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
	local leg = at(hip / m) * tilt * at(-hip / m)
	body.legs[side].C0 = leg
	body.boots[side].C0 = leg:Inverse() * (goal.Rotation + goal.Position / m) * at(-ankle / m)
end

local function apply(
	worker: Worker,
	floor: CFrame,
	round: Staff.Round,
	leg: Staff.Segment?,
	t: number,
	aim: Motion.Target?
)
	local pose = if leg then leg.a else round.home
	local base, stance, swing, side, lift = pose, pose, pose, -1, 0
	if leg and leg.count > 0 then
		base, stance, swing, side, lift = Motion.gait(leg, t)
	end
	local body = worker.body
	local centre = at(base.u, M.Waist, -base.v) * turn(0, base.yaw, 0) * at(-side * lift * 0.46, -lift * 0.17, 0)
	worker.root.CFrame = floor * (centre.Rotation + centre.Position / body.scale)
	foot(body, centre, stance, -side, 0)
	foot(body, centre, swing, side, lift)
	local sway = side * lift
	rotate(body.pelvis, 0, sway)
	rotate(body.waist, 0, -sway)
	local stroke = Motion.work(if leg and leg.task then leg.task else round.tool, t, aim)
	local gaze = M.sight(stroke.depth, Staff.ShoulderX, stroke.height)
	local pitch = if leg == nil then -0.35 else M.HOME.pitch
	rotate(body.pan, 0, sway + stroke.focus * gaze.yaw)
	rotate(body.neck, pitch + stroke.focus * (gaze.pitch - pitch), 0)
	rotate(body.arm.shoulder, stroke.shoulder + sway, 0)
	rotate(body.arm.elbow, stroke.elbow, 0)
	rotate(body.arm.hand.wrist, stroke.wrist, 0)
	local equipment = worker.equipment
	if equipment.head then
		equipment.head.C0 = at(0, -stroke.length / body.scale, 0) * turn(-stroke.pitch - sway, 0, 0)
	end
	for i, slide in equipment.slides do
		local extension = (stroke.length - Motion.Length.Skim) * i / 2
		slide.weld.C0 = slide.rest + Vector3.new(0, -extension / body.scale, 0)
	end
end

return table.freeze({ make = make, apply = apply, show = show })
