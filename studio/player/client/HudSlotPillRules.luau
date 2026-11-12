--!strict
-- The house SlotPill's maths (brief 61 items 173, 178 and 179; docs/ui-spec/moonlight-hud/components.md section 5
-- "SlotPill", the boards docs/detail-notes/61/dj-ui/EmergencyAction.dc.html and ShiftPill.dc.html): one row of glass,
-- fully round, and what it holds. Pure Luau on plain numbers, no Roblox API: the caller passes Kit.Display's sizes and
-- its parts' measured widths. Where a pill stands on the screen is HudRegions', never this module's. Offline tests:
-- studio/player/tests/hud_slot_pill.luau.
-- The one row, by one rule for every slot:
--   - its height is the slot's: ButtonHeight (Emergency, Status), PillToastHeight (Toast), SlotBarHeight (Bar);
--   - the words are one group, RowGap apart (a label and its value);
--   - SectionGap before the first words and between the words and the actions;
--   - an action's face is concentric in the round end: its nest, the clear room round it, is (row height − face
--     height) / 2, at the start before an action with no words and at the end after the last action; with no action
--     the row ends SectionGap after its words;
--   - two actions (the Bar's keep and commit, or a confirm's halves, keep first) stand RowGap apart.
-- Actions per slot: Emergency and Status at most one, a compact Button (a ButtonCompactHeight face in the row's full
-- ButtonHeight hit box, item 179.1) of Fit width; Bar up to two Row Buttons at full ButtonHeight; Toast none. The one
-- exception (item 178.8): Status takes one confirm pair in place of its action (CLOCK OUT? STAY | CLOCK OUT), two
-- compact Row halves, the keep left. A Status box holds a reserved Tag row (RowGap + TagHeight) above its pill whether
-- or not a tag shows, so a tag's arrival never moves the pill.
-- A pill's shape is what its row is built from: its parts' kinds, its icon, its action count, whether they are a
-- confirm pair, and whether a tag shows. A spec change that keeps the shape (a ticking clock, new words, a button's
-- state) updates the row in place; only a new shape builds it anew.
-- API (HudTypes.SlotPillRulesApi):
--   HudSlotPillRules.height(slot, sizes) -> px          the slot's row height
--   HudSlotPillRules.most(slot) -> count                the actions the slot holds at most (a confirm pair aside)
--   HudSlotPillRules.compact(slot) -> boolean           its actions are compact Buttons
--   HudSlotPillRules.width(slot, pair) -> HudNames.Width   its actions' Button width: Fit, or Row on the Bar and for a
--                                                       confirm pair's halves
--   HudSlotPillRules.actions(spec) -> { ButtonSpec }    the Buttons the spec draws, in order: a confirm's keep and
--                                                       commit, else its actions
--   HudSlotPillRules.check(slot, spec) -> (ok, reason?) the spec fits the slot: no more actions than it holds, a
--                                                       confirm on Status only and never beside an action, a tag on
--                                                       Status only
--   HudSlotPillRules.shape(slot, spec?) -> string?      the spec's shape key (nil for no spec); equal keys share a row
--   HudSlotPillRules.row(slot, words, actions, sizes) -> HudTypes.SlotRow   the row for its words' widths (each part,
--                                                       px) and its actions' hit-box widths: its paddings, gaps, face,
--                                                       nest, width, height and box height
-- Kit values (read by name by the caller, px at ReferenceHeight): ButtonHeight, ButtonCompactHeight, PillToastHeight,
-- SlotBarHeight, TagHeight, SectionGap, RowGap.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudSlotPillRules. Mirror of studio/player/client/HudSlotPillRules.luau
-- in the project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

type Slot = HudNames.Slot
type Sizes = HudTypes.SlotSizes
type Spec = HudTypes.SlotPillSpec

local SLOT = HudNames.Slot
-- the shape key's marks: a part's kind joins with KIND, the groups with GROUP
local KEY = table.freeze({ Kind = ",", Group = "|", Icon = "icon:", Pair = "pair", Tag = "tag" })

