--!strict
-- The SKY CAR HUD on each client (brief 68 items 65 and 73; the boards docs/ui-spec/sky-car-hud/), thin wiring over
-- SkyCarHudView (the words), SkyCarHudLayout (the size and place) and SkyCarHudPanel (the Fusion panel). Script
-- (RunContext Client by its meta file) at ReplicatedStorage.DalbitSkyCar.SkyCarHud.
--   The model: SkyCarHudState.model (SkyCarClient's), bound through SkyCarHudModel's API alone; each change redraws
--   the panel from SkyCarHudView.show. The panel shows while the rider has a view (R1). A result the server answered
--   (SKIP FAILED, RIDE FAILED, a pick row's Notice) holds Kit.SkyCar.Hud.SkipFailHold, then the model's clearResult.
--   The fades (the boards' Metrics section 8): the panel is a CanvasGroup the panel's box, the Pane inset by its edge
--   line's width, which fades in over Kit.Display.InvertFade as the panel appears and out over it as it goes, still
--   showing its last words; its ride's words start again once it has gone. With the player's reduce motion on
--   (Kit.House.ReduceMotion) each fade is a cut. Within a ride the words and the action cross-fade over InvertFade from
--   state to state (SkyCarHudPanel's faded Pane, keyed on the show's stage; a cut with reduce motion on), while a tick
--   or a result changes them in place.
--   The glass by daylight (R11): MoonGlass with the sky car's seat as an outdoor seat, painted on the Pane while it shows.
--   Gamepad focus (R4): none on arrival, so the gamepad's A stays the jump that stands the rider up; the pick view takes
--   focus on its first row when the last input is a gamepad; a focus inside the panel stays on its action when the
--   action changes (or moves to the front layer's first row when the stack is rebuilt or the words cross-fade to the
--   other layer), and leaves when the panel goes.
--   The size: SkyCarHudLayout.size from every word the ride has shown (its titles, its RIDE TO and its pick view's bay
--   names, the most bays that view listed), measured in the HUD face (HudTypeRules.box of HudFontMetrics.width), so it only grows in a ride and
--   no state of it changes the panel's width or height (R7); the words start again when the panel goes.
--   The place: the lift HUD's slot by SkyCarHudLayout.place in this ScreenGui (inside the safe area, under the
--   topbar's inset, Kit.Lifts.Hud.DisplayOrder: the lift HUD's), laid out again when the GUI's size, the camera, the
--   Studio screen override (HudViewport) or the chat's box changes. On a desktop the chat's box is TextChatService's
--   ChatWindowConfiguration and ChatInputBarConfiguration (LeftStackRules.chatBox, read whether chat is open or not);
--   its deepest bottom since the GUI last changed size stands, so opening chat never moves the panel (R8).
--   The presses: a Button's press, or the ride's one action by key (R3): the RIDE prompt's KeyboardKeyCode and
--   GamepadKeyCode (Roblox's own, which the server's prompt keeps: SkyCarRiders sets neither), bound with
--   ContextActionService at High priority and sunk while a ride's panel shows. A new action ignores every press for
--   Kit.Display.ConfirmGuard after it appears (a double RIDE NOW can't SKIP). A press sends its verb through
--   SkyCarHudModel (go, skip, ride, choose: SkyCarClient's remote verbs) and shows Pending until the model next changes
--   or Kit.SkyCar.Hud.PendingMax passes.
--   The key cap: the last input's (HousePromptRules.cap: the key on a keyboard, the button on a gamepad); none on touch,
--   the words alone, centred. The pick view's rows take no key; a bay name wider than a row is cut to whole characters
--   before the ellipsis (HudTypeRules.cut, at ACTION, in SkyCarHudLayout.rowWords).
-- Every Instance is in the Fusion scope and every connection in this script's scope; both end with the script.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require("../Packages/Fusion")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudFontMetrics = require("../DalbitPlayer/HudFontMetrics")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local HudType = require("../DalbitPlayer/HudType")
local HudTypeRules = require("../DalbitPlayer/HudTypeRules")
local HudViewport = require("../DalbitPlayer/HudViewport")
local LeftStackRules = require("../DalbitPlayer/LeftStackRules")
local LiftHudLayout = require("../DalbitLifts/LiftHudLayout")
local MoonGlass = require("../DalbitPlayer/MoonGlass")
local PlayerNames = require("../DalbitPlayer/PlayerNames")
local SettingsRules = require("../DalbitPlayer/SettingsRules")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarHudLayout = require("./SkyCarHudLayout")
local SkyCarHudModel = require("./SkyCarHudModel")
local SkyCarHudPanel = require("./SkyCarHudPanel")
local SkyCarHudState = require("./SkyCarHudState")
local SkyCarHudView = require("./SkyCarHudView")

local peek = Fusion.peek
local D = Kit.Display
local WORDS, HUD = Kit.SkyCar.Words, Kit.SkyCar.Hud
local SPEC = SkyCarHudLayout.spec(D, Kit.Lifts.Hud)
local Kind, Verb = SkyCarHudView.Kind, SkyCarHudView.Verb
local Input = HousePromptRules.Input
local Role, BState, Tier = HudNames.Role, HudNames.ButtonState, HudNames.Tier
local NAME = table.freeze({
	Gui = "DalbitSkyCarHud",
	Fader = "Fader", -- the CanvasGroup the panel fades in
	Action = "DalbitSkyCarHudAction", -- the ContextActionService action of the ride's one key
	Window = "ChatWindowConfiguration",
	Bar = "ChatInputBarConfiguration",
})
local PROP = table.freeze({ AbsoluteSize = "AbsoluteSize", AbsolutePosition = "AbsolutePosition" })
local SIZE_SUFFIX = "TextSize" -- a text size's px: Kit.Display's <Size>TextSize
local PAD: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

local player = Players.LocalPlayer
local model = SkyCarHudState.model
local life = Scope.new()
local scope: HudProps.Scope = Fusion.scoped(Fusion)

-- the RIDE prompt's keys: a ProximityPrompt's own, read from one never parented
local keys = Instance.new("ProximityPrompt")
local KEYBOARD, GAMEPAD = keys.KeyboardKeyCode, keys.GamepadKeyCode
keys:Destroy()

local function tierPx(tier: HudNames.Tier): number
	return HudLook.number(HudType.look(tier).size .. SIZE_SUFFIX)
end
local PX: SkyCarHudLayout.Px = {
	title = tierPx(Tier.Title),
	meta = tierPx(Tier.Meta),
	value = tierPx(Tier.Value),
	action = tierPx(Tier.Action),
}

-- a text's box as the HUD shows it
local function measure(text: string, px: number): number
	return HudTypeRules.box(HudText.upper(text), px, HudFontMetrics.width)
end

local STATUS = SkyCarHudView.status(WORDS, HUD.Words)
local CLOCKS = SkyCarHudView.clocks(HUD.Clock)

-- the words this ride has shown: the panel's size only grows while it lasts
local ride = { titles = {} :: { string }, actions = {} :: { string }, picks = 0 }

local function sizeNow(): SkyCarHudLayout.Size
	local texts: SkyCarHudLayout.Texts = {
		titles = ride.titles,
		status = STATUS,
		clocks = CLOCKS,
		actions = SkyCarHudView.actions(WORDS, ride.actions),
	}
	return SkyCarHudLayout.size(texts, ride.picks, measure, PX, SPEC)
end

local function lastInput(kind: Enum.UserInputType): HousePromptRules.Input
	if PAD[kind] == true then
		return Input.Gamepad
	end
	return if HudViewport.touch(kind == Enum.UserInputType.Touch) then Input.Touch else Input.Keyboard
end

-- the key cap for the last input: the key on a keyboard, the button on a gamepad, none on touch
local function capOf(inputNow: HousePromptRules.Input): string?
	local text, isKey = HousePromptRules.cap(inputNow, KEYBOARD.Name, GAMEPAD.Name, Kit.Player.PromptTapWord)
	return if isKey then text else nil
end

local NONE = SkyCarHudView.show(nil, nil, nil, WORDS, HUD.Words, HUD.Clock)
-- the words the panel draws: the model's while it has a view, its last while it fades out
local show = scope:Value(NONE)
local live = false -- the model has a view: presses and the key count only then
local size = scope:Value(sizeNow())
local hudScale = scope:Value(SettingsRules.scale(HudViewport.height(D.ReferenceHeight), D))
local position = scope:Value(UDim2.new()) -- the panel's box: its place ...
local panelBox = scope:Value(UDim2.new()) -- ... and its size, its edge line included
local inset = scope:Value(UDim2.new()) -- the glass sheet's place in it: the edge line's width in
local firstCap: string? = capOf(lastInput(UserInputService:GetLastInputType()))
local cap = scope:Value(firstCap)
local pending = scope:Value(nil :: number?)

-- ---------------------------------------------------------------- the presses

local appeared = 0 -- os.clock() the current action appeared
local actionId = "" -- the current action: a new one restarts ConfirmGuard
local pendingTurn = 0 -- the latest press; an older press's PendingMax ends nothing

local function send(a: SkyCarHudView.Act)
	if a.verb == Verb.Go then
		SkyCarHudModel.go(model)
	elseif a.verb == Verb.Skip then
		SkyCarHudModel.skip(model)
	elseif a.verb == Verb.Ride then
		SkyCarHudModel.ride(model)
	elseif a.key ~= nil then
		SkyCarHudModel.choose(model, a.key)
	end
end

-- the action at `i` pressed: ignored within ConfirmGuard of its appearing (by design, no warning) or while one waits
local function press(i: number)
	local a = peek(show).acts[i]
	if not live or a == nil or peek(pending) ~= nil or os.clock() - appeared < D.ConfirmGuard then
		return
	end
	pendingTurn += 1
	local turn = pendingTurn
	pending:set(i)
	task.delay(HUD.PendingMax, function()
		if pendingTurn == turn then
			pending:set(nil)
		end
	end)
	send(a)
end

local function onKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		press(1)
	end
	return Enum.ContextActionResult.Sink
end

local bound = false
local function bind(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		local high = Enum.ContextActionPriority.High.Value
		ContextActionService:BindActionAtPriority(NAME.Action, onKey, false, high, KEYBOARD, GAMEPAD)
	else
		ContextActionService:UnbindAction(NAME.Action)
	end
end
life:add(function()
	bind(false)
end)

-- a pick row's words: whole where they fit the row, else cut to whole characters before the ellipsis
local function rowText(text: string, contentW: number): string
	return HudTypeRules.cut(
		HudText.upper(text),
		SkyCarHudLayout.rowWords(contentW, SPEC),
		HudFontMetrics.width,
		PX.action
	)
end

-- one layer's rows, from its own show
local function rowsOf(
	layerScope: HudProps.Scope,
	layerShow: HudProps.UsedAs<SkyCarHudView.Show>
): HudProps.UsedAs<{ SkyCarHudPanel.Row }>
	return layerScope:Computed(function(use): { SkyCarHudPanel.Row }
		local s, sz, waiting = use(layerShow), use(size), use(pending)
		local key = if s.kind == Kind.Ride then use(cap) else nil
		local out: { SkyCarHudPanel.Row } = {}
		for i, a in s.acts do
			local text = if s.kind == Kind.Pick
				then rowText(a.text, sz.contentW)
				else SkyCarHudLayout.actionText(a.text, a.fallback, sz.contentW, measure, PX, SPEC)
			local notice = a.notice
			table.insert(out, {
				button = {
					role = if a.filled then Role.Primary else Role.Secondary,
					text = text,
					key = key,
					state = if waiting == i then BState.Pending else BState.Rest,
					onActivated = function()
						press(i)
					end,
				},
				notice = if notice ~= nil then { kind = HudNames.NoticeKind.Failed, text = notice } else nil,
			})
		end
		return out
	end)
end

-- ---------------------------------------------------------------- the place

local gui = scope:New("ScreenGui")({
	Name = NAME.Gui,
	ResetOnSpawn = false,
	DisplayOrder = Kit.Lifts.Hud.DisplayOrder,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}) :: ScreenGui
HudViewport.confine(gui)

local chatDeepest: number? = nil -- the chat box's deepest bottom since the GUI last changed size, GUI px

-- a chat configuration's box in px from `origin` (the GUI's AbsolutePosition)
local function boxOf(p: Vector2, s: Vector2, origin: Vector2): LeftStackRules.Box
	return { x = p.X - origin.X, y = p.Y - origin.Y, w = s.X, h = s.Y }
end

local function chatBottom(): number?
	local window = TextChatService:FindFirstChildOfClass(NAME.Window)
	local bar = TextChatService:FindFirstChildOfClass(NAME.Bar)
	if window == nil or bar == nil or not window:IsA(NAME.Window) or not bar:IsA(NAME.Bar) then
		return chatDeepest
	end
	local w, b = window :: ChatWindowConfiguration, bar :: ChatInputBarConfiguration
	local origin = gui.AbsolutePosition
	-- whether chat is open or not (R8): the collapsed state is read as open
	local box = LeftStackRules.chatBox(
		boxOf(w.AbsolutePosition, w.AbsoluteSize, origin),
		boxOf(b.AbsolutePosition, b.AbsoluteSize, origin),
		w.Enabled,
		true
	)
	if box ~= nil then
		local bottom = box.y + box.h
		chatDeepest = if chatDeepest ~= nil then math.max(chatDeepest, bottom) else bottom
	end
	return chatDeepest
end

local function place()
	local area = HudViewport.area(gui)
	local viewH = HudViewport.height(D.ReferenceHeight)
	local touch = HudViewport.touch(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local sz = peek(size)
	local screen: SkyCarHudLayout.Screen =
		{ viewH = viewH, guiW = area.X, guiH = area.Y, touch = touch, chatBottom = if touch then nil else chatBottom() }
	local at = SkyCarHudLayout.place(screen, sz.panelW, sz.panelH, SPEC, LiftHudLayout.panelSlot)
	-- the fader is the panel's box; the glass sheet stands its edge line's width in from it: the line, drawn outside
	-- the sheet, fills the inset, inside the fader's clip
	local ring = D.RingWidth * at.scale
	position:set(UDim2.fromOffset(at.x, at.y))
	panelBox:set(UDim2.fromOffset(at.w, at.h))
	inset:set(UDim2.fromOffset(ring, ring))
	hudScale:set(SettingsRules.scale(viewH, D))
end

-- ---------------------------------------------------------------- the panel and its fade

local fadeGoal = scope:Value(1) -- the fader's transparency the fade runs to: 0 shown, 1 gone
local fadeInfo = scope:Value(TweenInfo.new(D.InvertFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
local faded = scope:Tween(fadeGoal, fadeInfo)
local glassAt = scope:Value(nil :: number?) -- the Pane's glass by daylight (R11); nil: the plate's own

-- the player's reduce motion: every fade a cut
local function still(): boolean
	return player:GetAttribute(Kit.House.ReduceMotion) == true
end

local panel = SkyCarHudPanel.Panel(scope, {
	show = show,
	size = size,
	spec = SPEC,
	scale = hudScale,
	rows = rowsOf,
	still = still,
	time = D.InvertFade,
})
local plate = panel.BackgroundTransparency
scope:Hydrate(panel)({
	Position = inset,
	BackgroundTransparency = scope:Computed(function(use): number
		local t = use(glassAt)
		return if t ~= nil then t else plate
	end),
})
local fader = scope:New("CanvasGroup")({
	Name = NAME.Fader,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = position,
	Size = panelBox,
	GroupTransparency = faded,
	Visible = scope:Computed(function(use): boolean
		return use(fadeGoal) == 0 or use(faded) < 1
	end),
	[Fusion.Children] = { panel },
	Parent = gui,
}) :: CanvasGroup

local glass = MoonGlass.new({
	sun = Kit.Atmosphere.Sun,
	glass = { day = D.GlassTransparencyDay, night = D.GlassTransparencyNight, marginHours = D.GlassDayMarginHours },
	outdoorAreas = string.split(D.GlassDayAreas, ","),
	outdoorSeatTags = { Kit.SkyCar.Names.SeatTag },
	tick = Kit.Profile.AreaTick,
	paint = function(t: number)
		glassAt:set(t)
	end,
})
life:add(function()
	glass.destroy()
end)

local fadeTurn = 0 -- the latest fade; an older fade-out's end resets nothing
local fadedIn = false -- the fade's way: in (shown) or out (going or gone)
-- the panel fades in or out, only when its way changes; the daylight glass is read while it shows, and stops once it
-- has gone
local function fade(on: boolean, gone: () -> ())
	if on == fadedIn then
		return
	end
	fadedIn = on
	fadeTurn += 1
	local turn = fadeTurn
	local time = if still() then 0 else D.InvertFade
	fadeInfo:set(TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
	fadeGoal:set(if on then 0 else 1)
	if on then
		glass.setOpen(true)
		return
	end
	task.delay(time, function()
		if fadeTurn == turn then
			glass.setOpen(false)
			gone()
		end
	end)
end

-- ---------------------------------------------------------------- the model

local function remember(list: { string }, text: string)
	if text ~= "" and table.find(list, text) == nil then
		table.insert(list, text)
	end
end

local function sameSize(a: SkyCarHudLayout.Size, b: SkyCarHudLayout.Size): boolean
	return a.panelW == b.panelW and a.panelH == b.panelH and a.labelW == b.labelW and a.clockW == b.clockW
end

local function resize()
	local now = sizeNow()
	if not sameSize(now, peek(size)) then
		size:set(now)
	end
end

-- the panel has gone: its ride's words start again
local function gone()
	ride.titles, ride.actions, ride.picks = {}, {}, 0
	show:set(NONE)
	resize()
end

-- the result's hold: SkipFailHold after it came, the model clears it (unless a newer one came)
local heldResult: SkyCarHudModel.Press? = nil
local resultTurn = 0
local function holdResult()
	local result = model.result
	if result == heldResult then
		return
	end
	heldResult = result
	resultTurn += 1
	local turn = resultTurn
	if result ~= nil then
		task.delay(HUD.SkipFailHold, function()
			if resultTurn == turn then
				SkyCarHudModel.clearResult(model)
			end
		end)
	end
end

-- gamepad focus (R4): the pick view's first row on its arrival with a gamepad; a focus held in the panel kept on its
-- action, or put back on the first row once a rebuilt stack lost it; none once the panel goes
local function focus(kind: string, was: string, held: boolean)
	local selected = GuiService.SelectedObject
	if kind == Kind.None then
		if selected ~= nil and selected:IsDescendantOf(fader) then
			GuiService.SelectedObject = nil
		end
		return
	end
	local arrives = kind == Kind.Pick and was ~= Kind.Pick and PAD[UserInputService:GetLastInputType()] == true
	if arrives or held then
		task.defer(function()
			-- a held focus stays where it is while it is in the front layer; it moves once the words have crossed
			local now, layer = GuiService.SelectedObject, SkyCarHudPanel.front(panel)
			local kept = now ~= nil and layer ~= nil and now:IsDescendantOf(layer)
			local first = SkyCarHudPanel.firstButton(panel)
			if first ~= nil and live and (arrives or not kept) then
				GuiService.SelectedObject = first
			end
		end)
	end
end

local function onModel()
	local s = SkyCarHudView.show(model.view, model.pick, model.result, WORDS, HUD.Words, HUD.Clock)
	local was = peek(show).kind
	local selected = GuiService.SelectedObject
	local held = selected ~= nil and selected:IsDescendantOf(fader)
	holdResult()
	pendingTurn += 1
	pending:set(nil)
	live = s.kind ~= Kind.None
	bind(s.kind == Kind.Ride)
	if not live then
		focus(Kind.None, was, held)
		fade(false, gone)
		return
	end
	remember(ride.titles, s.title)
	for _, a in s.acts do
		-- a RIDE TO's words and the pick view's bay names: a Panel Button never cuts its words where they fit
		if a.verb == Verb.Ride or a.verb == Verb.Choose then
			remember(ride.actions, a.text)
		end
	end
	if s.kind == Kind.Pick then
		ride.picks = math.max(ride.picks, #s.acts)
	end
	resize()
	local first = s.acts[1]
	local id = s.kind .. (if first ~= nil then first.verb .. first.text else "")
	if id ~= actionId then
		actionId = id
		appeared = os.clock()
	end
	show:set(s)
	place()
	fade(true, gone)
	focus(s.kind, was, held)
end

local modelConnection = SkyCarHudModel.onChanged(model, onModel)
life:add(function()
	modelConnection:Disconnect()
end)

-- ---------------------------------------------------------------- the watches

local function resized()
	chatDeepest = nil
	place()
end

life:add(gui:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(resized))
for _, c in HudViewport.watch(resized) do
	life:add(c)
end
for _, c in HudViewport.watchCamera(resized) do
	life:add(c)
end
life:add(UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
	local now = capOf(lastInput(kind))
	if now ~= peek(cap) then
		cap:set(now)
	end
end))

-- the chat's boxes moving or growing
local chatScope = life:add(Scope.new())
local function watchChat()
	chatScope:clean()
	for _, name in { NAME.Window, NAME.Bar } do
		local config = TextChatService:FindFirstChildOfClass(name)
		if config ~= nil then
			chatScope:add(config:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(place))
			chatScope:add(config:GetPropertyChangedSignal(PROP.AbsolutePosition):Connect(place))
		end
	end
	place()
end
life:add(TextChatService.ChildAdded:Connect(watchChat))
life:add(TextChatService.ChildRemoved:Connect(watchChat))

gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)
watchChat()
onModel()

life:add(script.Destroying:Connect(function()
	life:clean()
	Fusion.doCleanup(scope)
end))
