--!strict
-- The visible tray (part of the food loop, Food.server; brief 22 item 42; docs/detail-notes/6b/interfaces.md "6b3" C6
-- "The visible tray"): the food side of FoodBus.trayFor, FoodBus.trayForJob and FoodBus.setDown, which Life's servers
-- call. A ticket's pieces are decided once (FoodLay.plan: the very pieces, seeds and marks FoodLay.lay would lay),
-- shared over one or two walnut trays (TrayRules.split over the board inside Kit.Food.Models.Tray's border) and built on
-- them from their recipes' full (TableDetail, FoodRecipes': the look the table shows). At the set-down each tray's
-- pieces become the table's TableItems entries (FoodLay.place) and leave the tray. A table job with no ticket
-- (SwapGrate, ReplaceWater) gets one tray with its load, which leaves the tray at the set-down.
--
--   FoodTray.NAME                       the shared modules it finds under ReplicatedStorage.DalbitFood, the NPC runtime's
--       Service, its welds' name, the grate's and the MeatPlate kind (FoodRules.layPieces' piece kind)
--   FoodTray.new(m, lay, deps?, seatOf?) -> FoodTray   m: { Kit, Tables, FoodModels, TableItems, shared (ReplicatedStorage.
--       DalbitFood), npcs (ServerScriptService.DalbitNpcs), FoodBus?, root? (where a seat group's holder path starts;
--       default the DataModel) }; lay: FoodLay's; deps: { TableDetail, Spots, FoodModelKit?, FoodMeshModels?, JobKinds?,
--       Clock? } (default: required from m.shared by NAME; JobKinds Service.KIND from m.npcs' NAME.Service; Clock
--       os.clock, the kitchen's clock). Each tray is dressed with its meshes (FoodMeshModels.dress as
--       Kit.Food.Mesh.TrayRecipe, brief 72: the Board kept) where they are ready; without FoodMeshModels it stays parts
--   trayFor(ticket) -> { Model }        ticket: Kitchen's ticket record, of which it reads id, key, owner, items
--       and payload (FoodLay.plan and FoodRules.layPieces read the last four). One or two unparented tray Models
--       (FoodModels.tray, seeded by the ticket's id), each with PrimaryPart Board (FoodNames.TRAY.Base); every part
--       unanchored, massless, not colliding, touching or queried, and welded to the board, so Life welds only the board
--       at the hand. Each piece is a Model on the board carrying Spots.ATTR.Kind, the C1 spot kind it lands on
--       (TrayRules.spotKind), where it has one. A piece takes its footprint on the board: a MeatPlate its stone plate's
--       rectangle (FoodModels.plateSize), any other kind the square round its FoodModels.footprint; it lies as its slot
--       says (TrayRules' turned: a quarter turn). Pieces no tray holds (TrayRules' overflow, or a piece with no
--       footprint) ride with the last tray unseen, with a warning; a ticket whose pieces can't be planned gets no tray
--   pickup(id) -> Pickup?               a ticket's latest pickup (brief 71, the order row's carry start): { at (Clock's
--       seconds at the trayFor call that filled it), trays (the Models it returned still standing) }. The latest call
--       for an id replaces the earlier (a tray given back and filled again restarts the carry); a call that returns no
--       tray stamps nothing; a table job's tray never does. It ends with its last tray's set-down or destruction
--   trayForJob(kind, key, spotId?) -> { Model }   a table job's tray (C6: SwapGrate, ReplaceWater have no ticket):
--       one tray as trayFor's (PrimaryPart Board, welded, unanchored, massless), carrying the job's load
--       (TrayRules.jobLoad) at the board's centre tagged with its spot kind: SwapGrate the clean grate (Kit.Npc.JobProps'
--       fresh SwapGrate blocks) for Grill, ReplaceWater the full steel bottle (its recipe's full model, filled) for Bottle.
--       {} with a warning for any other kind, a key that is not a string or no job kinds (Life not running)
--   setDown(ticket, tray) -> boolean, Player?    The second result confirms a seated diner on a nonempty lay.
--       Called at TraySetDown, once per tray. A tray trayForJob filled takes the job record
--       (JobDone's { kind, key, spot, id } or Service's job; TrayRules.jobMatches) in place of the ticket: its load
--       leaves the tray and nothing on the table changes here (the job's end is FoodBus.JobDone's: EatDrinks.jobDone
--       fills the table's steel bottle again); true. False, with a warning, when the record is another job's or its table is gone (the
--       tray keeps its load). A ticket's tray (it reads the ticket's id and key): at a grill
--       table its pieces laid at the ticket's current key (FoodLay.place: spots, banchan refill on a plan's first, gift
--       marks and card, Owner) and removed from the tray; at a tablet place the tray emptied only (DalbitBars lays the
--       reservation before Delivered); true. False, with a warning, when the ticket's table is gone (the tray keeps
--       its pieces; Life walks it back), the tray is not one trayFor filled (or was set down already), or laying fails.
--       A key that is neither a grill's nor a tablet place's is an NPC party's seat group (Food.foodSpec's g.key): it is
--       there while FoodBus.groupFor(key) gives a group with seats or, with no groupFor, while the instance at its
--       holder path (TrayRules.holderPath) stands; the tray is emptied there and nothing is laid, as Delivered lays
--       nothing at such a key (TrayRules.TARGET.Table)
-- A tray's record lasts until its set-down returns true or the tray is destroyed (its Destroying connection).
-- Values: Kit.Food.Tray, Kit.Food.Models.Tray, Kit.Food.Detail.Attr, Kit.Food.Pour.WaterBottle, Kit.Npc.JobProps.
local FoodNames = require("./FoodNames")
local TrayRules = require("./TrayRules")

