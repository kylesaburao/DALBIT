--!strict
-- Removable fittings in the residence construction frame. Each detail grows
-- from the installed face it dresses. Keep the nine vanities, wet equipment,
-- animated sheets and seats as read-only hosts.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Form = require("./Residence93Form")
local Room = require("./Residence93Names").Room
type Hosts = C.Hosts
local M, P = N.MetresPerStud, N.P
local at, solid, rim, parts = C.offset, C.solid, C.rim, C.parts
local EDGE = N.Kit.Detail.PANELLING_REVEAL * M
local FACE = CFrame.Angles(math.pi / 2, 0, 0)
local END = CFrame.Angles(0, 0, math.pi / 2)
local BOTH = table.freeze({ -1, 1 })
local NAME = table.freeze({
	vanity = "LitVanity",
	vessel = "WashBasin",
	rain = "RainEnclosure",
	bath = "Bath",
	jacuzzi = "Jacuzzi",
	bed = "Daybed",
	sheet = "Water",
	glint = "Catchlight",
	fold = "Fold",
	band = "Binding",
})

local function relative(hosts: Hosts, frame: CFrame, part: BasePart): Vector3
	return frame:PointToObjectSpace(hosts.cf(part).Position) * M
end

-- Front-on, the soft ends of the two folded cloths show at different
-- widths. The binding wraps the upper fold without entering the counter.
local function linen(m: Model, cf: CFrame, accent: N.Finish)
	solid(m, NAME.fold, at(cf, 0, 0.026, 0) * FACE, 0.29, 0.052, 0.19, 0.026, P.OatmealLinen)
	solid(m, NAME.fold, at(cf, 0, 0.076, 0) * FACE, 0.263, 0.048, 0.181, 0.024, P.OatmealLinen)
	rim(m, NAME.band, at(cf, -0.072, 0.076, 0) * END, 0.06, 0.193, 0.031, 0.012, 0.006, accent)
end

-- A raised tray rim surrounds all three bottles. Their bases stand directly
-- on the stone through its open bottom. The small towel stack fits behind
-- the upright roll even on the narrow single vanity.
local function vanity(parent: Instance, hosts: Hosts, home: Instance)
	local room = assert(home.Parent, "Spa: vanity without a room")
	local m = N.model(parent, room.Name)
	local counter = C.part(home, "Counter")
	local d = counter.Size * M
	local top = at(hosts.cf(counter), 0, d.Y / 2, 0)
	local rolls = relative(hosts, top, C.part(home, "Flannel"))
	local shade = if room.Name == Room.Suite04Bath or room.Name == Room.Suite02Bath
		then P.CharcoalWool
		else P.TealVelvet
	local span, upstand = d.X - 0.08, 0.172
	local back = at(top, 0, 0, d.Z / 2 - EDGE)
	solid(m, "Splash", at(back, 0, upstand / 2, 0), span, 2 * EDGE, upstand, EDGE, P.BlackStone)
	solid(m, "Cap", at(back, 0, upstand + EDGE / 2, 0), span, 2 * EDGE, EDGE, EDGE, P.Brass)
	local centre = Vector3.new()
	local bottles = parts(home, "Essence")
	for _, bottle in bottles do
		centre += relative(hosts, top, bottle)
	end
	centre /= #bottles
	local tray = at(top, centre.X, 0, centre.Z)
	rim(m, "Toiletries", at(tray, 0, EDGE, 0), 0.34, 0.16, EDGE * 2, 0.055, 0.012, P.Celadon)
	rim(m, "Lip", at(tray, 0, 2.5 * EDGE, 0), 0.34, 0.16, EDGE, 0.055, 0.012, P.Brass)
	local bowls = 0
	for _, vessel in home:GetChildren() do
		if vessel.Name == NAME.vessel then
			bowls += 1
		end
	end
	if bowls == 2 then
		linen(m, at(top, 0, 0, 0), shade)
	else
		linen(m, at(top, rolls.X + 0.075, 0, 0.122), shade)
	end
	local tank = C.part(C.one(room, "ElectronicBidet"), "CisternCase")
	local size = tank.Size * M
	local cap = at(hosts.cf(tank), 0, size.Y / 2 + EDGE, 0)
	solid(m, "CisternCrown", cap, size.X, size.Z, 2 * EDGE, EDGE, P.Walnut)
end

