-- Table detail near the player, on each client (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item
-- 22: TableDetail"). The server keeps every table's setting and food as TableItems entries under
-- Workspace.DalbitFood/Settings/<key> and Tables/<key>, and each grill piece as one slab Part under Grills/<key>; this
-- builds them into Workspace.<Kit.Food.Detail.ClientFolder>/<key>, the client's own.
-- Every Kit.Food.Detail.ScanSeconds it decides which tables are near (TableDetail.scan: the player's floor,
-- TableItems.floorOf, against each table folder's Floor, and within Radius of its Centre; a near table goes far only past
-- Radius plus Hysteresis). A near table's entries are built with their recipe's full, a far one's with its simple (none
-- when it has none); an entry is rebuilt when its table swaps or an attribute changes (its recipe's update shows a
-- change on a full model when it can; a new Pivot moves it), and holds no model while Held. A near table's grill pieces
-- get their meat (FoodRecipes.onSlab) on the slab, following it as it turns, the slab hidden here
-- (LocalTransparencyModifier); a far one's show the slab. Every model carries TableKey and ItemId (the entry's name, a
-- slab's name), and TableDetail.live maps it back (entryOf, slabOf; pieces maps a slab to its meat) for FoodClient's
-- clicks and colours.
-- The recipes: FoodRecipes', and builder1's SettingRecipes when ReplicatedStorage.DalbitFood has it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TableDetailClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TableDetail = require(folder:WaitForChild("TableDetail"))
local TableItems = require(folder:WaitForChild("TableItems"))
local FoodRecipes = require(folder:WaitForChild("FoodRecipes"))

local D, E = Kit.Food.Detail, Kit.Food.Eat
local A = D.Attr
local PIECE_ID = require(folder:WaitForChild("Grill")).ATTR.Id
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

local near: { [string]: boolean } = {}

-- ---------------------------------------------------------------- entries
-- entry -> { entry, key, model, dirty }
local records: { [Instance]: any } = {}

local function stamp(model: Instance, key: string, id: string)
	model:SetAttribute(A.TableKey, key)
	model:SetAttribute(A.ItemId, id)
end

local function drop(rec)
	if rec.model then
		live.entryOf[rec.model] = nil
		rec.model:Destroy()
		rec.model = nil
	end
end

local function build(rec)
	drop(rec)
	rec.dirty = false
	rec.full = near[rec.key] == true
	local entry = rec.entry
	if not entry.Parent then
		return
	end
	local attrs = TableItems.read(entry)
	local def = TableDetail.recipe(attrs[A.Recipe])
	if attrs[A.Held] == true or not def then
		return
	end
	local fn = if rec.full then def.full else def.simple
	if not fn then
		return
	end
	local ok, model = pcall(fn, ownFolder(rec.key), attrs, entry)
	if not ok then
		warn("TableDetail: " .. tostring(attrs[A.Recipe]) .. " at " .. rec.key .. ": " .. tostring(model))
	elseif typeof(model) == "Instance" then
		stamp(model, rec.key, entry.Name)
		live.entryOf[model] = entry
		rec.model = model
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

local function changed(rec, name: string)
	local model = rec.model
	if model and name == A.Pivot then
		model:PivotTo(rec.entry:GetAttribute(A.Pivot))
		return
	end
	if model and rec.full and name ~= A.Held and name ~= A.Recipe then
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
	local rec = { entry = entry, key = key }
	records[entry] = rec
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
	if not near[rec.key] or not slab.Parent then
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
end

local function removeSlab(slab: Instance)
	local rec = slabs[slab]
	if rec then
		slabs[slab] = nil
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

-- every table folder now: key -> { centre, floor } from any of its folders that carries them, and the folders
-- { folder, kind } (watched once the decision is made, so a new table's entries are built once)
local function tables(): ({ [string]: any }, { any })
	local out, folders = {}, {}
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	if not root then
		return out, folders
	end
	for _, pair in { { E.TablesFolder, "entries" }, { Kit.Food.Table.SettingsFolder, "entries" }, { E.GrillsFolder, "slabs" } } do
		local r = root:FindFirstChild(pair[1])
		for _, f in if r then r:GetChildren() else {} do
			table.insert(folders, { f, pair[2] })
			local centre, floor = f:GetAttribute(A.Centre), f:GetAttribute(A.Floor)
			if typeof(centre) == "Vector3" and not out[f.Name] then
				out[f.Name] = { centre = centre, floor = floor }
			end
		end
	end
	return out, folders
end

-- ---------------------------------------------------------------- the scan
local function scan()
	unwatchGone()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	local at = if rootPart then rootPart.Position elseif camera then camera.CFrame.Position else nil
	local all, folders = tables()
	local now, swapped = TableDetail.scan(all, at, at and TableItems.floorOf(at), near, D)
	near = now
	for _, pair in folders do
		watch(pair[1], pair[2])
	end
	if #swapped == 0 then
		return
	end
	local swap = {}
	for _, key in swapped do
		swap[key] = true
	end
	-- (a folder watched just now was built at its table's new state)
	for _, rec in records do
		if swap[rec.key] and rec.full ~= (near[rec.key] == true) then
			build(rec)
		end
	end
	for _, rec in slabs do
		if swap[rec.key] and (rec.model ~= nil) ~= (near[rec.key] == true) then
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
