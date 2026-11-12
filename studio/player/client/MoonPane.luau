--!strict
-- The MOON panel's item pane (brief 61 S4; items 109, 110 and 123; the boards Shop, Owned, Inputs, Worst, States A to
-- S and the Phone* item boards): one pane per panel that SHOP, OWNED and STORE show their picked item in. What each
-- state shows and how a press, an answer or the clock moves it are MoonPaneRules' (pure); this draws it and wires it:
-- the preview on top (MoonPreview: the item turning, its ON ME / ON SHOW track, NEW, DRAG TO TURN), STORE's pick-one
-- track (MoonPaneExtras.top), the item's name with its slot or gift tag, its line, an edge line, the price row, the
-- action rows, STORE's moment rows, free row and queue (MoonPaneExtras.body) and GIFT TO. Sizes are px at
-- ReferenceHeight under the panel's UIScale; every word a Kit.MoonPanel word on a MoonType tier through MoonLook.text.
--   MoonPane.new(look, draw, preview?) -> Pane   the panel's pane (MoonHud makes it with the panel's MoonPreview and
--       hands both on as draw.pane and draw.preview; draw: the panel's MoonLook.Draw; preview nil: the pane makes one on
--       the panel's ScreenGui at its first show, and destroys it with itself)
--   MoonPane.of(draw) -> Pane   the pane made for this draw (MoonHud's), made now when there is none (a test's draw)
--   pane.show(item, into)       the item (MoonPaneRules.PaneItem) drawn into `into` (the pane's lane, or the compact
--                               item view), filling it; the same item again keeps its preview and its state
--   pane.act(act)               a press on the shown item's `act` as its button's (STORE's BUY on a moment's row)
--   pane.detach()               the pane taken out of its frame, kept (a tab's MoonLook.beforeClear calls it)
--   pane.clear()                no item: the state dropped, the preview and the drawing destroyed
--   pane.back() -> boolean      B while the pane shows in its tab (MoonPaneRules.back): true when it stepped back (a
--                               confirm cancelled, GIFT TO closed), false when there was nothing to step back from
--   pane.state() -> MoonPaneRules.Machine
--   pane.preview(gui?) -> MoonPreview.Preview?   the panel's preview (the grids mount their cards through it), made on
--                               `gui`'s ScreenGui when there is none yet
--   pane.focus() -> GuiObject?  the button the state's focus target is (MoonPaneView.view's focus): CONFIRM after BUY,
--                               BUY after CANCEL; the gamepad's selection moves to it whenever the state changes while it
--                               is inside the pane
--   pane.setStore(fn)           GET MOON and VIEW PASS: fn(MoonPaneRules.Store) opens STORE there (MoonHud's wiring);
--                               until then they open the STORE tab at its top, with a warning
--   pane.answer(payload)        a Result payload as the remote gives it (also a Studio fixture's)
--   pane.force(phase, recipient?, reason?), pane.players(list?)   a Studio fixture's forced state and players (plan
--                               section 8); players nil: the real ones
--   pane.destroy()              every connection, timer and instance
-- The answers. The profile server's Result remote (ProfileResult, ReplicatedStorage.<Kit.Profile.Client.Folder>) is
-- found by name when it appears; each payload is checked (ProfileResult.valid) and handed to MoonPaneRules.answer. No
-- answer comes for a request the server drops before it applies it, in three ways: an argument of the wrong type falls
-- through the server's Request handler (Profile.server), a request sent before this client found the Request remote is
-- dropped by MoonRequests, and a client whose Result remote never appeared (an older or absent profile server) hears
-- nothing. So the pane waits BuyAnswerSeconds for the first answer, then shows the server DIDN'T ANSWER (or the bought
-- state when State shows the item owned by then), with a warning; GiftTargets unanswered falls back to every other
-- player here, with a warning.
-- The clock. One task.delay at a time, at MoonPaneRules.wake's moment (BUYING's delay, a timeout): never a poll.
-- State: MoonPane.of's registry (draw -> pane, weak keys) is this module's own; each pane owns its machine, its drawing
-- and its Scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPane. Mirror of studio/player/client/MoonPane.luau in the project
-- folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../DalbitShared/Kit")
local ProfileResult = require("../DalbitProfile/ProfileResult")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")

