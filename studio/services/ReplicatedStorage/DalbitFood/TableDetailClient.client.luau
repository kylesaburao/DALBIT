-- Table detail near the player, on each client (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item
-- 22: TableDetail"). The server keeps every table's setting and food as TableItems entries under
-- Workspace.DalbitFood/Settings/<key> and Tables/<key>, and each grill piece as one slab Part under Grills/<key>; this
-- builds them into Workspace.<Kit.Food.Detail.ClientFolder>/<key>, the client's own.
-- Every Kit.Food.Detail.ScanSeconds it decides what is near (TableDetail.scan: the player's floor, TableItems.floorOf,
-- and within Radius; a near one goes far only past Radius plus Hysteresis): a table whose folders carry a Centre as
-- one, by its folders' Floor and its Centre (a grill table swaps all at once); a table whose folders carry none (a
-- tablet place's) per entry, each by its Pivot's position and the floor of it (kept until the Pivot changes), a new
-- entry decided as it comes. A near entry is built with its recipe's full, a far one with its simple (none when it has
-- none); an entry is rebuilt when its own state swaps or an attribute changes (its recipe's update shows a change on a
-- full model when it can; a new Pivot moves it), and holds no model while Held. A near table's grill pieces
-- get their meat (FoodRecipes.onSlab) on the slab, following it as it turns, the slab hidden here
-- (LocalTransparencyModifier); a far one's show the slab. Every model carries TableKey and ItemId (the entry's name, a
-- slab's name), and TableDetail.live maps it back (entryOf and byKey, slabOf; pieces maps a slab to its meat) for
-- FoodClient's clicks and colours.
-- Flair: a build notes the flair slots its recipe asked for with the entry's FlairId (TableDetail.worn); when 6c
-- registers a slot's builder later (TableDetail.flair, after the first scan), every entry whose build asked for that
-- slot is built again, so it wears the flair (a Cup on a glass, a Plate on a plate, the setting's slots alike).
-- The recipes: FoodRecipes', and builder1's SettingRecipes when ReplicatedStorage.DalbitFood has it.
-- Meshes (brief 72; docs/detail-notes/72/runtime-switch.md section 2.4): an entry whose item's meshes are ready
-- (FoodMeshModels.ready) is built full at every distance and never flips near and far, and its recipe's update shows
-- every change it can; a meshed stew pot that simmers shows its next spoonful at the time restage gives (restaged, not
-- rebuilt). A grill piece whose meat is meshed (Kit.Food.Mesh.SlabRecipe on the slab's attributes) gets its meat at
-- every distance, as its table's near pieces do. The templates are place content present before this runs, so no item
-- becomes ready later in the session.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TableDetailClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TableDetail = require(folder:WaitForChild("TableDetail"))
local TableItems = require(folder:WaitForChild("TableItems"))
local FoodRecipes = require(folder:WaitForChild("FoodRecipes"))
local FoodMeshModels = require("./FoodMeshModels")

local D, E = Kit.Food.Detail, Kit.Food.Eat
local SLAB_RECIPE = Kit.Food.Mesh.SlabRecipe
local A = D.Attr
local GRILL_ATTR = require(folder:WaitForChild("Grill")).ATTR
local PIECE_ID, PIECE_LENGTH = GRILL_ATTR.Id, GRILL_ATTR.Length
local live = TableDetail.live
local player = Players.LocalPlayer

FoodRecipes.register(TableDetail)
do
	local settings = folder:FindFirstChild("SettingRecipes")
	if settings then
		local ok, err = pcall(function()
			require(settings :: ModuleScript).register(TableDetail)
		end)
		if not ok then
			warn("TableDetail: SettingRecipes did not register: " .. tostring(err))
		end
	end
end

local own = workspace:FindFirstChild(D.ClientFolder) or Instance.new("Folder")
own.Name = D.ClientFolder
own.Parent = workspace

local function ownFolder(key: string): Instance
	local f = own:FindFirstChild(key)
	if not f then
		f = Instance.new("Folder")
		f.Name = key
		f.Parent = own
	end
	return f
end

-- the near decisions: the tables judged as one (by key) and the entries of the tables judged per entry (by their
-- record's id), with those tables' keys and the player's point and floor at the last scan
local near: { [string]: boolean } = {}
local nearEntry: { [string]: boolean } = {}
local perEntry: { [string]: boolean } = {}
local lastAt: Vector3?, lastFloor: string? = nil, nil

-- ---------------------------------------------------------------- entries
-- entry -> { entry, key, id, model, dirty, full, meshed (its item's meshes ready), timer (a simmering pot's next
-- spoonful), pivot, unit, slots (the flair slots its build asked for) }
local records: { [Instance]: any } = {}
local nextId = 0

-- an entry's point and floor for its own decision ({ centre, floor }, TableDetail.scan's unit), kept until its Pivot
-- changes; nil without a Pivot
local function unitOf(rec)
	local pivot = rec.entry:GetAttribute(A.Pivot)
	if typeof(pivot) ~= "CFrame" then
		return nil
	end
	if rec.pivot ~= pivot then
		rec.pivot = pivot
		rec.unit = { centre = pivot.Position, floor = TableItems.floorOf(pivot.Position) }
	end
	return rec.unit
end

-- whether an entry is near now: its own decision at a table judged per entry, else its table's
local function nearOf(rec): boolean
	return if perEntry[rec.key] then nearEntry[rec.id] == true else near[rec.key] == true
end

local function stamp(model: Instance, key: string, id: string)
	model:SetAttribute(A.TableKey, key)
	model:SetAttribute(A.ItemId, id)
end

local function drop(rec)
	if rec.timer then
		task.cancel(rec.timer)
		rec.timer = nil
	end
	if rec.model then
		TableDetail.untrack(rec.key, rec.model)
		rec.model:Destroy()
		rec.model = nil
	end
end

-- a simmering pot's next spoonful shown at `changeAt` (the server's time), and the one after it
local function nextStage(rec, changeAt: number?)
	if changeAt == nil then
		return
	end
	rec.timer = task.delay(math.max(0, changeAt - workspace:GetServerTimeNow()), function()
		rec.timer = nil
		local model = rec.model
		if model and records[rec.entry] == rec then
			nextStage(rec, FoodMeshModels.restage(model, TableItems.read(rec.entry)))
		end
	end)
end

local function build(rec)
	drop(rec)
	rec.dirty = false
	rec.full = nearOf(rec)
	local entry = rec.entry
	if not entry.Parent then
		return
	end
	local attrs = TableItems.read(entry)
	local def = TableDetail.recipe(attrs[A.Recipe])
	if attrs[A.Held] == true or not def then
		return
	end
	rec.meshed = FoodMeshModels.ready(attrs[A.Recipe], attrs)
	local fn = if rec.full or rec.meshed then def.full else def.simple
	if not fn then
		return
	end
	TableDetail.worn() -- clear: what this build asks for is its own
	local ok, model = pcall(fn, ownFolder(rec.key), attrs, entry)
	rec.slots = TableDetail.worn()
	if not ok then
		warn("TableDetail: " .. tostring(attrs[A.Recipe]) .. " at " .. rec.key .. ": " .. tostring(model))
	elseif typeof(model) == "Instance" then
		stamp(model, rec.key, entry.Name)
		TableDetail.track(rec.key, model, entry)
		rec.model = model
		if rec.meshed then
			nextStage(rec, FoodMeshModels.restage(model :: Model, attrs))
		end
	end
end

-- several attributes set together rebuild once
local function later(rec)
	if not rec.dirty then
		rec.dirty = true
		task.defer(function()
			if rec.dirty and records[rec.entry] == rec then
				build(rec)
			end
		end)
	end
end

-- a flair slot's builder registered (6c's, maybe after these were built): every entry whose build asked for it again
TableDetail.onFlair(function(slot: string)
	for _, rec in records do
		if rec.slots and rec.slots[slot] then
			later(rec)
		end
	end
end)

