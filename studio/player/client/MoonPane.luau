--!strict
-- The MOON panel's item pane (brief 61 S4; items 109, 110, 123, 170, 175 to 177, 179 and 184; the item states of the
-- approved boards Shop, PhoneItem, PhoneShort and Tablet): one pane per panel that SHOP, OWNED and STORE show their
-- picked item in. What each state shows and how a press, an answer or the clock moves it are MoonPaneRules' (the
-- machine) and MoonItemPaneView's (the view), both pure; the pane is MoonItemPane's Fusion tree reading one state
-- object, the view, which this glue sets after every event. The glue feeds the machine its events (presses, a GIFT TO
-- row picked, the Result remote's answers, the clock, a player leaving) and applies its effects (a request, STORE
-- opened at its packs or the GIFT PASS); it mounts the item's preview (MoonPreview) in the pane's preview slot with
-- its overlay (MoonPaneChrome: the views' track, a gift's tag) or STORE's own track (MoonPaneExtras.top), the item
-- framed above its views' track (the preview handle's keepClear with the band the track takes; item 188.2).
-- Wide, the pane is a Tall HudPane on its own plate at the right edge of SHOP's pane lane (PaneWidth of the lane's
-- width); compact (phone and tablet), a Compact pane in the panel's body, its header's BACK stepping back.
--   MoonPane.new(look, draw, preview?) -> Pane   the panel's pane (MoonHud makes it with the panel's MoonPreview and
--       hands both on as draw.pane and draw.preview; draw: the panel's MoonLook.Draw; preview nil: the pane makes one on
--       the panel's ScreenGui at its first show, and destroys it with itself)
--   MoonPane.of(draw) -> Pane   the pane made for this draw (MoonHud's), made now when there is none (a test's draw)
--   pane.show(item, into, opts?)   the item (MoonPaneRules.PaneItem) shown in `into` (the pane lane, or the compact
--                               item view); the same item again keeps its preview and its state. opts.back: what BACK
--                               does when nothing in the pane steps back first (MoonPaneRules.ShowOptions; the pane is
--                               its one fixed height, so opts.fit changes nothing)
--   pane.backButton() -> GuiObject?   the compact header's BACK (a tab's draw.focus.first)
--   pane.setPad(on)             the last input is a gamepad (on) or not (the pane has no hint of its own to follow it)
--   pane.toggleView() -> boolean   Y: the preview's next view (ON ME, ON SHOW), its track's pick with it; false when
--                               the pane isn't shown, its preview isn't, or its item has one view
--   pane.stepBack()             BACK and B in the compact view: the pane steps back (pane.back), else opts.back
--   pane.act(act)               a press on the shown item's `act` as its button's
--   pane.detach()               the pane taken out of its frame, kept (a tab's MoonLook.beforeClear calls it)
--   pane.clear()                no item: the state dropped, the preview and the tree destroyed
--   pane.back() -> boolean      B while the pane shows in its tab (MoonPaneRules.back): true when it stepped back (a
--                               confirm cancelled, GIFT TO closed), false when there was nothing to step back from
--   pane.state() -> MoonPaneRules.Machine
--   pane.preview(gui?) -> MoonPreview.Preview?   the panel's preview (the grids mount their cards through it), made on
--                               `gui`'s ScreenGui when there is none yet
--   pane.focus() -> GuiObject?  the button or row the view's focus names (CONFIRM after BUY, GIFT TO's first row); the
--                               gamepad's selection moves to it whenever the state changes while it is inside the pane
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
-- nothing. So the pane waits BuyAnswerSeconds for the first answer, then shows the server didn't answer (or the bought
-- state when State shows the item owned by then), with a warning; GiftTargets unanswered falls back to every other
-- player here, with a warning.
-- The clock. One task.delay at a time, at MoonPaneRules.wake's moment (BUYING's delay, a timeout): never a poll.
-- State: MoonPane.of's registry (draw -> pane, weak keys) is this module's own; each pane owns its machine, its tree
-- (a Fusion scope) and its Scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPane. Mirror of studio/player/client/MoonPane.luau in the project
-- folder.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../DalbitShared/Kit")
local ProfileResult = require("../DalbitProfile/ProfileResult")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")

