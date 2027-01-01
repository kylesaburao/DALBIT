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
local function portrait(art: Instance, removed: { Instance }): () -> ()
	local panel = C.one(art, Figures.titles[1])
	local figure = C.one(panel, Figures.names.portrait)
	local inlay = C.one(figure, Figures.names.inlay)
	local outgoing: { [Instance]: boolean } = {}
	for _, obj in removed do
		outgoing[obj] = true
	end
	local cloth, edgings = 0, 0
	local fixed: { [BasePart]: { home: Instance, cf: CFrame, size: Vector3 } } = {}
	for _, piece in figure:GetDescendants() do
		if not piece:IsA("BasePart") then
			continue
		end
		local home = assert(piece.Parent, piece.Name)
		if not outgoing[piece] then
			fixed[piece] = { home = home, cf = piece.CFrame, size = piece.Size }
		elseif home == figure and (piece.Name == Figures.names.cutout or piece.Name == Figures.names.cloth) then
			cloth += 1
		elseif home == inlay and piece.Name == Figures.names.fillet then
			edgings += 1
		else
			error("Residence93HallSwap: protected Tokyo detail " .. piece.Name)
		end
	end
	assert(cloth == 32 and edgings == 10, "Residence93HallSwap: unexpected Tokyo garment stock")
	return function()
		for item, original in fixed do
			assert(
				item.Parent == original.home and item.CFrame == original.cf and item.Size == original.size,
				"Residence93HallSwap: changed Tokyo detail " .. item.Name
			)
		end
	end
end

local function plan(root: Instance): Detail.Plan
	local fixed = architecture(root)
	local art = C.one(root, Survey.names.art)
	local relief, removed = Art.preview(root)
	local unchanged = portrait(art, removed)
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

return table.freeze({ prepare = prepare, restore = restore })
