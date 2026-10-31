-- The grills' registry (phase 6b1; docs/detail-notes/6b/interfaces.md, "Tables"): every grill a diner cooks on, by its
-- GrillKey, with its seats, its size class, its cooking plane and its Grill record (ReplicatedStorage.DalbitFood.Grill,
-- one per grill, created here). The names are Kit.Grills': a grill is a Part tagged Tag with the attributes Key and
-- Size (a Kit.Food.Grill.Capacity key); its top face's centre is the cooking plane's centre, its X and Z sizes the
-- cooking area. Its seats are the targets of the ObjectValues in the Folder (SeatList) its ObjectValue Seats points at
-- (the communal trench's sections, which arrive tagged), or else the Seats under its nearest ancestor Model holding any.
--
-- For the grill tables (the Building's models named by Kit.Food.Table.Kinds that carry SizzleAt, their grill top's
-- centre) start adds that Part itself, named Kit.Grills.Tag in the table's model: invisible, no collision or query,
-- its top on the grate (SizzleAt less Kit.Detail.GRATE_DROP), as wide as the grill's pan (Kit.Food.Table.GrillPan, the
-- grate's diameter); its Key is the model's name and its Size FoodRules.sizeOf its seats.
--
--   Tables.start(building)      -- tags the Building's grill tables and registers every tagged grill, now and as they
--                               -- come (the trench's); again on a new Building (the old registry is dropped)
--   Tables.all()                -- the grill keys, sorted
--   Tables.grillOf(key)         -- the grill's Grill record
--   Tables.size(key)            -- its GrillSize
--   Tables.seatsOf(key)         -- its Seats
--   Tables.ofSeat(seat)         -- the grill key a Seat belongs to, or nil
--   Tables.plane(key)           -- the cooking plane's centre (a CFrame, +Y up), its inscribed radius, its half
--                               -- extents (X, Z in the plane's frame) and whether it is round (a grill table's pan)
--                               -- or its rectangle (a trench section)
--   Tables.partOf(key)          -- the grill's Part
--   Tables.modelOf(key)         -- the table's Model (the Seats' holder), or nil for a trench section
--   Tables.plateOf(key, seat)   -- the diner's Plate entry (Setting.plateOf)
--   Tables.configure(T, grillCfg, names) / Tables.add(key, part, seats, size, model) / Tables.reset()
--                               -- the registry's pure core, which start drives and the offline tests call with
--                               -- stand-ins (T: Kit.Food.Table; grillCfg: Kit.Food.Grill; names: Kit.Grills)
-- Mirror of studio/services/ServerScriptService/DalbitFood/Tables.luau in the project folder.
local Grill = require(if script then game:GetService("ReplicatedStorage"):WaitForChild("DalbitFood"):WaitForChild("Grill")
	else "../../ReplicatedStorage/DalbitFood/Grill")
local FoodRules = require(if script then script.Parent:WaitForChild("FoodRules") else "./FoodRules")

local Tables = {}

type Entry = { key: string, part: any, seats: { any }, size: string, grill: Grill.GrillRecord, model: any? }

local T, grillCfg, N = nil, nil, nil
local entries: { [string]: Entry } = {}
local seatKey: { [any]: string } = {}
local connections: { RBXScriptConnection } = {}

function Tables.configure(t, g, names)
	T, grillCfg, N = t, g, names
end

function Tables.reset()
	table.clear(entries)
	table.clear(seatKey)
end

-- registers a grill: its record is made here; a key already taken by another Part keeps the first (nil, "taken")
function Tables.add(key: string, part: any, seats: { any }, size: string, model: any?): (Entry?, string?)
	local old = entries[key]
	if old and old.part ~= part then
		return nil, "taken"
	end
	if old then
		return old
	end
	local entry = { key = key, part = part, seats = seats, size = size, grill = Grill.new(size, grillCfg), model = model }
	entries[key] = entry
	for _, seat in seats do
		seatKey[seat] = key
	end
	return entry
end

function Tables.remove(key: string)
	local entry = entries[key]
	if entry then
		for _, seat in entry.seats do
			if seatKey[seat] == key then
				seatKey[seat] = nil
			end
		end
		entries[key] = nil
	end
end

function Tables.all(): { string }
	local out = {}
	for key in entries do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Tables.grillOf(key: string): Grill.GrillRecord?
	local e = entries[key]
	return e and e.grill
end

function Tables.size(key: string): string?
	local e = entries[key]
	return e and e.size
end

function Tables.seatsOf(key: string): { any }
	local e = entries[key]
	return if e then e.seats else {}
end

function Tables.ofSeat(seat: any): string?
	return seat and seatKey[seat]
end

function Tables.partOf(key: string): any?
	local e = entries[key]
	return e and e.part
end

function Tables.modelOf(key: string): any?
	local e = entries[key]
	return e and e.model
end

function Tables.plane(key: string): (CFrame?, number?, Vector2?, boolean?)
	local e = entries[key]
	if not e then
		return nil, nil, nil, nil
	end
	local p = e.part
	return p.CFrame * CFrame.new(0, p.Size.Y / 2, 0), math.min(p.Size.X, p.Size.Z) / 2,
		Vector2.new(p.Size.X / 2, p.Size.Z / 2), p:GetAttribute(T.RoundAttribute) == true
end

function Tables.plateOf(key: string, seat: any): Instance?
	local Setting = require(script.Parent:WaitForChild("Setting")) :: any
	return Setting.plateOf(key, seat)
end

-- ---------------------------------------------------------------- the Roblox side
local function seatsUnder(holder: Instance): { Seat }
	local out = {}
	for _, d in holder:GetDescendants() do
		if d:IsA("Seat") then
			table.insert(out, d)
		end
	end
	return out
end

-- a tagged grill Part's seats (the contract's two ways) and the Model holding them
local function seatsFor(part: BasePart): ({ Seat }, Model?)
	local ref = part:FindFirstChild(N.Seats)
	if ref and ref:IsA("ObjectValue") and ref.Value then
		local out = {}
		for _, v in ref.Value:GetChildren() do
			if v:IsA("ObjectValue") and v.Value and v.Value:IsA("Seat") then
				table.insert(out, v.Value)
			end
		end
		return out, nil
	end
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") then
			local seats = seatsUnder(node)
			if #seats > 0 then
				return seats, node
			end
		end
		node = node.Parent
	end
	return {}, nil
