--!strict
-- The visible tray (part of the food loop, Food.server; brief 22 item 42; docs/detail-notes/6b/interfaces.md "6b3" C6
-- "The visible tray"): the food side of FoodBus.trayFor and FoodBus.setDown, which Life's servers call. A ticket's
-- pieces are decided once (FoodLay.plan: the very pieces, seeds and marks FoodLay.lay would lay), shared over one or two
-- walnut trays (TrayRules.split over the board inside Kit.Food.Models.Tray's border) and built on them from their
-- recipes' full (TableDetail, FoodRecipes': the look the table shows). At the set-down each tray's pieces become the
-- table's TableItems entries (FoodLay.place) and leave the tray.
--
--   FoodTray.NAME                       the shared modules it finds under ReplicatedStorage.DalbitFood, and its welds' name
--   FoodTray.new(m, lay, deps?) -> FoodTray   m: { Kit, Tables, FoodModels, TableItems, shared (ReplicatedStorage.
--       DalbitFood) }; lay: FoodLay's; deps: { TableDetail, Spots } (default: required from m.shared by NAME)
--   trayFor(ticket) -> { Model }        ticket: Kitchen's ticket record, of which it reads id, key, owner, items
--       and payload (FoodLay.plan and FoodRules.layPieces read the last four). One or two unparented tray Models
--       (FoodModels.tray, seeded by the ticket's id), each with PrimaryPart Board (FoodNames.TRAY.Base); every part
--       unanchored, massless, not colliding, touching or queried, and welded to the board, so Life welds only the board
--       at the hand. Each piece is a Model on the board carrying Spots.ATTR.Kind, the C1 spot kind it lands on
--       (TrayRules.spotKind), where it has one. Pieces no tray holds (TrayRules' overflow, or a piece with no
--       footprint) ride with the last tray unseen, with a warning; a ticket whose pieces can't be planned gets no tray
--   setDown(ticket, tray) -> boolean    at TraySetDown, once per tray (it reads the ticket's id and key): at a grill
--       table its pieces laid at the ticket's current key (FoodLay.place: spots, banchan refill on a plan's first, gift
--       marks and card, Owner) and removed from the tray; at a tablet place the tray emptied only (DalbitBars lays the
--       order at the seat on Delivered); true. False, with a warning, when the ticket's table is gone (the tray keeps
--       its pieces; Life walks it back), the tray is not one trayFor filled (or was set down already), or laying fails
-- A tray's record lasts until its set-down returns true or the tray is destroyed (its Destroying connection).
-- Values: Kit.Food.Tray, Kit.Food.Models.Tray, Kit.Food.Detail.Attr.
local FoodNames = (require(if script then script.Parent.FoodNames else "./FoodNames") :: any) :: typeof(require(
	"./FoodNames"
))
local TrayRules = (require(if script then script.Parent.TrayRules else "./TrayRules") :: any) :: typeof(require(
	"./TrayRules"
))

local TARGET = TrayRules.TARGET

-- Instances, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Inst = any

export type Deps = { TableDetail: any, Spots: any }

export type FoodTray = {
	trayFor: (ticket: any) -> { Inst },
	setDown: (ticket: any, tray: Inst) -> boolean,
}

-- a filled tray: its ticket's plan (FoodLay.Plan), the plan's piece indices it carries, their models on it, and the
-- connection that forgets it when the tray is destroyed
type Record = { plan: any, indices: { number }, models: { Inst }, gone: any }

local FoodTrayModule = {}