-- The reveal surrounds the clear opening in front of the chase, leaving
-- the spray, downlight, shower buttons and sliding glass independent.
local function niche(parent: Instance, hosts: Hosts, enclosure: Instance)
	local lower = C.part(enclosure, "Spandrel")
	local upper = C.part(enclosure, "UpperSlab")
	local base = at(hosts.cf(lower), 0, lower.Size.Y * M / 2, -lower.Size.Z * M / 2)
	local height = relative(hosts, base, upper).Y - upper.Size.Y * M / 2
	local cheek = parts(enclosure, "Cheek")[1]
	local width = lower.Size.X * M - 2 * cheek.Size.X * M
	local frame = at(base, 0, height / 2, -EDGE / 2) * FACE
	rim(parent, "NicheReturn", frame, width + 4 * EDGE, height + 4 * EDGE, EDGE, 0.06, 2 * EDGE, P.Brass)
end

local function tub(parent: Instance, hosts: Hosts, bath: Instance)
	local mixer = C.part(bath, "Mixer")
	local deck = C.part(bath, "Deck")
	local top = at(hosts.cf(deck), 0, deck.Size.Y * M / 2, 0)
	local axis = relative(hosts, top, mixer)
	local tap = parts(bath, "Tap")[1]
	local width = 2 * (math.abs(relative(hosts, top, tap).X - axis.X) + tap.Size.Y * M / 2 + EDGE)
	local depth = mixer.Size.Y * M + 2 * EDGE
	local plate = at(top, axis.X, EDGE / 2, axis.Z)
	solid(parent, "TapPlate", plate, width, depth, EDGE, depth / 2, P.Stainless)
	rim(parent, "TapBead", at(plate, 0, EDGE, 0), depth, depth, EDGE, depth / 2, EDGE, P.Brass)
end

local function washrooms(parent: Instance, hosts: Hosts)
	local m = N.model(parent, "BathFittings")
	for _, item in hosts.fitout:GetDescendants() do
		if not item:IsA("Model") then
			continue
		end
		if item.Name == NAME.vanity then
			vanity(m, hosts, item)
		elseif item.Name == NAME.rain then
			niche(m, hosts, item)
		elseif item.Name == NAME.bath or item.Name == NAME.jacuzzi then
			tub(m, hosts, item)
		end
	end
end

-- A sliver cut between two eccentric circles tapers to points. Its middle
-- meets the wet face of the post, with both tips curving into the water.
-- Cut once near the origin. Preserve the solid's own offset on every stamp.
local GLINT_RADIUS = 0.173
local function glintDie()
	local r, depth = GLINT_RADIUS, EDGE
	local die = Instance.new("Folder")
	local function disc(radius: number, offset: number, h: number)
		return solid(die, NAME.glint, at(CFrame.new(), 0, 0, offset), 2 * radius, 2 * radius, h, radius, P.Ceramic)
	end
	local blank = disc(r, 0, depth)
	local bite = disc(r + 0.032, 0.053, depth * 3)
	local glint = Form.combine(die, NAME.glint, { blank }, { bite }, P.Ceramic, C.DECOR)
	local function place(m: Model, face: CFrame)
		C.stamp(m, glint, at(face, 0, depth / 4, r - depth / 2), P.Ceramic)
	end
	return place, die
end

local function water(parent: Instance, hosts: Hosts, spa: Instance, west: Instance)
	local glint, die = glintDie()
	for _, name in { "LapPool", "ColdPlunge", "JetBath" } do
		local pool = C.one(spa, name)
		local m = N.model(parent, name)
		local sheet = C.part(pool, NAME.sheet)
		local size = sheet.Size * M
		local plane = at(hosts.cf(sheet), 0, size.Y / 2, 0)
		-- Continuous meniscus against all four finished faces. Only this
		-- narrow perimeter crosses the sheet, preserving the submerged view.
		rim(m, "Meniscus", plane, size.X, size.Z, size.Y, 0, EDGE * 2, P.Ceramic)
		for _, post in parts(pool, "Post") do
			local q = relative(hosts, plane, post)
			-- Leave the lower rail elbow free where it grazes the surface.
			if math.abs(q.Y) + post.Size.Y * M / 2 < post.Size.X * M / 2 then
				local endWall = size.X / 2 - math.abs(q.X) < size.Z / 2 - math.abs(q.Z)
				local angle = if endWall then -math.sign(q.X) * math.pi / 2 elseif q.Z > 0 then math.pi else 0
				local axis = at(plane, q.X, 0, q.Z) * CFrame.Angles(0, angle, 0)
				glint(m, at(axis, 0, 0, post.Size.Y * M / 2))
			end
		end
	end
	local garden = C.one(C.one(west, "WestGallery"), "WaterGarden")
	local fall, sheet = C.part(garden, "Cascade"), C.part(garden, NAME.sheet)
	local plane = at(hosts.cf(sheet), 0, sheet.Size.Y * M / 2, 0)
	local q = relative(hosts, plane, fall)
	local front = at(plane, q.X + fall.Size.X * M / 2, 0, q.Z) * CFrame.Angles(0, math.pi / 2, 0)
	glint(N.model(parent, garden.Name), front)
	die:Destroy()