end

local function register(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local key, size = part:GetAttribute(N.Key), part:GetAttribute(N.Size)
	if type(key) ~= "string" or type(size) ~= "string" or not grillCfg.Capacity[size] then
		warn("Tables: a tagged grill without a good " .. N.Key .. " and " .. N.Size .. ": " .. part:GetFullName())
		return
	end
	local seats, model = seatsFor(part)
	local _, why = Tables.add(key, part, seats, size, model)
	if why then
		warn("Tables: two grills share the key " .. key .. "; the first is kept: " .. part:GetFullName())
	end
end

local function isGrillTable(m: Instance): boolean
	if not m:IsA("Model") or typeof(m:GetAttribute("SizzleAt")) ~= "Vector3" then
		return false
	end
	for _, pattern in T.Kinds do
		if string.find(m.Name, pattern) then
			return true
		end
	end
	return false
end

-- the grill table's grill Part, added once (a second start finds it)
local function tagTable(m: Model, D)
	local part = m:FindFirstChild(N.Tag)
	if not part then
		local pan = m:FindFirstChild(T.GrillPan, true)
		if not pan then
			warn("Tables: no " .. T.GrillPan .. " in " .. m:GetFullName())
			return
		end
		local r = pan.Size.Y / 2 -- a Kit.cylinder's local X is its axis: Y and Z are its diameter
		local top = m:GetAttribute("SizzleAt") - Vector3.new(0, D.GRATE_DROP, 0)
		part = Instance.new("Part")
		part.Name = N.Tag
		part.Size = Vector3.new(2 * r, D.COPLANAR_SET, 2 * r)
		part.CFrame = CFrame.new(top - Vector3.new(0, D.COPLANAR_SET / 2, 0))
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency, part.CastShadow = 1, false
		part:SetAttribute(N.Key, m.Name)
		part:SetAttribute(N.Size, FoodRules.sizeOf(#seatsUnder(m), T))
		part:SetAttribute(T.RoundAttribute, true) -- the pan's circle; a built grill Part (the trench's) is its rectangle
		part.Parent = m
	end
	if not part:HasTag(N.Tag) then
		part:AddTag(N.Tag)
	end
end

function Tables.start(building: Instance)
	local CollectionService = game:GetService("CollectionService")
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	Tables.configure(Kit.Food.Table, Kit.Food.Grill, Kit.Grills)
	local tag = N.Tag
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	Tables.reset()
	for _, d in building:GetDescendants() do
		if isGrillTable(d) then
			local ok, err = pcall(tagTable, d, Kit.Detail)
			if not ok then
				warn("Tables: " .. d:GetFullName() .. ": " .. tostring(err))
			end
		end
	end
	-- only this Building's grills: an old one still standing keeps its own
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsDescendantOf(building) then
			register(part)
		end
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		-- a section built later may set its attributes just after the tag
		task.defer(function()
			if part:IsDescendantOf(building) then
				register(part)
			end
		end)
	end))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		local key = part:GetAttribute(N.Key)
		if type(key) == "string" and entries[key] and entries[key].part == part then
			Tables.remove(key)
		end
	end))
end

return Tables
