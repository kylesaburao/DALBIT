--!strict
-- A meal's MOON record (phase 6b3-B5; brief 22 item 43; interfaces C7): the CHEF tally and the spill count of one
-- player's meal, which FoodMeals keeps beside the meal and reports at its end (MealComplete's `chef`) and on each spill
-- (the Spill event's count). Pure Luau: no Roblox API, values passed in. Whether CHEF is earned and when a spill costs
-- MOON are the profile's rules (ProfileRules.chef and ProfileRules.spill), so this module only counts.
--
--   MealMoon.new() -> Record                       an empty record: nothing grilled, burnt, spilt or paid as PERFECT
--   MealMoon.addChef(rec, grilled, burnt) -> boolean   adds whole counts of pieces grilled (taken off the grill done)
--       and burnt; false, and nothing added, when either is not a whole number at or above 0
--   MealMoon.addSpill(rec) -> number               one more spill: the meal's count after it
--   MealMoon.chef(rec?) -> Chef                    a copy of the tally (zeros for no record), MealComplete's `chef`
--   MealMoon.userIdOf(actor) -> number?            the player's UserId a grill actor names (GrillPiece.Actor): a whole
--       number above 0; nil for an NPC's key (a string), nobody (nil or 0) or anything else
--   MealMoon.keeps(mealKey, carriedKeys, pending) -> boolean   whether an ended meal is kept (brief 37 answers 79, 80):
--       its table side ends on time, but its MealComplete waits while the player carries a food or drink tool from it
--       (a carried key, Kit.Food.Tools.ToolAttr.MealKey, equal to the meal's) or their tools' reissue is pending
--       (`pending`: carried entries with no Tool yet, after a respawn)
--   MealMoon.creditOf(hasOpen, hasKept) -> Credit?   which of the eater's meals a bite, sip, spill or CHEF note goes
--       to (answers 21, 79, 132): their open meal, else their kept meal, else none (nil). The eater's, whoever's
--       seating the food came from
--   MealMoon.perfectPieces(hasOpen, seated, grilled) -> number   the perfectly grilled pieces a CHEF note adds to the GRILL MASTER
--       count: all `grilled` (pieces taken off a grill done, the actor's last place or flip) when the player has an
--       open meal and sits at a table, else 0 (a kept meal, none, or a diner stood up counts none)
--   MealMoon.staffSkips(hasMeal, onShift) -> boolean   a CHEF note with no meal for a player on shift is a staff actor's (a
--       server or cook turning pieces at a table): skipped with no warning
--   MealMoon.perfectBite(rec, cap) -> boolean       a PERFECT bite's MOON (brief 74 item 3): true, and the record's
--       count one higher, while the meal has paid fewer than `cap` (Kit.Profile.Perfect.Cap); false, and nothing counted,
--       at the cap or when cap is not a whole number at or above 0. The count is the id's `<n>`, once per piece
--   MealMoon.fullness(before, after, fullBites) -> boolean   a meal's bite count crossing Kit.Food.Eat.Full.Bites (item
--       15): true only when `before` is under fullBites and `after` has reached it, so FoodMeals marks MealFullAt once
--   MealMoon.CREDIT                                 the Credit names: Open, Kept

export type Chef = { grilled: number, burnt: number }
export type Record = { chef: Chef, spills: number, perfect: number }
export type Credit = "Open" | "Kept"

local MealMoon = {}

MealMoon.CREDIT = table.freeze({ Open = "Open" :: Credit, Kept = "Kept" :: Credit })

local function whole(n: any): boolean
	return type(n) == "number" and n >= 0 and n == math.floor(n) and n ~= math.huge
end

function MealMoon.new(): Record
	return { chef = { grilled = 0, burnt = 0 }, spills = 0, perfect = 0 }
end

function MealMoon.addChef(rec: Record, grilled: number, burnt: number): boolean
	if not whole(grilled) or not whole(burnt) then
		return false
	end
	rec.chef.grilled += grilled
	rec.chef.burnt += burnt
	return true
end

function MealMoon.addSpill(rec: Record): number
	rec.spills += 1
	return rec.spills
end

function MealMoon.chef(rec: Record?): Chef
	if rec == nil then
		return { grilled = 0, burnt = 0 }
	end
	return { grilled = rec.chef.grilled, burnt = rec.chef.burnt }
end

function MealMoon.userIdOf(actor: any): number?
	if type(actor) == "number" and actor > 0 and actor == math.floor(actor) and actor ~= math.huge then
		return actor
	end
	return nil
end

function MealMoon.keeps(mealKey: string, carriedKeys: { string }, pending: boolean): boolean
	if pending then
		return true
	end
	for _, key in carriedKeys do
		if key == mealKey then
			return true
		end
	end
	return false
end

function MealMoon.creditOf(hasOpen: boolean, hasKept: boolean): Credit?
	if hasOpen then
		return MealMoon.CREDIT.Open
	end
	if hasKept then
		return MealMoon.CREDIT.Kept
	end
	return nil
end

function MealMoon.perfectPieces(hasOpen: boolean, seated: boolean, grilled: number): number
	if hasOpen and seated and whole(grilled) then
		return grilled
	end
	return 0
end

function MealMoon.perfectBite(rec: Record, cap: number): boolean
	if not whole(cap) or rec.perfect >= cap then
		return false
	end
	rec.perfect += 1
	return true
end

function MealMoon.fullness(before: number, after: number, fullBites: number): boolean
	return before < fullBites and after >= fullBites
end

function MealMoon.staffSkips(hasMeal: boolean, onShift: boolean): boolean
	return not hasMeal and onShift
end

return table.freeze(MealMoon)
