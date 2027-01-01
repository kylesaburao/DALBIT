--!strict
-- Shielded floor washes on fitted furniture and stair risers. All seats
-- are read in their own frames so both new and installed homes use the
-- same constructor. The entire addition occupies one reversible root.
local N = require("./ResidenceNative")
local R = require("./Residence93")
local Names = require("./Residence93Names")
local Art = require("./ResidenceArt")
local C = require("./Residence93CraftKit")
local Craft = require("./Residence93Craft")
local Gallery = require("./Residence93CraftGallery").names
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local A, Tag, Room = Names.Attr, Names.Tag, Names.Room
local ROOT, FIXTURE = "NightLights", "CaseGlow"
local STOCK = table.freeze({
	benches = "Benches",
	baths = "Vanities",
	vanity = "LitVanity",
	riser = "Riser",
	foot = "Plinth",
	hood = "BronzeRecess",
	lens = "Diffuser",
	crown = "Visor",
})
local BATHS = table.freeze({
	Room.PrimaryBath,
	Room.Suite01Bath,
	Room.Suite02Bath,
	Room.Suite03Bath,
	Room.Suite04Bath,
	Room.WC1,
	Room.WC2,
	Room.WC3,
	Room.WC4,
})
-- The rolled bronze lip shields a downward insert recessed by one welt.
local LIP = K.Detail.WELT_D * M / 2
local DROP = K.Detail.PANELLING_REVEAL * M
local DEPTH = K.Detail.BRASS_LINE_D * M
local SETBACK = K.Detail.BOARD_T * M
local TURN = CFrame.Angles(0, math.pi / 2, 0)
local OFF = Color3.new(0, 0, 0)

local function mount(parent: Model, top: CFrame, width: number, room: string, stair: boolean)
	local m = N.model(parent, room)
	local at = C.offset(top, 0, -DROP / 2, 0)
	local hood = C.rim(m, STOCK.hood, at, width, DEPTH, DROP, DEPTH / 2, LIP, P.Fin)
	if stair then
		-- A closed top carries the housing on the vertical face. On the
		-- horizontal mounts the overhanging board itself closes the recess.
		local cap = C.offset(top, 0, LIP / 2, 0)
		K.structural(C.solid(m, STOCK.crown, cap, width, DEPTH, LIP, DEPTH / 2, P.Fin))
		K.structural(hood)
	end
	local face = C.offset(top, 0, -(DROP - LIP) / 2, 0)
	local d = DEPTH - 2 * LIP
	local lens = C.solid(m, STOCK.lens, face, width - 2 * LIP, d, DROP - LIP, d / 2, P.Glow)
	local lamp = K.light(lens, FIXTURE, Enum.NormalId.Bottom)
	R.light(lamp, room)
	R.glow(lens, room)
	-- Store both full ratings through the normal circuit. Stay dark until
	-- the client has the room state, including during a fresh stream-in.
	lens:SetAttribute(A.NightLight, true)
	lamp:SetAttribute(A.NightLight, true)
	lens.Color, lamp.Brightness = OFF, 0
end

local function underside(parent: Model, base: BasePart, width: number, room: string)
	local size = base.Size * M
	assert(width < size.X and size.Z > SETBACK + DEPTH / 2, "Residence93NightLights: unsupported fixture")
	local top = C.offset(base.CFrame, 0, -size.Y / 2, SETBACK - size.Z / 2)
	mount(parent, top, width, room, false)
end

