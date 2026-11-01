-- The grills' and tablet places' registry (phase 6b1; docs/detail-notes/6b/interfaces.md, "Tables" and "TabletPlace"):
-- every grill a diner cooks on, by its GrillKey, with its seats, its size class, its cooking plane and its Grill record (ReplicatedStorage.DalbitFood.Grill,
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
--   Tables.seatsOf(key)         -- its Seats (a grill's or a tablet place's)
--   Tables.ofSeat(seat)         -- the grill or tablet place key a Seat belongs to, or nil
--   Tables.plane(key)           -- the cooking plane's centre (a CFrame, +Y up), its inscribed radius, its half
--                               -- extents (X, Z in the plane's frame) and whether it is round (a grill table's pan)
--                               -- or its rectangle (a trench section)
--   Tables.partOf(key)          -- the grill's Part
--   Tables.modelOf(key)         -- the table's Model (the Seats' holder), or nil for a trench section
--   Tables.plateOf(key, seat)   -- the diner's Plate entry (Setting.plateOf)
--   Tables.grillKeyOf(seat)     -- the grill key a Seat belongs to, or nil (nil at a tablet place's seats)
--
-- Tablet places (decisions 24-30; Kit.Food.Table's TabletPlace names): a place with a tablet and no grill (the glass
-- bar, UMBRA, ECLIPSE, the cart, the jeongja) is an Attachment named TabletPlaceName, tagged TabletPlaceTag, anywhere in
-- the Workspace, with its TabletPlaceAttribute (a Kit.Food.Menu.Places entry) and TabletPlaceKeyAttribute (its key), and
-- an ObjectValue TabletPlaceSeats naming its seats (a Folder of ObjectValues to the Seats, as a trench section's, or a
-- Folder or Model holding them). A tablet place's key has seats, a place and an anchor: ofSeat and seatsOf answer for it
-- as for a grill's; it has no grill, no size, no plane, no Part, no Model and no setting (grillOf, size, plane, partOf,
-- modelOf are nil, and it is not in all()). A key is a grill's or a place's, never both: the one registered first keeps
-- it.
--   Tables.syncPlaces()         -- reads every tagged Attachment and makes the places the registry's: new ones in, gone
--                               -- ones out, a changed place, anchor or seat list taken again (the runtime calls it
--                               -- every pass, so a place added or removed later follows within a pass)
--   Tables.places()             -- the tablet places' keys, sorted
--   Tables.placeOf(key)         -- a tablet place's menu place, or nil (a grill's key, or none)
--   Tables.anchorOf(key)        -- a tablet place's Attachment, or nil
--   Tables.titleOf(key)         -- a tablet place's own title-row words (its T.TabletPlaceTitleAttribute), or nil
--   Tables.hasTablet(key)       -- whether a tablet place builds a tablet (false for T.TabletPlaceTabletAttribute =
--                               -- false; false for a grill's key or none)
--   Tables.tabletKeyOf(key, from?, reach?) -- the key whose tablet takes a tablet place's pieces with no top
--                               -- (FoodRules.tabletKey: its own, else another key of its place with a tablet), or nil;
--                               -- with from (a seat's position) and reach, only a tablet whose anchor is within reach
--                               -- of from: its own, else the nearest
--   Tables.configure(T, grillCfg, names, menu) / Tables.add(key, part, seats, size, model) / Tables.setPlaces(list) /
--   Tables.reset()              -- the registry's pure core, which start and syncPlaces drive and the offline tests
--                               -- call with stand-ins (T: Kit.Food.Table; grillCfg: Kit.Food.Grill; names: Kit.Grills;
--                               -- menu: Kit.Food.Menu;
--                               -- list: { { key, place, anchor, seats, name?, tablet? } }, the places now; it returns the keys it
--                               -- refused, key -> "taken")
-- Mirror of studio/services/ServerScriptService/DalbitFood/Tables.luau in the project folder.
local Grill = require(if script then game:GetService("ReplicatedStorage"):WaitForChild("DalbitFood"):WaitForChild("Grill")
	else "../../ReplicatedStorage/DalbitFood/Grill")
local FoodRules = require(if script then script.Parent:WaitForChild("FoodRules") else "./FoodRules")

local Tables = {}

type Entry = { key: string, part: any, seats: { any }, size: string, grill: Grill.GrillRecord, model: any? }
type Place = { key: string, place: string, anchor: any, seats: { any }, name: string?, tablet: boolean? }

local T, grillCfg, N, M = nil, nil, nil, nil
local entries: { [string]: Entry } = {}
local placeEntries: { [string]: Place } = {}
local seatKey: { [any]: string } = {}
local connections: { RBXScriptConnection } = {}

function Tables.configure(t, g, names, menu)
	T, grillCfg, N, M = t, g, names, menu
end

function Tables.reset()
	table.clear(entries)
	table.clear(placeEntries)
	table.clear(seatKey)
end

-- registers a grill: its record is made here; a key already taken by another Part (or a place) keeps the first
-- (nil, "taken")
function Tables.add(key: string, part: any, seats: { any }, size: string, model: any?): (Entry?, string?)
	local old = entries[key]
	if (old and old.part ~= part) or placeEntries[key] then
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

-- the places now, as the registry's: a key a grill holds, or one an earlier record in `list` took, is refused unless
-- the registered place's own anchor carries it (that one is kept); a seat a grill holds stays the grill's
function Tables.setPlaces(list: { Place }): { [string]: string }
	local refused, keep = {}, {}
	for _, r in list do
		local old = placeEntries[r.key]
		if entries[r.key] then
			refused[r.key] = "taken"
		elseif keep[r.key] == nil or (old and old.anchor == r.anchor and keep[r.key].anchor ~= r.anchor) then
			if keep[r.key] then
				refused[r.key] = "taken"
			end
			keep[r.key] = r
		else
			refused[r.key] = "taken"
		end
	end
	for seat, key in seatKey do
		if placeEntries[key] then
			seatKey[seat] = nil
		end
	end
	table.clear(placeEntries)
	for key, r in keep do
		placeEntries[key] = { key = key, place = r.place, anchor = r.anchor, seats = r.seats, name = r.name,
			tablet = r.tablet ~= false }
		for _, seat in r.seats do
			if seatKey[seat] == nil then
				seatKey[seat] = key
			end
		end
	end
	return refused
end

function Tables.places(): { string }
	local out = {}
	for key in placeEntries do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Tables.placeOf(key: string): string?
	local e = placeEntries[key]
	return e and e.place
end

function Tables.anchorOf(key: string): any?
	local e = placeEntries[key]
	return e and e.anchor
end

function Tables.titleOf(key: string): string?
	local e = placeEntries[key]
	return e and e.name
end

function Tables.hasTablet(key: string): boolean
	local e = placeEntries[key]
	return e ~= nil and e.tablet
end

function Tables.tabletKeyOf(key: string, from: Vector3?, reach: number?): string?
	local places = {}
	for k, e in placeEntries do
		places[k] = { place = e.place, tablet = e.tablet,
			d = if from then (e.anchor.WorldPosition - from).Magnitude else nil }
	end
	return FoodRules.tabletKey(key, places, if from then reach else nil)
end

function Tables.grillKeyOf(seat: any): string?
	local key = seat and seatKey[seat]
	return if key and entries[key] then key else nil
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
	local e = entries[key] or placeEntries[key]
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

-- the seats an ObjectValue names: the targets of the ObjectValues in the Folder it points at, and any Seat under it
local function seatsNamed(ref: Instance?): { Seat }?
	if not (ref and ref:IsA("ObjectValue") and ref.Value) then
		return nil
	end
	local out = {}
	for _, v in ref.Value:GetChildren() do
		if v:IsA("ObjectValue") and v.Value and v.Value:IsA("Seat") then
			table.insert(out, v.Value)
		end
	end
	for _, seat in seatsUnder(ref.Value) do
		if not table.find(out, seat) then
			table.insert(out, seat)
		end
	end
	return out
end

-- a tagged grill Part's seats (the contract's two ways) and the Model holding them
local function seatsFor(part: BasePart): ({ Seat }, Model?)
	local named = seatsNamed(part:FindFirstChild(N.Seats))
	if named then
		return named, nil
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

-- the tablet places in the Workspace now; one with bad attributes is left out, with a warning once per reason
local warned: { [Instance]: string } = {}
local warnedKeys: { [string]: boolean } = {}
function Tables.syncPlaces()
	local CollectionService = game:GetService("CollectionService")
	local list = {}
	for _, anchor in CollectionService:GetTagged(T.TabletPlaceTag) do
		if anchor:IsA("Attachment") and anchor.Name == T.TabletPlaceName and anchor:IsDescendantOf(workspace) then
			local r, why = FoodRules.tabletPlace(anchor:GetAttributes(), T, M)
			if r then
				table.insert(list, { key = r.key, place = r.place, anchor = anchor, name = r.name, tablet = r.tablet,
					seats = seatsNamed(anchor:FindFirstChild(T.TabletPlaceSeats)) or {} })
				warned[anchor] = nil
			elseif warned[anchor] ~= why then
				warned[anchor] = why
				warn("Tables: a tablet place left out (" .. tostring(why) .. "): " .. anchor:GetFullName())
			end
		end
	end
	for anchor in warned do
		if not anchor:IsDescendantOf(workspace) then
			warned[anchor] = nil
		end
	end
	local refused = Tables.setPlaces(list)
	for key in refused do
		if not warnedKeys[key] then
			warnedKeys[key] = true
			warn("Tables: a tablet place's key " .. key .. " is taken by a grill or another place; the first is kept")
		end
	end
	for key in warnedKeys do
		if not refused[key] then
			warnedKeys[key] = nil
		end
	end
end

function Tables.start(building: Instance)
	local CollectionService = game:GetService("CollectionService")
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	Tables.configure(Kit.Food.Table, Kit.Food.Grill, Kit.Grills, Kit.Food.Menu)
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
