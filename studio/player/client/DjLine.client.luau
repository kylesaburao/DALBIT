--!strict
-- The line owner controls queue, vote, invite and lock transitions. Stable
-- service rows keep presses through clock updates. EdgeSlot handles replacement.
local Fusion = require("../Packages/Fusion")
local Pages = require("./DjLinePages")
local Sheet = require("./WorkSheet")
local Surface = require("./WorkSurface")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MixLineDisc = require("../DalbitMix/MixLineDisc")
local MixLineDiscFlow = require("../DalbitMix/MixLineDiscFlow")
local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLinePanel = require("../DalbitMix/MixLinePanel")
local MixLinePress = require("../DalbitMix/MixLinePress")
local MixLineView = require("../DalbitMix/MixLineView")
local MixNames = require("../DalbitMix/MixNames")
local WorkNames = require("../DalbitWork/WorkNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local HudViewport = require("./HudViewport")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local EdgeSlot = require("./EdgeSlot")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local LineWhenChild = require("./LineWhenChild")
local MixBound = require("./MixBound")
local ProfileState = require("./ProfileState")
local WorkState = require("./WorkState")

local MODULE = "DjLine: "
local NAME = Kit.DjLine.EdgeName
local D = Kit.Display
local GUI_NAME = "DjLine"
local GAMEPAD = Enum.UserInputType.Gamepad1.Name -- the last input's name starts with it while a gamepad is in use
-- the DJ role's key in Kit.Profile.RoleLocks and Kit.Store.Passes: the roster role the line seats
local DJ_LOCK = WorkNames.Role.Dj
local Act = MixLinePanel.Act
local Phase, Kind, PanelAction = MixLineDiscFlow.Phase, MixLineDiscFlow.Kind, MixLineDiscFlow.PanelAction
local Motion = HudNames.Motion
assert(
	Kit.Profile.RoleLocks[DJ_LOCK] ~= nil and Kit.Store.Passes[DJ_LOCK] ~= nil,
	MODULE .. "no DJ lock or pass in Kit"
)

local player = Players.LocalPlayer
local scope = Scope.new()
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string, message: string)
	if not warned[reason] then
		warned[reason] = true
		warn(MODULE .. message)
	end
end

-- ---------------------------------------------------------------- the screen, through HudViewport
local life = Fusion.scoped(Fusion)
scope:add(function()
	Fusion.doCleanup(life)
end)
local gui = Surface.gui(life, GUI_NAME, Kit.House.HudDisplayOrder)
-- ---------------------------------------------------------------- presses
local request: RemoteEvent? = nil
local function send(verb: string)
	local remote = request
	if remote == nil then
		warnOnce("remote", MixNames.Remote.Request .. " is not there yet: a press is dropped")
		return
	end
	remote:FireServer({ [MixNames.Field.Verb] = verb })
end
LineWhenChild(ReplicatedStorage, MixNames.Remote.Parent, scope, function(folder)
	LineWhenChild(folder, MixNames.Remote.Request, scope, function(remote)
		if remote:IsA("RemoteEvent") then
			request = remote
		else
			warnOnce("remoteclass", MixNames.Remote.Request .. " is not a RemoteEvent: DJ LINE presses are off")
		end
	end)
end)

-- the role's prices as numbers (the MOON unlock; the pass's Robux while it can be bought: it has an Id and the player's
-- policy allows Robux purchases, ProfileState.canBuy; else no DJ PASS) and the MOON balance around the price from the
-- profile's State as the MOON panel reads it (ProfileState, the one listener; nil until a State arrives)
local function unlockOf(): MixLinePanel.Unlock
	local lock, pass = Kit.Profile.RoleLocks[DJ_LOCK], Kit.Store.Passes[DJ_LOCK]
	local view = ProfileState.view()
	local b = MixLinePanel.balance(if view ~= nil then view.balance else nil, lock.Moon)
	return {
		moon = lock.Moon,
		robux = if pass.Id ~= nil and ProfileState.canBuy() then pass.Robux else nil,
		passName = pass.Name,
		now = b.now,
		after = b.after,
		short = b.short,
	}