local function changed(rec, name: string)
	local model = rec.model
	if model and name == A.Pivot then
		model:PivotTo(rec.entry:GetAttribute(A.Pivot))
		return
	end
	if model and (rec.full or rec.meshed) and name ~= A.Held and name ~= A.Recipe then
		local def = TableDetail.recipe(rec.entry:GetAttribute(A.Recipe))
		if def and def.update then
			local ok, done = pcall(def.update, model, TableItems.read(rec.entry), name)
			if ok and done then
				return
			end
		end
	end
	later(rec)
end

local function addEntry(entry: Instance, key: string)
	if records[entry] or not entry:IsA("Configuration") then
		return
	end
	nextId += 1
	local rec = { entry = entry, key = key, id = tostring(nextId) }
	records[entry] = rec
	-- an entry of a table judged per entry is decided as it comes, so it is built once
	local unit = perEntry[key] and unitOf(rec)
	if unit and TableDetail.scan({ [rec.id] = unit }, lastAt, lastFloor, {}, D)[rec.id] then
		nearEntry[rec.id] = true
	end
	rec.conn = entry.AttributeChanged:Connect(function(name)
		changed(rec, name)
	end)
	build(rec)
end

local function removeEntry(entry: Instance)
	local rec = records[entry]
	if rec then
		records[entry] = nil
		rec.conn:Disconnect()
		drop(rec)
	end
end

-- ---------------------------------------------------------------- grill pieces
-- slab -> { slab, key, model, conn }
local slabs: { [Instance]: any } = {}

local function slabDrop(rec)
	if rec.model then
		live.slabOf[rec.model] = nil
		rec.model:Destroy()
		rec.model = nil
	end
	if rec.follow then
		rec.follow:Disconnect()
		rec.follow = nil
	end
	live.pieces[rec.slab] = nil
	rec.slab.LocalTransparencyModifier = 0
end

