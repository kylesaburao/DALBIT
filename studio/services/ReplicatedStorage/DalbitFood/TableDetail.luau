-- Table detail near the player (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item 22:
-- TableDetail"): the recipes that turn a TableItems entry into a model, the flair registry, the near and far decision,
-- and the client's live registry. Each client's TableDetailClient script builds every entry with its recipe: full while
-- it is near (the player's floor, within Kit.Food.Detail.Radius; a near one goes far only past Radius plus Hysteresis),
-- simple otherwise. A table whose folders carry a Centre is judged as one (its Centre and Floor: a grill table swaps
-- all at once); a table whose folders carry none (a tablet place's, TableItems.table with no centre) is judged per
-- entry, each by its own Pivot's position and floor. The server builds a held item's copy with the same full recipe.
--
--   TableDetail.define(recipe, { full, simple?, update? })   the recipe's builders:
--       full(parent, attrs, entry) -> Model                  the whole piece, built into parent at attrs.Pivot
--       simple(parent, attrs, entry) -> Model?               the far piece (nil, or a simple that returns nil: nothing)
--       update(model, attrs, changedName) -> boolean         shows one attribute's change on a full model; true when it
--                                                            did, else the entry is rebuilt (a simple one always is)
--       attrs are TableItems.read(entry): Pivot (a CFrame), Seed, Food, FlairId and the rest
--   TableDetail.recipe(recipe) -> the definition, or nil
--   TableDetail.flair(slot, fn(itemId, attrs) -> Model?)     6c's flair builder for a slot (Chopsticks, Cup, Plate, Tongs);
--                                                            then tells every onFlair listener the slot, so a builder
--                                                            registered after the first scan reaches the pieces built
--                                                            before it
--   TableDetail.onFlair(cb(slot)) -> remove()                 a listener for flair registrations (TableDetailClient's:
--                                                            it rebuilds the live entries that asked for that slot)
--   TableDetail.flairFor(slot) -> fn?                        that builder
--   TableDetail.wear(slot, id, attrs) -> Model?             flair id (an entry's FlairId) built by the slot's builder:
--                                                            anchored, decor, unparented; nil without an id or a
--                                                            builder, or when the builder fails or gives no Model.
--                                                            A call with an id notes its slot, builder or not
--   TableDetail.worn() -> { [slot] = true }                  the slots wear was called for with an id since the last
--                                                            call, then cleared: a client reads it round each build
--   TableDetail.near(wasNear, sameFloor, distance, cfg) -> boolean   one decision (cfg: Radius, Hysteresis)
--   TableDetail.scan(units, at, floor, near, cfg) -> near', changed   every unit's: units { [id] = { centre, floor } }
--       (centre and at anything with X, Y, Z; a unit is a table judged as one, by its key, or one entry of a table
--       judged per entry, by the client's id for it, each kind in its own scan), near the set of near ids before; near'
--       the set now, changed the ids that moved, sorted
--   TableDetail.live                                          one client's models, shared by its scripts:
--       entryOf [model] = entry; byKey [table key][model] = entry (the same models grouped by table, so a scan reads
--       one table's at a time); slabOf [model] = slab; pieces [slab] = the near meat model on it
--   TableDetail.track(key, model, entry)                      records an entry's built model in entryOf and byKey
--   TableDetail.untrack(key, model)                           forgets it in both
-- Pure Luau at require (no Roblox API but in wear, and warn where it exists), so the offline tests drive it. ModuleScript at
-- ReplicatedStorage.DalbitFood.TableDetail. Mirror of studio/services/ReplicatedStorage/DalbitFood/TableDetail.luau in
-- the project folder.
local TableDetail = {}

local recipes: { [string]: any } = {}
local flairs: { [string]: any } = {}
local flairListeners: { (string) -> () } = {}
local asked: { [string]: boolean } = {}

function TableDetail.define(recipe: string, def)
	assert(type(def) == "table" and type(def.full) == "function", "TableDetail.define: " .. tostring(recipe) .. " has no full")
	recipes[recipe] = def
end

function TableDetail.recipe(recipe: string?)
	return if recipe then recipes[recipe] else nil
end

function TableDetail.flair(slot: string, fn)
	flairs[slot] = fn
	for _, cb in table.clone(flairListeners) do
		local ok, err = pcall(cb, slot)
		if not ok then
			(warn or print)("TableDetail: a flair listener for " .. slot .. ": " .. tostring(err)) -- print offline
		end
	end
end

function TableDetail.onFlair(cb: (string) -> ()): () -> ()
	table.insert(flairListeners, cb)
	return function()
		local i = table.find(flairListeners, cb)
		if i then
			table.remove(flairListeners, i)
		end
	end
end

function TableDetail.worn(): { [string]: boolean }
	local out = asked
	asked = {}
	return out
end

function TableDetail.flairFor(slot: string)
	return flairs[slot]
end

function TableDetail.wear(slot: string, id: any, attrs): Model?
	local build = flairs[slot]
	if id ~= nil then
		asked[slot] = true
	end
	if id == nil or not build then
		return nil
	end
	local ok, model = pcall(build, id, attrs)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		if not ok then
			warn("TableDetail: the " .. slot .. " flair " .. tostring(id) .. ": " .. tostring(model))
		end
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	return model
end

-- ---------------------------------------------------------------- near and far

function TableDetail.near(wasNear: boolean, sameFloor: boolean, distance: number, cfg): boolean
	if not sameFloor then
		return false
	end
	return distance <= cfg.Radius + (if wasNear then cfg.Hysteresis else 0)
end

function TableDetail.scan(units, at, floor: string?, near: { [string]: boolean }, cfg): ({ [string]: boolean }, { string })
	local now, changed = {}, {}
	for key, t in units do
		local d = 0
		if at and t.centre then
			local dx, dy, dz = t.centre.X - at.X, t.centre.Y - at.Y, t.centre.Z - at.Z
			d = math.sqrt(dx * dx + dy * dy + dz * dz)
		end
		local is = at ~= nil and t.centre ~= nil
			and TableDetail.near(near[key] == true, floor ~= nil and t.floor == floor, d, cfg)
		if is then
			now[key] = true
		end
		if is ~= (near[key] == true) then
			table.insert(changed, key)
		end
	end
	for key in near do
		if units[key] == nil then
			table.insert(changed, key) -- it went (its folders or its entry): nothing of it is near now
		end
	end
	table.sort(changed)
	return now, changed
end

-- ---------------------------------------------------------------- one client's models

TableDetail.live = {
	entryOf = setmetatable({}, { __mode = "k" }),
	byKey = {},
	slabOf = setmetatable({}, { __mode = "k" }),
	pieces = setmetatable({}, { __mode = "k" }),
}

function TableDetail.track(key: string, model: Instance, entry: Instance)
	local live = TableDetail.live
	live.entryOf[model] = entry
	local models = live.byKey[key]
	if models == nil then
		models = setmetatable({}, { __mode = "k" })
		live.byKey[key] = models
	end
	models[model] = entry
end

function TableDetail.untrack(key: string, model: Instance)
	local live = TableDetail.live
	live.entryOf[model] = nil
	local models = live.byKey[key]
	if models ~= nil then
		models[model] = nil
	end
end

return TableDetail
