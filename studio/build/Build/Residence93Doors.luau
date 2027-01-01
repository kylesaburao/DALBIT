--!strict
-- Each portal streams as one unit. Its model children alone move, one
-- anchored leaf per track. Signed travels follow the sensor's local X.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Form = require("./Residence93Form")
local Plan = require("./Residence93Plan")
local Inserts = require("./Residence93Architecture").inserts
local Ground = require("./Residence93FinishesPlan")
local Motion = require("./ResidenceDoorsPlan")
local Door = require("../ResidenceDoor")
local Bind = require("./Residence93")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local SOUND = table.freeze({
	[Plan.sound.Cinema] = Bind.Room.Cinema,
	[Plan.sound.Karaoke] = Bind.Room.Karaoke,
	[Plan.sound.Listening] = Bind.Room.Listening,
})
local ROOMS: { [string]: Plan.Room } = table.freeze({
	[Bind.Room.Cinema] = Plan.rooms.Cinema,
	[Bind.Room.Karaoke] = Plan.rooms.Karaoke,
	[Bind.Room.Listening] = Plan.rooms.Listening,
})
local BOTH = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local GAP = Motion.gap
local REVEAL = K.Detail.PANELLING_REVEAL * M
local BEAD = K.Detail.BRASS_LINE_D * M
local WAIST = K.Plan.COUNTER_Z * M
local SILL = K.Detail.SKIRTING_H * M
local STILE = 4 * BEAD
local PULL = STILE - 2 * REVEAL
local HEIGHT = 3 * SILL
local VERTICAL = CFrame.Angles(math.pi / 2, 0, 0)
local NAME = table.freeze({
	panel = "Core",
	sensor = "Sensor",
	band = "Inlay",
	grip = "FingerPull",
	lip = "Escutcheon",
	jamb = "Stile",
	rib = "Flute",
	shoe = "Shoe",
	header = "Cap",
	skin = "Field",
})

type Wall = Plan.Wall
type Doorway = Plan.Door
type Leaf = Motion.Leaf
type Piece = (string, number, number, number, number, number, number, N.Finish) -> BasePart
type Profile = (string, number, number, number, number, number, number, number, N.Finish) -> ()

-- The backplate sits below the open brass lip. On the two sides of
-- the moving panel the entire fitting occupies just the veneer depth.
local function pull(shape: Profile, panel: Leaf, face: number, inset: number)
	local pad = GAP / 3
	local x = (STILE - panel.width) / 2 + inset
	local y = panel.depth / 2 - GAP
	local z = WAIST + HEIGHT / 2
	shape(NAME.grip, x, face * (y + pad / 2), z, PULL, HEIGHT, pad, PULL / 2, P.BlackStone)
	shape(NAME.lip, x, face * (y + 2 * pad), z, PULL, HEIGHT, 2 * pad, PULL / 2, P.Brass)
end

local function frame(box: Piece, shape: Profile, panel: Leaf, bottom: number, top: number)
	local stile = BEAD
	local width = panel.width - 2 * stile
	for _, sign in BOTH do
		local x = sign * (panel.width - stile) / 2
		box(NAME.jamb, x, 0, bottom, stile, panel.depth, top, P.Fin)
		local y = sign * (panel.depth - GAP) / 2
		for _, edge in BOTH do
			box("GlazingBead", edge * (width - GAP) / 2, y, bottom + stile, GAP, GAP, top - stile, P.Brass)
		end
		box("SettingBlock", 0, y, bottom + stile, width - 2 * GAP, GAP, bottom + stile + REVEAL, P.Brass)
		if panel.leading then
			pull(shape, panel, sign, stile)
		end
	end
	box(NAME.shoe, 0, 0, bottom, width, panel.depth, bottom + BEAD, P.Fin)
	box(NAME.header, 0, 0, top - BEAD, width, panel.depth, top, P.Fin)
end

local function timber(
	box: Piece,
	shape: Profile,
	d: Doorway,
	panel: Leaf,
	bottom: number,
	top: number,
	finish: N.Finish
)
	local width = panel.width
	local depth = panel.depth
	local rail = STILE
	for _, face in BOTH do
		local y = face * (depth - GAP) / 2
		if d.concealed then
			-- No exposed pull. Match the fine vertical grooves of the
			-- adjacent walnut cheeks.
			local steps = math.max(1, math.round(width / SILL))
			for i = 1, steps do
				local pitch = width / steps
				box(NAME.rib, (i - 0.5) * pitch - width / 2, y, bottom, pitch - GAP, GAP, top, P.Walnut)
			end
		else
			local field = width - 2 * rail
			box(NAME.shoe, 0, y, bottom, field, GAP, SILL, P.Fin)
			local function fieldAt(lo: number, hi: number)
				shape(NAME.skin, 0, y, (lo + hi) / 2, field - 2 * GAP, hi - lo - 2 * GAP, GAP, BEAD, finish)
			end
			fieldAt(SILL, WAIST)
			box(NAME.band, 0, y, WAIST, field, GAP, WAIST + REVEAL, P.Brass)
			fieldAt(WAIST + REVEAL, top - rail)
			box(NAME.header, 0, y, top - rail, field, GAP, top, P.Walnut)
			box(NAME.jamb, (width - rail) / 2, y, bottom, rail, GAP, top, P.Walnut)
			local x = (rail - width) / 2
			if panel.leading then
				box(NAME.jamb, x, y, bottom, rail, GAP, WAIST - GAP, P.Walnut)
				box(NAME.jamb, x, y, WAIST + HEIGHT + GAP, rail, GAP, top, P.Walnut)
				pull(shape, panel, face, 0)
			else
				box(NAME.jamb, x, y, bottom, rail, GAP, top, P.Walnut)
			end
		end
	end