local function slabBuild(rec)
	slabDrop(rec)
	local slab = rec.slab
	rec.meshed = FoodMeshModels.ready(SLAB_RECIPE, slab:GetAttributes())
	if not (near[rec.key] or rec.meshed) or not slab.Parent then
		return
	end
	local ok, model = pcall(FoodRecipes.onSlab, ownFolder(rec.key), slab)
	if not ok then
		warn("TableDetail: the meat on " .. slab.Name .. " at " .. rec.key .. ": " .. tostring(model))
		return
	end
	if model then
		stamp(model, rec.key, slab.Name)
		live.slabOf[model] = slab
		live.pieces[slab] = model
		rec.model = model
		slab.LocalTransparencyModifier = 1
		rec.follow = slab:GetPropertyChangedSignal("CFrame"):Connect(function()
			FoodRecipes.follow(model, slab)
		end)
	end
end

local function addSlab(slab: Instance, key: string)
	if slabs[slab] or not slab:IsA("BasePart") or slab:GetAttribute(PIECE_ID) == nil then
		return
	end
	local rec = { slab = slab, key = key }
	slabs[slab] = rec
	slabBuild(rec)
	-- a cut shortens the piece: its meat is built again at its new length
	rec.length = slab:GetAttributeChangedSignal(PIECE_LENGTH):Connect(function()
		slabBuild(rec)
	end)
end

local function removeSlab(slab: Instance)
	local rec = slabs[slab]
	if rec then
		slabs[slab] = nil
		rec.length:Disconnect()
		slabDrop(rec)
	end
end

-- ---------------------------------------------------------------- the table folders
-- table folder -> { key, kind ("entries" | "slabs"), conns }
local watched: { [Instance]: any } = {}

local function watch(f: Instance, kind: string)
	if watched[f] then
		return
	end
	local key = f.Name
	local add = if kind == "slabs" then addSlab else addEntry
	local remove = if kind == "slabs" then removeSlab else removeEntry
	local w = { key = key, kind = kind }
	watched[f] = w
	w.conns = {
		f.ChildAdded:Connect(function(c)
			add(c, key)
		end),
		f.ChildRemoved:Connect(remove),
	}
	for _, c in f:GetChildren() do
		add(c, key)
	end
end

local function unwatchGone()
	for f, w in watched do
		if not f:IsDescendantOf(workspace) then
			for _, c in w.conns do
				c:Disconnect()
			end
			watched[f] = nil
		end
	end
	for entry in records do
		if not entry:IsDescendantOf(workspace) then
			removeEntry(entry)
		end
	end
	for slab in slabs do
		if not slab:IsDescendantOf(workspace) then
			removeSlab(slab)
		end
	end
end

-- every table folder now: key -> { centre, floor } from any of its folders that carries them, the keys judged per
-- entry (entry folders and none of the key's folders carrying a Centre), and the folders { folder, kind } (watched once
-- the decision is made, so a new table's entries are built once)
local function tables(): ({ [string]: any }, { [string]: boolean }, { any })
	local out, entryKeys, folders = {}, {}, {}
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	if not root then
		return out, entryKeys, folders
	end
	for _, pair in
		{ { E.TablesFolder, "entries" }, { Kit.Food.Table.SettingsFolder, "entries" }, { E.GrillsFolder, "slabs" } }
	do
		local r = root:FindFirstChild(pair[1])
		for _, f in if r then r:GetChildren() else {} do
			table.insert(folders, { f, pair[2] })
			local centre, floor = f:GetAttribute(A.Centre), f:GetAttribute(A.Floor)
			if typeof(centre) == "Vector3" and not out[f.Name] then
				out[f.Name] = { centre = centre, floor = floor }
			end
			if pair[2] == "entries" then
				entryKeys[f.Name] = true
			end
		end
	end
	for key in entryKeys do
		if out[key] then
			entryKeys[key] = nil
		end
	end
	return out, entryKeys, folders
end

-- ---------------------------------------------------------------- the scan
local function scan()
	unwatchGone()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	local at = if rootPart then rootPart.Position elseif camera then camera.CFrame.Position else nil
	local floor = at and TableItems.floorOf(at)
	local all, entryKeys, folders = tables()
	local now, swapped = TableDetail.scan(all, at, floor, near, D)
	near, perEntry, lastAt, lastFloor = now, entryKeys, at, floor
	-- (a folder watched just now is built at its table's new state, its per-entry ones decided as they come)
	for _, pair in folders do
		watch(pair[1], pair[2])
	end
	local units = {}
	for _, rec in records do
		local unit = perEntry[rec.key] and unitOf(rec)
		if unit then
			units[rec.id] = unit
		end
	end
	nearEntry = TableDetail.scan(units, at, floor, nearEntry, D)
	-- only an entry whose state swapped is built again
	for _, rec in records do
		if rec.full ~= nearOf(rec) and not rec.meshed then
			build(rec)
		end
	end
	if #swapped == 0 then
		return
	end
	local swap = {}
	for _, key in swapped do
		swap[key] = true
	end
	for _, rec in slabs do
		if swap[rec.key] and (rec.model ~= nil) ~= (near[rec.key] == true or rec.meshed == true) then
			slabBuild(rec)
		end
	end
end

while true do
	local ok, err = pcall(scan)
	if not ok then
		warn("TableDetail: " .. tostring(err))
	end
	task.wait(D.ScanSeconds)
end
