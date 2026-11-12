--!strict
-- Offline layout test: nothing of the HUD draws over the open hall DJ panel (brief 61 items 155 and 158), on Kit's own
-- Kit.Display, at every size of the screen-size matrix (docs/ops/ui-loop.md metric 1, with the 1510 x 855 and 1000 x 585
-- MacBook windows and the 844 x 390 notch phone) with a mouse and with touch. The panel's rect is MixPanelLayout's (every tab
-- in the tabs mode), given the rail's width as MixPanel's client gives it (MixPanelFit's `rail`: EdgeSlot.extent of every
-- disc, past the right safe inset) and the device's safe insets (the Phone board's at 844 x 390, none elsewhere). The HUD's
-- rects: the top-centre stack (the ON SHIFT pill, the work goal and work line, the FIRST NIGHT pill: TopStackRules, each
-- pill at least as wide as it is tall, as a fully round pill is), the left cards (the DJ line's worst-case cards placed by
-- LeftStackRules under the chat window the panel keeps, MixPanelLayout's Chat region), the right-edge discs (EdgeSlot,
-- every disc that comes and goes present but DJ LINE (gone while on the decks), on touch over the jump button by EdgeSlot.jumpRule; the DECKS disc only while
-- the panel draws none of its own; on a phone only the DECKS disc, EdgeSlot.shows with MixPanelFit.phone) and the tools'
-- hotbar (HotbarRules.layout with all ten slots, shown by HotbarRules.visible while the open panel's box is published). A
-- stack hidden while the panel is open (TopStackRules.hidden), a card stack that steps aside (LeftStackRules.yields) or a
-- hidden disc or hotbar has no rect. The HUD's GUIs stand under the topbar's inset (Kit.MoonPanel.TopbarReference, the
-- boards' topbar), the panel's GUI over the whole screen. At 844 x 390 the panel is also the Tablet board's: BPM and TEMPO
-- in its deck header. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/dj_panel_clear.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau). It prints one line per test and the totals;
-- it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local DjLineScreen = require("../client/DjLineScreen")
local EdgeSlot = require("../client/EdgeSlot")
local HotbarRules = require("../../services/ReplicatedStorage/DalbitFood/HotbarRules")
local HudLayout = require("../client/HudLayout")
local LeftStackRules = require("../client/LeftStackRules")
local MixLineNames = require("../../services/ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../services/ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLinePanelLayout = require("../../services/ReplicatedStorage/DalbitMix/MixLinePanelLayout")
local MixLineView = require("../../services/ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../services/ReplicatedStorage/DalbitMix/MixNames")
local MixPanelConfig = require("../../services/ReplicatedStorage/DalbitMix/MixPanelConfig")
local MixPanelFit = require("../../services/ReplicatedStorage/DalbitMix/MixPanelFit")
local MixPanelLayout = require("../../services/ReplicatedStorage/DalbitMix/MixPanelLayout")
local MixPanelNames = require("../../services/ReplicatedStorage/DalbitMix/MixPanelNames")
local SettingsRules = require("../client/SettingsRules")
local SprintNames = require("../client/SprintNames")
local TopStackRules = require("../client/TopStackRules")

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

type Rect = { x: number, y: number, w: number, h: number }
type Hud = { name: string, rect: Rect }

local D = Kit.Display
local Element, Tab, Mode, InputKind =
	MixPanelNames.Element, MixPanelNames.Tab, MixPanelNames.Mode, MixPanelNames.InputKind
local Words, LineState, PartKind = MixNames.Words, MixNames.LineState, MixLineView.PartKind
local INSET = Kit.MoonPanel.TopbarReference
local L: LeftStackRules.Spacing =
	{ ScreenMargin = D.ScreenMargin, RowGap = D.RowGap, ButtonSize = D.ButtonSize, ButtonGap = D.ButtonGap }
local R: LeftStackRules.RowSpacing = {
	PadLeft = D.PanelPadding,
	PadRight = D.Unit,
	PadEnd = D.PanelPadding,
	PadY = D.Unit,
	SectionGap = D.SectionGap,
	RowGap = D.RowGap,
	ChipHeight = D.ChipHeight,
}
local T: TopStackRules.Spacing = { ScreenMargin = D.ScreenMargin, ChipHeight = D.ChipHeight, RowGap = D.RowGap }
local EDGE: EdgeSlot.Spacing = {
	ScreenMargin = D.ScreenMargin,
	ButtonSize = D.ButtonSize,
	ButtonGap = D.ButtonGap,
	RowGap = D.RowGap,
	TargetSpacing = D.TargetSpacing,
}

-- the screen-size matrix (docs/ops/ui-loop.md), viewport px
local MATRIX: { { number } } = {
	{ 1920, 1080 },
	{ 1510, 855 },
	{ 1366, 768 },
	{ 1280, 600 },
	{ 1024, 768 },
	{ 1000, 585 },
	{ 844, 390 },
	{ 667, 375 },
}
local KINDS = { InputKind.Mouse, InputKind.Touch }
local TABS = { Tab.DeckA, Tab.Mixer, Tab.DeckB }
local NAME = string.rep("W", 20) -- a 20-character player name, wide capitals (ui-loop metric 2)
local NOW = 1000
local LATER = NOW + 30
-- the Phone board's notch phone (docs/detail-notes/61/dj-ui/Phone.dc.html): its screen, and its safe insets, px
-- (Kit.Display's NotchSide and NotchBottom)
local NOTCH_W, NOTCH_H = 844, 390
local NOTCH: MixPanelFit.Safe = { left = D.NotchSide, right = D.NotchSide, bottom = D.NotchBottom }
local HOTBAR = Kit.Food.Tools.Hotbar
local HOTBAR_SLOTS = 10 -- every slot taken: the widest bar (the server's tool limit)

local function scaleOf(h: number): number
	return SettingsRules.scale(h, {
		ReferenceHeight = D.ReferenceHeight,
		MinScale = D.MinScale,
		MaxScale = D.MaxScale,
		ScreenMargin = D.ScreenMargin,
		ButtonGap = D.ButtonGap,
	})
end

local function meets(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- a GUI box under the topbar's inset as screen px
local function onScreen(box: Rect): Rect
	return { x = box.x, y = box.y + INSET, w = box.w, h = box.h }
end

-- ---------------------------------------------------------------- the top-centre stack

-- a pill's height before the HUD scale: one ChipHeight row inside a RowGap inset and a RingWidth edge
local PILL_H = D.ChipHeight + 2 * (D.RowGap + D.RingWidth)

local function topStack(w: number, s: number, hidden: boolean): { Hud }
	if hidden then
		return {}
	end
	local rows: { [string]: TopStackRules.Row } = {}
	for _, slot in TopStackRules.Order do
		if TopStackRules.ColumnOf[slot] == TopStackRules.Column.Top then
			rows[slot] = { visible = true, height = PILL_H * s }
		end
	end
	local tops =
		TopStackRules.tops(rows, { [TopStackRules.Column.Top] = TopStackRules.firstTop(T, s) }, TopStackRules.gap(T, s))
	local out: { Hud } = {}
	for slot, top in tops do
		local h = rows[slot].height
		table.insert(out, { name = "top " .. slot, rect = onScreen({ x = (w - h) / 2, y = top, w = h, h = h }) })
	end
	return out
end

-- ---------------------------------------------------------------- the left cards

-- every card the line shows at once: the call-up and the turn-end card (brief 61 item 159)
local function worstRows(): { MixLineView.Row }
	local mine: MixLineView.Mine = {
		state = LineState.CalledUp,
		place = nil,
		action = MixLineNames.Action.Take,
		calledEndsAt = LATER,
		canVote = false,
		invite = nil,
		inviteEndsAt = nil,
		notice = nil,
		setWord = Words.GreatSet,
		setWordEndsAt = LATER,
	}
	return MixLineView.model(mine, NOW).rows
end

-- a row's parts' widths (a button's words at LabelTextSize with ChipPaddingX each side) and which are buttons
local function widths(row: MixLineView.Row): ({ number }, { boolean })
	local out: { number }, buttons: { boolean } = {}, {}
	for _, part in row.parts do
		local isButton = part.kind == PartKind.Button
		local size = if isButton then D.LabelTextSize else D.ChipTextSize
		local w = HudLayout.estimateWidth(part.text, size, D.TextAdvanceEstimate)
		if isButton then
			w += 2 * D.ChipPaddingX
		end
		table.insert(out, w)
		table.insert(buttons, isButton)
	end
	return out, buttons
end

local function leftCards(w: number, s: number, panel: MixPanelLayout.Result, hidden: boolean): { Hud }
	if hidden then
		return {}
	end
	local chatEntry = panel.elements[Element.Chat]
	local chat: LeftStackRules.Box? = nil
	if chatEntry ~= nil then
		local c = chatEntry.rect
		chat = { x = c.x, y = c.y - INSET, w = c.w, h = c.h }
	end
	local x, y = LeftStackRules.x(L, s), LeftStackRules.firstTop(chat, L, s)
	local room = LeftStackRules.room(w, L, s) / s
	local boxes: { Rect } = {}
	local all: Rect? = nil
	for _, row in worstRows() do
		local parts, buttons = widths(row)
		local box = LeftStackRules.row(parts, room, R, buttons)
		local placed = { x = x, y = y, w = box.w * s, h = box.h * s }
		table.insert(boxes, placed)
		all = if all == nil
			then placed
			else {
				x = all.x,
				y = all.y,
				w = math.max(all.w, placed.w),
				h = placed.y + placed.h - all.y,
			}
		y += (box.h + D.RowGap) * s
	end
	local p = panel.panel
	if all == nil or LeftStackRules.yields({ x = p.x, y = p.y - INSET, w = p.w, h = p.h }, all) then
		return {}
	end
	local out: { Hud } = {}
	for i, box in boxes do
		table.insert(out, { name = "left card " .. i, rect = onScreen(box) })
	end
	return out
end

-- ---------------------------------------------------------------- the right-edge discs

-- the right-edge discs shown with the panel open: present, the DECKS disc only while the panel draws none of its own, and
-- each as EdgeSlot.shows says with the disc the open panel keeps (`keep`); in the edge GUIs' box inside the safe insets
local function discs(case: Case): { Hud }
	local shown: { [string]: boolean } = {}
	for disc in EdgeSlot.presence(D.EdgePresence) do
		shown[disc] = true
	end
	shown[D.EdgeDecks] = case.panel.elements[Element.DecksDisc] == nil
	shown[Kit.DjLine.EdgeName] = false -- the DJ LINE disc goes while the player is on the decks (MixLineDisc.shown)
	local out: { Hud } = {}
	for _, name in string.split(D.EdgeButtons, ",") do
		if shown[name] ~= false and EdgeSlot.shows(name, case.keep) then
			local slot =
				EdgeSlot.place(D.EdgeButtons, name, shown, case.guiH, case.s, EDGE, case.jumpTop, case.safeRight)
			if slot ~= nil then
				table.insert(out, {
					name = "disc " .. name,
					rect = onScreen({
						x = case.w - case.safeRight - slot.inset - slot.size,
						y = case.guiH / 2 - slot.rise - slot.size / 2,
						w = slot.size,
						h = slot.size,
					}),
				})
			end
		end
	end
	return out
end

-- the tools' hotbar with every slot taken, while HotbarRules.visible shows it under the open panel (its box published)
local function hotbar(case: Case): { Hud }
	if not HotbarRules.visible(HOTBAR_SLOTS, false, true) then
		return {}
	end
	local guiW, guiH = case.w, case.h - INSET
	local scale = scaleOf(guiH)
	local l = HotbarRules.layout(HOTBAR, HOTBAR_SLOTS, guiW, guiH, scale, {})
	return {
		{
			name = "hotbar",
			rect = onScreen({ x = l.x * scale, y = l.y * scale, w = l.width * scale, h = l.height * scale }),
		},
	}
end

-- the touch RUN disc (Sprint.client): on touch, Kit.Display.ButtonSize at the HUD scale, SprintDiscGap of the jump button's size
-- left of Roblox's small-screen jump button (EdgeSlot.jumpRule) and centred on it, in a GUI over the whole screen; shown
-- as EdgeSlot.clear says with the cover the open panel sets and the panel open
local function sprintDisc(case: Case): { Hud }
	if
		case.kind ~= InputKind.Touch or not EdgeSlot.clear(SprintNames.Gui.Disc, case.keep, D.EdgeDecks, D.EdgeDecks)
	then
		return {}
	end
	local jump = EdgeSlot.jumpRule(case.w, case.h, Kit.Player)
	local d = D.ButtonSize * case.s
	local right = jump.x - jump.size * Kit.Player.SprintDiscGap
	return {
		{
			name = "sprint " .. SprintNames.Gui.Disc,
			rect = { x = right - d, y = jump.y + jump.size / 2 - d / 2, w = d, h = d },
		},
	}
end

-- ---------------------------------------------------------------- the cases

-- a screen with the panel open: its size, input, HUD scale, safe insets, the edge GUIs' height and jump top, the rail's
-- width as the client gives it, the panel, and the disc the open panel keeps on the rail (nil: the whole rail)
type Case = {
	label: string,
	w: number,
	h: number,
	kind: string,
	s: number,
	safe: MixPanelFit.Safe?,
	safeRight: number,
	guiH: number,
	jumpTop: number?,
	rail: number,
	panel: MixPanelLayout.Result,
	keep: string?,
}

local function eachCase(fn: (case: Case) -> ())
	local count = #string.split(D.EdgeButtons, ",") - 1 -- every disc but DJ LINE, which goes on the decks
	for _, size in MATRIX do
		local w, h = size[1], size[2]
		local s = scaleOf(h)
		local safe: MixPanelFit.Safe? = if w == NOTCH_W and h == NOTCH_H then NOTCH else nil
		local safeLeft = if safe ~= nil then safe.left else 0
		local safeRight = if safe ~= nil then safe.right else 0
		local guiH = h - INSET - (if safe ~= nil then safe.bottom else 0)
		for _, kind in KINDS do
			-- on touch the rail stands over the jump button: Roblox's small-screen place where none is measured
			local jumpTop = if kind == InputKind.Touch
				then EdgeSlot.jumpRule(w - safeLeft - safeRight, guiH, Kit.Player).y
				else nil
			local rail = safeRight + EdgeSlot.extent(count, guiH, s, EDGE, jumpTop, safeRight)
			for _, tab in TABS do
				local result = MixPanelLayout.compute({
					viewport = { w = w, h = h },
					kind = kind,
					display = D,
					open = true,
					tab = tab,
					moreOpen = false,
					rail = rail,
					safe = safe,
					hud = s,
				})
				fn({
					label = string.format("%dx%d %s %s", w, h, kind, tab),
					w = w,
					h = h,
					kind = kind,
					s = s,
					safe = safe,
					safeRight = safeRight,
					guiH = guiH,
					jumpTop = jumpTop,
					rail = rail,
					panel = result,
					keep = if MixPanelFit.phone(w, D, rail, s) then D.EdgeDecks else nil,
				})
				if result.mode ~= Mode.Tabs then
					break
				end
			end
		end
	end
end

-- the HUD's rects of each group on a case's screen, with the DJ panel open
type Group = { name: string, huds: (case: Case, s: number, hidden: boolean) -> { Hud } }
local GROUPS: { Group } = {
	{
		name = "the top-centre stack",
		huds = function(case, s, hidden)
			return topStack(case.w, s, hidden)
		end,
	},
	{
		name = "the left cards",
		huds = function(case, s, hidden)
			return leftCards(case.w, s, case.panel, hidden)
		end,
	},
	{
		name = "the right-edge discs",
		huds = function(case)
			return discs(case)
		end,
	},
	{
		name = "the touch RUN disc",
		huds = function(case)
			return sprintDisc(case)
		end,
	},
	{
		name = "the tools' hotbar",
		huds = function(case)
			return hotbar(case)
		end,
	},
}

for _, group in GROUPS do
	test("clear: no element of " .. group.name .. " meets the open DJ panel at any matrix size", function()
		local hits: { string } = {}
		eachCase(function(case)
			local p = case.panel.panel
			local hidden = TopStackRules.hidden(false, D.EdgeDecks, D.EdgeDecks, nil)
			for _, hud in group.huds(case, scaleOf(case.h), hidden) do
				if meets(hud.rect, p) then
					local r = hud.rect
					table.insert(
						hits,
						string.format(
							"%s: %s (%.0f,%.0f %.0fx%.0f) meets the panel (%.0f,%.0f %.0fx%.0f)",
							case.label,
							hud.name,
							r.x,
							r.y,
							r.w,
							r.h,
							p.x,
							p.y,
							p.w,
							p.h
						)
					)
				end
			end
		end)
		if #hits > 0 then
			error(#hits .. " overlaps:\n  " .. table.concat(hits, "\n  "))
		end
	end)
end

test(
	"tablet: at 844 x 390 the panel is the Tablet board's, 750 px inside the safe insets with BPM and TEMPO (item 158)",
	function()
		local misses: { string } = {}
		eachCase(function(case)
			if case.w ~= NOTCH_W or case.h ~= NOTCH_H or case.panel.tab ~= Tab.DeckA then
				return
			end
			local p = case.panel.panel
			local insets = case.safe :: MixPanelFit.Safe
			if p.w ~= MixPanelConfig.Tabs.Width or p.x < insets.left or p.x + p.w > case.w - insets.right then
				table.insert(misses, string.format("%s: the panel %.0f wide at x %.0f", case.label, p.w, p.x))
			end
			if case.h - (p.y + p.h) < insets.bottom then
				table.insert(
					misses,
					string.format("%s: the panel's bottom %.0f is in the safe inset", case.label, p.y + p.h)
				)
			end
			for _, part in { MixPanelNames.DeckPart.Bpm, MixPanelNames.DeckPart.Tempo } do
				if case.panel.elements[MixPanelNames.deck(MixNames.Deck.A, part)] == nil then
					table.insert(misses, case.label .. ": no " .. part .. " in the deck header")
				end
			end
		end)
		if #misses > 0 then
			error(table.concat(misses, "; "))
		end
	end
)

-- ---------------------------------------------------------------- the open DJ LINE panel (brief 61 items 159 and 165)

-- Roblox's DynamicThumbstick area on a touch screen: the left 40% of the screen and its lower two thirds (Roblox's own,
-- as the PhoneDjLine board draws it; no Kit value)
local THUMB_W, THUMB_H = 0.4, 2 / 3
local LOOK = Kit.DjLine.Look
local DJLINE = Kit.DjLine.EdgeName

-- the panel's tallest states with the worst-case name (the DjLine board's states 7 and 20 and G's 20 x W): the rows
local function djLineRows(): { { MixLinePanel.Row } }
	local function none(_: string): unknown
		return nil
	end
	local out: { { MixLinePanel.Row } } = {}
	for _, invite in { false, true } do
		local strip = MixLineView.stripOf(none)
		strip.voteText, strip.voteEndsAt = string.format(Words.VoteTally, 99, 99), LATER
		local mine = MixLineView.mineOf(none)
		mine.state, mine.action, mine.canVote = LineState.Waiting, MixLineNames.Action.Leave, not invite
		if invite then
			strip.voteText, strip.voteEndsAt = nil, nil
			mine.invite, mine.inviteEndsAt = NAME, LATER
		end
		local extra = MixLinePanel.extraOf(none)
		extra.place = 99
		local model = MixLinePanel.model({
			strip = strip,
			mine = mine,
			hall = { nextName = NAME, nextMore = 120, onDecks = true, skipRefusal = nil, skipOpensAt = nil },
			extra = extra,
			now = NOW,
			ask = nil,
			unlock = nil,
			loading = false,
			refused = false,
		})
		table.insert(out, model.rows)
	end
	return out
end

local function words(text: string, size: number): number
	return HudLayout.estimateWidth(text, size, D.TextAdvanceEstimate)
end
local measure: MixLinePanelLayout.Measure = {
	text = words,
	amount = function(moon: number, size: number): number
		return words(tostring(moon), size) + size -- the figure and a coin about a text size wide
	end,
}

-- every DJ LINE case: each matrix size with a mouse and with touch, each tallest state; the panel's rect and the HUD's,
-- screen px, by the client's own steps (DjLineScreen.rail, MixLinePanelLayout.panel and place)
type DjCase = { label: string, panel: Rect, huds: { Hud }, phone: boolean }
local function eachDjLine(fn: (case: DjCase) -> ())
	local present: { [string]: boolean } = {}
	for disc in EdgeSlot.presence(D.EdgePresence) do
		present[disc] = true
	end
	present[D.EdgeDecks] = false -- DECKS never shows beside DJ LINE (MixLineDisc.shown)
	for _, size in MATRIX do
		local w, h = size[1], size[2]
		local s = scaleOf(h)
		local safe: MixPanelFit.Safe? = if w == NOTCH_W and h == NOTCH_H then NOTCH else nil
		local left = if safe ~= nil then safe.left else 0
		local right = if safe ~= nil then safe.right else 0
		local bottom = if safe ~= nil then safe.bottom else 0
		local guiW, guiH = w - left - right, h - INSET - bottom
		local phone = MixLinePanelLayout.isPhone(w, h, LOOK)
		for _, kind in KINDS do
			local touch = kind == InputKind.Touch
			local j = if touch then EdgeSlot.jumpRule(guiW, guiH, Kit.Player) else nil
			local jump = if j ~= nil then { x = j.x, y = j.y, w = j.size, h = j.size } else nil
			local keep = if phone then DJLINE else nil -- the open panel's cover on a phone
			local rail = DjLineScreen.rail({
				order = D.EdgeButtons,
				name = DJLINE,
				present = present,
				keep = keep,
				w = guiW,
				h = guiH,
				s = s,
				spacing = EDGE,
				jump = jump,
				safeRight = right,
				phone = phone,
				runGap = Kit.Player.SprintDiscGap,
			})
			local function toScreen(r: Rect): Rect
				return { x = r.x + left, y = r.y + INSET, w = r.w, h = r.h }
			end
			for i, rows in djLineRows() do
				local p = MixLinePanelLayout.scale(h, D)
				local drawn = MixLinePanelLayout.box(MixLinePanelLayout.panel(rows, D, LOOK, measure), D)
				local rect = MixLinePanelLayout.place({
					viewH = guiH,
					hud = s,
					panel = { w = drawn.w * p, h = drawn.h * p },
					right = rail.right,
					discTop = rail.discTop,
					topbar = 0,
					safeBottom = 0,
					controls = rail.controls,
				}, D)
				local huds: { Hud } = {}
				for _, name in string.split(D.EdgeButtons, ",") do
					local slot = if present[name] ~= false and EdgeSlot.shows(name, keep)
						then EdgeSlot.place(
							D.EdgeButtons,
							name,
							present,
							guiH,
							s,
							EDGE,
							if j ~= nil then j.y else nil,
							right
						)
						else nil
					if slot ~= nil then
						local box = { x = guiW - slot.inset - slot.size, y = guiH / 2 - slot.rise - slot.size / 2 }
						table.insert(huds, {
							name = "disc " .. name,
							rect = toScreen({ x = box.x, y = box.y, w = slot.size, h = slot.size }),
						})
					end
				end
				for k, c in rail.controls do
					table.insert(huds, { name = if k == 1 then "jump" else "RUN", rect = toScreen(c) })
				end
				if touch then
					table.insert(huds, {
						name = "thumbstick",
						rect = { x = 0, y = h * (1 - THUMB_H), w = w * THUMB_W, h = h * THUMB_H },
					})
				end
				for _, top in topStack(w, s, TopStackRules.hidden(false, DJLINE, D.EdgeDecks, keep)) do
					table.insert(huds, top)
				end
				local onPanel = { x = rect.x, y = rect.y, w = rect.w, h = rect.h }
				local l = HotbarRules.layout(HOTBAR, HOTBAR_SLOTS, w, h - INSET, s, { onPanel })
				table.insert(huds, {
					name = "hotbar",
					rect = onScreen({ x = l.x * s, y = l.y * s, w = l.width * s, h = l.height * s }),
				})
				fn({
					label = string.format("%dx%d %s state %d", w, h, kind, i),
					panel = toScreen(rect),
					huds = huds,
					phone = phone,
				})
			end
		end
	end
end

test(
	"the open DJ LINE panel: nothing of the HUD overlaps it at any matrix size, mouse or touch (items 159, 165)",
	function()
		local hits: { string } = {}
		eachDjLine(function(case)
			for _, hud in case.huds do
				if meets(case.panel, hud.rect) then
					table.insert(hits, case.label .. ": " .. hud.name)
				end
			end
		end)
		if #hits > 0 then
			error(#hits .. " overlaps:\n  " .. table.concat(hits, "\n  "))
		end
	end
)

test("the open DJ LINE panel stays on the screen, under the topbar and inside the safe insets", function()
	local misses: { string } = {}
	eachDjLine(function(case)
		local p = case.panel
		local w = if string.find(case.label, NOTCH_W .. "x", 1, true) == 1 then NOTCH_W else nil
		if p.x < 0 or p.y < INSET or (w ~= nil and p.x + p.w > w - NOTCH.right) then
			table.insert(misses, string.format("%s: %.0f, %.0f, %.0f x %.0f", case.label, p.x, p.y, p.w, p.h))
		end
	end)
	if #misses > 0 then
		error(table.concat(misses, "; "))
	end
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("dj_panel_clear: " .. failed .. " failed")
end
