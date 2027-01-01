--!strict
-- In Edit, compare prepare's detached world rows, all pages and forecast
-- before calling install with a fresh journal. Never frame the prepared
-- stage again. Restore this journal before any earlier residence recovery.
local K = require("../Kit")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local Craft = require("./Residence93Craft")
local Gallery = require("./Residence93CraftGallery")
local Art = require("./Residence93HallArt")
local C = require("./Residence93CraftKit")
local Figures = require("./ResidenceArtFiguresPlan")
local N = require("./ResidenceNative")
local NAME = Gallery.names

local function architecture(root: Instance): Instance
	return C.one(C.one(C.one(root, Craft.root), Survey.names.gallery), NAME.solid)
end

local function originals(stair: Instance, home: Instance, removed: { Instance })
	local count = #C.parts(stair, "CapRail")
	local expected: { [string]: number } = {
		[NAME.seat] = count,
		[NAME.timber] = count,
		[NAME.keeper] = 2 * count,
	}
	if stair.Name == NAME.balcony then
		local posts = #C.parts(stair, NAME.post)
		expected.Capital, expected.Saddle = posts, posts
		expected[NAME.rose], expected[NAME.enamel] = posts, posts
	end
	for key, total in expected do
		local stock = C.parts(home, key)
		assert(#stock == total, "Residence93HallSwap: unexpected count " .. key)
		for _, item in stock do
			assert(item:IsA(if key == NAME.enamel then "Part" else "UnionOperation"), "Residence93HallSwap: " .. key)
			table.insert(removed, item)
		end
	end
end

local function independent(item: Instance, locked: boolean)
	assert(#item:GetTags() == 0, "Residence93HallSwap: tagged " .. item.Name)
	for key in item:GetAttributes() do
		assert(locked and key == K.STRUCTURAL, "Residence93HallSwap: unexpected attribute " .. key)
	end
	if item:IsA("BasePart") then
		assert(
			item.Anchored
				and not item.CanCollide
				and not item.CanTouch
				and not item.CastShadow
				and item.Locked == locked
				and locked == (item:GetAttribute(K.STRUCTURAL) == true)
				and #item:GetChildren() == 0,
			"Residence93HallSwap: altered " .. item.Name
		)
	else
		assert(item:IsA("Model") and item.PrimaryPart == nil, "Residence93HallSwap: unexpected " .. item.Name)
	end
end

-- Count the two fitted stocks separately. Every remaining part in the
-- Tokyo portrait, including all hair, face and city pieces, stays in its
-- original parent with its exact geometry. No height-based selection.
local function portrait(art: Instance, removed: { Instance }, expected: number, trim: number): () -> ()
	local panel = C.one(art, Figures.titles[1])
	local figure = C.one(panel, Figures.names.portrait)
	local inlay = C.one(figure, Figures.names.inlay)
	local outgoing: { [Instance]: boolean } = {}
	for _, obj in removed do
		outgoing[obj] = true
	end
	local cloth, edgings, kept = 0, 0, 0
	local fixed: { [BasePart]: { home: Instance, cf: CFrame, size: Vector3, color: Color3, stock: Enum.Material } } = {}
	for _, piece in figure:GetDescendants() do
		if not piece:IsA("BasePart") then
			continue
		end
		local home = assert(piece.Parent, piece.Name)
		if not outgoing[piece] then
			fixed[piece] =
				{ home = home, cf = piece.CFrame, size = piece.Size, color = piece.Color, stock = piece.Material }
			kept += 1
		elseif home == figure and (piece.Name == Figures.names.cutout or piece.Name == Figures.names.cloth) then
			cloth += 1
		elseif home == inlay and piece.Name == Figures.names.fillet then
			edgings += 1
		else
			error("Residence93HallSwap: protected Tokyo detail " .. piece.Name)
		end
	end
	assert(cloth == expected and edgings == trim and kept == 770, "Residence93HallSwap: unexpected stock")
	return function()
		for item, original in fixed do
			assert(
				item.Parent == original.home
					and item.CFrame == original.cf
					and item.Size == original.size
					and item.Color == original.color
					and item.Material == original.stock,
				"Residence93HallSwap: changed Tokyo detail " .. item.Name
			)
		end
	end
end

local function plan(root: Instance): Detail.Plan
	local fixed = architecture(root)
	local art = C.one(root, Survey.names.art)
	local relief, removed = Art.preview(root)
	local unchanged = portrait(art, removed, 50, 10)
	local marks = #removed
	local added: { Swap.Addition } = { { item = relief, home = art } }
	local host = C.hosts(root, Frame.cframe(K.Building, K.Y0))
	local blank = Instance.new("Folder")
	for _, stair in C.one(root, Survey.names.steps):GetChildren() do
		local home = C.one(fixed, stair.Name)
		originals(stair, home, removed)
		local rail = Gallery.handrail(blank, stair, host)
		K.structural(rail)
		local entry: Swap.Addition = { item = rail, home = home }
		table.insert(added, entry)
	end
	-- Only the rails start in construction coordinates. The artwork
	-- already uses the mounted glass, paper and metalwork in world space.
	OnFrame.set(blank, K.Building, K.Y0)
	for _, item in blank:GetChildren() do
		item.Parent = nil
	end
	blank:Destroy()
	local function validate()
		unchanged()
		assert(architecture(root) == fixed and C.one(root, Survey.names.art) == art, "Residence93HallSwap: owner")
		for index, item in removed do
			independent(item, index > marks)
		end
		for _, entry in added do
			local item = entry.item
			local rail = entry.home ~= art
			assert(not entry.home:FindFirstChild(item.Name), "Residence93HallSwap: already installed")
			independent(item, rail)
			for _, part in item:GetDescendants() do
				independent(part, rail)
				assert(not part:IsA("BasePart") or part.CanQuery == false, "Residence93HallSwap: queryable fitting")
			end
		end
	end
	return { target = root, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	Survey.storage(root, backup)
	local balcony = C.one(architecture(root), NAME.balcony)
	assert(Swap.replaces(backup, balcony), "Residence93HallSwap: wrong journal")
	return Detail.restore(root, backup, root)
end

local STOCK: { [number]: { [string]: number } } = {
	[1] = {
		HosieryLeft = 1,
		HosieryRight = 1,
		Skirt = 1,
		Blazer = 1,
		Blouse = 1,
		LeftSleeve = 1,
		RightSleeve = 1,
		Lapel = 2,
		Silk = 5,
		Fold = 3,
		Pearl = 1,
	},
	[2] = { Fold = 4, Silk = 9 },
	[4] = { Fold = 4, Silk = 6, Lapel = 1 },
}

local function checkGroup(group: Instance, stock: { [string]: number }?)
	independent(group, false)
	assert(group:IsA("Model"), "Residence93HallSwap: unexpected group")
	local required = if stock ~= nil then table.clone(stock) else nil
	for _, p in group:GetChildren() do
		independent(p, false)
		assert(p:IsA("BasePart") and not p.CanQuery, "Residence93HallSwap: invalid insert")
		if required ~= nil then
			local n = required[p.Name]
			assert(n ~= nil, "Residence93HallSwap: unexpected piece " .. p.Name)
			required[p.Name] = n - 1
		end
	end
	if required ~= nil then
		for _, n in required do
			assert(n == 0, "Residence93HallSwap: incomplete group")
		end
	end
end

local function panel(root: Instance): Detail.Plan
	local art = C.one(root, Survey.names.art)
	local relief = C.one(art, Art.name)
	local removed: { Instance } = {}
	local groups: { [number]: Instance } = {}
	for index in STOCK do
		local group = C.one(relief, Figures.titles[index])
		checkGroup(group, STOCK[index])
		groups[index] = group
		table.insert(removed, group)
	end
	local insert, parts = Art.insert(art)
	for _, p in parts do
		table.insert(removed, p)
	end
	local unchanged = portrait(art, removed, #parts, 0)
	local function validate()
		unchanged()
		assert(C.one(root, Survey.names.art) == art and C.one(art, Art.name) == relief, "Residence93HallSwap: owner")
		for index, group in groups do
			assert(C.one(relief, Figures.titles[index]) == group, "Residence93HallSwap: changed group")
			checkGroup(group, STOCK[index])
		end
		for _, p in parts do
			independent(p, false)
		end
		assert(insert.Name == Figures.titles[1], "Residence93HallSwap: wrong insert")
		checkGroup(insert, nil)
	end
	return { target = art, removed = removed, added = { { item = insert, home = relief } }, validate = validate }
end

local function preparePanel(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, panel)
end

local function restorePanel(root: Instance, backup: Folder): string
	Survey.storage(root, backup)
	local art = C.one(root, Survey.names.art)
	assert(Swap.replaces(backup, C.one(art, Art.name)), "Residence93HallSwap: wrong journal")
	return Detail.restore(root, backup, art)
end

local GROUP = table.freeze({
	Figure = 2,
	Heel = 2,
	Court = 2,
	Skirt = 1,
	Blazer = 1,
	Blouse = 1,
	LeftSleeve = 1,
	RightSleeve = 1,
	Lapel = 2,
	Collar = 2,
	Welt = 2,
	Cuff = 2,
	Placket = 1,
	Button = 4,
})
local P = N.P
local BASE: { [string]: N.Finish } = table.freeze({
	Skirt = P.CharcoalWool,
	Blazer = P.CharcoalWool,
	LeftSleeve = P.CharcoalWool,
	RightSleeve = P.CharcoalWool,
	Lapel = { P.CharcoalWool[1], P.Charcoal[2] },
	Welt = { P.CharcoalWool[1], P.BlackStone[2] },
})

local function surface(p: BasePart, finish: N.Finish)
	independent(p, false)
	assert(p:IsA("UnionOperation") and p.UsePartColor and not p.CanQuery, "Residence93HallSwap: unexpected union")
	assert(
		p.Reflectance == 0 and p.Transparency == 0 and (p.MaterialVariant or "") == "",
		"Residence93HallSwap: coating"
	)
	assert(
		p.Material == (finish[1] :: Enum.Material) and p.Color == (finish[2] :: Color3),
		"Residence93HallSwap: unexpected finish " .. p.Name
	)
end

local function mount(root: Instance): Instance
	return C.one(C.one(C.one(root, Survey.names.art), Art.name), Figures.titles[1])
end

local function tone(root: Instance): Detail.Plan
	local group = mount(root)
	checkGroup(group, GROUP)
	local removed: { Instance } = {}
	local added: { Swap.Addition } = {}
	local pairsToCheck: { { UnionOperation } } = {}
	for _, p in group:GetChildren() do
		local original = BASE[p.Name]
		if original ~= nil then
			assert(p:IsA("UnionOperation"), "Residence93HallSwap: expected solid")
			surface(p, original)
			local copy = assert(p:Clone(), p.Name)
			local ink = Art.inks[p.Name]
			copy.Material = ink[1] :: Enum.Material
			copy.Color = ink[2] :: Color3
			table.insert(removed, p)
			table.insert(added, { item = copy :: Instance, home = group })
			table.insert(pairsToCheck, { p, copy })
		end
	end
	local unchanged = portrait(C.one(root, Survey.names.art), removed, 0, 0)
	local function validate()
		unchanged()
		assert(mount(root) == group, "Residence93HallSwap: moved mount")
		checkGroup(group, GROUP)
		for _, pair in pairsToCheck do
			local a, b = pair[1], pair[2]
			assert(a.Name == b.Name and a.CFrame == b.CFrame and a.Size == b.Size, "Residence93HallSwap: changed cut")
			surface(a, BASE[a.Name])
			surface(b, Art.inks[b.Name])
		end
	end
	return { target = group, removed = removed, added = added, validate = validate }
end

local function prepareTone(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, tone)
end

local function restoreTone(root: Instance, backup: Folder): string
	Survey.storage(root, backup)
	local group = mount(root)
	assert(Swap.replaces(backup, group), "Residence93HallSwap: wrong journal")
	return Detail.restore(root, backup, group)
end

return table.freeze({
	prepare = prepare,
	restore = restore,
	preparePanel = preparePanel,
	restorePanel = restorePanel,
	prepareTone = prepareTone,
	restoreTone = restoreTone,
})