-- Keep the promenade's end plinths and their fitted shoes clear. The
-- central strip sits one board thickness back from the apron.
local function benches(root: Instance, folder: Folder)
	local walk = C.one(C.one(root, Survey.names.art), Art.promenade)
	local group = N.model(folder, STOCK.benches)
	for _, bay in walk:GetChildren() do
		if bay.Name ~= Gallery.bench then
			continue
		end
		local fitted = C.one(bay, "Marquetry")
		local cap = C.part(fitted, Gallery.cap)
		local feet = C.parts(fitted, STOCK.foot)
		assert(#feet == 2, "Residence93NightLights: bench supports")
		local clear = cap.Size.X / 2
		for _, foot in feet do
			local x = cap.CFrame:PointToObjectSpace(foot.Position).X
			clear = math.min(clear, math.abs(x) - foot.Size.X / 2)
		end
		underside(group, cap, 2 * (clear * M - SETBACK), Room.Gallery)
	end
	assert(#group:GetChildren() == #C.parts(walk, "Pelmet"), "Residence93NightLights: incomplete promenade")
end

-- The halo's actual room binding also covers the spa and bar WCs, where
-- the enclosing model's name differs from the circuit key.
local function bathrooms(root: Instance, folder: Folder)
	local group = N.model(folder, STOCK.baths)
	for _, item in C.one(root, Survey.names.group):GetDescendants() do
		if item.Name ~= STOCK.vanity or not item:IsA("Model") then
			continue
		end
		local base = C.part(item, "Underside")
		local room: string? = nil
		for _, halo in C.parts(item, "Halo") do
			local lamp = C.one(halo, FIXTURE)
			local key = lamp:GetAttribute(A.Room)
			assert(lamp:HasTag(Tag.Light) and type(key) == "string", "Residence93NightLights: unbound halo")
			assert(room == nil or room == key, "Residence93NightLights: mixed washroom circuits")
			room = key
		end
		assert(room ~= nil and table.find(BATHS, room) ~= nil, "Residence93NightLights: unknown vanity")
		underside(group, base, base.Size.X * M / 2, room)
	end
	for _, room in BATHS do
		C.one(group, room)
	end
end

-- The plate gives the outward normal and the exact inner edge of the
-- retained enamel work. Seat the light beside it, below the brass nosing.
local function edge(group: Model, riser: BasePart, plates: { BasePart })
	local paired: { [number]: boolean } = {}
	local cf, size = riser.CFrame, riser.Size * M
	for _, plate in plates do
		local p = cf:PointToObjectSpace(plate.Position)
		if math.abs(p.Y) > K.Detail.JOINT_TOL then
			continue
		end
		local hand, out = math.sign(p.Z), math.sign(p.X)
		assert(not paired[hand] and plate.Locked and riser.Locked, "Residence93NightLights: stair fitting")
		paired[hand] = true
		local width = plate.Size.Z * M / 2
		local z = math.abs(p.Z) * M - width - DROP - width / 2
		assert(z > width / 2 and size.Y / 2 > DROP, "Residence93NightLights: insufficient stair edge")
		local top = C.offset(cf, out * (size.X + DEPTH) / 2, 0, hand * z) * TURN
		mount(group, top, width, Room.Gallery, true)
	end
	assert(paired[-1] and paired[1], "Residence93NightLights: missing kick plate")
end

local function stairs(root: Instance, folder: Folder)
	local gallery = C.one(C.one(root, Craft.root), Survey.names.gallery)
	local fixed = C.one(gallery, Gallery.solid)
	for _, stair in C.one(root, Survey.names.steps):GetChildren() do
		if stair.Name == Gallery.balcony then
			continue
		end
		local group = N.model(folder, stair.Name)
		local plates = C.parts(C.one(fixed, stair.Name .. "Flights"), "KickPlate")
		local landing = C.part(stair, "Rest")
		local height = landing.Position.Y + landing.Size.Y / 2
		local upper, lower = {} :: { BasePart }, {} :: { BasePart }
		for _, riser in C.parts(stair, STOCK.riser) do
			table.insert(if riser.Position.Y > height then upper else lower, riser)
		end
		-- Mark both approaches to the landing plus each flight's ends and centre.
		for _, flight in { upper, lower } do
			table.sort(flight, function(a, b)
				return a.Position.Y > b.Position.Y
			end)
			for _, index in { 1, math.ceil(#flight / 2), #flight } do
				edge(group, flight[index], plates)
			end
		end
	end
end

local function assemble(root: Instance): Folder
	assert(root:FindFirstChild(ROOT) == nil, "Residence93NightLights: already installed")
	local folder = Instance.new("Folder")
	folder.Name = ROOT
	benches(root, folder)
	bathrooms(root, folder)
	stairs(root, folder)
	return folder
end

local function validate(folder: Folder)
	for _, group in folder:GetChildren() do
		local stair = group.Name ~= STOCK.benches and group.Name ~= STOCK.baths
		for _, unit in group:GetChildren() do
			local lens = C.part(unit, STOCK.lens)
			local lamp = C.one(lens, FIXTURE)
			assert(lamp:IsA("SurfaceLight") and lamp.Face == Enum.NormalId.Bottom and lamp.Brightness == 0, lamp.Name)
			assert(lens.Color == OFF and lens:HasTag(Tag.Glow) and lamp:HasTag(Tag.Light), lens.Name)
			assert(
				lamp:GetAttribute(A.Full) == K.Light.CaseGlow.Brightness and lens:GetAttribute(A.Full) == P.Glow[2],
				unit.Name
			)
			for _, output in { lamp, lens } :: { Instance } do
				assert(
					output:GetAttribute(A.NightLight) == true and output:GetAttribute(A.Room) == unit.Name,
					unit.Name
				)
			end
			for _, item in unit:GetChildren() do
				assert(item:IsA("BasePart") and item.Locked == (stair and item ~= lens), item.Name)
				assert(
					not item.CanCollide and not item.CanTouch and not item.CastShadow and not item.CanQuery,
					item.Name
				)
			end
		end
	end
	Survey.inventory(folder)
end

local function build(root: Instance): Folder
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93NightLights: detached root required")
	local folder = assemble(root)
	validate(folder)
	folder.Parent = root
	return folder
end

local function addition(root: Instance): Detail.Plan
	local folder = assemble(root)
	return {
		target = root,
		addition = ROOT,
		removed = {},
		added = { { home = root, item = folder } },
		validate = function()
			validate(folder)
		end,
	}
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, addition)
end

local function restore(root: Instance, backup: Folder): string
	return Detail.restore(root, backup, root, ROOT)
end

return table.freeze({ root = ROOT, build = build, prepare = prepare, restore = restore })