local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonPaneExtras = require("./MoonPaneExtras")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPaneView = require("./MoonPaneView")
local MoonPreview = require("./MoonPreview")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonType = require("./MoonType")

export type Pane = MoonPaneRules.Pane & {
	act: (act: MoonPaneRules.Act) -> (),
	detach: () -> (),
	preview: (gui: Instance?) -> MoonPreview.Preview?,
	focus: () -> GuiObject?,
	setStore: (fn: (target: MoonPaneRules.Store) -> ()) -> (),
	answer: (payload: unknown) -> (),
	force: (phase: MoonPaneRules.Phase, recipient: MoonPaneRules.Recipient?, reason: string?) -> (),
	players: (list: { MoonPaneRules.Recipient }?) -> (),
	destroy: () -> (),
}

local MODULE = "MoonPane: "
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local CHIP, STATE = HudNames.ChipKind, HudNames.State
local VIEW = MoonPreviewRules.View
local CLEAR = 1
local RIGHT = Enum.TextXAlignment.Right
-- the instances the pane names
local GUI = table.freeze({ Pane = "Pane", Preview = "Preview", Body = "Body" })

local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}

local MoonPane = {}

-- the panes made, by the draw they were made for (MoonPane.of)
local panes: { [MoonLook.Draw]: Pane } = {}
setmetatable(panes, { __mode = "k" })

