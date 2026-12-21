--!strict
-- The house SlotPill (brief 61 items 173, 178, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 5
-- "SlotPill", the boards docs/detail-notes/61/dj-ui/EmergencyAction.dc.html and ShiftPill.dc.html), a Fusion
-- component: one row of glass, fully round, for one screen slot (HudNames.Slot: Emergency, Status, Toast, Bar). Its
-- row's paddings, gaps, face, nest, heights and shape are HudSlotPillRules' (pure, offline tested); Roblox's layout
-- objects lay the row out and size it to its words (AutomaticSize). It never places itself: HudRegions gives the
-- slot's place on the screen.
-- API (HudProps.SlotPillApi):
--   HudSlotPill.SlotPill(scope, props: HudProps.SlotPillProps) -> Frame   the slot's box, cleaned with scope; you
--       parent it and place it (the slot's HudRegions box):
--       - props.compact   optional physical screen metrics, with flush actions and type tiers.
--       - props.slot   the slot, fixed for its life;
--       - props.spec   the HudTypes.SlotPillSpec shown (a value or a state), or nil for none (the box hides). Its row
--                      is built once per shape (HudSlotPillRules.shape: the parts' kinds, the icon, the action count,
--                      a confirm pair, a tag): the icon (Toast's glyph, HudIcons at IconSize S), the words, one group
--                      RowGap apart (Heading and Meta on their tiers through HudType.Label, Value a VALUE clock, Amount
--                      a HudAmount), then the Buttons (HudButton: on Emergency and Status at most one, compact, a
--                      ButtonCompactHeight face in the row's full ButtonHeight hit box, item 179.1, or on Status a
--                      confirm pair, two compact Row halves, the keep left, item 178.8; on the Bar up to two Row
--                      Buttons, keep first; on Toast none). A spec of the same shape (a ticking clock, new words, a
--                      button's state) updates those in place, so a Button keeps its focus and a press in progress. A
--                      spec that doesn't fit its slot warns once per reason and shows what fits.
--       - spec.seconds hides the box that many seconds after its shape first shows (a clock ticking in the same shape
--                      never restarts it), until a new shape.
--       The box is ButtonHeight tall (Toast PillToastHeight, Bar SlotBarHeight) and as wide as its row; on Status the
--       Tag row (RowGap + TagHeight, HudChips.tag) above the pill is reserved whether or not a tag shows, so a tag never
--       moves the pill. The glass is the Panel plate (HudText.plate) with its GlassEdge line (none on Toast), fully
--       round.
-- Kit values (Kit.Display, through HudLook): ButtonHeight, ButtonCompactHeight, PillToastHeight, SlotBarHeight,
-- TagHeight, SectionGap, RowGap.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudSlotPill. Mirror of studio/player/client/HudSlotPill.luau in the
-- project folder.
local Fusion = require("../Packages/Fusion")
local HudAmount = require("./HudAmount")
local HudButton = require("./HudButton")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudSlotPillRules = require("./HudSlotPillRules")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

type Scope = HudProps.Scope
type Spec = HudTypes.SlotPillSpec
-- the SlotPart variants, each read once its kind is known (a shape fixes each index's kind)
type AmountPart = { kind: "Amount", amount: HudTypes.AmountSpec }
type WordPart = { kind: "Heading", text: string } | { kind: "Meta", text: string } | { kind: "Value", text: string }

local N = HudLook.Name
local Children = Fusion.Children
local peek = Fusion.peek
local PartKind = HudNames.SlotPartKind
local Tier = HudNames.Tier
local WARN = "DalbitPlayer.HudSlotPill: "
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Tag = "Tag", Pill = "Pill", Words = "Words", Actions = "Actions" })
local ORDER = table.freeze({ Tag = 1, Pill = 2, Words = 1, Actions = 2 })

-- each word part's tier
local TIER: { [HudNames.SlotPartKind]: HudNames.Tier } = table.freeze({
	[PartKind.Heading] = Tier.Heading,
	[PartKind.Meta] = Tier.Meta,
	[PartKind.Value] = Tier.Value,
})

local function sizes(screen: boolean): HudTypes.SlotSizes
	local look = HudLook.screen(false)
	return {
		buttonHeight = if screen then look.Target else HudLook.number(N.ButtonHeight),
		compactHeight = if screen then look.Target else HudLook.number(N.ButtonCompactHeight),
		toastHeight = HudLook.number(N.PillToastHeight),
		barHeight = if screen then look.Target else HudLook.number(N.SlotBarHeight),
		tagHeight = HudLook.number(N.TagHeight),
		sectionGap = HudLook.number(N.SectionGap),
		rowGap = if screen then look.Gap else HudLook.number(N.RowGap),
	}
end

-- a list `gap` px apart, its items centred across it
local function list(scope: Scope, direction: Enum.FillDirection, gap: number): Instance
	return scope:New("UIListLayout")({
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap),
	})
end

-- a clear group `h` px tall (0: as tall as it holds) and as wide as it holds, in a horizontal list `gap` apart
local function group(scope: Scope, name: string, order: number, h: number, gap: number, kids: { Fusion.Child }): Frame
	local all: { Fusion.Child } = { list(scope, Enum.FillDirection.Horizontal, gap) }
	for _, kid in kids do
		table.insert(all, kid)
	end
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromOffset(0, h),
		AutomaticSize = if h > 0 then Enum.AutomaticSize.X else Enum.AutomaticSize.XY,
		LayoutOrder = order,
		[Children] = all,
	}) :: Frame