local Fusion = require("../Packages/Fusion")
local HudProps = require("./HudProps")
local HudTracks = require("./HudTracks")
local MoonHudState = require("./MoonHudState")
local MoonItemPane = require("./MoonItemPane")
local MoonItemPaneRules = require("./MoonItemPaneRules")
local MoonItemPaneView = require("./MoonItemPaneView")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonTabs = require("./MoonTabs")
local MoonPaneChrome = require("./MoonPaneChrome")
local MoonPaneExtras = require("./MoonPaneExtras")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPreview = require("./MoonPreview")
local MoonPreviewRules = require("./MoonPreviewRules")

export type Pane = MoonPaneRules.Pane & {
	present: (
		MoonPaneRules.PaneItem,
		(MoonItemPaneView.View, (MoonPaneRules.Act, number?) -> (), (number) -> ()) -> ()
	) -> (),
	act: (act: MoonPaneRules.Act) -> (),
	detach: () -> (),
	preview: (gui: Instance?) -> MoonPreview.Preview?,
	focus: () -> GuiObject?,
	setStore: (fn: (target: MoonPaneRules.Store) -> ()) -> (),
	answer: (payload: unknown) -> (),
	force: (phase: MoonPaneRules.Phase, recipient: MoonPaneRules.Recipient?, reason: string?) -> (),
	players: (list: { MoonPaneRules.Recipient }?) -> (),
	destroy: () -> (),
	backButton: () -> GuiObject?,
	stepBack: () -> (),
	setPad: (on: boolean) -> (),
	toggleView: () -> boolean,
}

local MODULE = "MoonPane: "
local VIEW = MoonPreviewRules.View
-- the wide pane stands at its lane's top right
local TOP_RIGHT = Vector2.new(1, 0)
local Act = MoonPaneRules.Act

local NAMES: MoonPaneRules.Names = {
	actions = Kit.Profile.Actions,
	giftTargets = ProfileResult.Names.GiftTargets,
	kinds = Kit.Store.Kinds,
	status = ProfileResult.Status,
	reason = ProfileResult.Reason,
}
local FREE_MOMENT: string = Kit.Profile.Actions.FreeMoment

local MoonPane = {}

-- the panes made, by the draw they were made for (MoonPane.of)
local panes: { [MoonLook.Draw]: Pane } = {}
setmetatable(panes, { __mode = "k" })

-- the preview's view words (Kit.MoonPanel)
local function viewWord(view: string, V: any): string
	return if view == VIEW.OnMe then V.OnMe elseif view == VIEW.OnTable then V.OnTable else V.OnShow
end

-- ---------------------------------------------------------------- the pane