end

-- A rail fits between two existing ball stops. The towel turns over its
-- centre, with the longer leaf visible below the shorter outer face.
local function changing(parent: Instance, hosts: Hosts, room: Instance)
	local home = C.one(room, "ChangingSuite")
	local wall = hosts.cf(C.part(home, "RinseReturn"))
	local stops = parts(home, "RobeStop")
	table.sort(stops, function(a, b)
		return relative(hosts, wall, a).X < relative(hosts, wall, b).X
	end)
	local left = relative(hosts, wall, stops[1])
	local right = relative(hosts, wall, stops[2])
	local axis = at(wall, (left.X + right.X) / 2, left.Y, left.Z)
	local pitch, ball = right.X - left.X, stops[1].Size.X * M
	local width = pitch - ball - EDGE
	local m = N.model(parent, "BathSheet")
	solid(m, "Rail", axis * END, 0.032, 0.032, pitch - ball / 2, 0.016, P.Brass)
	solid(m, "Turn", axis * END, 0.068, 0.068, width, 0.034, P.OatmealLinen)
	local function drop(depth: number, length: number)
		solid(m, "Drop", at(axis, 0, -length / 2, depth) * FACE, width, length, EDGE, 0.023, P.OatmealLinen)
		local hem = at(axis, 0, -length + 0.056, depth + EDGE)
		solid(m, "Hem", hem * FACE, width, 2 * EDGE, EDGE, EDGE, P.TealVelvet)
		solid(m, "Selvedge", at(hem, 0, 0.032, 0) * FACE, width, EDGE, EDGE, EDGE / 2, P.TealVelvet)
	end
	drop(-0.018, 0.873)
	drop(0.018, 0.635)
end

local function sauna(parent: Instance, hosts: Hosts, home: Instance)
	local wall = parts(home, "Slat")[1]
	local face = at(hosts.cf(wall), 0, 0, -wall.Size.Z * M / 2)
	local ledge = -math.huge
	for _, seat in parts(home, "CedarSeat") do
		ledge = math.max(ledge, relative(hosts, face, seat).Y + seat.Size.Y * M / 2)
	end
	local m = N.model(parent, "Backrest")
	local width = wall.Size.X * M - 0.32
	local rail = at(face, 0, ledge + 0.401, 0)
	for _, side in BOTH do
		local support = at(rail, side * width / 3, 0, -EDGE)
		solid(m, "Cleat", support * FACE, 0.078, 0.387, EDGE * 2, 0.023, P.Walnut)
	end
	for _, side in BOTH do
		local front = at(rail, 0, side * 0.119, -3 * EDGE)
		solid(m, "CedarRest", front * FACE, width, 0.206, 2 * EDGE, 0.093, P.Oak)
		for _, sign in BOTH do
			local plug = at(front, sign * width / 3, 0, -1.5 * EDGE)
			solid(m, "Plug", plug * FACE, 0.036, 0.036, EDGE, 0.018, P.Walnut)
		end
	end
end

local function daybeds(parent: Instance, hosts: Hosts, spa: Instance)
	local m = N.model(parent, "Poolside")
	for _, bed in spa:GetChildren() do
		if bed.Name == NAME.bed then
			for _, cushion in parts(bed, "LegCushion") do
				local d = cushion.Size * M
				local front = at(hosts.cf(cushion), 0, 0, -d.Z / 2 - EDGE / 2)
				local welt = if cushion.Color == P.TealVelvet[2] then P.OatmealLinen else P.CognacLeather
				rim(m, "FootWelt", front * FACE, d.X - 0.242, d.Y - 0.04, EDGE, 0.046, EDGE, welt)
			end
			local plinth = C.part(bed, "RecessedToe")
			local d = plinth.Size * M
			local upper = at(hosts.cf(plinth), 0, d.Y / 2 - EDGE, 0)
			rim(m, "PlinthBand", upper, d.X + 2 * EDGE, d.Z + 2 * EDGE, EDGE * 2, 0.16 + EDGE, EDGE, P.Brass)
		end
	end
end

local function filters(parent: Instance, hosts: Hosts, plant: Instance)
	local m = N.model(parent, "PressureVessels")
	for _, tank in parts(C.one(plant, "DryPlant"), "Filter") do
		local radius, length = tank.Size.Y * M / 2, tank.Size.X * M
		local shoulder = at(hosts.cf(tank), length / 2, 0, 0) * END
		local neck = radius + EDGE
		rim(m, "Shoulder", at(shoulder, 0, -0.11, 0), neck * 2, neck * 2, 0.108, neck, EDGE, P.Grate)
		rim(m, "Brazing", at(shoulder, 0, -0.048, 0), neck * 2, neck * 2, 0.016, neck, EDGE, P.Brass)
	end
