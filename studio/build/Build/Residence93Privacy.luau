--!strict
-- Focused Edit exchange. Keep the library deck, stair, furnishings,
-- portal sensors and all unrelated controls in place. Build the extension on
-- the building frame, and translate the two complete cove fittings intact.
local N = require("./ResidenceNative")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local Swap = require("./Residence93FitoutSwap")
local Plan = require("./Residence93Plan")
local Architecture = require("./Residence93Architecture")
local Structure = require("./Residence93Structure")
local Library = Structure.library
local Furnish = require("./Residence93EastLibrary")
local Craft = require("./Residence93CraftKit")
local Joinery = require("./Residence93CraftSuites")
local Ceiling = require("./Residence93FinishesCeiling")
local Light = require("./Residence93Finishes").names
local Frame = require("../BuildingFrame")
local Doors = require("./Residence93Doors")
local Pools = require("./Residence93WellnessPools")
local Names = require("./Residence93Names")
local Door = require("../ResidenceDoor")
local OnFrame = require("./OnFrame")
local K = N.Kit
local BATH = Pools.screen
local CLEAR = K.SeoulTowers.Finish.TowerClearGlass
local ARCHITECTURE, STRUCTURE = "Architecture", "Structure"
local WALL = Architecture.names
local GLAZING = table.freeze({ [WALL.cheek] = true, [WALL.head] = true, [WALL.glazing] = true })
-- The Edit survey counted only these direct parts above the deck.
-- The stair's identically named courses are nested and remain untouched.
local ENCLOSURE: { [string]: number } = table.freeze({
	Heel = 9,
	Channel = 9,
	ShoeCap = 9,
	GlassSeat = 9,
	[Library.rail] = 4,
	Diffuser = 4,
	LightCove = 4,
	CapMoulding = 4,
	Handrail = 4,
	Newel = 2,
	NewelBand = 2,
	NewelSocket = 2,
	NewelCap = 2,
	GlassHead = 5,
	HeadBead = 5,
	ReadingCorner = 4,
	[Library.pane] = 14,
	PaneGasket = 18,
	Stile = 9,
})
local COVE: { [string]: number } = table.freeze({
	[Light.slot] = 2,
	[Light.cap] = 2,
	[Light.edge] = 4,
	[Light.vane] = 2,
	[Light.gasket] = 2,
	[Light.reveal] = 2,
	[Light.lens] = 1,
	[Light.opal] = 2,
	[Light.tray] = 1,
})
local CENTRES = table.freeze({ { -5, 35 }, { 3.4, 35 } })
local one = Survey.one

local function gallery(fitout: Instance): Instance
	return one(one(fitout, STRUCTURE), Library.name)
end

local function panel(item: Instance): BasePart
	if item:IsA("Model") then
		local core = one(item, Doors.core)
		assert(core:IsA("Part") and item.PrimaryPart == core, "Residence93Privacy: wrong leaf pivot")
		return core
	end
	assert(item:IsA("Part"), "Residence93Privacy: expected fixed pane")
	return item
end