end

-- the spec as far as its slot holds it: its actions cut to the slot's most, a confirm off Status or beside an action
-- and a tag off Status dropped; `warnOnce` warns once per reason
local function fitted(slot: HudNames.Slot, spec: Spec, warnOnce: (string) -> ()): Spec
	local ok, reason = HudSlotPillRules.check(slot, spec)
	if ok then
		return spec
	end
	warnOnce(tostring(reason))
	local own = table.clone(spec)
	local cut: { HudTypes.ButtonSpec } = {}
	if spec.actions ~= nil then
		table.move(spec.actions, 1, math.min(#spec.actions, HudSlotPillRules.most(slot)), 1, cut)
	end
	own.actions = cut
	local status = slot == HudNames.Slot.Status
	own.confirm = if status and #cut == 0 then spec.confirm else nil
	own.tag = if status then spec.tag else nil
	return own
end

-- the word part at `index` of the latest spec, as a Label's or an Amount's spec (its kind is the shape's)
local function wordAt(
	scope: Scope,
	latest: Fusion.StateObject<Spec>,
	index: number,
	small: HudProps.UsedAs<boolean>?
): GuiObject
	local first = peek(latest).words[index]
	if first.kind == PartKind.Amount then
		return HudAmount.Amount(scope, {
			compact = small,
			spec = scope:Computed(function(use): HudTypes.AmountSpec
				return (use(latest).words[index] :: AmountPart).amount
			end),
		})
	end
	local tier: HudNames.Tier = TIER[(first :: WordPart).kind]
	return HudType.Label(scope, {
		compact = small,
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = tier, text = (use(latest).words[index] :: WordPart).text }
		end),
	})
end

-- the words group: the icon, then each part in order
local function wordsGroup(
	scope: Scope,
	latest: Fusion.StateObject<Spec>,
	gap: number,
	small: HudProps.UsedAs<boolean>?
): Frame
	local first = peek(latest)
	local holder = group(scope, NAME.Words, ORDER.Words, 0, gap, {})
	if first.icon ~= nil then
		HudIcons.new(holder, first.icon, { size = HudNames.IconSize.S }).LayoutOrder = 0
	end
	for i in first.words do
		local made = wordAt(scope, latest, i, small)
		scope:Hydrate(made)({ LayoutOrder = i, Parent = holder })
	end
	return holder
end

-- the actions group: the slot's Buttons, each following its spec in the latest spec, keep first
local function actionsGroup(
	scope: Scope,
	slot: HudNames.Slot,
	latest: Fusion.StateObject<Spec>,
	r: HudTypes.SlotRow,
	small: HudProps.UsedAs<boolean>?
): Frame
	local first = peek(latest)
	local width: HudNames.Width = HudSlotPillRules.width(slot, first.confirm ~= nil)
	local compact = HudSlotPillRules.compact(slot)
	local buttons: { Fusion.Child } = {}
	for i in HudSlotPillRules.actions(first) do
		local button = HudButton.Button(scope, {
			spec = scope:Computed(function(use): HudTypes.ButtonSpec
				return HudSlotPillRules.actions(use(latest))[i]
			end),
			width = width,
			compact = compact and small == nil,
			screenCompact = small,
		})
		scope:Hydrate(button)({ LayoutOrder = i, SelectionOrder = i })
		table.insert(buttons, button)
	end
	return group(scope, NAME.Actions, ORDER.Actions, r.height, r.actionGap, buttons)
end

-- the row for one shape: its padding, its list, the words and the actions, all following `live` in place
local function rowChildren(
	scope: Scope,
	slot: HudNames.Slot,
	first: Spec,
	live: Fusion.StateObject<Spec?>,
	small: HudProps.UsedAs<boolean>?,
	S: HudTypes.SlotSizes
): Fusion.Child
	local held = first
	local expected = HudSlotPillRules.shape(slot, first)
	-- the latest spec of this shape (the last one shown while the box hides)
	local latest = scope:Computed(function(use): Spec
		local now = use(live)
		if now ~= nil and HudSlotPillRules.shape(slot, now) == expected then
			held = now
		end
		return held
	end)
	local hasWords = #first.words > 0 or first.icon ~= nil
	local count = #HudSlotPillRules.actions(first)
	local r = HudSlotPillRules.row(slot, if hasWords then { 0 } else {}, table.create(count, 0), S)
	local kids: { Fusion.Child } = {
		scope:New("UIPadding")({ PaddingLeft = UDim.new(0, r.padLeft), PaddingRight = UDim.new(0, r.padRight) }),
		list(scope, Enum.FillDirection.Horizontal, r.groupGap),
	}
	if hasWords then
		table.insert(kids, wordsGroup(scope, latest, r.wordGap, small))
	end
	if count > 0 then
		table.insert(kids, actionsGroup(scope, slot, latest, r, small))
	end
	return kids
end

-- the Status slot's Tag row: TagHeight tall, the goal's Tag in it when the spec has one
local function tagRow(scope: Scope, spec: Fusion.StateObject<Spec?>, S: HudTypes.SlotSizes): Frame
	local words = scope:Computed(function(use): string?
		local now = use(spec)
		return if now ~= nil then now.tag else nil
	end)
	local tag: Fusion.Child = scope:Computed(function(use, inner: Scope): Fusion.Child
		local text = use(words)
		if text == nil then
			return {}
		end
		local made = HudChips.tag(nil, text)
		table.insert(inner, made.root)
		return made.root
	end)
	return scope:New("Frame")({
		Name = NAME.Tag,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromOffset(0, S.tagHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = ORDER.Tag,
		[Children] = tag,
	}) :: Frame
end

-- whether the box shows: a spec is set and its seconds, counted from its shape's start, haven't run out
local function shownState(
	scope: Scope,
	spec: Fusion.StateObject<Spec?>,
	shape: Fusion.StateObject<string?>
): Fusion.StateObject<boolean>
	local expired = scope:Value(false)
	local stamp = 0 -- the shape armed; a timer for an older one does nothing
	local function arm()
		stamp += 1
		local mine = stamp
		expired:set(false)
		local now = peek(spec)
		if now ~= nil and now.seconds ~= nil then
			task.delay(now.seconds, function()
				if mine == stamp then
					expired:set(true)
				end
			end)
		end
	end
	arm()
	table.insert(scope, scope:Observer(shape):onChange(arm))
	table.insert(scope, function()
		stamp += 1
	end)
	return scope:Computed(function(use): boolean
		return use(shape) ~= nil and not use(expired)
	end)
end

local function SlotPill(scope: Scope, props: HudProps.SlotPillProps): Frame
	local slot: HudNames.Slot = props.slot
	local given = props.spec
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn(WARN .. reason .. "; it shows what fits")
		end
	end
	local spec = scope:Computed(function(use): Spec?
		local now = use(given)
		return if now ~= nil then fitted(slot, now, warnOnce) else nil
	end)
	local shape = scope:Computed(function(use): string?
		return HudSlotPillRules.shape(slot, use(spec))
	end)
	local S = sizes(props.compact ~= nil)
	local edge = HudSlotPillRules.row(slot, {}, {}, S)
	local row: Fusion.Child = scope:Computed(function(use, inner: Scope): Fusion.Child
		local now = peek(spec)
		if use(shape) == nil or now == nil then
			return {}
		end
		return rowChildren(inner, slot, now, spec, props.compact, S)
	end)
	local pill = scope:New("Frame")({
		Name = NAME.Pill,
		Size = UDim2.fromOffset(0, edge.height),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = ORDER.Pill,
		[Children] = row,
	}) :: Frame
	local line = HudText.plate(pill, HudText.PlateRole.Panel)
	if props.compact ~= nil then
		local look = HudLook.screen(false)
		pill.BackgroundColor3 = look.Glass
		pill.BackgroundTransparency = look.GlassTransparency
		line.Transparency = look.EdgeTransparency
	end
	line.Enabled = slot ~= HudNames.Slot.Toast
	HudLook.corner(pill)
	local held: { Fusion.Child } = { pill }
	if slot == HudNames.Slot.Status then
		table.insert(held, list(scope, Enum.FillDirection.Vertical, S.rowGap))
		table.insert(held, tagRow(scope, spec, S))
	end
	return scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromOffset(0, edge.box),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = shownState(scope, spec, shape),
		[Children] = held,
	}) :: Frame
end

local HudSlotPill: HudProps.SlotPillApi = table.freeze({ SlotPill = SlotPill })

return HudSlotPill
