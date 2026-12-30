--!strict
-- Fitted inspection tooling. Rig supplies the parent frames, materials and
-- weld factory. All offsets are metres in those frames, with -Z forward.
local M = require("./DataCentreRobotMotion")
local Detail = {}

export type Swatch = typeof(require(game:GetService("ReplicatedStorage").DalbitShared.KitPalette).Ceramic)
type PartMaker = (BasePart, string, CFrame, Vector3, Swatch, Enum.PartType?) -> (Part, Weld)
export type Shop = { part: PartMaker, p: typeof(require(game:GetService("ReplicatedStorage").DalbitShared.KitPalette)) }

Detail.UpperDiameter = 0.132
Detail.LowerDiameter = 0.118
Detail.Core = 0.8
Detail.BarrelY = -0.013
Detail.BarrelRatio = 0.55
Detail.ShinY = 0.024
Detail.ShinRatio = 0.39
Detail.SleeveY = -0.164
Detail.SleeveLength = 0.161
Detail.GauntletY = -0.15
Detail.GauntletLength = 0.13
Detail.RibDepth = 0.154
Detail.PelvisDepth = 0.168

local at, size, turn = CFrame.new, Vector3.new, CFrame.Angles
local ROUND = Enum.PartType.Cylinder
local UP = turn(0, 0, math.pi / 2)
local FRONT = turn(0, math.pi / 2, 0)
local SIDES = table.freeze({ -1, 1 })

-- Leave one entire facet open on the outside of the limb. The two clips
-- stop at the faces of the feed pair, with the conductors below the lip.
local function loom(shop: Shop, bone: Part, frame: CFrame, length: number, radius: number)
	local p, part = shop.p, shop.part
	local clip = 0.021
	local span = length - 2 * clip
	local channel = frame * at(0, 0, -radius * Detail.Core)
	for _, sign in SIDES do
		local wire = channel * at(sign * 0.007, 0, -0.005) * UP
		part(bone, "Feed", wire, size(span, 0.01, 0.01), if sign == 1 then p.Celadon else p.Brass, ROUND)
		local seat = channel * at(0, sign * (span + clip) / 2, -0.006)
		part(bone, "Crimp", seat, size(0.03, clip, 0.012), p.Fin)
		part(bone, "LockPin", seat * at(0, 0, -0.008) * FRONT, size(0.004, 0.012, 0.012), p.Stainless, ROUND)
		part(bone, "Guard", channel * at(sign * 0.016, 0, -0.007), size(0.006, span, 0.014), p.Grate)
	end
end

-- Each stave fits inside its own angular sector even at the inner edge.
-- Stepped ends expose the steel core through to the adjacent bearing.
local function casing(shop: Shop, bone: Part, frame: CFrame, side: number, length: number, diameter: number)
	local p, part = shop.p, shop.part
	local r = diameter / 2
	local seat = r * Detail.Core
	local depth = r - seat
	local step = math.pi / 4
	local width = 2 * seat * math.tan(step / 2) - 0.002
	for i = -3, 4 do
		local face = frame * turn(0, -side * i * step, 0)
		if i == 2 then
			loom(shop, bone, face, length - 0.014, r)
		else
			local cut = if i % 2 == 0 then 0.004 else 0.012
			local h = length - 2 * cut
			local center = face * at(0, 0, -seat - depth / 2)
			if i == 0 then
				local strip = 0.023
				part(bone, "Shroud", center * at(0, strip / 2, 0), size(width, h - strip, depth), p.Ceramic)
				local endCap = face * at(0, (strip - h) / 2, -seat - depth * 0.35)
				part(bone, "KeySeat", endCap, size(width, strip, depth * 0.7), p.Fin)
				for j = -1, 1 do
					part(
						bone,
						"KeyComb",
						endCap * at(j * 0.009, 0, -depth * 0.35 - 0.002),
						size(0.005, 0.014, 0.004),
						p.Brass
					)
				end
			else
				part(bone, "Stave", center, size(width, h, depth), p.Ceramic)
			end
		end
	end
end

function Detail.link(
	shop: Shop,
	root: Part,
	axis: CFrame,
	length: number,
	width: number,
	side: number,
	centerY: number,
	ratio: number
)
	casing(shop, root, axis * at(0, centerY, 0), side, length * ratio, width)
end