local TARGET = TrayRules.TARGET

-- Instances, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Inst = any

-- the modules found by name in m.shared and m.npcs, typed from their fixed places (a type only, never run)
type TableDetail = typeof(require(game.ReplicatedStorage.DalbitFood.TableDetail))
type Spots = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))
type FoodModelKit = typeof(require(game.ReplicatedStorage.DalbitFood.FoodModelKit))
type FoodMeshModels = typeof(require(game.ReplicatedStorage.DalbitFood.FoodMeshModels))
type Service = typeof(require(game.ServerScriptService.DalbitNpcs.Service))

export type Deps = {
	TableDetail: any,
	Spots: any,
	FoodModelKit: any?,
	FoodMeshModels: FoodMeshModels?,
	JobKinds: any?,
	Clock: (() -> number)?,
}

-- the trays a ticket's latest trayFor filled and when
export type Pickup = { at: number, trays: { Inst } }

export type FoodTray = {
	trayFor: (ticket: any) -> { Inst },
	pickup: (id: number) -> Pickup?,
	trayForJob: (kind: string, key: string, spotId: string?) -> { Inst },
	setDown: (ticket: any, tray: Inst) -> (boolean, Player?),
}

-- the table job a tray was filled for (trayForJob)
type Job = { kind: string, key: string, spot: string? }
-- a filled tray: its ticket's plan (FoodLay.Plan) and the plan's piece indices it carries, or the table job it carries
-- the load of; its models on it, and the connection that forgets it when the tray is destroyed
type Record = { plan: any, indices: { number }, job: Job?, models: { Inst }, gone: any }

local FoodTrayModule = {}

FoodTrayModule.NAME = table.freeze({
	TableDetail = "TableDetail",
	Spots = "Spots",
	FoodModelKit = "FoodModelKit",
	FoodMeshModels = "FoodMeshModels",
	Service = "Service",
	Weld = "TrayWeld",
	Grate = "Grate",
	MeatPlate = "MeatPlate",
})
local NAME = FoodTrayModule.NAME