FoodTrayModule.NAME = table.freeze({
	TableDetail = "TableDetail",
	Spots = "Spots",
	Weld = "TrayWeld",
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

function FoodTrayModule.new(m: any, lay: any, deps: Deps?): FoodTray
	local Kit, Tables, FoodModels, TableItems = m.Kit, m.Tables, m.FoodModels, m.TableItems
	local d: Deps
	if deps ~= nil then
		d = deps
	else
		d = {
			TableDetail = require(m.shared:WaitForChild(NAME.TableDetail)) :: any,
			Spots = require(m.shared:WaitForChild(NAME.Spots)) :: any,
		}
	end
	local TableDetail, Spots = d.TableDetail, d.Spots
	local A, CFG, V = Kit.Food.Detail.Attr, Kit.Food.Tray, Kit.Food.Models.Tray
	local board = { l = V.L - 2 * V.Border, w = V.W - 2 * V.Border }
	local records: { [Inst]: Record } = {}

	local function forget(tray: Inst)
		local rec = records[tray]
		if rec ~= nil then
			records[tray] = nil
			rec.gone:Disconnect()
		end
	end

	-- a planned piece built from its recipe's full on the board, its foot at plan (x, y) on the board's top
	local function buildPiece(parent: Inst, piece: any, x: number, y: number, top: number, who: string): Inst?
		local def = TableDetail.recipe(piece.recipe)
		if def == nil then
			say("FoodTray: " .. who .. ": no recipe " .. tostring(piece.recipe) .. " registered; it rides unseen")
			return nil
		end
		local attrs = table.clone(piece.attrs)
		attrs[A.Pivot] = TableItems.pivot(x, y, top, 0)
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
		local kind = TrayRules.spotKind(piece.attrs[A.FoodKind], Spots.KIND)
		if kind ~= nil then
			built:SetAttribute(Spots.ATTR.Kind, kind)
		end
		built.Parent = parent
		return built
	end

	-- one tray of the split: the board, its slots' pieces, extra (unseen) indices with it, its record
	local function buildTray(plan: any, slots: { any }, extra: { number }, seed: number, who: string): Inst?
		local built = FoodModels.tray(nil, 0, 0, 0, 0, { seed = seed })
		local model = built.model
		local boardPart = model:FindFirstChild(FoodNames.TRAY.Base)
		if boardPart == nil then
			say("FoodTray: " .. who .. ": the tray has no " .. FoodNames.TRAY.Base .. "; its pieces go untrayed")
			model:Destroy()
			return nil
		end
		model.PrimaryPart = boardPart
		local indices, models = {}, {}
		for _, slot in slots do
			table.insert(indices, slot.index)
			local piece = buildPiece(model, plan.pieces[slot.index], slot.x, slot.y, built.z, who)
			if piece ~= nil then
				table.insert(models, piece)
			end
		end
		for _, i in extra do
			table.insert(indices, i)
		end
		weldToBoard(model, boardPart)
		records[model] = {
			plan = plan,
			indices = indices,
			models = models,
			gone = model.Destroying:Connect(function()
				forget(model)
			end),
		}
		return model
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
		-- a piece with no footprint takes no room on a board: it overflows, laid with the last tray
		local radii = {}
		for i, piece in plan.pieces do
			local ok, r = pcall(FoodModels.footprint, piece.kind, piece.cutKind, piece.count)
			if not ok then
				say("FoodTray: " .. who .. ": " .. tostring(r))
			end
			radii[i] = if ok then r else math.huge
		end
		local split = TrayRules.split(radii, board, CFG.Gap, CFG.Trays)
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
		return out
	end

	local function setDown(ticket: any, tray: Inst): boolean
		local who = ticketName(ticket)
		if type(ticket) ~= "table" or type(ticket.key) ~= "string" then
			say("FoodTray: setDown(" .. who .. "): not a ticket with a table key; the tray stays")
			return false
		end
		local key = ticket.key
		local target = TrayRules.target(Tables.grillOf(key) ~= nil, Tables.placeOf(key) ~= nil)
		if target == TARGET.Gone then
			say("FoodTray: " .. who .. ": its table " .. key .. " is gone; the tray stays with its server")
			return false
		end
		local rec = records[tray]
		if rec == nil then
			say("FoodTray: " .. who .. ": a tray trayFor did not fill, or one set down already; nothing laid")
			return false
		end
		if target == TARGET.Lay then
			local ok, err = pcall(lay.place, key, rec.plan, rec.indices)
			if not ok then
				say("FoodTray: " .. who .. ": laying the tray at " .. key .. ": " .. tostring(err))
				return false
			end
		end
		for _, piece in rec.models do
			piece:Destroy()
		end
		forget(tray)
		return true
	end

	return {
		trayFor = trayFor,
		setDown = setDown,
	}
end

return table.freeze(FoodTrayModule)