function Detail.arm(shop: Shop, upper: Part, lower: Part, side: number)
	casing(shop, upper, at(0, Detail.SleeveY, 0), side, Detail.SleeveLength, Detail.UpperDiameter)
	casing(shop, lower, at(0, Detail.GauntletY, 0), side, Detail.GauntletLength, Detail.LowerDiameter)
end

function Detail.hub(shop: Shop, bone: Part, side: number, width: number, diameter: number)
	local p, part = shop.p, shop.part
	local rim = at(side * (width / 2 + 0.02), 0, 0)
	local face = rim * at(side * 0.007, 0, 0)
	part(bone, "ServoCap", face * at(side * 0.002, 0, 0), size(0.004, diameter * 0.36, diameter * 0.36), p.Hood, ROUND)
	part(bone, "Register", face * at(side * 0.006, 0, 0), size(0.004, diameter * 0.2, diameter * 0.2), p.Brass, ROUND)
	for i = 0, 3 do
		local socket = rim * turn(i * math.pi / 2, 0, 0) * at(side * 0.002, diameter * 0.32, 0)
		part(bone, "RaceSocket", socket, size(0.004, 0.013, 0.013), p.Grate, ROUND)
	end
end

-- Interrupted retaining ring around the optical well. The upper key
-- indexes a replacement lens above the mark. The lower gap clears the neck.
function Detail.cowl(shop: Shop, head: Part)
	local p, part = shop.p, shop.part
	for i = -8, 8 do
		local clock = turn(0, 0, i * math.pi / 10)
		local finish = if i == 0 then p.Celadon elseif i % 5 == 0 then p.Stainless else p.Brass
		local width = if i % 5 == 0 then 0.017 else 0.033
		part(head, "BezelKey", clock * at(0, 0.118, -0.076), size(width, 0.008, 0.006), finish)
	end
	for i = -1, 1 do
		part(head, "CowlComb", at(i * 0.011, 0.092, -0.0815), size(0.006, 0.016, 0.006), p.Celadon)
	end
	local range = at(0.059, 0.006, -0.086)
	part(head, "OpticStop", range * at(0, 0, -0.002), size(0.035, 0.011, 0.004), p.Hood)
	part(head, "ScanLine", range * at(0, 0, -0.0055), size(0.027, 0.004, 0.003), p.Celadon)
	for _, side in SIDES do
		local mount = at(side * 0.067, 0.066, -0.0785) * FRONT
		part(head, "SensorWell", mount * at(0.002, 0, 0), size(0.004, 0.025, 0.025), p.Fin, ROUND)
		part(head, "SensorGlass", mount * at(0.006, 0, 0), size(0.004, 0.016, 0.016), p.Celadon, ROUND)
	end
end

-- Single-stroke cast letters. Local +X appears on the left from the aisle.
local function badge(shop: Shop, waist: Part, frame: CFrame)
	local part, p = shop.part, shop.p
	part(waist, "DataPlate", frame * at(0, 0, -0.003), size(0.103, 0.04, 0.006), p.Grate)
	local function line(x: number, y: number, w: number, h: number)
		part(
			waist,
			"NaraeType",
			frame * at(-x * 0.001, y * 0.001, -0.008),
			size(w * 0.001, h * 0.001, 0.004),
			p.Ceramic
		)
	end
	-- N and the lower leg of R use stepped diagonals with butt joints.
	line(-44, 0, 4, 26)
	line(-41, 7, 2, 10)
	line(-38, 0, 4, 10)
	line(-35, -7, 2, 10)
	line(-32, 0, 4, 26)
	for _, x in SIDES do
		local center = x * 19
		line(center, 11, 16, 4)
		line(center - 6, -2, 4, 22)
		line(center + 6, -2, 4, 22)
		line(center, -1, 8, 4)
	end
	line(-6, 0, 4, 26)
	line(2, 11, 12, 4)
	line(6, 5.5, 4, 7)
	line(2, 0, 12, 4)
	line(1, -4, 4, 4)
	line(4, -8, 4, 4)
	line(6, -11.5, 4, 3)
	line(32, 0, 4, 26)
	line(40, 11, 12, 4)
	line(39, 0, 10, 4)
	line(40, -11, 12, 4)
end