-- a clear frame `parent`'s width
local function clearFrame(name: string?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	if name ~= nil then
		f.Name = name
	end
	return f
end

-- the pane's frame: its lane's size, scrolling down when a state's rows run past the lane's bottom (board-check R2-1:
-- GET MOON under a tall preview), its bar ScrollBarWidth in the Led at the resting ring's strength; the gamepad's
-- selection scrolls it into view (the ScrollingFrame's own behaviour)
local function paneScroll(D: any): ScrollingFrame
	local f = Instance.new("ScrollingFrame")
	f.Name = GUI.Pane
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.CanvasSize = UDim2.new()
	f.AutomaticCanvasSize = Enum.AutomaticSize.Y
	f.ScrollingDirection = Enum.ScrollingDirection.Y
	f.ScrollBarThickness = D.ScrollBarWidth
	f.ScrollBarImageColor3 = D.Led
	f.ScrollBarImageTransparency = D.RingRestTransparency
	f.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	return f
end

-- the preview's view words (Kit.MoonPanel)
local function viewWord(view: string, V: any): string
	return if view == VIEW.OnMe then V.OnMe elseif view == VIEW.OnTable then V.OnTable else V.OnShow
end

-- words at a row's left, centred down it: a player's name over their @username, or one line
local function leftWords(look: MoonLook.Look, f: Frame, r: MoonPaneRules.Row)
	local keep = if r.user ~= nil then HudText.Keep.Typed else nil
	local stack = clearFrame()
	stack.AutomaticSize = Enum.AutomaticSize.XY
	stack.AnchorPoint = Vector2.new(0, 0.5)
	stack.Position = UDim2.fromScale(0, 0.5)
	look.list(stack, 0)
	if r.label ~= nil then
		look.place(look.text(nil, r.tier, r.label, { strength = r.strength, keep = keep }), stack)
	end
	if r.user ~= nil then
		look.place(look.text(nil, TIER.Body, r.user, { keep = HudText.Keep.Typed }), stack)
	end
	stack.Parent = f
end

-- a frame at a row's right end holding its buttons in order, RowGap apart, centred down it
local function rightHolder(look: MoonLook.Look, f: Frame): Frame
	local holder = clearFrame()
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = UDim2.fromScale(1, 0)
	holder.Size = UDim2.fromScale(0, 1)
	local list = look.list(holder, look.rowGap, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	holder.Parent = f
	return holder
end

-- ---------------------------------------------------------------- the pane

type Drawn = { root: ScrollingFrame, body: Frame?, previewFrame: Frame?, handle: MoonPreview.Handle?, key: string? }

local function newPane(look: MoonLook.Look, draw: MoonLook.Draw, given: MoonPreview.Preview?): Pane
	local V, D = draw.V, draw.D
	local scope = Scope.new()
	local say = SayOnce.new(warn)
	local m = MoonPaneRules.new(NAMES, V)
	local preview: MoonPreview.Preview? = given
	local item: MoonPaneRules.PaneItem? = nil
	local drawn: Drawn? = nil
	local buttons: { [string]: GuiObject } = {}
	local focusOn: GuiObject? = nil
	local storeOpener: ((target: MoonPaneRules.Store) -> ())? = nil
	local fixturePlayers: { MoonPaneRules.Recipient }? = nil
	local timerGen = 0
	local pane = {} :: Pane

	local function others(): { MoonPaneRules.Recipient }
		if fixturePlayers ~= nil then
			return fixturePlayers
		end
		local list: { MoonPaneRules.Recipient } = {}
		local me = Players.LocalPlayer
		for _, p in Players:GetPlayers() do
			if p ~= me then
				table.insert(list, { id = p.UserId, name = p.DisplayName, user = p.Name })
			end
		end
		return list
	end

	local function ctx(): MoonPaneRules.Ctx
		local view = draw.state.view
		return {
			now = os.clock(),
			balance = if view ~= nil then view.balance else 0,
			staff = view ~= nil and view.staff,
			others = others(),
		}
	end

	local redraw: () -> ()
	local schedule: () -> ()
	local drawExtras: (d: Drawn, shown: MoonPaneRules.PaneItem) -> ()

	-- a press on one of the pane's buttons (its act and target): the rules move, the request or hand-off goes out, the
	-- pane redraws
	local function press(act: MoonPaneRules.Act, target: number?)
		local shown = item
		if shown == nil then
			return
		end
		local effect = MoonPaneRules.press(m, act, shown, ctx(), target)
		if effect ~= nil and effect.kind == MoonPaneRules.EffectKind.Request and effect.action ~= nil then
			draw.send(effect.action, effect.a, effect.b, effect.c)
		elseif effect ~= nil and effect.target ~= nil then
			local store: MoonPaneRules.Store = if effect.target == MoonPaneRules.Store.Packs
				then MoonPaneRules.Store.Packs
				else MoonPaneRules.Store.GiftPass
			if storeOpener ~= nil then
				storeOpener(store)
			else
				say("NoStore", MODULE .. "STORE's hand-off isn't wired yet; STORE opens at its top")
				if MoonHudState.chooseTab(draw.state, MoonNames.Tab.Store, V.EventsTab) then
					draw.render()
				end
			end
		end
		redraw()
		schedule()
	end

	-- a pane button as a chip in `holder` (its LayoutOrder `i`), kept for the focus target
	local function buttonChip(holder: Frame, b: MoonPaneRules.Button, i: number): GuiObject
		local chip = HudChips.chip(holder, {
			text = b.words,
			kind = CHIP.RowAction,
			role = b.role,
			state = if b.lit then STATE.Lit else STATE.Rest,
			width = MoonPaneView.buttonWidth(b, V, D),
			onActivated = function()
				press(b.act, b.target)
			end,
		})
		chip.root.LayoutOrder = i
		buttons[b.act .. tostring(b.target)] = chip.root
		return chip.root
	end

	local function rowFrame(parent: Instance, r: MoonPaneRules.Row): Frame
		local f = look.row(parent, 0)
		local h = if r.user ~= nil then D.ChipTextSize + D.LabelHeight else D.LabelHeight
		if #r.buttons > 0 then
			local holder = rightHolder(look, f)
			for i, b in r.buttons do
				h = math.max(h, buttonChip(holder, b, i).Size.Y.Offset)
			end
		elseif r.status ~= nil then
			local tag = look.text(f, TIER.Tag, r.status)
			tag.AnchorPoint, tag.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
		end
		if r.status ~= nil and #r.buttons > 0 then
			say("StatusAndButton", MODULE .. "a row with both a status and buttons shows the buttons only")
		end
		leftWords(look, f, r)
		f.Size = UDim2.new(1, 0, 0, h)
		return f
	end

	-- the name with its slot (or gift) tag, the line, an edge line, then the price row
	local function header(body: Frame, shown: MoonPaneRules.PaneItem, v: MoonPaneRules.View)
		local top = look.box(body, D.Unit)
		local nameRow = look.row(top, D.ChipTextSize + D.Unit)
		-- the name, and a gift's GIFT FROM pill (look.tag) RowGap right of it (the Owned board)
		local named = clearFrame()
		named.AutomaticSize = Enum.AutomaticSize.XY
		named.AnchorPoint, named.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
		look.list(named, D.RowGap, true).VerticalAlignment = Enum.VerticalAlignment.Center
		look.place(look.text(nil, TIER.Item, shown.name), named)
		local from = shown.from
		if from ~= nil then
			look.tag(named, from, look.nameKeep)
		else
			local tag = look.text(nameRow, TIER.Tag, shown.slotWord)
			tag.AnchorPoint, tag.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
		end
		named.Parent = nameRow
		if shown.line ~= nil then
			look.place(look.text(nil, TIER.Body, shown.line), top)
		end
		for _, perk in (if shown.perks ~= nil then shown.perks else {}) :: { string } do
			look.place(look.text(nil, TIER.Body, perk), top)
		end
		look.rule(body)
		local price = v.price
		if price == nil then
			return
		end
		local f = look.row(body, D.TargetHeight)
		local words = look.text(f, TIER.Price, price.words, { strength = if price.dim then STRENGTH.Dim else nil })
		words.AnchorPoint, words.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
		local buy = price.button
		if buy ~= nil then
			f.Size = UDim2.new(1, 0, 0, buttonChip(rightHolder(look, f), buy, 1).Size.Y.Offset)
		elseif price.right ~= nil then
			local right = look.text(f, TIER.Body, price.right, { align = RIGHT })
			right.AnchorPoint, right.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
		end
	end

	-- GIFT TO in the highlight box: its heading on the TAG tier (with WAITING at the right while asked), then each
	-- recipient's row (or NO ONE HERE WITHOUT IT's)
	local function giftTo(body: Frame, list: MoonPaneRules.List)
		local box = look.highlight(body)
		local head = look.row(box, D.LabelHeight)
		local words = look.text(head, TIER.Tag, list.heading)
		words.TextXAlignment, words.Position = Enum.TextXAlignment.Left, UDim2.fromScale(0, 0)
		if list.empty ~= nil then
			local empty = look.text(head, TIER.Tag, list.empty)
			empty.AnchorPoint, empty.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		end
		for _, r in list.rows do
			rowFrame(box, r)
		end
	end

	-- the body under the preview drawn anew from the state
	local function drawBody(d: Drawn, shown: MoonPaneRules.PaneItem): MoonPaneRules.View
		if d.body ~= nil then
			d.body:Destroy()
		end
		table.clear(buttons)
		local body = clearFrame(GUI.Body)
		body.Size = UDim2.fromScale(1, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		look.list(body, V.PaneGap)
		local compact = draw.mode ~= nil and draw.mode ~= MoonLayout.Mode.Wide
		local v = MoonPaneView.view(m, shown, ctx(), V, compact)
		header(body, shown, v)
		local into: Frame = if v.boxed and #v.rows > 0 then look.highlight(body) else body
		for _, r in v.rows do
			rowFrame(into, r)
		end
		local extras = MoonPaneExtras.of(shown)
		if extras ~= nil then
			MoonPaneExtras.body(look, draw, body, extras)
		end
		if v.list ~= nil then
			giftTo(body, v.list)
		end
		look.place(body, d.root)
		d.body = body
		return v
	end

	-- the preview's frame: the turning item, its views' track, NEW, DRAG TO TURN
	local function drawPreview(d: Drawn, shown: MoonPaneRules.PaneItem)
		local frame = clearFrame(GUI.Preview)
		frame.Size = UDim2.new(1, 0, 0, MoonPaneView.previewHeight(shown, V))
		look.place(frame, d.root)
		d.previewFrame = frame
		local spec = shown.preview
		local p = pane.preview(d.root)
		if spec == nil or p == nil then
			say("NoPreview:" .. tostring(spec == nil), MODULE .. "an item without a preview shows an empty picture")
			return
		end
		local handle = p.mount(frame, spec, MoonPreviewRules.Role.Pane)
		handle.live(true)
		d.handle = handle
		local labels: { string } = {}
		for _, view in spec.views do
			table.insert(labels, viewWord(view, V))
		end
		if #labels > 1 then
			local track = look.track(frame, labels, {
				selected = 1,
				onSelect = function(index: number)
					handle.setView(spec.views[index])
				end,
			})
			track.root.Position = UDim2.fromOffset(D.RowGap, D.RowGap)
		end
		if shown.isNew == true then
			local pill = HudChips.pill(frame, { text = V.New, size = HudNames.PillSize.Small })
			pill.root.AnchorPoint = Vector2.new(1, 0)
			pill.root.Position = UDim2.new(1, -D.RowGap, 0, D.RowGap)
		end
		local hint = look.text(frame, TIER.Body, V.DragToTurn)
		hint.AnchorPoint, hint.Position = Vector2.new(0, 1), UDim2.new(0, D.RowGap, 1, -D.RowGap)
	end

	-- the preview showing `spec` in place of the item's own (a VIP piece picked under it)
	local function remount(d: Drawn, spec: MoonPreviewRules.Spec)
		local p, frame = pane.preview(d.root), d.previewFrame
		if p == nil or frame == nil then
			return
		end
		if d.handle ~= nil then
			d.handle.destroy()
		end
		local handle = p.mount(frame, spec, MoonPreviewRules.Role.Pane)
		handle.live(true)
		d.handle = handle
	end

	-- STORE's pick-one track under the preview (MoonPaneExtras.top): a VIP piece worn on the preview, a photo filter on
	-- its sample shot
	drawExtras = function(d: Drawn, shown: MoonPaneRules.PaneItem)
		local e = MoonPaneExtras.of(shown)
		if e == nil then
			return
		end
		MoonPaneExtras.top(look, draw, d.root, e, {
			wear = function(key: string)
				local specOf = e.specOf
				if specOf ~= nil then
					remount(d, specOf(key))
				else
					say("NoSpec", MODULE .. "a VIP piece picked without a spec; the preview keeps the pass")
				end
			end,
			filter = function(id: string)
				if d.handle ~= nil then
					d.handle.filter(id)
				end
			end,
		})
	end

	-- the focus target's button; the gamepad's selection follows it while it is inside the pane
	local function refocus(v: MoonPaneRules.View, root: GuiObject)
		local f = v.focus
		focusOn = if f ~= nil then buttons[f.act .. tostring(f.target)] else nil
		local selected = GuiService.SelectedObject
		if focusOn ~= nil and selected ~= nil and (selected.Parent == nil or selected:IsDescendantOf(root)) then
			GuiService.SelectedObject = focusOn
		end
	end

	redraw = function()
		local d, shown = drawn, item
		if d == nil or shown == nil then
			return
		end
		refocus(drawBody(d, shown), d.root)
	end

	local function onTick()
		local shown = item
		if shown == nil then
			return
		end
		local wasFallback, action = m.fallback, m.action
		MoonPaneRules.tick(m, shown, ctx())
		if m.fallback and not wasFallback then
			say("TargetsFallback", MODULE .. "GiftTargets went unanswered; GIFT TO lists every other player here")
		end
		if m.reason == MoonPaneRules.NoAnswer and action ~= nil then
			say(
				"NoAnswer:" .. action,
				MODULE .. "no answer to " .. action .. " within BuyAnswerSeconds; shown as failed"
			)
		end
		redraw()
		schedule()
	end

	schedule = function()
		timerGen += 1
		local gen = timerGen
		local now = os.clock()
		local at = MoonPaneRules.wake(m, now)
		if at == nil then
			return
		end
		task.delay(at - now, function()
			if gen == timerGen then
				onTick()
			end
		end)
	end

	function pane.show(shown: MoonPaneRules.PaneItem, into: Frame)
		local d = drawn
		if d ~= nil and d.key ~= shown.key then
			pane.clear()
			d = nil
		end
		item = shown
		if d == nil then
			local root = paneScroll(D)
			look.list(root, V.PaneGap)
			d = { root = root, key = shown.key }
			drawn = d
			drawPreview(d :: Drawn, shown)
			drawExtras(d :: Drawn, shown)
		end
		local made = d :: Drawn
		made.root.Parent = into
		redraw()
		schedule()
	end

	function pane.act(act: MoonPaneRules.Act)
		press(act, nil)
	end

	function pane.detach()
		if drawn ~= nil then
			drawn.root.Parent = nil
		end
	end

	function pane.clear()
		MoonPaneRules.reset(m, nil)
		timerGen += 1
		item, focusOn = nil, nil
		local d = drawn
		drawn = nil
		if d ~= nil then
			if d.handle ~= nil then
				d.handle.destroy()
			end
			d.root:Destroy()
		end
	end

	function pane.state(): MoonPaneRules.Machine
		return m
	end

	function pane.back(): boolean
		local d = drawn
		if d == nil or d.root.Parent == nil or item == nil or not MoonPaneRules.back(m, os.clock()) then
			return false
		end
		redraw()
		schedule()
		return true
	end

	function pane.preview(gui: Instance?): MoonPreview.Preview?
		if preview == nil and gui ~= nil then
			local screen = gui:FindFirstAncestorOfClass("ScreenGui")
			if screen ~= nil then
				local made = MoonPreview.new(screen, look, V)
				preview = made
				scope:add(made.destroy)
			end
		end
		return preview
	end

	function pane.focus(): GuiObject?
		return focusOn
	end

	function pane.setStore(fn: (target: MoonPaneRules.Store) -> ())
		storeOpener = fn
	end

	function pane.answer(payload: unknown)
		if not ProfileResult.valid(payload) then
			say("Malformed", MODULE .. "a Result payload that isn't one is ignored")
			return
		end
		local shown = item
		if shown ~= nil and MoonPaneRules.answer(m, payload :: ProfileResult.Payload, shown, ctx()) then
			redraw()
		end
		schedule()
	end

	function pane.force(phase: MoonPaneRules.Phase, recipient: MoonPaneRules.Recipient?, reason: string?)
		MoonPaneRules.force(m, phase, ctx(), recipient, reason)
		redraw()
	end

	function pane.players(list: { MoonPaneRules.Recipient }?)
		fixturePlayers = list
		redraw()
	end

	function pane.destroy()
		pane.clear()
		scope:clean()
	end

	-- the Result remote, found by name whenever it appears
	local function hook(remote: Instance)
		if remote:IsA("RemoteEvent") then
			scope:add(remote.OnClientEvent:Connect(pane.answer))
		end
	end
	local function watchFolder(folder: Instance)
		local remote = folder:FindFirstChild(ProfileResult.Names.Remote)
		if remote ~= nil then
			hook(remote)
		end
		scope:add(folder.ChildAdded:Connect(function(child: Instance)
			if child.Name == ProfileResult.Names.Remote then
				hook(child)
			end
		end))
	end
	local folderName = Kit.Profile.Client.Folder
	local folder = ReplicatedStorage:FindFirstChild(folderName)
	if folder ~= nil then
		watchFolder(folder)
	else
		scope:add(ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
			if child.Name == folderName then
				watchFolder(child)
			end
		end))
	end
	scope:add(Players.PlayerRemoving:Connect(function(p: Player)
		if MoonPaneRules.left(m, p.UserId) then
			redraw()
		end
	end))
	return pane
end

function MoonPane.new(look: MoonLook.Look, draw: MoonLook.Draw, preview: MoonPreview.Preview?): Pane
	local pane = newPane(look, draw, preview)
	panes[draw] = pane
	return pane
end

function MoonPane.of(draw: MoonLook.Draw): Pane
	local pane = panes[draw]
	if pane ~= nil then
		return pane
	end
	return MoonPane.new(draw.look, draw)
end

return table.freeze(MoonPane)
