-- The live table setting (phase 6b1, decision 7; docs/detail-notes/6b/interfaces.md, "Setting"): a STUB with the
-- contract's names, which builder1's live setting (brief 22 A5) replaces inside. While a grill is sat its empty
-- setting's parts are hidden (Transparency 1, CanQuery off; never destroyed), all but the table number's
-- (Kit.Food.Table.KeepVisible), and each occupied seat gets a plate where the empty setting had its plate nearest that
-- seat; when the sitting ends the plates go and every hidden part gets back its exact values.
-- The diners' plates are TableItems entries (recipe Plate, data the clients' TableDetail builds) in
-- Workspace.<Kit.Food.Eat.WorkspaceFolder>.<Kit.Food.Table.SettingsFolder>.<GrillKey> (TableItems.table: its Centre and
-- Floor), each with its "Seat".
--
-- A grill's empty setting is registered under its key: by the runtime (the grill tables' TableSetting_<x>_<y> chunks,
-- matched in ServerScriptService.DalbitFood.Food), and by start for every part, or every BasePart of a Model or Folder,
-- carrying the attribute Kit.Grills.SettingOf = "<GrillKey>" (the trench's sections), now and as they come.
--
--   Setting.start()                 -- registers the attribute-marked settings now and as they appear
--   Setting.register(key, parts)    -- adds parts to the grill's empty setting (hidden at once while it is sat)
--   Setting.seat(key)               -- hides the empty setting and lays a plate at each occupied seat that has none;
--                                   -- called again as diners sit, it lays only the missing plates
--   Setting.clear(key)              -- the plates go, the empty setting comes back
--   Setting.plateOf(key, seat)      -- the diner's Plate entry, or nil
--   Setting.registered(key)         -- whether the grill has empty-setting parts registered
--   Setting.spot(key, r)            -- x, y, z, yaw: the plan point (and bearing) for the next delivered item of
--                                   -- footprint radius r on the table, clear of the places; clear frees them all.
--                                   -- The stub lays a ring round the grill (Kit.Food.Table.FoodRing out from the pan,
--                                   -- FoodPitch apart; a full ring starts another further out)
--   Setting.hide(parts, keep) / Setting.restore(memo) -- the pure bookkeeping (plain stand-ins in the offline tests)
-- A player's tableware flair (6c's, builder5; stored here, placed by the live setting):
--   Setting.equip(player, set?)     -- the player's set { Chopsticks?, Cup?, Plate?, Tongs? }; nil clears it
--   Setting.flairOf(player)         -- the set, or nil
--   Setting.flairBuilder(slot, fn)  -- the builder for a slot's flair (a key of the set), kept by slot
--   Setting.builders                -- slot -> fn
-- Mirror of studio/services/ServerScriptService/DalbitFood/Setting.luau in the project folder.
local Setting = {}

type Memo = { { part: any, Transparency: number, CanQuery: boolean } }
type State = { parts: { any }, memo: Memo?, plates: { [any]: any }, slot: number }

local states: { [string]: State } = {}

local function stateOf(key: string): State
	local s = states[key]
	if not s then
		s = { parts = {}, memo = nil, plates = {}, slot = 0 }
		states[key] = s
	end
	return s
end

-- hides every part not named in keep, remembering its exact values; returns the memo
function Setting.hide(parts: { any }, keep: { [string]: boolean }): Memo
	local memo = {}
	for _, p in parts do
		if not keep[p.Name] then
			table.insert(memo, { part = p, Transparency = p.Transparency, CanQuery = p.CanQuery })
			p.Transparency = 1
			p.CanQuery = false
		end
	end
	return memo
end

-- puts back what hide changed, exactly
function Setting.restore(memo: Memo)
	for _, m in memo do
		m.part.Transparency = m.Transparency
		m.part.CanQuery = m.CanQuery
	end
end

local function T()
	local ServerStorage = game:GetService("ServerStorage")
	return require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit")).Food
end

function Setting.register(key: string, parts: { any })
	local s = stateOf(key)
	local added = {}
	for _, p in parts do
		if not table.find(s.parts, p) then
			table.insert(s.parts, p)
			table.insert(added, p)
		end
	end
	if s.memo then
		for _, m in Setting.hide(added, T().Table.KeepVisible) do
			table.insert(s.memo, m)
		end
	end
end