-- Open frame: only a thin dark return at the base of the recess. The
-- bronze cheeks stand proud of the slats and the captive corner screws.
function Detail.rib(shop: Shop, waist: Part, flank: CFrame, side: number)
	local p, part = shop.p, shop.part
	local face = flank * at(0, 0, -Detail.RibDepth / 2)
	local center = face * at(0, -0.032, 0)
	part(waist, "Intake", center * at(0, 0, -0.003), size(0.101, 0.136, 0.006), p.Hood)
	for _, sign in SIDES do
		part(waist, "Lip", center * at(sign * 0.0465, 0, -0.013), size(0.008, 0.136, 0.014), p.Fin)
		for _, endSign in SIDES do
			local pin = center * at(sign * 0.033, endSign * 0.059, -0.009)
			part(waist, "IntakeBolt", pin * FRONT, size(0.006, 0.011, 0.011), p.Stainless, ROUND)
		end
	end
	for i = -3, 3 do
		local slat = center * at(0, i * 0.015, -0.012)
		part(waist, "IntakeFin", slat, size(0.085, 0.007, 0.012), if i == 3 then p.Celadon else p.Fin)
	end
	if side == 1 then
		badge(shop, waist, face * at(0, 0.069, 0))
	else
		for i = -1, 1 do
			part(
				waist,
				"IDStripe",
				face * at(i * 0.018, 0.068, -0.003) * turn(0, 0, -0.31),
				size(0.01, 0.035, 0.006),
				p.Fin
			)
		end
	end
end

function Detail.shell(shop: Shop, waist: Part)
	local p, part = shop.p, shop.part
	for i = 0, 2 do
		part(waist, "Bellows", at(0, 0.062 + i * 0.023, -0.086), size(0.161 - 0.014 * i, 0.012, 0.014), p.Fin)
	end
end

function Detail.pelvis(shop: Shop, pelvis: Part)
	local p, part = shop.p, shop.part
	local panel = at(0, 0, -Detail.PelvisDepth / 2)
	part(pelvis, "ServicePort", panel * at(0, 0, -0.004), size(0.098, 0.082, 0.008), p.Hood)
	for _, sign in SIDES do
		part(pelvis, "Buckler", panel * at(sign * 0.04, 0, -0.016), size(0.018, 0.082, 0.016), p.Ceramic)
		part(pelvis, "BusStop", panel * at(0, sign * 0.028, -0.014), size(0.062, 0.018, 0.012), p.Fin)
		part(
			pelvis,
			"BusLink",
			panel * at(sign * 0.01, 0, -0.014) * UP,
			size(0.038, 0.012, 0.012),
			if sign == 1 then p.Brass else p.Celadon,
			ROUND
		)
	end
end

function Detail.foot(shop: Shop, root: Part, foot: CFrame, side: number)
	local p, part = shop.p, shop.part
	for i = -3, 3 do
		for _, sign in SIDES do
			part(root, "Lug", foot * at(sign * 0.082, 0.014, -0.053 + i * 0.043), size(0.007, 0.024, 0.032), p.Grate)
		end
	end
	local guard = foot * at(0, 0.078, -0.072) * turn(-0.22, 0, 0)
	for i = 0, 2 do
		part(root, "Cleat", guard * at(0, 0.0435, -0.073 + i * 0.021), size(0.124, 0.008, 0.011), p.Fin)
	end
	local rim = foot * at(side * 0.075, 0.048, -0.167)
	part(root, "ToeRivet", rim * at(side * 0.004, 0, 0), size(0.008, 0.04, 0.04), p.Stainless, ROUND)
	part(root, "ToeKey", rim * at(side * 0.01, 0, 0), size(0.004, 0.023, 0.023), p.Hood, ROUND)
end

function Detail.hand(shop: Shop, palm: Part)
	local p, part = shop.p, shop.part
	for _, sign in SIDES do
		local face = at(sign * 0.0485, -0.06, 0)
		part(palm, "ClampFace", face * at(sign * 0.003, 0, 0), size(0.006, 0.024, 0.062), p.Ceramic)
		part(palm, "ToolLock", face * at(sign * 0.008, 0, 0), size(0.004, 0.014, 0.041), p.Fin)
	end
end

function Detail.finger(shop: Shop, digit: Part, side: number, pad: CFrame)
	local p, part = shop.p, shop.part
	part(digit, "Tendon", at(side * 0.0125, -M.Finger / 2, 0), size(0.004, 0.028, 0.011), p.Stainless)
	part(digit, "Pin", at(0, -0.021, -0.0105) * FRONT, size(0.002, 0.012, 0.012), p.Brass, ROUND)
	part(digit, "PadPin", pad * at(0, 0.009, -0.011) * FRONT, size(0.002, 0.011, 0.011), p.Fin, ROUND)
end

return table.freeze(Detail)