local function check(item: Instance, finish: N.Finish)
	local p = panel(item)
	local fixed = p == item
	assert(
		p.Material == (finish[1] :: Enum.Material) and p.Color == (finish[2] :: Color3),
		"Residence93Privacy: unexpected finish " .. p.Name
	)
	assert(p.Anchored and p.CanCollide == fixed and p.CanTouch == fixed and p.CanQuery ~= false, p.Name)
	assert(p.Locked == fixed and (p:GetAttribute(K.STRUCTURAL) == true) == fixed, "Residence93Privacy: lock")
	assert(#p:GetChildren() == 0 and #p:GetTags() == 0, "Residence93Privacy: attached hardware")
	if not fixed then
		assert(#item:GetTags() == 0, "Residence93Privacy: tagged leaf")
		for _, part in item:GetChildren() do
			assert(part:IsA("BasePart") and part.Anchored and not part.CanCollide and not part.Locked, part.Name)
			assert(#part:GetChildren() == 0 and #part:GetTags() == 0, "Residence93Privacy: leaf attachment")
		end
	end
end

type Collect = (Instance, N.Finish, N.Finish) -> ()
type Stock = { [Plan.Skin]: boolean }
type SelectWall = (Plan.Wall) -> boolean

local function collect(fitout: Instance, selected: SelectWall, replace: Collect)
	local function fixed(owner: Instance, names: { [string]: boolean }, from: N.Finish, to: N.Finish)
		local found = false
		for _, item in owner:GetChildren() do
			if names[item.Name] then
				assert(item:IsA("Part"), "Residence93Privacy: bad stock")
				replace(item, from, to)
				found = true
			end
		end
		assert(found, "Residence93Privacy: missing panes " .. owner.Name)
	end
	local walls, doors = one(fitout, ARCHITECTURE), one(fitout, Survey.names.doors)
	for _, wall in Plan.walls do
		if not selected(wall) then
			continue
		end
		local finish = Architecture.inserts[wall.skin]
		fixed(one(walls, wall.name), GLAZING, CLEAR, finish)
		for _, d in wall.doors do
			local portal = one(doors, d.name)
			assert(portal:IsA("Model") and portal.PrimaryPart ~= nil and portal:HasTag(Door.Tag), d.name)
			local count = 0
			for _, child in portal:GetChildren() do
				if child:IsA("Model") then
					replace(child, CLEAR, finish)
					count += 1
				end
			end
			assert(count == d.leaves, "Residence93Privacy: incomplete " .. d.name)
		end
	end
end

local function verifyCount(count: { [string]: number }, expected: { [string]: number })
	for key, total in expected do
		assert(count[key] == total, "Residence93Privacy: installed stock " .. key)
	end
end

local function enclosure(home: Instance, removed: { Instance }): () -> ()
	local originals: { BasePart } = {}
	for _, p in home:GetChildren() do
		if ENCLOSURE[p.Name] then
			assert(p:IsA("BasePart"), "Residence93Privacy: bad enclosure")
			table.insert(removed, p)
			table.insert(originals, p)
		end
	end
	return function()
		assert(home:FindFirstChild(Library.projection) == nil, "Residence93Privacy: already projected")
		local count: { [string]: number } = {}
		for _, p in originals do
			assert(p.Anchored and p.Locked and p.CanCollide and p:GetAttribute(K.STRUCTURAL), p.Name)
			assert(#p:GetChildren() == 0 and #p:GetTags() == 0, "Residence93Privacy: attached trim")
			if p.Name == Library.pane or p.Name == Library.rail then
				check(p, N.P.Glass)
			end
			count[p.Name] = (count[p.Name] or 0) + 1
		end
		verifyCount(count, ENCLOSURE)
	end
end

local function covePart(p: BasePart)
	assert(p.Anchored and not p.Locked and not p.CanCollide, p.Name)
	local glowing = p.Name == Light.lens or p.Name == Light.opal
	assert(p:HasTag(Names.Tag.Glow) == glowing, "Residence93Privacy: cove glow")
	if glowing then
		assert(p:GetAttribute(Names.Attr.Room) == Names.Room.Library, "Residence93Privacy: cove circuit")
	end
	local children = p:GetChildren()
	if p.Name == Light.lens then
		local lamp = children[1]
		assert(#children == 1 and lamp:IsA("SurfaceLight") and lamp:HasTag(Names.Tag.Light), p.Name)
		assert(lamp:GetAttribute(Names.Attr.Room) == Names.Room.Library, "Residence93Privacy: task circuit")
	else
		assert(#children == 0, "Residence93Privacy: cove attachments")
	end
end

-- Move each original's copy by a single common translation. No light is
-- recomputed, rotated or re-rated, even if its authored state is dimmed.
local function coves(fitout: Instance, removed: { Instance }, added: { Swap.Addition }): () -> ()
	local lights = one(one(fitout, "Finishes"), Light.lights)
	local origin = Frame.cframe(K.Building, K.Y0) * N.cf(0, 0, 0)
	local scale = N.MetresPerStud
	local top = require("./Residence93StructurePlan").roof - K.Detail.BRASS_LINE_D * scale
	local half = 2 * K.Detail.BRASS_LINE * scale
	local pairsToCheck: { { BasePart } } = {}
	for i, bay in Ceiling.studyCoves do
		local old = CENTRES[i]
		local delta = Vector3.new(bay[1] - old[1], 0, old[2] - bay[2]) / scale
		local shift = CFrame.new(origin:VectorToWorldSpace(delta))
		local count: { [string]: number } = {}
		for _, p in lights:GetChildren() do
			if not p:IsA("BasePart") or not COVE[p.Name] then
				continue
			end
			local point = origin:PointToObjectSpace(p.Position) * scale
			if
				math.abs(point.X - old[1]) <= bay[3] / 2
				and math.abs(-point.Z - old[2]) <= half
				and math.abs(point.Y - top) <= half
			then
				count[p.Name] = (count[p.Name] or 0) + 1
				local copy = p:Clone()
				copy.CFrame = shift * p.CFrame
				table.insert(removed, p)
				table.insert(added, { item = copy :: Instance, home = lights })
				table.insert(pairsToCheck, { p, copy })
			end
		end
		verifyCount(count, COVE)
	end
	return function()
		for _, pair in pairsToCheck do
			for _, p in pair do
				covePart(p)
			end
		end
	end
end

local function divider(fitout: Instance, removed: { Instance }, added: { Swap.Addition }): () -> ()
	local spa = one(one(fitout, "Wellness"), Names.Room.Spa)
	local bath = one(spa, BATH.name)
	local wall, lamp = one(bath, BATH.backing), one(bath, BATH.strip)
	table.insert(removed, wall)
	table.insert(removed, lamp)
	local flutes = 0
	for _, p in bath:GetChildren() do
		if p.Name == BATH.flute then
			assert(p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and not p.CanCollide and not p.Locked, p.Name)
			assert(#p:GetChildren() == 0 and #p:GetTags() == 0, "Residence93Privacy: attached flute")
			table.insert(removed, p)
			flutes += 1
		end
	end
	assert(flutes == BATH.count, "Residence93Privacy: incomplete fluting")
	local holder = Instance.new("Folder")
	Pools.screenWall(holder)
	OnFrame.set(holder, K.Building, K.Y0)
	local fresh = one(holder, BATH.strip)
	assert(
		lamp:IsA("Part") and fresh:IsA("Part") and (lamp.Size - fresh.Size).Magnitude <= K.Detail.JOINT_TOL,
		"Residence93Privacy: strip changed"
	)
	-- Preserve the actual authored lamp, including brightness and room bindings.
	local strip = lamp:Clone()
	strip.CFrame = fresh.CFrame
	fresh:Destroy()
	strip.Parent = holder
	for _, item in holder:GetChildren() do
		item.Parent = nil
		table.insert(added, { item = item, home = bath })
	end
	holder:Destroy()
	return function()
		assert(wall:IsA("Part") and wall.Locked and wall.CanCollide and wall:GetAttribute(K.STRUCTURAL), wall.Name)
		assert(#wall:GetChildren() == 0 and #wall:GetTags() == 0, "Residence93Privacy: divider attachments")
		assert(
			math.abs(wall.Size.Y - BATH.height / N.MetresPerStud) < K.Detail.JOINT_TOL,
			"Residence93Privacy: divider height"
		)
		for _, piece in { lamp, strip } do
			assert(piece:HasTag(Names.Tag.Glow) and piece:GetAttribute(Names.Attr.Room) == Names.Room.Spa, piece.Name)
			local children = piece:GetChildren()
			assert(
				#children == 1 and children[1]:IsA("SurfaceLight") and children[1]:HasTag(Names.Tag.Light),
				"Residence93Privacy: wash fixture"
			)
		end
	end
end

-- The gym and pool share a finish but have separate journals. Select by
-- wall schedule before visiting the installed panes and their moving leaves.
local function exchange(
	fitout: Instance,
	selected: SelectWall,
	removed: { Instance },
	added: { Swap.Addition }
): () -> ()
	local checks: { () -> () } = {}
	collect(fitout, selected, function(old, from, to)
		check(old, from)
		local home = assert(old.Parent, old.Name)
		local copy = assert(old:Clone(), old.Name)
		K.finish(panel(copy), to, { CastShadow = to.Transparency == nil })
		table.insert(removed, old)
		table.insert(added, { item = copy, home = home })
		table.insert(checks, function()
			check(old, from)
			check(copy, to)
			if old:IsA("Model") then
				assert(home:IsA("Model") and home:HasTag(Door.Tag) and home.PrimaryPart ~= nil, home.Name)
				for _, attr in { Door.Travel, Door.Closed } do
					local value = old:GetAttribute(attr)
					assert(value ~= nil and copy:GetAttribute(attr) == value, "Residence93Privacy: changed " .. attr)
				end
			end
		end)
	end)
	return function()
		for _, verify in checks do
			verify()
		end
	end
end

local function inserts(fitout: Instance, stock: Stock, removed: { Instance }, added: { Swap.Addition }): () -> ()
	return exchange(fitout, function(wall)
		return stock[wall.skin] == true
	end, removed, added)
end

local function gym(root: Instance): Detail.Plan
	local fitout = one(root, Survey.names.group)
	local wall = one(one(fitout, ARCHITECTURE), Plan.training)
	local portal = one(one(fitout, Survey.names.doors), Names.Room.Gym)
	local sensor = one(portal, Doors.sensor)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	local panels = exchange(fitout, function(w)
		return w.name == Plan.training and w.skin == Plan.panel.smoke
	end, removed, added)
	-- Surveyed infills only. The transom, fixed framing, lighting and
	-- sensor remain attached to their current owners throughout.
	local counts: { [string]: number } = { [WALL.glazing] = 2, [WALL.cheek] = 4, [WALL.head] = 1 }
	local leaves = 0
	for _, part in removed do
		if part.Parent == wall then
			counts[part.Name] -= 1
		else
			assert(part.Parent == portal and part:IsA("Model") and #part:GetChildren() == 15, part.Name)
			leaves += 1
		end
	end
	for name, left in counts do
		assert(left == 0, "Residence93Privacy: gym inventory " .. name)
	end
	assert(leaves == 2, "Residence93Privacy: gym leaves")
	local function validate()
		panels()
		assert(portal:IsA("Model") and portal.PrimaryPart == sensor, "Residence93Privacy: gym sensor")
	end
	return { target = fitout, removed = removed, added = added, validate = validate }
end

local function prepareGym(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, gym)
end

local function restoreGym(root: Instance, backup: Folder): string
	local fitout = one(root, Survey.names.group)
	assert(
		Swap.replaces(backup, one(one(fitout, ARCHITECTURE), Plan.training)),
		"Residence93Privacy: wrong gym journal"
	)
	return Detail.restore(root, backup, fitout)
end

local function assemble(root: Instance): Detail.Plan
	local fitout = one(root, Survey.names.group)
	local walls = one(fitout, ARCHITECTURE)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	local panels = exchange(fitout, function(w)
		return w.name ~= Plan.training and (w.skin == Plan.panel.wood or w.skin == Plan.panel.smoke)
	end, removed, added)
	-- Edit inventory of direct fixed infills and the two portals' leaves.
	assert(#removed == 34, "Residence93Privacy: wrong installed inventory")
	local bath = divider(fitout, removed, added)
	local deck = gallery(fitout)
	local library = one(one(one(fitout, "East"), "NorthRooms"), Names.Room.Library)
	local shell, lighting = enclosure(deck, removed), coves(fitout, removed, added)
	local holder = Instance.new("Folder")
	local study = Furnish.study(K.folder(holder, Survey.names.group))
	local wood = one(one(one(root, "Craft"), "Suites"), Names.Room.Library)
	local trim = N.model(holder, Names.Room.Library)
	Joinery.study(trim, Craft.hosts(holder), study)
	local pieces: { Swap.Addition } = {
		{ item = Architecture.screens(holder), home = walls },
		{ item = Structure.study(holder), home = deck },
		{ item = study, home = library },
	}
	for _, piece in trim:GetChildren() do
		table.insert(pieces, { item = piece, home = wood })
	end
	OnFrame.set(holder, K.Building, K.Y0)
	for _, change in pieces do
		change.item.Parent = nil
		table.insert(added, change)
	end
	holder:Destroy()
	local function validate()
		assert(walls:FindFirstChild(WALL.screens) == nil, "Residence93Privacy: already fitted")
		assert(library:FindFirstChild(Furnish.studyName) == nil, "Residence93Privacy: study occupied")
		panels()
		bath()
		shell()
		lighting()
	end
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	local fitout = one(root, Survey.names.group)
	assert(Swap.replaces(backup, gallery(fitout)), "Residence93Privacy: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({
	prepare = prepare,
	restore = restore,
	inserts = inserts,
	prepareGym = prepareGym,
	restoreGym = restoreGym,
})