end

local function leaf(
	parent: Model,
	w: Wall,
	d: Doorway,
	panel: Leaf,
	index: number,
	sensor: BasePart,
	u: number,
	v: number,
	yaw: number
)
	local model = N.model(parent, `Leaf{index}`)
	local function shape(
		name: string,
		x: number,
		y: number,
		z: number,
		width: number,
		height: number,
		depth: number,
		radius: number,
		finish: N.Finish
	)
		local a, b = F.offset(u, v, yaw, panel.x + math.sign(panel.travel) * x, panel.offset + y)
		local cf = N.cf(a, b, w.base + z, yaw) * VERTICAL
		if name == NAME.lip then
			Form.rimAt(model, name, cf, width, height, depth, radius, REVEAL, finish, DECOR)
		else
			Form.place(model, name, cf, width, height, depth, radius, finish, DECOR)
		end
	end
	local function piece(
		name: string,
		x: number,
		y: number,
		lo: number,
		width: number,
		depth: number,
		hi: number,
		finish: N.Finish
	): BasePart
		local a, b = F.offset(u, v, yaw, panel.x + math.sign(panel.travel) * x, panel.offset + y)
		return N.boxAt(model, name, a, b, w.base + (lo + hi) / 2, width, depth, hi - lo, yaw, finish, DECOR)
	end
	local bottom, top = Motion.bottom, d.head - 2 * GAP
	local margin = if d.framed then BEAD else 0
	local width = panel.width - 2 * margin
	local core = if d.framed then Inserts[w.skin] or K.SeoulTowers.Finish.TowerClearGlass else P.Fin
	local root = piece(NAME.panel, 0, 0, bottom + margin, width, panel.depth - 2 * GAP, top - margin, core)
	if d.framed then
		frame(piece, shape, panel, bottom, top)
	else
		local finish = if w.skin == "Acoustic" then P.CharcoalWool elseif w.skin == "Walnut" then P.Walnut else P.Oak
		timber(piece, shape, d, panel, bottom, top, finish)
	end
	model.PrimaryPart = root
	model:SetAttribute(Door.Closed, sensor.CFrame:ToObjectSpace(root.CFrame))
	model:SetAttribute(Door.Travel, panel.travel / M)
end

local function portal(parent: Instance, w: Wall, d: Doorway)
	local m, flush = K.chunk(d.name)
	local u, v, yaw =
		if w.alongV then w.at else d.centre, if w.alongV then d.centre else w.at, if w.alongV then 90 else 0
	local sensor =
		N.boxAt(m, NAME.sensor, u, v, w.base + d.head / 2, d.width, Door.Depth * M, d.head, yaw, P.Invisible, DECOR)
	sensor.CanQuery = false
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.PrimaryPart = sensor
	local start, stop = Plan.recess(d)
	local left, right = d.centre - d.width / 2 - start, stop - d.centre - d.width / 2
	local panels = Motion.leaves(d.width, left, right)
	assert(#panels == d.leaves, "Residence93Doors: mechanism mismatch " .. d.name)
	for i, panel in panels do
		leaf(m, w, d, panel, i, sensor, u, v, yaw)
	end
	if d.sound ~= nil then
		local room = assert(SOUND[d.sound], "Residence93Doors: unbound sound door")
		local space = if d.concealed then Plan.rooms.Vestibule else ROOMS[room]
		local bounds = Ground.extend(space)
		-- The solid acoustic backing starts above the decorative lining.
		-- The vestibule has no dropped ceiling and keeps its own volume.
		local ceiling = if d.concealed then space.ceiling else space.ceiling + BEAD
		local a = sensor.CFrame:PointToObjectSpace(N.cf(bounds.u0, bounds.v0, 0).Position)
		local b = sensor.CFrame:PointToObjectSpace(N.cf(bounds.u1, bounds.v1, ceiling).Position)
		Bind.door(
			sensor,
			room,
			Vector3.new(math.min(a.X, b.X), a.Y, math.min(a.Z, b.Z)),
			Vector3.new(math.max(a.X, b.X), b.Y, math.max(a.Z, b.Z))
		)
	end
	m:AddTag(Door.Tag)
	flush(parent)
end
local function build(parent: Instance)
	for _, w in Plan.walls do
		for _, d in w.doors do
			if d.leaves > 0 then
				portal(parent, w, d)
			end
		end
	end
end
return table.freeze({ build = build, portal = portal, core = NAME.panel, sensor = NAME.sensor })