end

-- Pierce one steel gusset and turn a pair into each upright. The long
-- edge bears on the foot. Its high edge faces the upright on both sides.
local function press(parent: Instance, hosts: Hosts, rack: Instance)
	local foot = parts(rack, "RackFoot")[1]
	local post = parts(rack, "Upright")[1]
	local plate = post.Size.X * M / 2
	local depth = (foot.Size.Z - post.Size.Z) * M / 3
	local rise = depth * 0.89
	local die = Instance.new("Folder")
	local blank = Instance.new("WedgePart")
	blank.Size = Vector3.new(plate, rise, depth) / M
	blank.CFrame = CFrame.new()
	blank.Anchored = true
	blank.Parent = die
	local bore = at(CFrame.new(), 0, -rise / 5, depth / 5)
	local radius = rise / 7
	local cut = solid(die, "Bore", bore * END, 2 * radius, 2 * radius, plate * 2, radius, P.Fin)
	local shape = Form.combine(die, "Gusset", { blank }, { cut }, P.Stainless, C.DECOR)
	for _, upright in parts(rack, "Upright") do
		local base = at(hosts.cf(upright), 0, -upright.Size.Y * M / 2, 0)
		for _, s in BOTH do
			local cf = at(base, 0, rise / 2, s * (depth + upright.Size.Z * M) / 2)
			if s > 0 then
				cf *= CFrame.Angles(0, math.pi, 0)
			end
			C.stamp(parent, shape, cf, P.Stainless)
			local eye = cf * bore * END
			rim(parent, "Insert", eye, 2 * radius, 2 * radius, plate + EDGE, radius, EDGE, P.Fin)
		end
	end
	die:Destroy()
end

-- Fit end grain and bearing covers to the axes of the actual rollers.
local function ends(parent: Instance, hosts: Hosts, barrel: BasePart, radius: number, finish: N.Finish)
	for _, side in BOTH do
		local axis = at(hosts.cf(barrel), side * (barrel.Size.X * M + EDGE) / 2, 0, 0) * END
		rim(parent, "EndTrim", axis, 2 * radius, 2 * radius, EDGE, radius, EDGE, finish)
	end
end

local function gym(parent: Instance, hosts: Hosts, room: Instance)
	local m = N.model(parent, "Training")
	press(m, hosts, C.one(room, "FreeWeights"))
	for _, roll in parts(C.one(room, "Stretch"), "RolledEnd") do
		ends(m, hosts, roll, roll.Size.Y * M / 2, P.TealVelvet)
	end
	local function wheel(machine: string, name: string)
		local rotor = C.part(C.one(room, machine), name)
		ends(m, hosts, rotor, rotor.Size.Y * M / 6, P.Brass)
	end
	wheel("Cycle", "Flywheel")
	wheel("Rower", "Rotor")
	local hood = C.part(C.one(room, "Treadmill"), "MotorCover")
	local d = hood.Size * M
	local frame = at(hosts.cf(hood), 0, d.Y / 2 + EDGE / 2, 0)
	rim(m, "Access", frame, d.X * 0.7, d.Z * 0.8, EDGE, 0.058, EDGE, P.Stainless)
	for _, guide in parts(C.one(room, "CableCrossover"), "Guide") do
		local radius = guide.Size.Y * M / 2 + EDGE
		local axis = at(hosts.cf(guide), -guide.Size.X * M / 2 + 2 * EDGE, 0, 0) * END
		rim(m, "Boot", axis, 2 * radius, 2 * radius, 4 * EDGE, radius, EDGE, P.Brass)
	end
	for _, post in parts(C.one(room, "Pilates"), "PulleyPost") do
		local radius = post.Size.Y * M / 2 + EDGE
		local axis = at(hosts.cf(post), -post.Size.X * M / 2 + EDGE, 0, 0) * END
		rim(m, "Mount", axis, 2 * radius, 2 * radius, 2 * EDGE, radius, EDGE, P.Stainless)
	end
end

local function build(parent: Instance, hosts: Hosts)
	local wing = C.one(hosts.fitout, "Wellness")
	local spa = C.one(wing, Room.Spa)
	washrooms(parent, hosts)
	water(parent, hosts, spa, C.one(wing, Room.West))
	changing(parent, hosts, C.one(wing, Room.Changing))
	sauna(parent, hosts, C.one(spa, Room.Sauna))
	daybeds(parent, hosts, spa)
	filters(parent, hosts, C.one(wing, Room.Plant))
	gym(parent, hosts, C.one(wing, Room.Gym))
end

return table.freeze({ build = build })