-- what one item's tree holds: its Fusion scope, the view's state object, the pane, its preview's handle and overlay
-- (the views' track shown now), the band at the preview's foot the views' track takes (the scene keeps clear of it),
-- and whether it is the compact pane
type Drawn = {
	scope: HudProps.Scope,
	view: Fusion.Value<MoonItemPaneView.View>,
	pane: MoonItemPane.ItemPane,
	key: string,
	compact: boolean,
	handle: MoonPreview.Handle?,
	overlay: MoonPaneChrome.Overlay?,
	views: { MoonPreviewRules.View },
	viewAt: number,
	clear: number,
}

local function newPane(look: MoonLook.Look, draw: MoonLook.Draw, given: MoonPreview.Preview?): Pane
	local V = draw.V
	local scope = Scope.new()
	local say = SayOnce.new(warn)
	local m = MoonPaneRules.new(NAMES, V)
	local preview: MoonPreview.Preview? = given
	local item: MoonPaneRules.PaneItem? = nil
	local drawn: Drawn? = nil
	local focusOn: GuiObject? = nil
	local storeOpener: ((target: MoonPaneRules.Store) -> ())? = nil
	local fixturePlayers: { MoonPaneRules.Recipient }? = nil
	local showOpts: MoonPaneRules.ShowOptions? = nil
	local timerGen = 0
	local pane = {} :: Pane
	local present: ((MoonItemPaneView.View, (MoonPaneRules.Act, number?) -> (), (number) -> ()) -> ())? = nil

	-- the compact pane (phone and tablet)
	local function isCompact(): boolean
		return draw.mode ~= nil and draw.mode ~= MoonLayout.Mode.Wide
	end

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

	-- STORE opened where GET MOON and VIEW PASS point
	local function openStore(target: MoonPaneRules.Store)
		if storeOpener ~= nil then
			storeOpener(target)
			return
		end
		say("NoStore", MODULE .. "STORE's hand-off isn't wired yet; STORE opens at its top")
		if MoonHudState.chooseTab(draw.state, MoonNames.Tab.Store, V.EventsTab) then
			draw.render()
		end
	end

	-- a press on one of the pane's buttons (its act and target): the machine moves, the request or hand-off goes out,
	-- the view is set anew
	local function press(act: MoonPaneRules.Act, target: number?)
		local shown = item
		if shown == nil then
			return
		end
		if act == Act.Free then
			draw.send(FREE_MOMENT)
			return
		end
		local effect = MoonPaneRules.press(m, act, shown, ctx(), target)
		if effect ~= nil and effect.kind == MoonPaneRules.EffectKind.Request and effect.action ~= nil then
			draw.send(effect.action, effect.a, effect.b, effect.c)
		elseif effect ~= nil and effect.target ~= nil then
			openStore(effect.target)
		end
		redraw()
		schedule()
	end

	-- a GIFT TO row picked
	local function pick(userId: number)
		if MoonPaneRules.choose(m, userId) then
			redraw()
		end
	end

	-- the button or row the view's focus names; the gamepad's selection follows it while it is inside the pane
	local function refocus(d: Drawn, v: MoonItemPaneView.View)
		focusOn = d.pane.focus(v)
		local selected = GuiService.SelectedObject
		local root = d.pane.root
		if focusOn ~= nil and selected ~= nil and (selected.Parent == nil or selected:IsDescendantOf(root)) then
			GuiService.SelectedObject = focusOn
		end
	end

	redraw = function()
		local send = present
		if send ~= nil and item ~= nil then
			send(MoonItemPaneView.view(m, item, ctx(), V), press, pick)
			return
		end
		local d, shown = drawn, item
		if d == nil or shown == nil then
			return
		end
		local v = MoonItemPaneView.view(m, shown, ctx(), V)
		d.view:set(v)
		if d.handle ~= nil then
			d.handle.live(v.body.kind == MoonItemPaneView.BodyKind.Preview)
		end
		refocus(d, v)
	end

	-- the preview mounted in the pane's preview slot, with its views' track or STORE's own, and a gift's tag
	local function mountPreview(d: Drawn, shown: MoonPaneRules.PaneItem)
		local frame = d.pane.preview
		local spec = shown.preview
		local p = pane.preview(frame)
		local handle = if spec ~= nil and p ~= nil then p.mount(frame, spec, MoonPreviewRules.Role.Pane) else nil
		if handle ~= nil then
			handle.live(true)
		else
			say("NoPreview:" .. tostring(spec == nil), MODULE .. "an item without a preview shows an empty picture")
		end
		d.handle = handle
		d.views = if spec ~= nil then spec.views else {}
		local labels: { string } = {}
		for _, view in d.views do
			table.insert(labels, viewWord(view, V))
		end
		local e = MoonPaneExtras.of(shown)
		local extras = e ~= nil
			and MoonPaneExtras.top(look, draw, frame, e, {
				wear = function(key: string)
					local specOf = e.specOf
					local made = d.handle
					if specOf ~= nil and p ~= nil then
						if made ~= nil then
							made.destroy()
						end
						local worn = p.mount(frame, specOf(key), MoonPreviewRules.Role.Pane)
						worn.keepClear(d.clear)
						worn.live(true)
						d.handle = worn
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
		local overlay = MoonPaneChrome.overlay(look, draw, frame, {
			labels = labels,
			onView = function(index: number)
				d.viewAt = index
				if d.handle ~= nil then
					d.handle.setView(d.views[index])
				end
			end,
			-- the item framed above its own views' track (item 188.2)
			onClear = function(px: number)
				d.clear = px
				if d.handle ~= nil then
					d.handle.keepClear(px)
				end
			end,
			extras = extras == true,
			tag = shown.from,
		})
		d.overlay = overlay
		for _, c in overlay.held do
			table.insert(d.scope, c)
		end
	end

	-- the tree destroyed (its preview and every instance), the machine kept
	local function discard()
		local d = drawn
		drawn = nil
		if d ~= nil then
			if d.handle ~= nil then
				d.handle.destroy()
			end
			Fusion.doCleanup(d.scope)
		end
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

	-- a new tree for the item: the pane in its layout, reading the view's state object
	local function make(shown: MoonPaneRules.PaneItem): Drawn
		local compact = isCompact()
		local fscope: HudProps.Scope = Fusion.scoped(Fusion)
		local view = fscope:Value(MoonItemPaneView.view(m, shown, ctx(), V))
		local made = MoonItemPane.new(fscope, {
			layout = MoonItemPaneRules.profile(if compact then MoonLayout.Mode.Compact else MoonLayout.Mode.Wide),
			view = view,
			press = press,
			pick = pick,
			back = if compact then pane.stepBack else nil,
		})
		if not compact then
			made.root.AnchorPoint = TOP_RIGHT
			made.root.Position = UDim2.fromScale(1, 0)
		end
		local d: Drawn = {
			scope = fscope,
			view = view,
			pane = made,
			key = shown.key,
			compact = compact,
			handle = nil,
			overlay = nil,
			views = {},
			viewAt = 1,
			clear = 0,
		}
		mountPreview(d, shown)
		return d
	end

	function pane.present(shown, send)
		if m.key ~= shown.key then
			pane.clear()
		end
		MoonPaneRules.reconcile(m, shown)
		item = shown
		present = send
		redraw()
		schedule()
	end
	function pane.show(shown: MoonPaneRules.PaneItem, into: Frame, opts: MoonPaneRules.ShowOptions?)
		local d = drawn
		if d ~= nil and d.key ~= shown.key then
			pane.clear()
			d = nil
		elseif d ~= nil and d.compact ~= isCompact() then
			discard() -- the same item in the other layout: its tree made anew, its state kept
			d = nil
		end
		MoonPaneRules.reconcile(m, shown)
		item = shown
		showOpts = opts
		local made = if d ~= nil then d else make(shown)
		drawn = made
		made.pane.root.Parent = into
		redraw()
		schedule()
	end

	function pane.setPad(_on: boolean) end

	function pane.toggleView(): boolean
		local d = drawn
		local overlay = if d ~= nil then d.overlay else nil
		local track = if overlay ~= nil then overlay.track else nil
		if d == nil or track == nil or d.pane.root.Parent == nil or #d.views < 2 or not d.pane.preview.Visible then
			return false
		end
		d.viewAt = d.viewAt % #d.views + 1
		HudTracks.pick(track, d.viewAt)
		if d.handle ~= nil then
			d.handle.setView(d.views[d.viewAt])
		end
		return true
	end

	function pane.backButton(): GuiObject?
		local d = drawn
		return if d ~= nil then d.pane.back() else nil
	end

	function pane.stepBack()
		if pane.back() then
			return
		end
		local back = if showOpts ~= nil then showOpts.back else nil
		if back ~= nil then
			back()
		end
	end

	function pane.act(act: MoonPaneRules.Act)
		press(act, nil)
	end

	function pane.detach()
		if drawn ~= nil then
			drawn.pane.root.Parent = nil
		end
	end

	function pane.clear()
		present = nil
		MoonPaneRules.reset(m, nil)
		timerGen += 1
		item, focusOn = nil, nil
		discard()
	end

	function pane.state(): MoonPaneRules.Machine
		return m
	end

	function pane.back(): boolean
		local d = drawn
		if
			(present == nil and (d == nil or d.pane.root.Parent == nil))
			or item == nil
			or not MoonPaneRules.back(m, os.clock())
		then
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
		MoonTabs.publishResult(payload :: ProfileResult.Payload)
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
