--!strict
-- The food side of an NPC diner's bite and sip (FoodBus.npcBite; brief 72 item 17): the Roblox glue under NpcBite, which
-- holds the rules. It reads what lies at the seat's table (the delivered food under Workspace.<Eat.WorkspaceFolder>/
-- Tables/<key> and the live setting under Settings/<key>, as TableItems entries), gives NpcBite each entry's FoodKind,
-- attributes, studs from the seat and whether it lies at the seat's own place, and applies what NpcBite writes through
-- TableItems. A shared dish's portion is Eat's (Eat.takePortion, Eat.portionsLeft), the one path a player's morsel takes.
-- A piece cooking on a grill (a Grill-encoded entry not Frozen) is not food to bite and is left out.
--
--   FoodNpcBite.new(m, world, Eat) -> (character, seat, kind) -> boolean   FoodBus.npcBite's function; m is Food.server's
--       shared table (Kit, TableItems, Tables, Grill, shared), world its FoodWorld, Eat the connected Eat module
-- Values: Kit.Food.Eat (Reach, Bites, Sips, Portions, Piece), Kit.Food.Tools.WaterSips, Kit.Food.Pour.WaterItem,
-- Kit.Food.Models.Levels, Kit.Food.Detail (Attr, SeatRef).
local EatNames = require("./EatNames")
local FoodNames = require("./FoodNames")
local FoodWire = require("./FoodWire")
local NpcBite = require("./NpcBite")

local MODULE = FoodNames.MODULE

type Inst = any

type InteractT = typeof(require(game.ReplicatedStorage.DalbitFood.Interact))
type FoodActRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.FoodActRules))
type HandT = typeof(require(game.ReplicatedStorage.DalbitFood.Hand))
type EatT = typeof(require("./Eat"))

local FoodNpcBite = {}

function FoodNpcBite.new(m: any, world: any, Eat: EatT): (character: Inst, seat: Inst, kind: string) -> boolean
	local Kit, Tables, TableItems, Grill = m.Kit, m.Tables, m.TableItems, m.Grill
	local E, D = Kit.Food.Eat, Kit.Food.Detail
	local A = D.Attr
	local Hand = require(m.shared:WaitForChild(MODULE.Hand)) :: HandT
	local bus = m.FoodBus
	local say = FoodWire.sayOnce(warn)

	local function candidates(seat: Inst): { NpcBite.Candidate }?
		local key = Tables.ofSeat(seat)
		if key == nil then
			return nil
		end
		local out: { NpcBite.Candidate } = {}
		for _, rootFolder in { world.tablesRoot, world.settingsRoot } do
			for _, entry in TableItems.entries(rootFolder:FindFirstChild(key)) do
				local attrs = TableItems.read(entry)
				local pivot, kind = attrs[A.Pivot], attrs[A.FoodKind]
				local cooking = attrs[Grill.ATTR.Id] ~= nil and attrs[Grill.ATTR.Frozen] ~= true
				if type(kind) == "string" and typeof(pivot) == "CFrame" and not cooking then
					table.insert(out, {
						entry = entry,
						id = entry.Name,
						kind = kind,
						held = attrs[A.Held] == true,
						own = attrs[D.SeatRef] == seat,
						distance = (pivot.Position - seat.Position).Magnitude,
						attrs = attrs,
					})
				end
			end
		end
		return out
	end

	return NpcBite.new({
		Rules = require(m.shared:WaitForChild(MODULE.FoodActRules)) :: FoodActRulesT,
		Interact = require(m.shared:WaitForChild(MODULE.Interact)) :: InteractT,
		Hand = Hand,
		names = {
			Level = A.Level,
			Fill = A.Fill,
			Recipe = A.Recipe,
			Item = A.FoodItem,
			Kept = Hand.ATTR.EntryBitesLeft,
			Piece = E.Piece,
			Glass = EatNames.KIND.Glass,
			Rice = EatNames.KIND.Rice,
		},
		values = {
			Levels = Kit.Food.Models.Levels,
			Bites = E.Bites,
			Sips = E.Sips,
			Portions = E.Portions,
			Reach = E.Reach,
			WaterItem = Kit.Food.Pour.WaterItem,
			WaterSips = Kit.Food.Tools.WaterSips,
		},
		kinds = { Bite = bus.BiteKinds.Bite, Sip = bus.BiteKinds.Sip },
		stewKind = EatNames.KIND.Stew,
		none = TableItems.NONE,
		seams = {
			candidates = candidates,
			takePortion = Eat.takePortion,
			portionsLeft = Eat.portionsLeft,
			write = TableItems.set,
			remove = TableItems.remove,
		},
		say = function(message: string)
			say(message, message)
		end,
	})
end

return FoodNpcBite