end
local config: Instance? = nil
local flow = MixLineDiscFlow.new()
local lastModel: MixLinePanel.Model? = nil
local schedule: () -> ()
local feed: (event: MixLineDiscFlow.Event) -> ()

local function event(kind: string): MixLineDiscFlow.Event
	return { kind = kind, verb = nil, act = nil, enabled = nil, row = nil, part = nil }
end

local panel: EdgeSlot.Panel
local disc = EdgeDisc.new(gui, {
	name = NAME,
	icon = HudIcons.Name.queue,
	label = MixNames.Words.DjLine,
	onActivated = function()
		feed(event(Kind.Toggle))
	end,
})

-- a panel button pressed: the flow decides what it does
local function onPress(row: number, part: number, original: Pages.Part)
	local model = lastModel
	local p = if model ~= nil and model.rows[row] ~= nil then model.rows[row].parts[part] else nil
	if p == nil or p ~= original then
		warnOnce("press", "a press on a part the panel no longer draws is dropped")
		return
	end
	feed({ kind = Kind.Press, verb = p.verb, act = p.act, enabled = p.enabled, row = row, part = part })
end
local mapped: { [Pages.Part]: Sheet.Action } = {}
local view = Surface.new({
	name = GUI_NAME .. "Panel",
	gui = gui,
	disc = NAME,
	invoker = disc.root,
	back = function()
		feed(event(Kind.Back))
	end,
	visible = function(on, phone)
		EdgeSlot.cover(player, D.EdgeCoverAttribute, NAME, on and phone)
	end,
})
scope:add(view.destroy)
for _, connection in EdgeBox.publish(player, view.root, EdgeBox.name(D.EdgeBoxAttribute, NAME)) do
	scope:add(connection)
end
local function playerGet(name: string): unknown
	return player:GetAttribute(name)
end
local function configGet(name: string): unknown
	local source = config
	return if source ~= nil then source:GetAttribute(name) else nil
end

local function gamepadInUse(): boolean
	return string.find(UserInputService:GetLastInputType().Name, GAMEPAD, 1, true) == 1
end

local function focusDefault()
	local model = lastModel
	if model == nil or not gamepadInUse() then
		return
	end
	local row, part = MixLinePanel.focus(model)
	local action = if row ~= nil and part ~= nil then mapped[model.rows[row].parts[part]] else nil
	local target = if action ~= nil then view.button(action) else nil
	if target ~= nil then
		GuiService.SelectedObject = target
	end
end
local function draw(model: MixLinePanel.Model, now: number)
	table.clear(mapped)
	if flow.phase ~= Phase.Open and flow.phase ~= Phase.Asking then
		view.show(nil)
		return
	end
	local selected = GuiService.SelectedObject
	local hadFocus = selected ~= nil and selected:IsDescendantOf(view.root)
	local pressed = flow.pressed
	local pending: MixLinePanel.Part? = nil
	if MixLinePress.look(flow.press, now) == MixLinePress.Look.Waiting and pressed ~= nil then
		local row = model.rows[pressed.row]
		if row ~= nil then
			pending = row.parts[pressed.part]
		end
	end
	view.show(Pages.queue(MixLinePanel, MixNames, model.rows, onPress, pending, mapped))
	if hadFocus and GuiService.SelectedObject == nil then
		focusDefault()
	end
end
local timed: thread? = nil
local function refresh()
	if timed ~= nil then
		task.cancel(timed)
		timed = nil
	end
	local now = Workspace:GetServerTimeNow()
	local open = flow.phase == Phase.Open or flow.phase == Phase.Asking
	local model = MixLinePanel.model({
		strip = MixLineView.stripOf(configGet),
		mine = MixLineView.mineOf(playerGet),
		hall = MixLinePanel.hallOf(configGet),
		extra = MixLinePanel.extraOf(playerGet),
		now = now,
		ask = flow.ask,
		unlock = unlockOf(),
		loading = config == nil,
		refused = MixLinePress.look(flow.press, now) == MixLinePress.Look.Refused,
	})
	lastModel = model
	if flow.ask ~= nil and model.ask == nil then
		feed(event(Kind.AskLapsed)) -- the confirm's moment passed; the feed draws again
		return
	end
	local markAt, markEndsAt = MixLinePanel.markOf(playerGet)
	local news = MixLineDisc.pending(markAt, markEndsAt, flow.seenAt, open, now)
	EdgeDisc.motion(disc, if news then Motion.Pulse else Motion.Still)
	EdgeDisc.lit(disc, open)
	draw(model, now)
	local wake: number? = model.refreshAt
	for _, at in { MixLinePress.nextChange(flow.press, now), if news then markEndsAt else nil } do
		if at ~= nil and (wake == nil or at < wake) then
			wake = at
		end
	end
	if wake ~= nil then
		timed = task.delay(math.max(0, wake - now), function()
			timed = nil
			refresh()
		end)
	end