-- the hidden setting's plate nearest the seat, as a plan point (x, y, z of its foot); nil when it has none
local function platePoint(s: State, seat: BasePart, Kit): (number?, number?, number?)
	local plateName = Kit.Food.Table.SettingPlate
	local best, bestD = nil, math.huge
	for _, p in s.parts do
		if p.Name == plateName and p.Parent then
			local d = (p.Position - seat.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	if not best then
		return nil, nil, nil
	end
	local v = best.Position
	-- a Kit.cylinder's local X is its axis: its height
	return v.X, -v.Z, v.Y - Kit.Y0 - best.Size.X / 2
end

local function plateFolder(key: string, food, TableItems, centre: Vector3): Instance
	local root = workspace:FindFirstChild(food.Eat.WorkspaceFolder)
	if not root then
		root = Instance.new("Folder")
		root.Name = food.Eat.WorkspaceFolder
		root.Parent = workspace
	end
	local settings = root:FindFirstChild(food.Table.SettingsFolder)
	if not settings then
		settings = Instance.new("Folder")
		settings.Name = food.Table.SettingsFolder
		settings.Parent = root
	end
	return settings:FindFirstChild(key) or TableItems.table(settings, key, centre)
end

function Setting.seat(key: string)
	local s = stateOf(key)
	local food = T()
	if not s.memo then
		s.memo = Setting.hide(s.parts, food.Table.KeepVisible)
	end
	local Tables = require(script.Parent:WaitForChild("Tables")) :: any
	local TableItems = require(game:GetService("ReplicatedStorage"):WaitForChild("DalbitFood"):WaitForChild("TableItems")) :: any
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	for _, seat in Tables.seatsOf(key) do
		if seat.Occupant and not (s.plates[seat] and s.plates[seat].Parent) then
			local x, y, z = platePoint(s, seat, Kit)
			if not x then
				-- no empty-setting plate to stand in for: between the seat and the grill, past the grill's edge
				local plane, r = Tables.plane(key)
				if plane then
					local toward = Vector3.new(seat.Position.X - plane.X, 0, seat.Position.Z - plane.Z)
					local at = plane.Position + (if toward.Magnitude > 0 then toward.Unit else Vector3.zero)
						* (r + food.Table.FoodRing)
					x, y, z = at.X, -at.Z, at.Y - Kit.Y0 + Kit.Detail.GRATE_DROP
				end
			end
			if x then
				local ok, entry = pcall(function()
					local f = plateFolder(key, food, TableItems, (Tables.plane(key) :: CFrame).Position)
					local e = TableItems.add(f, "Plate", TableItems.pivot(x, y, z, 0), {})
					TableItems.seat(e, seat)
					return e
				end)
				if ok then
					s.plates[seat] = entry
				else
					warn("Setting: a plate at " .. key .. ": " .. tostring(entry))
				end
			end
		end
	end
end

function Setting.clear(key: string)
	local s = states[key]
	if not s then
		return
	end
	s.slot = 0
	for _, m in s.plates do
		m:Destroy()
	end
	table.clear(s.plates)
	if s.memo then
		Setting.restore(s.memo)
		s.memo = nil
	end
end

function Setting.spot(key: string, _r: number): (number, number, number, number)
	local Tables = require(script.Parent:WaitForChild("Tables")) :: any
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	local food = Kit.Food.Table
	local plane, pan = Tables.plane(key)
	local s = stateOf(key)
	local ringR = pan + food.FoodRing
	local i = s.slot
	local perRing = math.max(1, math.floor(2 * math.pi * ringR / food.FoodPitch))
	while i >= perRing do
		i -= perRing
		ringR += food.FoodPitch
		perRing = math.max(1, math.floor(2 * math.pi * ringR / food.FoodPitch))
	end
	s.slot += 1
	local a = 2 * math.pi * i / perRing
	local at = plane.Position + Vector3.new(0, Kit.Detail.GRATE_DROP, 0) + Vector3.new(math.cos(a), 0, -math.sin(a)) * ringR
	return at.X, -at.Z, at.Y - Kit.Y0, math.deg(a)
end

function Setting.registered(key: string): boolean
	local s = states[key]
	return s ~= nil and #s.parts > 0
end

function Setting.plateOf(key: string, seat: any): Instance?
	local s = states[key]
	local m = s and s.plates[seat]
	return if m and m.Parent then m else nil
end

-- every BasePart a marked instance stands for
local function partsOf(d: Instance): { BasePart }
	if d:IsA("BasePart") then
		return { d }
	end
	local out = {}
	if d:IsA("Model") or d:IsA("Folder") then
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(out, p)
			end
		end
	end
	return out
end

local started = false
function Setting.start()
	if started then
		return
	end
	started = true
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	local attr = Kit.Grills.SettingOf
	local function look(d: Instance)
		local key = d:GetAttribute(attr)
		if type(key) == "string" then
			Setting.register(key, partsOf(d))
		end
	end
	for _, d in workspace:GetDescendants() do
		look(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		-- a Model's parts are added after it: its key is read once it is filled
		if d:GetAttribute(attr) ~= nil then
			task.defer(look, d)
		end
	end)
end

-- ---------------------------------------------------------------- flair (stored; the live setting places it)
local flair: { [any]: any } = {}
Setting.builders = {} :: { [string]: any }

function Setting.equip(player: any, set: any?)
	flair[player] = set
end

function Setting.flairOf(player: any): any?
	return flair[player]
end

function Setting.flairBuilder(slot: string, fn: any)
	Setting.builders[slot] = fn
end

return Setting
