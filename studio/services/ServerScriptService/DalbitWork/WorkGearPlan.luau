--!strict
-- WorkGearPlan: the decisions WorkGear makes about a role kit's Tools (brief 61 items 88 and 103, mech-design.md
-- sections 2 and 4), pure Luau on plain values with no Roblox API, so the offline test drives it
-- (tests/workgearplan.luau). ModuleScript at ServerScriptService.DalbitWork.WorkGearPlan.
--
--   WorkGearPlan.FINISH                    a tool's look for a player who owns a profile item: its steel shape in that
--                                          item's Kit.Palette finish. TONGS in jade for an owner of the JADE CHOPSTICKS
--                                          (brief 74 item 39e: the look by finish; the id, a Catalogue id the Catalogue
--                                          names no constant for, defined once here and checked against Catalogue.Items
--                                          by WorkGear)
--   WorkGearPlan.diff(have, want) -> Diff  what a kit change takes and gives: take, the keys of have not in want (have's
--                                          order); give, the keys of want not in have (want's order). A renewed shift on
--                                          the same chip changes nothing
--   WorkGearPlan.hand(left, names) -> Hand the grip hand's part names (R15's hand, then R6's arm) and its grip
--                                          attachment: the left for a LEFT-HANDED player. names: Kit.Food.Eat's
--   WorkGearPlan.shape(part) -> Shape      a WorkGearConfig part as a Roblox part takes it: a round part is a cylinder,
--                                          whose axis is the part's x, so its size is turned (y first) and it rolls a
--                                          quarter turn about z to run up the tool's y
--   WorkGearPlan.steelTongs(pair) -> { Shape }   the steel TONGS: two sticks pair.L long and pair.W thick, pair.Gap
--                                          apart between their centres (as HeldUtensil's pair), the fist at their hinge
--                                          end and the tips up the tool's y
--   WorkGearPlan.fit(have, want) -> number?   the scale that makes a model have long want long; nil for a length that
--                                          is not above 0
--   WorkGearPlan.trayAt(thickness) -> Vec  the TRAY board's centre in the tool's frame: its underside on the fist, as on
--                                          a waiter's palm (the board's up runs along the tool's z, which the grip's
--                                          pitch stands upright)
--   WorkGearPlan.poseEnds(welded, otherOut) -> boolean   whether letting go of a work Tool (put away, or dropped when
--                                          the kit is taken back) ends the hold pose: it was in hand (welded, so its pose
--                                          plays) and no other Tool is out
-- Vectors are { x, y, z } lists in the tool's frame (WorkGearConfig: y up the handle, the fist at the origin, -z ahead).
-- Types: Vec, Diff, Hand, HandNames, Shape, Pair.
local WorkGearConfig = require("../../ReplicatedStorage/DalbitWork/WorkGearConfig")
local WorkGearNames = require("../../ReplicatedStorage/DalbitWork/WorkGearNames")

export type Vec = { number }
export type Diff = { take: { string }, give: { string } }
export type HandNames = {
	GripPart: string,
	GripPartR6: string,
	GripPartLeft: string,
	GripPartLeftR6: string,
	GripAttachment: string,
	GripAttachmentLeft: string,
}
export type Hand = { parts: { string }, attachment: string }
export type Shape = { size: Vec, at: Vec, roll: boolean }
export type Pair = { L: number, W: number, Gap: number }

local WorkGearPlan = {}

export type Finish = { item: string, finish: string }

WorkGearPlan.FINISH = table.freeze({
	[WorkGearNames.Tool.Tongs] = table.freeze({ item = "jade_chopsticks", finish = "Celadon" }),
} :: { [string]: Finish })

local function setOf(list: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, key in list do
		set[key] = true
	end
	return set
end

function WorkGearPlan.diff(have: { string }, want: { string }): Diff
	local haveSet, wantSet = setOf(have), setOf(want)
	local take: { string } = {}
	local give: { string } = {}
	for _, key in have do
		if wantSet[key] ~= true then
			table.insert(take, key)
		end
	end
	for _, key in want do
		if haveSet[key] ~= true then
			table.insert(give, key)
		end
	end
	return { take = take, give = give }
end

function WorkGearPlan.hand(left: boolean, names: HandNames): Hand
	if left then
		return { parts = { names.GripPartLeft, names.GripPartLeftR6 }, attachment = names.GripAttachmentLeft }
	end
	return { parts = { names.GripPart, names.GripPartR6 }, attachment = names.GripAttachment }
end

function WorkGearPlan.shape(part: WorkGearConfig.Part): Shape
	local s = part.size
	if part.round == true then
		return { size = { s[2], s[1], s[3] }, at = table.clone(part.at), roll = true }
	end
	return { size = table.clone(s), at = table.clone(part.at), roll = false }
end

function WorkGearPlan.steelTongs(pair: Pair): { Shape }
	local size = { pair.W, pair.L, pair.W }
	return {
		{ size = size, at = { -pair.Gap / 2, pair.L / 2, 0 }, roll = false },
		{ size = table.clone(size), at = { pair.Gap / 2, pair.L / 2, 0 }, roll = false },
	}
end

function WorkGearPlan.fit(have: number, want: number): number?
	if have <= 0 or want <= 0 then
		return nil
	end
	return want / have
end

function WorkGearPlan.trayAt(thickness: number): Vec
	return { 0, 0, thickness / 2 }
end

function WorkGearPlan.poseEnds(welded: boolean, otherOut: boolean): boolean
	return welded and not otherOut
end

return table.freeze(WorkGearPlan)