end

local deferred: thread? = nil
function schedule()
	if deferred ~= nil then
		return
	end
	deferred = task.defer(function()
		deferred = nil
		refresh()
	end)
end

-- ---------------------------------------------------------------- the flow's effects
local function apply(effects: MixLineDiscFlow.Effects)
	if effects.send ~= nil then
		send(effects.send)
	end
	if effects.profile == Act.Unlock then
		WorkState.get().profile(Kit.Profile.Actions.UnlockRole, DJ_LOCK)
	elseif effects.profile == Act.Pass then
		WorkState.get().profile(Kit.Profile.Actions.BuyRobux, Kit.Store.Kinds.Pass, DJ_LOCK)
	end
	if effects.panel == PanelAction.Open then
		panel.open()
	elseif effects.panel == PanelAction.Close then
		panel.close()
	end
end

function feed(e: MixLineDiscFlow.Event)
	local effects
	flow, effects = MixLineDiscFlow.step(flow, e, Workspace:GetServerTimeNow())
	apply(effects)
	refresh()
	if effects.focus then
		focusDefault()
	end
end

panel = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, NAME, function(isOpen: boolean)
	feed(event(if isOpen then Kind.Opened else Kind.Closed))
end)
for _, connection in panel.connections do
	scope:add(connection)
end
scope:add(panel.close)
scope:add(script.Destroying:Connect(function()
	scope:clean()
end))
-- ---------------------------------------------------------------- what it follows
-- the disc's presence attribute: one event for entering the music area and one for leaving it, however the player left
local presence = EdgeSlot.presence(D.EdgePresence)[NAME]
local inArea = false
local function followArea()
	local now = EdgeSlot.present(player:GetAttribute(presence))
	if now ~= inArea then
		inArea = now
		feed(event(if now then Kind.AreaEntered else Kind.AreaLeft))
	end
end
for _, connection in
	EdgeSlot.watch(player, D.EdgePresence, function()
		followArea()
		schedule()
	end, D.EdgeJumpAttribute, D.EdgeCoverAttribute)
do
	scope:add(connection)
end
for _, connection in HudViewport.watch(schedule) do
	scope:add(connection)
end
for _, connection in HudViewport.watchCamera(schedule) do
	scope:add(connection)
end

-- an attribute the panel reads changed: the line answered any press out, and the panel draws again
local function changed()
	feed(event(Kind.Answer))
end
local function watch(target: Instance, names: { [string]: string }, within: Scope.Scope)
	for _, name in names do
		within:add(target:GetAttributeChangedSignal(name):Connect(changed))
	end
end
watch(player, MixLineNames.Mine, scope)
watch(player, MixLineNames.PanelMine, scope)
scope:add(ProfileState.changed:Connect(schedule)) -- the balance on the UNLOCK confirm and the DJ PASS offer (canBuy)
-- the bound venue's line Configuration (MixBound), dropped on a change of venue
local rebinding = false -- a venue was bound before: the change is an Answer
MixBound.watch(scope, function(entry: MixBound.Entry, bound: Scope.Scope)
	config = nil
	if rebinding then
		changed()
	end
	rebinding = true
	LineWhenChild(ReplicatedStorage, entry.names.line, bound, function(found)
		config = found
		watch(found, MixLineNames.Strip, bound)
		watch(found, MixLineNames.PanelHall, bound)
		schedule()
	end)
end)
scope:add(function()
	if deferred ~= nil then
		task.cancel(deferred)
	end
	if timed ~= nil then
		task.cancel(timed)
	end
end)
followArea()
schedule()
