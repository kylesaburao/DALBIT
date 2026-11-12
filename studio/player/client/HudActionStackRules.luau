--!strict
-- The house ActionStack's rules (brief 61 items 175, 177 and 179; docs/ui-spec/moonlight-hud/components.md section 4
-- "ActionStack"): what the engine can't decide for a stack, its fixed height, each row's button widths and whether a
-- set of rows is one the house allows. Pure Luau, no Roblox API: HudActionStack draws from it and the offline test
-- (studio/player/tests/hud_action_stack.luau) drives it on Kit.Display's sizes.
--   HudActionStackRules.height(slots, buttonHeight, rowGap) -> px   slots rows ButtonHeight tall, RowGap apart: fixed
--       for the stack's life, so a state with fewer rows leaves its room empty at the bottom
--   HudActionStackRules.widths(row) -> { HudNames.Width }   its buttons' widths in order: One a Stack, Pair two Halves
--       (keep on the left, then commit: two equal halves filling the stack), Notice none
--   HudActionStackRules.buttons(row) -> { HudTypes.ButtonSpec }   its buttons in the same order
--   HudActionStackRules.filled(spec) -> boolean   whether a button draws filled (Primary, Spend or Robux with `main`:
--       ButtonRoles.look's Primary, SpendMain and RobuxMain)
--   HudActionStackRules.check(rows, slots) -> (ok, reason?)   whether the rows are a house stack; the first rule broken
--       is reason, one of HudActionStackRules.Reason: Slots (more rows than slots), Tertiary (a Tertiary button stands
--       in it), Pair (a pair's filled half on the left: a pair is any two choices, at most one filled and that one the
--       right half, so a confirm reads CANCEL | CONFIRM), Filled (more than one filled button, ButtonRoles.oneFilled's
--       rule), Order (a ring button's row stands above the filled button's; a Notice may)
--   HudActionStackRules.shown(rows, slots) -> rows   the rows drawn: the first `slots`
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudActionStackRules. Mirror of
-- studio/player/client/HudActionStackRules.luau in the project folder.
local ButtonRoles = require("./ButtonRoles")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local Kind, Width, Role, Look = HudNames.StackRowKind, HudNames.Width, HudNames.Role, HudNames.ButtonRole

local Reason = table.freeze({
	Slots = "more rows than the stack has slots",
	Tertiary = "a Tertiary button never stands in a stack",
	Pair = "a pair's filled half stands on the right",
	Filled = "a stack holds at most one filled button",
	Order = "the filled button stands above every ring button",
})

-- the looks drawn filled (ButtonRoles.filled on Kit.Display's tokens; the offline test holds the two together)
local FILLED: { [HudNames.ButtonRole]: boolean } = table.freeze({
	[Look.Primary] = true,
	[Look.SpendMain] = true,
	[Look.RobuxMain] = true,
})

local HudActionStackRules = {}

HudActionStackRules.Reason = Reason

function HudActionStackRules.height(slots: number, buttonHeight: number, rowGap: number): number
	if slots <= 0 then
		return 0
	end
	return slots * buttonHeight + (slots - 1) * rowGap
end

function HudActionStackRules.widths(row: HudTypes.StackRow): { HudNames.Width }
	if row.kind == Kind.One then
		return { Width.Stack }
	elseif row.kind == Kind.Pair then
		return { Width.Half, Width.Half }
	end
	return {}
end

function HudActionStackRules.buttons(row: HudTypes.StackRow): { HudTypes.ButtonSpec }
	if row.kind == Kind.One then
		return { row.button }
	elseif row.kind == Kind.Pair then
		return { row.keep, row.commit }
	end
	return {}
end

function HudActionStackRules.filled(spec: HudTypes.ButtonSpec): boolean
	return FILLED[ButtonRoles.look(spec.role, spec.main)] == true
end

-- the row's count of filled buttons and of ring buttons, and whether a Tertiary stands in it
local function tally(row: HudTypes.StackRow): (number, number, boolean)
	local filled, ring, tertiary = 0, 0, false
	for _, spec in HudActionStackRules.buttons(row) do
		if spec.role == Role.Tertiary then
			tertiary = true
		end
		if HudActionStackRules.filled(spec) then
			filled += 1
		else
			ring += 1
		end
	end
	return filled, ring, tertiary
end

function HudActionStackRules.check(rows: { HudTypes.StackRow }, slots: number): (boolean, string?)
	if #rows > slots then
		return false, Reason.Slots
	end
	local filled, ringAbove = 0, false
	for _, row in rows do
		local f, ring, tertiary = tally(row)
		if tertiary then
			return false, Reason.Tertiary
		end
		if row.kind == Kind.Pair and HudActionStackRules.filled(row.keep) then
			return false, Reason.Pair
		end
		filled += f
		if filled > 1 then
			return false, Reason.Filled
		end
		if f > 0 and ringAbove then
			return false, Reason.Order
		end
		if ring > 0 then
			ringAbove = true
		end
	end
	return true, nil
end

function HudActionStackRules.shown(rows: { HudTypes.StackRow }, slots: number): { HudTypes.StackRow }
	return table.move(rows, 1, math.min(#rows, math.max(slots, 0)), 1, {})
end

local _api: HudTypes.ActionStackRulesApi = HudActionStackRules

return table.freeze(HudActionStackRules)
