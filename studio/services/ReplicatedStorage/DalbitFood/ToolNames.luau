--!strict
-- The food and drink tools' names (brief 37): which Hand.ITEM kinds become a Roblox Tool when picked (answer 1), the
-- acts on the Tools remote, and the reasons a tool act is refused. Pure Luau with no Roblox API; it requires only Hand,
-- whose ITEM and REASON values it reuses. Tool attribute names, the limits and the words live in Kit.Food.Tools.
--
--   ToolNames.KIND         the tool kinds by name (Hand.ITEM values): Piece, Wrap, Side, Morsel, Rice, Spoonful, Glass, Cup,
--                          Bottle (the soju and beer bottles, answer 147; the steel water bottle is Hand.ITEM.Water and
--                          stays hand-held)
--   ToolNames.KINDS        the same kinds as a set, { [kind]: true }
--   ToolNames.ACT          the acts on Remotes.Tools: Use (a bite or sip), PutBack, Drop, Mix (a shot into a beer, answer
--                          63), Fold (meat and a leaf into a wrap, answer 70), Equip, Grill (a cooked piece back on the
--                          grill, answer 71), Scrap (a food tool into the scrap dish, answer 72), Dip (a piece or wrap into
--                          the dipping dish: its sauce, brief 74), Blow (a held press with a hot piece out cools it)
--   ToolNames.REASON       why a tool act was refused, sent back on Remotes.ToolsResult: Hand.REASON's values, HandsFull
--                          among them
--   ToolNames.REMOTE       the remote names under ReplicatedStorage.DalbitFood.Remotes
--   ToolNames.REMOTE_CLASS each remote's class (both RemoteEvents, as Hand's)
--   ToolNames.GEAR         gear values of Kit.Food.Tools.GearAttribute that DalbitFood owns: Work, a role kit's work
--                          tool (brief 61, WorkGear): the hotbar's WORK tone (HotbarRing), never counted toward
--                          Kit.Food.Tools.Max (ToolRules.isGear), and the food hand stands down while one is out
--                          (WorkStandDown). Chopsticks and Scissors, the seated tools (brief 74 item 35): given on sitting
--                          at a table and taken on standing (ToolSeats), never counted toward Kit.Food.Tools.Max, and the
--                          hand stays on while one is out; Chopsticks is Hand.UTENSIL.Chopsticks's value. Each is also its
--                          Tool's Name and its Kit.Food.Tools.Grip row's key. Kit.Food.Tools.GearDance is Kit's own
-- Types: ToolKind, ToolAct, SeatGear.
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolNames.luau.

local Hand = require("./Hand")

local ToolNames = {}

export type ToolKind = Hand.ItemKind
export type ToolAct = "Use" | "PutBack" | "Drop" | "Mix" | "Fold" | "Equip" | "Grill" | "Scrap" | "Dip" | "Blow"

local I, R = Hand.ITEM, Hand.REASON

ToolNames.KIND = table.freeze({
	Piece = I.Piece,
	Wrap = I.Wrap,
	Side = I.Side,
	Morsel = I.Morsel,
	Rice = I.Rice,
	Spoonful = I.Spoonful,
	Glass = I.Glass,
	Cup = I.Cup,
	Bottle = I.Bottle,
})

local kinds: { [string]: boolean } = {}
for _, kind: ToolKind in { I.Piece, I.Wrap, I.Side, I.Morsel, I.Rice, I.Spoonful, I.Glass, I.Cup, I.Bottle } do
	kinds[kind] = true
end
ToolNames.KINDS = table.freeze(kinds)

ToolNames.ACT = table.freeze({
	Use = "Use" :: ToolAct,
	PutBack = "PutBack" :: ToolAct,
	Drop = "Drop" :: ToolAct,
	Mix = "Mix" :: ToolAct,
	Fold = "Fold" :: ToolAct,
	Equip = "Equip" :: ToolAct,
	Grill = "Grill" :: ToolAct,
	Scrap = "Scrap" :: ToolAct,
	Dip = "Dip" :: ToolAct,
	Blow = "Blow" :: ToolAct,
})

ToolNames.REASON = table.freeze({
	HandsFull = R.HandsFull,
	Missed = R.Missed,
	Spot = R.Spot,
	Reach = R.Reach,
	Member = R.Member,
	Rate = R.Rate,
	Busy = R.Busy,
	Gone = R.Gone,
})

ToolNames.REMOTE = table.freeze({
	Tools = "Tools",
	ToolsResult = "ToolsResult",
})

-- both reliable, the class of Hand's own act remote
local EVENT = Hand.REMOTE_CLASS[Hand.REMOTE.Hand]
ToolNames.REMOTE_CLASS = table.freeze({
	[ToolNames.REMOTE.Tools] = EVENT,
	[ToolNames.REMOTE.ToolsResult] = EVENT,
} :: { [string]: string })

export type SeatGear = "Chopsticks" | "Scissors"

type GearNames = { Work: string, Chopsticks: SeatGear, Scissors: SeatGear }

ToolNames.GEAR = table.freeze({
	Work = "Work",
	Chopsticks = (Hand.UTENSIL.Chopsticks :: string) :: SeatGear,
	Scissors = "Scissors" :: SeatGear,
}) :: GearNames

return table.freeze(ToolNames)
