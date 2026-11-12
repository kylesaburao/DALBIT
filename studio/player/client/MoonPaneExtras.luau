--!strict
-- The MOON panel's item pane, STORE's extras (brief 61 S5, item 124; BC-MOON-1; the boards Store and States L and M):
-- what a STORE tile's pane shows beyond the item (MoonStoreRules.extras, carried on PaneItem.extras), drawn in the house
-- look through MoonLook. MoonPane calls both.
--   MoonPaneExtras.top(look, draw, parent, extras, hooks)   the pick-one track under the preview, as parent's next row:
--       the VIP set's pieces (a pick shows that piece on the preview: hooks.wear(key)) or PHOTO EXTRAS' filters
--       FilterColumns across (a pick tints the sample shot: hooks.filter(id)) with the line naming the rest of the
--       pass under them; nothing for any other tile
--   MoonPaneExtras.body(look, draw, body, extras)   a moment's pane under its header (States L): every moment's row (its
--       name on the ITEM tier over its R$ price on the VALUE tier at 55%, and at the right edge BUY R$ n, a Robux spend
--       SpendButtonWidth wide (MoonPaneView.wordsWidth) that extras.buy(key) carries out, or its status on the TAG tier: FULL, ECLIPSE ONLY), the VIP
--       DAILY CONFETTI row (FREE, the FreeMoment request, or its status), then an edge line and NOW and NEXT's grid: the
--       word on the TAG tier, the moment's name and its buyer's, QueueColumnGap apart; NOW's row full, NEXT's at 55%
--   MoonPaneExtras.of(item) -> MoonStoreRules.Extras?   a PaneItem's extras as STORE made them (nil: none)
-- Hooks: { wear: (key) -> (), filter: (id) -> () }, the pane's preview (MoonPane).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneExtras. Mirror of studio/player/client/MoonPaneExtras.luau in
-- the project folder.
local Kit = require("../DalbitShared/Kit")

local HudChips = require("./HudChips")
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")
local HudTracks = require("./HudTracks")
local MoonLook = require("./MoonLook")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPaneView = require("./MoonPaneView")
local MoonStoreRules = require("./MoonStoreRules")
local MoonType = require("./MoonType")

export type Hooks = { wear: (key: string) -> (), filter: (id: string) -> () }

local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local REQUEST = Kit.Profile.Actions
local CLEAR = 1
local LEFT_MIDDLE, RIGHT_MIDDLE = Vector2.new(0, 0.5), Vector2.new(1, 0.5)
local LEFT = Enum.TextXAlignment.Left

local MoonPaneExtras = {}

function MoonPaneExtras.of(item: MoonPaneRules.PaneItem): MoonStoreRules.Extras?
	local e = item.extras
	if type(e) ~= "table" then
		return nil
	end
	return e :: MoonStoreRules.Extras
end