-- offline (the tests) there is no warn
local say: (...any) -> () = if warn ~= nil then warn else print

-- welds every part to the board and makes the whole tray a carried prop: unanchored, massless, not colliding
local function weldToBoard(model: Inst, board: Inst)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p ~= board then
				local w = Instance.new("WeldConstraint")
				w.Name = NAME.Weld
				w.Part0, w.Part1 = board, p
				w.Parent = p
			end
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
	end
end

local function ticketName(ticket: any): string
	return "ticket " .. tostring(if type(ticket) == "table" then ticket.id else ticket)
end

-- a fill fraction: a full bottle
local FULL = 1
-- a quarter turn in the degrees TableItems.pivot takes: a turned slot's yaw
local QUARTER_TURN = 90

function FoodTrayModule.new(m: any, lay: any, deps: Deps?, seatOf: ((Player) -> (string?, Inst?))?): FoodTray
	local Kit, Tables, FoodModels, TableItems = m.Kit, m.Tables, m.FoodModels, m.TableItems
	local d: Deps
	if deps ~= nil then
		d = deps
	else
		local service = if m.npcs ~= nil then require(m.npcs:WaitForChild(NAME.Service)) :: Service else nil
		d = {
			TableDetail = require(m.shared:WaitForChild(NAME.TableDetail)) :: TableDetail,
			Spots = require(m.shared:WaitForChild(NAME.Spots)) :: Spots,
			FoodModelKit = require(m.shared:WaitForChild(NAME.FoodModelKit)) :: FoodModelKit,
			FoodMeshModels = require(m.shared:WaitForChild(NAME.FoodMeshModels)) :: FoodMeshModels,
			JobKinds = if service ~= nil then service.KIND else nil,
		}
	end
	local TableDetail, Spots, FoodModelKit, jobKinds = d.TableDetail, d.Spots, d.FoodModelKit, d.JobKinds
	local clock: () -> number = if d.Clock ~= nil then d.Clock else os.clock
	local A, CFG, V = Kit.Food.Detail.Attr, Kit.Food.Tray, Kit.Food.Models.Tray
	local board = { l = V.L - 2 * V.Border, w = V.W - 2 * V.Border }
	local records: { [Inst]: Record } = {}
	-- each ticket's latest pickup, and the ticket each of its standing trays was filled for
	local pickups: { [number]: Pickup } = {}
	local trayTicket: { [Inst]: number } = {}

	-- the tray leaves its ticket's pickup, which ends with its last tray
	local function leavePickup(tray: Inst)
		local id = trayTicket[tray]
		if id == nil then
			return
		end
		trayTicket[tray] = nil
		local held = pickups[id]
		local at = if held ~= nil then table.find(held.trays, tray) else nil
		if held ~= nil and at ~= nil then
			table.remove(held.trays, at)
			if #held.trays == 0 then
				pickups[id] = nil
			end
		end
	end

	local function forget(tray: Inst)
		local rec = records[tray]
		if rec ~= nil then
			records[tray] = nil
			rec.gone:Disconnect()
		end
		leavePickup(tray)
	end

	-- a planned piece built from its recipe's full on the board, its foot at plan (x, y) on the board's top
	local function buildPiece(
		parent: Inst,
		piece: any,
		x: number,
		y: number,
		yaw: number,
		top: number,
		kind: string?,
		who: string
	): Inst?
		local def = TableDetail.recipe(piece.recipe)
		if def == nil then
			say("FoodTray: " .. who .. ": no recipe " .. tostring(piece.recipe) .. " registered; it rides unseen")
			return nil
		end
		local attrs = table.clone(piece.attrs)
		attrs[A.Pivot] = TableItems.pivot(x, y, top, yaw)
		local ok, built = pcall(def.full, nil, attrs)
		if not ok or typeof(built) ~= "Instance" then
			say(
				"FoodTray: "
					.. who
					.. ": "
					.. tostring(piece.recipe)
					.. " was not built; it rides unseen: "
					.. tostring(built)
			)
			return nil
		end
		if kind ~= nil then
			built:SetAttribute(Spots.ATTR.Kind, kind)
		end
		built.Parent = parent
		return built
	end

	-- an empty tray: its model with PrimaryPart Board, and its board's top; nil (warned) when it has no board
	local function newTray(opts: any, who: string): (Inst?, number)
		local built = FoodModels.tray(nil, 0, 0, 0, 0, opts)
		local model = built.model
		if d.FoodMeshModels ~= nil then
			d.FoodMeshModels.dress(model, Kit.Food.Mesh.TrayRecipe, {})
		end
		local boardPart = model:FindFirstChild(FoodNames.TRAY.Base)
		if boardPart == nil then
			say("FoodTray: " .. who .. ": the tray has no " .. FoodNames.TRAY.Base .. "; its pieces go untrayed")
			model:Destroy()
			return nil, 0
		end
		model.PrimaryPart = boardPart
		return model, built.z
	end

	-- a filled tray welded to its board and recorded until its set-down or its end
	local function keep(model: Inst, rec: { plan: any, indices: { number }, job: Job?, models: { Inst } })
		weldToBoard(model, model.PrimaryPart)
		records[model] = {
			plan = rec.plan,
			indices = rec.indices,
			job = rec.job,
			models = rec.models,
			gone = model.Destroying:Connect(function()
				forget(model)
			end),
		}
	end

	-- one tray of the split: the board, its slots' pieces, extra (unseen) indices with it, its record
	local function buildTray(plan: any, slots: { any }, extra: { number }, seed: number, who: string): Inst?
		local model, top = newTray({ seed = seed }, who)
		if model == nil then
			return nil
		end
		local indices, models = {}, {}
		for _, slot in slots do
			table.insert(indices, slot.index)
			local p = plan.pieces[slot.index]
			local kind = TrayRules.spotKind(p.attrs[A.FoodKind], Spots.KIND)
			local yaw = if slot.turned then QUARTER_TURN else 0
			local piece = buildPiece(model, p, slot.x, slot.y, yaw, top, kind, who)
			if piece ~= nil then
				table.insert(models, piece)
			end
		end
		for _, i in extra do
			table.insert(indices, i)
		end
		keep(model, { plan = plan, indices = indices, models = models })
		return model
	end

	-- a planned piece's footprint on the board (TrayRules.Size): a MeatPlate's stone plate, else the square round its
	-- footprint; a piece with no footprint takes no room on a board (warned): it overflows, laid with the last tray
	local function sizeOf(piece: any, who: string): TrayRules.Size
		if piece.kind == NAME.MeatPlate then
			local ok, l, w = pcall(FoodModels.plateSize, piece.cutKind, piece.count)
			if ok and type(l) == "number" and type(w) == "number" then
				return { l = l, w = w }
			end
			say("FoodTray: " .. who .. ": no plate size for " .. tostring(piece.cutKind) .. ": " .. tostring(l))
			return TrayRules.round(math.huge)
		end
		local ok, r = pcall(FoodModels.footprint, piece.kind, piece.cutKind, piece.count)
		if not ok then
			say("FoodTray: " .. who .. ": " .. tostring(r))
		end
		return TrayRules.round(if ok then r else math.huge)
	end

	local function trayFor(ticket: any): { Inst }
		local who = ticketName(ticket)
		if type(ticket) ~= "table" or type(ticket.key) ~= "string" then
			say("FoodTray: trayFor(" .. who .. "): not a ticket with a table key; no tray")
			return {}
		end
		local planned, plan = pcall(lay.plan, ticket)
		if not planned then
			say("FoodTray: " .. who .. ": its pieces were not planned; no tray: " .. tostring(plan))
			return {}
		end
		local sizes = {}
		for i, piece in plan.pieces do
			sizes[i] = sizeOf(piece, who)
		end
		local split = TrayRules.split(sizes, board, CFG.Gap, CFG.Trays)
		if #split.overflow > 0 then
			say(
				"FoodTray: "
					.. who
					.. ": "
					.. #split.overflow
					.. " pieces had no room on the trays; they ride unseen with the last and are laid with it"
			)
		end
		local base = if type(ticket.id) == "number" then ticket.id else 0
		local out = {}
		for i, slots in split.trays do
			local extra = if i == #split.trays then split.overflow else {}
			local model = buildTray(plan, slots, extra, base + i, who)
			if model ~= nil then
				table.insert(out, model)
			end
		end
		if #out > 0 and type(ticket.id) == "number" then
			-- a fill replaces the ticket's earlier pickup: its trays were given back
			for tray, owner in trayTicket do
				if owner == ticket.id then
					trayTicket[tray] = nil
				end
			end
			pickups[ticket.id] = { at = clock(), trays = table.clone(out) }
			for _, tray in out do
				trayTicket[tray] = ticket.id
			end
		end
		return out
	end

	local function pickup(id: number): Pickup?
		return pickups[id]
	end

	-- the clean grate a SwapGrate's server brings: the blocks of Kit.Npc.JobProps' fresh grate, standing on the board's
	-- centre (each block's offset from the first kept: the hand's +x along the board, its -z across)
	local function buildGrate(parent: Inst, kind: string, top: number, who: string): Inst?
		local props = Kit.Npc.JobProps[kind]
		local blocks = if props ~= nil then props.Fresh else nil
		if blocks == nil or #blocks == 0 or FoodModelKit == nil then
			say("FoodTray: " .. who .. ": no fresh grate in Kit.Npc.JobProps (or no FoodModelKit); it rides unseen")
			return nil
		end
		local model = FoodModelKit.newModel(parent, NAME.Grate, 0, 0, top, 0)
		local first = blocks[1].at
		for _, b in blocks do
			local size, at = b.size, b.at
			local dx, dy, dz = at[1] - first[1], first[3] - at[3], at[2] - first[2]
			FoodModelKit.block(model, NAME.Grate, dx, dy, top + dz, size[1], size[3], size[2], 0, b.look)
		end
		FoodModelKit.seal(model, 0, 0, top, 0)
		return model
	end

	-- a table job's load on the board's centre, tagged with the spot kind it lands on
	local function buildLoad(
		parent: Inst,
		kind: string,
		load: string,
		spotKind: string,
		top: number,
		who: string
	): Inst?
		if load == TrayRules.LOAD.WaterBottle then
			local piece = { recipe = Kit.Food.Pour.WaterBottle, attrs = { [A.Fill] = FULL } }
			return buildPiece(parent, piece, 0, 0, 0, top, spotKind, who)
		end
		local grate = buildGrate(parent, kind, top, who)
		if grate ~= nil then
			grate:SetAttribute(Spots.ATTR.Kind, spotKind)
		end
		return grate
	end

	local function trayForJob(kind: string, key: string, spotId: string?): { Inst }
		local who = tostring(kind) .. " at " .. tostring(key)
		if type(kind) ~= "string" or type(key) ~= "string" or (spotId ~= nil and type(spotId) ~= "string") then
			say("FoodTray: trayForJob(" .. who .. "): not a table job's kind, key and spot; no tray")
			return {}
		end
		if jobKinds == nil then
			say("FoodTray: trayForJob(" .. who .. "): no job kinds (is Life running?); no tray")
			return {}
		end
		local load = TrayRules.jobLoad(kind, jobKinds, Spots.KIND)
		if load == nil then
			say("FoodTray: trayForJob(" .. who .. "): that job carries nothing; no tray")
			return {}
		end
		local model, top = newTray(nil, who)
		if model == nil then
			return {}
		end
		local models = {}
		local piece = buildLoad(model, kind, load.load, load.spotKind, top, who)
		if piece ~= nil then
			table.insert(models, piece)
		end
		keep(model, { plan = nil, indices = {}, job = { kind = kind, key = key, spot = spotId }, models = models })
		return { model }
	end

	-- a set-down of a tray trayForJob filled: its load leaves the tray; the table is JobDone's to change
	local function setDownJob(record: any, tray: Inst, rec: Record, job: Job): boolean
		local who = job.kind .. " at " .. job.key
		if not TrayRules.jobMatches(record, job.kind, job.key) then
			say("FoodTray: setDown(" .. who .. "): the record is not the job this tray was filled for; the tray stays")
			return false
		end
		local target = TrayRules.target(Tables.grillOf(job.key) ~= nil, Tables.placeOf(job.key) ~= nil)
		if target == TARGET.Gone then
			say("FoodTray: " .. who .. ": the table is gone; the tray stays with its server")
			return false
		end
		for _, piece in rec.models do
			piece:Destroy()
		end
		forget(tray)
		return true
	end

	-- whether an NPC party's seat group with this key stands: by FoodBus.groupFor where Life filled it, else by the
	-- instance at the key's holder path
	local function isSeatGroup(key: string): boolean
		local bus = m.FoodBus
		local groupFor = if bus ~= nil then bus.groupFor else nil
		if groupFor ~= nil then
			local group = groupFor(key)
			return group ~= nil and #group.seats > 0
		end
		local path = TrayRules.holderPath(key)
		local node: Inst = if m.root ~= nil then m.root else game
		if #path == 0 then
			return false
		end
		for _, name in path do
			if node == nil then
				return false
			end
			node = node:FindFirstChild(name)
		end
		return node ~= nil
	end

	local function setDown(ticket: any, tray: Inst): (boolean, Player?)
		local held = records[tray]
		if held ~= nil and held.job ~= nil then
			return setDownJob(ticket, tray, held, held.job), nil
		end
		local who = ticketName(ticket)
		if type(ticket) ~= "table" or type(ticket.key) ~= "string" then
			say("FoodTray: setDown(" .. who .. "): not a ticket with a table key; the tray stays")
			return false, nil
		end
		local key = ticket.key
		local target
		if ticket.bar == true then
			target = if ticket.destination ~= nil
					and Tables.current(ticket.destination)
					and trayTicket[tray] == ticket.id
				then TARGET.Seat
				else TARGET.Gone
		else
			target = TrayRules.target(Tables.grillOf(key) ~= nil, Tables.placeOf(key) ~= nil, isSeatGroup(key))
		end
		if target == TARGET.Gone then
			say("FoodTray: " .. who .. ": its table " .. key .. " is gone; the tray stays with its server")
			return false, nil
		end
		local rec = records[tray]
		if rec == nil then
			say("FoodTray: " .. who .. ": a tray trayFor did not fill, or one set down already; nothing laid")
			return false, nil
		end
		local diner: Player? = nil
		if target == TARGET.Lay then
			local ok, entries = pcall(lay.place, key, rec.plan, rec.indices)
			if not ok then
				say("FoodTray: " .. who .. ": laying the tray at " .. key .. ": " .. tostring(entries))
				return false, nil
			end
			local owner = rec.plan.owner
			if
				seatOf
				and owner
				and owner == ticket.owner
				and trayTicket[tray] == ticket.id
				and type(entries) == "table"
				and #entries > 0
				and seatOf(owner) == key
			then
				diner = owner
			end
		end
		for _, piece in rec.models do
			piece:Destroy()
		end
		forget(tray)
		return true, diner
	end

	return {
		trayFor = trayFor,
		pickup = pickup,
		trayForJob = trayForJob,
		setDown = setDown,
	}
end

return table.freeze(FoodTrayModule)