local MOST: { [Slot]: number } = table.freeze({
	[SLOT.Emergency] = 1,
	[SLOT.Status] = 1,
	[SLOT.Toast] = 0,
	[SLOT.Bar] = 2,
})

local COMPACT: { [Slot]: boolean } = table.freeze({
	[SLOT.Emergency] = true,
	[SLOT.Status] = true,
	[SLOT.Toast] = false,
	[SLOT.Bar] = false,
})

local function height(slot: Slot, sizes: Sizes): number
	if slot == SLOT.Toast then
		return sizes.toastHeight
	elseif slot == SLOT.Bar then
		return sizes.barHeight
	end
	return sizes.buttonHeight
end

local function most(slot: Slot): number
	return MOST[slot]
end

local function compact(slot: Slot): boolean
	return COMPACT[slot]
end

local function width(slot: Slot, pair: boolean): HudNames.Width
	return if slot == SLOT.Bar or pair then HudNames.Width.Row else HudNames.Width.Fit
end

local function actions(spec: Spec): { HudTypes.ButtonSpec }
	local confirm = spec.confirm
	if confirm ~= nil then
		return { confirm.keep, confirm.commit }
	end
	return if spec.actions ~= nil then spec.actions else {}
end

local function check(slot: Slot, spec: Spec): (boolean, string?)
	local count = if spec.actions ~= nil then #spec.actions else 0
	if count > MOST[slot] then
		return false, string.format("the %s slot holds at most %d actions, not %d", slot, MOST[slot], count)
	end
	if spec.confirm ~= nil and slot ~= SLOT.Status then
		return false, "a confirm pair belongs on the Status slot, not " .. slot
	end
	if spec.confirm ~= nil and count > 0 then
		return false, "a confirm pair takes the action's place; it never stands beside one"
	end
	if spec.tag ~= nil and slot ~= SLOT.Status then
		return false, "a tag belongs on the Status slot, not " .. slot
	end
	return true, nil
end

local function shape(slot: Slot, spec: Spec?): string?
	if spec == nil then
		return nil
	end
	local kinds: { string } = {}
	for _, part: HudTypes.SlotPart in spec.words do
		table.insert(kinds, part.kind)
	end
	local count = math.min(#actions(spec), if spec.confirm ~= nil then 2 else MOST[slot])
	local marks: { string } = {
		table.concat(kinds, KEY.Kind),
		if spec.icon ~= nil then KEY.Icon .. spec.icon else "",
		tostring(count),
		if spec.confirm ~= nil then KEY.Pair else "",
		if spec.tag ~= nil then KEY.Tag else "",
	}
	return table.concat(marks, KEY.Group)
end

-- the widths' sum and the gaps between them
local function run(widths: { number }, gap: number): number
	local sum = 0
	for _, w: number in widths do
		sum += w
	end
	return sum + gap * math.max(#widths - 1, 0)
end

local function row(slot: Slot, words: { number }, buttons: { number }, sizes: Sizes): HudTypes.SlotRow
	local h = height(slot, sizes)
	local face = if COMPACT[slot] then sizes.compactHeight elseif MOST[slot] > 0 then sizes.buttonHeight else h
	local nest = (h - face) / 2
	local hasWords, hasActions = #words > 0, #buttons > 0
	local padLeft = if hasWords then sizes.sectionGap else nest
	local padRight = if hasActions then nest else sizes.sectionGap
	local between = if hasWords and hasActions then sizes.sectionGap else 0
	local w = padLeft + run(words, sizes.rowGap) + between + run(buttons, sizes.rowGap) + padRight
	return {
		padLeft = padLeft,
		padRight = padRight,
		wordGap = sizes.rowGap,
		groupGap = sizes.sectionGap,
		actionGap = sizes.rowGap,
		face = face,
		nest = nest,
		width = w,
		height = h,
		box = if slot == SLOT.Status then h + sizes.rowGap + sizes.tagHeight else h,
	}
end

local HudSlotPillRules: HudTypes.SlotPillRulesApi = table.freeze({
	height = height,
	most = most,
	compact = compact,
	width = width,
	actions = actions,
	check = check,
	shape = shape,
	row = row,
})

return HudSlotPillRules