local function clearFrame(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	return f
end

-- a frame as tall as its rows, `gap` apart, as parent's next row
local function stack(look: MoonLook.Look, parent: Instance, gap: number): Frame
	local f = clearFrame()
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	look.list(f, gap)
	look.place(f, parent)
	return f
end

function MoonPaneExtras.top(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	parent: Instance,
	e: MoonStoreRules.Extras,
	hooks: Hooks
)
	local V = draw.V
	local set, filters = e.set, e.filters
	if set ~= nil and #set > 0 then
		local words: { string } = {}
		for _, piece in set do
			table.insert(words, piece.slot)
		end
		local track = look.track(nil, words, {
			padX = V.PickPaddingX,
			onSelect = function(index: number)
				hooks.wear(set[index].key)
			end,
		})
		look.place(track.root, parent)
	elseif filters ~= nil and #filters > 0 then
		local f = stack(look, parent, draw.D.RowGap)
		local words: { string } = {}
		for _, filter in filters do
			table.insert(words, filter.word)
		end
		local tabs = HudTracks.tabs(nil, {
			labels = words,
			columns = V.FilterColumns,
			onSelect = function(index: number)
				hooks.filter(filters[index].id)
			end,
		})
		look.place(tabs.root, f)
		look.place(look.text(nil, TIER.Body, V.StoreFiltersNote), f)
	end
end

-- words at a row's left, centred down it: the name over its price
local function nameOver(look: MoonLook.Look, f: Frame, name: string, under: string)
	local s = clearFrame()
	s.AutomaticSize = Enum.AutomaticSize.XY
	s.AnchorPoint, s.Position = LEFT_MIDDLE, UDim2.fromScale(0, 0.5)
	look.list(s, 0)
	look.place(look.text(nil, TIER.Item, name), s)
	look.place(look.text(nil, TIER.Value, under, { strength = STRENGTH.Rest }), s)
	s.Parent = f
end

local function atRight(inst: GuiObject, f: Frame)
	inst.AnchorPoint, inst.Position = RIGHT_MIDDLE, UDim2.fromScale(1, 0.5)
	inst.Parent = f
end

local function momentRow(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	body: Frame,
	r: MoonStoreRules.MomentRow,
	e: MoonStoreRules.Extras
)
	local V = draw.V
	local f = look.row(body, draw.D.TargetHeight)
	nameOver(look, f, r.name, r.price)
	local status = r.status
	if status ~= nil then
		atRight(look.text(nil, TIER.Tag, status), f)
		return
	end
	local chip = HudChips.chip(nil, {
		text = string.format(V.RobuxActionFormat, V.Buy, r.price),
		kind = HudNames.ChipKind.RowAction,
		role = HudNames.ButtonRole.RobuxRing,
		width = MoonPaneView.wordsWidth(string.format(V.RobuxActionFormat, V.Buy, r.price), V.SpendButtonWidth, draw.D),
		onActivated = function()
			local buy = e.buy
			if buy ~= nil then
				buy(r.key)
			end
		end,
	})
	atRight(chip.root, f)
end

local function freeRow(look: MoonLook.Look, draw: MoonLook.Draw, body: Frame, free: MoonStoreRules.Free)
	local V = draw.V
	local f = look.row(body, draw.D.TargetHeight)
	nameOver(look, f, V.StoreFreeLine, V.StoreFreeOnce)
	if not free.ready then
		atRight(look.text(nil, TIER.Tag, if free.status ~= nil then free.status else V.StoreFull), f)
		return
	end
	local chip = HudChips.chip(nil, {
		text = V.StoreFree,
		kind = HudNames.ChipKind.RowAction,
		role = HudNames.ButtonRole.Secondary,
		width = V.MainButtonWidth,
		onActivated = function()
			draw.send(REQUEST.FreeMoment)
		end,
	})
	atRight(chip.root, f)
end

-- a column of the queue's grid: its words' widest estimate, so each column is as wide as its content
local function columnWidth(words: { string }, D: any): number
	local w = 0
	for _, text in words do
		w = math.max(w, HudLayout.estimateWidth(text, D.LabelTextSize, D.TextAdvanceEstimate))
	end
	return math.ceil(w)
end

type Line = { label: string, name: string, buyer: string, full: boolean }
-- a cell of the grid: its words on its tier, its column's width (nil: its own), its HudText.Keep reason
type Cell = { words: string, tier: MoonType.Tier, w: number?, keep: string? }

-- NOW and NEXT's grid: one line each, three columns (the word, the moment, its buyer)
local function queueGrid(look: MoonLook.Look, draw: MoonLook.Draw, body: Frame, lines: { Line })
	local V, D = draw.V, draw.D
	local labels, names = {}, {}
	for _, l in lines do
		table.insert(labels, l.label)
		table.insert(names, l.name)
	end
	local labelW, nameW = columnWidth(labels, D), columnWidth(names, D)
	local grid = stack(look, body, V.QueueRowGap)
	for _, l in lines do
		local row = clearFrame()
		row.Size = UDim2.fromScale(1, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		look.list(row, V.QueueColumnGap, true)
		local strength: MoonType.Strength = if l.full then STRENGTH.Full else STRENGTH.Rest
		local cells: { Cell } = {
			{ words = l.label, tier = TIER.Tag, w = labelW, keep = nil },
			{ words = l.name, tier = TIER.Value, w = nameW, keep = nil },
			{ words = l.buyer, tier = TIER.Value, w = nil, keep = look.nameKeep }, -- as the panel shows names
		}
		for _, c in cells do
			local t = look.text(nil, c.tier, c.words, {
				strength = if c.tier == TIER.Tag then STRENGTH.Full else strength,
				keep = c.keep,
			})
			t.TextXAlignment = LEFT -- a Tag is right-aligned by default; the grid's columns read from the left
			if c.w ~= nil then
				t.AutomaticSize = Enum.AutomaticSize.Y
				t.Size = UDim2.fromOffset(c.w, 0)
			end
			look.place(t, row)
		end
		look.place(row, grid)
	end
end

function MoonPaneExtras.body(look: MoonLook.Look, draw: MoonLook.Draw, body: Frame, e: MoonStoreRules.Extras)
	local moments = e.moments
	if moments == nil then
		return
	end
	local V = draw.V
	for _, r in moments do
		momentRow(look, draw, body, r, e)
	end
	if e.free ~= nil then
		freeRow(look, draw, body, e.free :: MoonStoreRules.Free)
	end
	local lines: { Line } = {}
	if e.now ~= nil then
		table.insert(lines, { label = V.StoreNow, name = e.now :: string, buyer = "", full = true })
	end
	for i, q in (if e.queue ~= nil then e.queue else {}) :: { MoonStoreRules.Queued } do
		table.insert(
			lines,
			{ label = if i == 1 then V.StoreNext else "", name = q.name, buyer = q.buyer, full = false }
		)
	end
	if #lines == 0 then
		return
	end
	look.rule(body)
	queueGrid(look, draw, body, lines)
end

return table.freeze(MoonPaneExtras)
