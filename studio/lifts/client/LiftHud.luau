--!strict
-- The lift car HUD on each client (a part of LiftClient, over LiftWorld; brief 36 panel 14,
-- docs/ui-spec/moonlight-hud/docs/panels/14-lift.md). While the player's attribute PlayerAttribute names a car: a
-- glass panel ScreenMargin in from the screen edge Kit.Lifts.Hud.Side names, its edge line included (a sheet with
-- HudText.plate's Panel look, inset by the plate's RingWidth line, which is drawn outside it), laid out by
-- LiftHudLayout (its header has the geometry): the title row (the current floor at TitleTextSize, then the arrow; while
-- the car's Loading, LoadingText at ControlTextSize in the floor's place); a rule (HudLines.rule); a chip per floor the
-- car serves (HudChips, ChipKind.Footer: its figure and English name, centred; its state's Floors, the service car's
-- its own; highest first, re-laid when the player is in a car serving other floors), lit (State.Lit) while it is one of
-- the car's calls; a rule; and two door discs, door open and door close (HudIcons dooropen and doorclose at
-- IconSize.Default in the Secondary role, a RingWidth ring in the Rest ring role, ButtonSize across).
-- The arrow is LiftGui's triangle in a CanvasGroup (faded as one by its GroupTransparency, clipped to the title row): it
-- glides in the car's direction, fading in and out, while the car rides (LiftGui.glide, on the shared clock), with a
-- two-step trail behind it (LiftHudLayout.trail: each copy its strength of the way from the glass's colour to the
-- Primary ink, opaque, so overlaps never show); it rests full with no trail otherwise or with reduce motion on.
-- The chips fire LiftRequest (car, Floor, floor), the discs (car, Open) and (car, Close). Sizes are GUI units under a
-- UIScale (LiftHudLayout.scale), re-laid whenever the viewport, the usable screen or the served floors change; centred in
-- the usable height, or under Kit.Lifts.Hud.SmallBelow the small layout (SmallColumns columns, its bottom SmallBottom of
-- the height up). Buttons take touch, mouse and gamepad (Activated).
-- The chips' and figures' widths (HudText.width, a yielding TextService call) are measured once at build, outside the
-- frame and each under pcall, for every text any served list can need (LiftHudLayout.texts); the frame step reads the
-- cached widths only (LiftHudLayout.widths) and never yields. A text whose measure fails is warned once (SayOnce) and
-- measured again off the frame (task.spawn, one thread at a time, started by the frame step while a list waits for
-- it), Kit.Lifts.Hud.MeasureGap seconds apart, up to MeasureTries tries a text; a text that has used its tries is
-- given up with a warning once; a list that waits after a different one was served or waited starts its texts' tries
-- afresh. Until every width a new list needs is in, the chips keep the last list's floors (a warning once per list).
--
--   LiftHud.new(world) -> Hud   builds the HUD (ResetOnSpawn off) into the player's PlayerGui
--   hud.step(current, s, t, still)   each frame: current, the car PlayerAttribute names (the buttons' car); s, its
--       state (nil hides the HUD); server time t; still, reduce motion on
-- State: the car the buttons send for, the floors served, the measured widths and the last layout's key, held in the
--   Hud it was made for and written only here. The door discs' connections are the session's (world.own); the chips'
--   are on their own instances (HudChips), which live as long as the HUD's ScreenGui.
-- Types: Hud.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftHud. Mirror of studio/lifts/client/LiftHud.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./LiftNames")
local LiftGui = require("./LiftGui")
local LiftHudLayout = require("./LiftHudLayout")
local LiftRead = require("./LiftRead")
local LiftWorld = require("./LiftWorld")

-- the shared HUD modules' types from their static paths; the runtime requires wait for them by name
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudLinesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudLines))
type HudIconsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
type HudNamesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
type HudViewportApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudViewport))
type SayOnceApi = typeof(require(ReplicatedStorage.DalbitShared.SayOnce))
-- SayOnce's Say: warns a reason's first message only
type Say = (reason: string, message: string) -> ()

local ATTR, CONFIG, ACTION, LOOK, M = N.Attr, N.Config, N.Action, N.Look, N.Module

local LiftHud = {}

export type Hud = { step: (current: string?, s: Instance?, t: number, still: boolean) -> () }
type World = LiftWorld.World

-- the shared HUD modules (ReplicatedStorage.DalbitPlayer)
type Shared = {
	text: HudTextApi,
	chips: HudChipsApi,
	lines: HudLinesApi,
	icons: HudIconsApi,
	names: HudNamesApi,
	viewport: HudViewportApi,
}
-- a floor's chip: its cell (the chip fills it), its state setter, whether it is lit, and its slot (from 1, the highest
-- shown; 0 while hidden)
type FloorButton = { cell: Frame, setLit: (boolean) -> (), lit: boolean, slot: number }
-- an arrow for one direction: the frame that glides (holder) and its trail's copies (shown only while it glides)
type Arrow = { holder: Frame, trail: { Frame } }
-- the HUD's instances and its state: the car the buttons send for (current), the floors served (served: the list as
-- given; shownCount, labelW and figureW of its floors), the last layout's viewport (laidView: height, usable height and
-- width) and served list (laidServed), the car's calls (calledText as given, calls as a set), the title's arrows (1 up, -1
-- down) and their transparency at full (lit); the texts to measure (chipTexts at ChipTextSize, titleTexts at
-- TitleTextSize), their measured widths (chipW, titleW), the tries each text has used (tried, by its measure reason),
-- the last list served or waiting for its widths (waiting), whether a measure runs off the frame (measuring), the
-- tries a text gets and their gap (Kit.Lifts.Hud.MeasureTries and MeasureGap), the floors' numbers and English names
-- (numberOf, enOf) and the warnings (say)
type Parts = {
	w: World,
	ui: Shared,
	gui: ScreenGui,
	uiScale: UIScale,
	panel: Frame,
	title: Frame,
	titleFloor: TextLabel,
	titleLoading: TextLabel,
	arrowCell: CanvasGroup,
	arrows: { [number]: Arrow },
	ruleTop: Frame,
	ruleBottom: Frame,
	floors: Frame,
	floorButtons: { [string]: FloorButton },
	doorRow: Frame,
	doorButtons: { TextButton },
	spec: LiftHudLayout.Spec,
	arrowH: number,
	lit: number,
	current: string?,
	served: string?,
	shownCount: number,
	labelW: number,
	figureW: number,
	laidView: Vector3?,
	laidServed: string?,
	calledText: string,
	calls: { [string]: boolean },
	chipTexts: { string },
	titleTexts: { string },
	chipW: { [string]: number },
	titleW: { [string]: number },
	tried: { [string]: number },
	waiting: string?,
	measuring: boolean,
	tries: number,
	gap: number,
	numberOf: (string) -> number,
	enOf: (string) -> string,
	say: Say,
}

local NO_TEXT = ""
local ROUND = UDim.new(0.5, 0) -- a full round: the door discs
local CENTRE = Vector2.new(0.5, 0.5)
-- the warnings: a text's measure failed (its words and the error), a list held back (the list); their SayOnce reasons
local WARN_MEASURE = "LiftHud: measuring %q failed (%s); it is measured again off the frame"
local WARN_HELD = "LiftHud: the floor chips keep the last floors until every width of the list %q is measured"
local WARN_GIVE_UP = "LiftHud: measuring %q failed %d times (%s); given up until the floors list changes"
local REASON_MEASURE, REASON_HELD, REASON_GIVE_UP = "measure %s %s", "held %s", "give up %s"

local function shared(): Shared
	local folder = ReplicatedStorage:WaitForChild(M.Player)
	return {
		text = require(folder:WaitForChild(M.HudText)) :: HudTextApi,
		chips = require(folder:WaitForChild(M.HudChips)) :: HudChipsApi,
		lines = require(folder:WaitForChild(M.HudLines)) :: HudLinesApi,
		icons = require(folder:WaitForChild(M.HudIcons)) :: HudIconsApi,
		names = require(folder:WaitForChild(M.HudNames)) :: HudNamesApi,
		viewport = require(folder:WaitForChild(M.HudViewport)) :: HudViewportApi,
	}
end

-- the warnings, once per reason (DalbitShared.SayOnce)
local function sayOf(): Say
	local SayOnce = require(ReplicatedStorage:WaitForChild(M.Shared):WaitForChild(M.SayOnce)) :: SayOnceApi
	return SayOnce.new(warn)
end

-- Kit.Lifts.Hud's values (read from Config by name) and the Kit.Display values LiftGui.Look lacks, for LiftHudLayout
local function specOf(w: World): LiftHudLayout.Spec
	return {
		Width = w.cfg(CONFIG.Width),
		ArrowSize = w.cfg(CONFIG.ArrowSize),
		ArrowInk = w.cfg(CONFIG.ArrowInk),
		TrailNear = w.cfg(CONFIG.TrailNear),
		TrailFar = w.cfg(CONFIG.TrailFar),
		TrailNearStrength = w.cfg(CONFIG.TrailNearStrength),
		TrailFarStrength = w.cfg(CONFIG.TrailFarStrength),
		SmallBelow = w.cfg(CONFIG.SmallBelow),
		SmallColumns = w.cfg(CONFIG.SmallColumns),
		FloorColumns = w.cfg(CONFIG.FloorColumns),
		SmallBottom = w.cfg(CONFIG.SmallBottom),
		Side = w.cfg(CONFIG.Side),
		RingWidth = w.kit(LOOK.RingWidth),
		ButtonSize = w.kit(LOOK.ButtonSize),
		TitleTextSize = w.kit(LOOK.TitleTextSize),
		Hairline = w.kit(LOOK.Hairline),
	}
end

-- a transparent frame named name in parent
local function frame(name: string, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end

-- the ScreenGui, its UIScale (every size below is in GUI units) and the glass panel (HudText's Panel plate)
local function screen(w: World, text: HudTextApi): (ScreenGui, UIScale, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = N.Inst.Hud
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = w.cfg(CONFIG.DisplayOrder)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local panel = Instance.new("Frame")
	panel.Name = N.Inst.Panel
	panel.BorderSizePixel = 0
	text.plate(panel, text.PlateRole.Panel)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, w.kit(LOOK.CornerRadius))
	corner.Parent = panel
	panel.Parent = gui
	return gui, uiScale, panel
end

-- the title: the current floor at TitleTextSize, the LOADING word in its place at ControlTextSize, and the arrow's cell
-- (a CanvasGroup: the arrow's overlapping frames fade as one by its GroupTransparency, clipped to the row)
local function titleOf(w: World, text: HudTextApi, panel: Frame): (Frame, TextLabel, TextLabel, CanvasGroup)
	local title = frame(N.Inst.Title, panel)
	local titleFloor = text.new(N.Class.TextLabel, title, { size = text.Size.Title }) :: TextLabel
	titleFloor.Name = N.Inst.Floor
	titleFloor.TextXAlignment = Enum.TextXAlignment.Left
	local titleLoading =
		text.new(N.Class.TextLabel, title, { text = w.cfg(CONFIG.LoadingText), size = text.Size.Control }) :: TextLabel
	titleLoading.Name = N.Inst.Loading
	titleLoading.TextXAlignment = Enum.TextXAlignment.Left
	titleLoading.Visible = false
	local arrowCell = Instance.new("CanvasGroup")
	arrowCell.Name = N.Inst.Arrow
	arrowCell.BackgroundTransparency = 1
	arrowCell.Parent = title
	return title, titleFloor, titleLoading, arrowCell
end

-- the title's arrows, one per direction, each with its trail behind it (LiftHudLayout.trail, farthest first, so each
-- nearer copy lies over the farther): every copy LiftGui's triangle arrowH tall, its strength of the way from the
-- glass's colour to the Primary ink
local function arrowsOf(p: Parts)
	local w = p.w
	local field, ink = w.kit(LOOK.Glass) :: Color3, w.kit(LOOK.TextPrimary) :: Color3
	local width = LiftGui.width(p.arrowH, w.look)
	local stepNames = { N.Inst.TrailFar, N.Inst.TrailNear, N.Inst.Head }
	for _, dir in { 1, -1 } do
		local holder = frame(if dir > 0 then N.Inst.Up else N.Inst.Down, p.arrowCell)
		holder.AnchorPoint = CENTRE
		holder.Size = UDim2.fromOffset(width, p.arrowH)
		holder.Visible = false
		local tri = LiftGui.triangle(p.arrowH, dir, w.look)
		local trail = {}
		for i, step in LiftHudLayout.trail(dir, p.spec) do
			local f = frame(stepNames[i], holder)
			f.Size = UDim2.fromScale(1, 1)
			f.Position = UDim2.fromOffset(0, step.offset)
			f.ZIndex = i
			LiftGui.draw(f, tri, field:Lerp(ink, step.strength))
			if step.offset ~= 0 then
				table.insert(trail, f)
			end
		end
		p.arrows[dir] = { holder = holder, trail = trail }
	end
end

-- every live floor's chip (shown for the cars serving it), each sending its floor for the current car
local function floorButtonsOf(p: Parts)
	local w, ui = p.w, p.ui
	local chips, state = ui.chips, ui.names.State
	for _, key in w.floors do
		local cell = frame(N.Prefix.FloorButton .. key, p.floors)
		local _, en = w.names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
		local chip = chips.chip(cell, {
			text = LiftHudLayout.label(w.figure(key), en),
			kind = ui.names.ChipKind.Footer,
			state = state.Rest,
			onActivated = function()
				local current = p.current
				if current ~= nil then
					w.request:FireServer(current, ACTION.Floor, key)
				end
			end,
		})
		p.floorButtons[key] = {
			cell = cell,
			setLit = function(lit: boolean)
				chips.state(chip, if lit then state.Lit else state.Rest)
			end,
			lit = false,
			slot = 0,
		}
	end
end

-- door open and door close: a glass disc each, its ring at rest and its icon centred in the Secondary role, sending for
-- the current car
local function doorButtonsOf(p: Parts)
	local w, ui = p.w, p.ui
	local text, icons = ui.text, ui.icons
	for _, d in
		{
			{ name = N.Inst.Open, action = ACTION.Open, icon = icons.Name.dooropen },
			{ name = N.Inst.Close, action = ACTION.Close, icon = icons.Name.doorclose },
		}
	do
		local b = text.new(N.Class.TextButton, nil) :: TextButton
		b.Name = d.name
		b.BackgroundColor3 = w.kit(LOOK.Button)
		b.BackgroundTransparency = w.kit(LOOK.ButtonTransparency)
		b.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = ROUND
		corner.Parent = b
		text.ring(b, text.RingRole.Rest)
		local icon = icons.new(b, d.icon, { size = ui.names.IconSize.Default, role = text.Role.Secondary })
		icon.AnchorPoint = CENTRE
		icon.Position = UDim2.fromScale(0.5, 0.5)
		b.Parent = p.doorRow
		w.own(b.Activated:Connect(function()
			local current = p.current
			if current ~= nil then
				w.request:FireServer(current, d.action)
			end
		end))
		table.insert(p.doorButtons, b)
	end
end

-- whether words at size is unmeasured in cache with tries left
local function left(p: Parts, cache: { [string]: number }, words: string, size: string): boolean
	if cache[words] ~= nil then
		return false
	end
	local used = p.tried[string.format(REASON_MEASURE, size, words)]
	return used == nil or used < p.tries
end

-- words' width at size into cache, under pcall, while it is missing with tries left; a failure warned once and left for
-- the next try, and the last failed try warned once as given up
local function measureOne(p: Parts, cache: { [string]: number }, words: string, size: string)
	if not left(p, cache, words, size) then
		return
	end
	local reason = string.format(REASON_MEASURE, size, words)
	local before = p.tried[reason]
	local used = (if before ~= nil then before else 0) + 1
	p.tried[reason] = used
	local ok, result = pcall(p.ui.text.width, words, size)
	if ok then
		cache[words] = result
	elseif used >= p.tries then
		p.say(string.format(REASON_GIVE_UP, reason), string.format(WARN_GIVE_UP, words, used, tostring(result)))
	else
		p.say(reason, string.format(WARN_MEASURE, words, tostring(result)))
	end
end

-- every text the HUD can need, measured while missing with tries left (it yields: never from the frame step)
local function measure(p: Parts)
	local size = p.ui.text.Size
	for _, words in p.chipTexts do
		measureOne(p, p.chipW, words, size.Chip)
	end
	for _, figure in p.titleTexts do
		measureOne(p, p.titleW, figure, size.Title)
	end
end

-- whether any text is missing with tries left
local function pending(p: Parts): boolean
	local size = p.ui.text.Size
	for _, words in p.chipTexts do
		if left(p, p.chipW, words, size.Chip) then
			return true
		end
	end
	for _, figure in p.titleTexts do
		if left(p, p.titleW, figure, size.Title) then
			return true
		end
	end
	return false
end

-- the missing widths measured again in their own thread, gap seconds apart, until none is missing with tries left
local function remeasure(p: Parts)
	if p.measuring or not pending(p) then
		return
	end
	p.measuring = true
	task.spawn(function()
		while pending(p) do
			task.wait(p.gap)
			measure(p)
		end
		p.measuring = false
	end)
end

-- the floors list serves (its keys shown, highest first: slot 1 is the highest, as on a lift's panel; the others
-- hidden), the widest chip words among them at ChipTextSize and the widest figure a ride among them shows at
-- TitleTextSize (LiftGui.figures), which size the chips and place the arrow; read from the measured widths only, and
-- served only once every one of them is in (else the last list stays and the missing ones are measured off the frame)
local function serve(p: Parts, list: string)
	if list == p.served then
		return
	end
	local w = p.w
	local keys = {}
	for _, key in w.floors do
		if w.listed(list, key) then
			table.insert(keys, key)
		end
	end
	local labelW, figureW, complete = LiftHudLayout.widths(keys, p.numberOf, p.enOf, p.chipW, p.titleW, w.figure)
	if not complete then
		if list ~= p.waiting then
			p.waiting = list -- a different list than the last one served or waiting: its texts' tries start afresh
			table.clear(p.tried)
		end
		p.say(string.format(REASON_HELD, list), string.format(WARN_HELD, list))
		remeasure(p)
		return
	end
	p.waiting = list
	p.served = list
	p.labelW, p.figureW = labelW, figureW
	for key, entry in p.floorButtons do
		local at = table.find(keys, key)
		entry.slot = if at ~= nil then #keys - at + 1 else 0
		entry.cell.Visible = at ~= nil
	end
	p.shownCount = #keys
	p.laidView = nil
end

-- a rule at (x, y), width wide and Hairline tall (HudLines.rule's height)
local function placeRule(rule: Frame, x: number, y: number, width: number, hairline: number)
	rule.Position = UDim2.fromOffset(x, y)
	rule.Size = UDim2.fromOffset(width, hairline)
end

-- the title row, the rules, the chips' cells and the discs placed for layout l
local function placeParts(p: Parts, l: LiftHudLayout.Layout)
	local D = p.w.look
	local pad = D.PanelPadding
	p.title.Position = UDim2.fromOffset(pad, l.titleY)
	p.title.Size = UDim2.fromOffset(l.contentW, l.titleH)
	p.titleFloor.Size = UDim2.fromScale(1, 1)
	p.titleLoading.Size = UDim2.fromScale(1, 1)
	p.arrowCell.Position = UDim2.fromOffset(l.arrowX, 0)
	p.arrowCell.Size = UDim2.fromOffset(l.arrowW, l.titleH)
	placeRule(p.ruleTop, pad, l.ruleTopY, l.contentW, p.spec.Hairline)
	placeRule(p.ruleBottom, pad, l.ruleBottomY, l.contentW, p.spec.Hairline)
	p.floors.Position = UDim2.fromOffset(pad, l.floorsY)
	p.floors.Size = UDim2.fromOffset(l.contentW, l.floorsH)
	for _, entry in p.floorButtons do
		local x, y, bw, bh = LiftHudLayout.slot(l, math.max(entry.slot, 1), D)
		entry.cell.Position = UDim2.fromOffset(x, y)
		entry.cell.Size = UDim2.fromOffset(bw, bh)
	end
	p.doorRow.Position = UDim2.fromOffset(pad, l.doorsY)
	p.doorRow.Size = UDim2.fromOffset(l.contentW, l.disc)
	for i, b in p.doorButtons do
		b.Position = UDim2.fromOffset(l.discX[i], 0)
		b.Size = UDim2.fromOffset(l.disc, l.disc)
	end
end

-- Lays the HUD out for the viewport's height (its scale), the usable screen (the ScreenGui's area, under the topbar's
-- inset; under Studio's screen override, HudViewport's: the override's screen) and the served floors (serve), by LiftHudLayout.place; only when one of them changes.
local function fit(p: Parts)
	local D = p.w.look
	local viewH = p.ui.viewport.height(D.ReferenceHeight)
	local size = p.ui.viewport.area(p.gui)
	local view = Vector3.new(viewH, size.Y, size.X)
	if view == p.laidView and p.served == p.laidServed then
		return
	end
	p.laidView, p.laidServed = view, p.served
	local at = LiftHudLayout.place(viewH, size.Y, size.X, p.shownCount, p.labelW, p.figureW, p.spec, D)
	p.uiScale.Scale = at.scale
	local l = at.layout
	-- the glass sheet, its edge line's width in from the panel's box: the line, drawn outside it, fills the inset
	p.panel.Position = UDim2.fromOffset(at.left + l.ring, at.top + l.ring)
	p.panel.Size = UDim2.fromOffset(l.sheetW, l.sheetH)
	placeParts(p, l)
end

-- the title's arrow for car state s at server time t: its direction's, gliding with its trail while the car rides
-- (LiftGui.glide, on the shared clock), resting in place and full with no trail otherwise or when still (reduce
-- motion); faded by the group
local function arrow(p: Parts, s: Instance, t: number, still: boolean)
	local w = p.w
	local dir = w.attr(s, ATTR.Dir) or 0
	local way = math.sign(dir)
	for d, a in p.arrows do
		a.holder.Visible = d == way
	end
	local a = p.arrows[way]
	if a == nil then
		return
	end
	local moving = w.attr(s, ATTR.Riding) == true and not still
	local offset, lit = LiftGui.glide(t, dir, moving, w.period, w.glide)
	a.holder.Position = UDim2.new(0.5, 0, 0.5, offset * p.arrowH)
	for _, f in a.trail do
		f.Visible = moving
	end
	p.arrowCell.GroupTransparency = 1 - lit * (1 - p.lit)
end

-- the HUD for car state s at time t: its floors served and laid out, the title (the floor, or LOADING), the arrow and
-- the lit calls
local function show(p: Parts, s: Instance, t: number, still: boolean)
	local w = p.w
	local list = w.attr(s, ATTR.Floors)
	serve(p, if list ~= nil then list else w.cfg(CONFIG.Floors))
	fit(p)
	local label = w.shown(s, t)
	p.ui.text.text(p.titleFloor, label)
	local loading = w.attr(s, ATTR.Loading) == true
	p.titleFloor.Visible = not loading
	p.titleLoading.Visible = loading
	arrow(p, s, t, still)
	local called = w.attr(s, ATTR.Calls)
	local calledText = if called ~= nil then called else NO_TEXT
	if calledText ~= p.calledText then
		p.calledText, p.calls = calledText, LiftRead.set(calledText, N.Separator)
	end
	for key, entry in p.floorButtons do
		local lit = p.calls[key] == true
		if entry.lit ~= lit then
			entry.lit = lit
			entry.setLit(lit)
		end
	end
end

-- a rule (HudLines.rule) named name in the panel; its width is set by placeParts
local function ruleOf(ui: Shared, name: string, panel: Frame): Frame
	local rule = ui.lines.rule(panel)
	rule.Name = name
	return rule
end

function LiftHud.new(w: World): Hud
	local ui = shared()
	local gui, uiScale, panel = screen(w, ui.text)
	local title, titleFloor, titleLoading, arrowCell = titleOf(w, ui.text, panel)
	local spec = specOf(w)
	local function numberOf(key: string): number
		return w.number[key]
	end
	local function enOf(key: string): string
		local _, en = w.names(key)
		return en -- screen UI is English only (docs/ops/rules.md "Screen UI")
	end
	local chipTexts, titleTexts = LiftHudLayout.groupTexts(w.groups, numberOf, enOf, w.figure)
	local p: Parts = {
		w = w,
		ui = ui,
		gui = gui,
		uiScale = uiScale,
		panel = panel,
		title = title,
		titleFloor = titleFloor,
		titleLoading = titleLoading,
		arrowCell = arrowCell,
		arrows = {},
		ruleTop = ruleOf(ui, N.Inst.RuleTop, panel),
		ruleBottom = ruleOf(ui, N.Inst.RuleBottom, panel),
		floors = frame(N.Inst.Floors, panel),
		floorButtons = {},
		doorRow = frame(N.Inst.DoorRow, panel),
		doorButtons = {},
		spec = spec,
		arrowH = LiftHudLayout.arrowHeight(spec),
		lit = w.kit(LOOK.TextPrimaryTransparency), -- the title arrow's transparency at full (the Primary role's)
		current = nil,
		served = nil,
		shownCount = 0,
		labelW = 0,
		figureW = 0,
		laidView = nil,
		laidServed = nil,
		calledText = NO_TEXT,
		calls = {},
		chipTexts = chipTexts,
		titleTexts = titleTexts,
		chipW = {},
		titleW = {},
		tried = {},
		waiting = nil,
		measuring = false,
		tries = w.cfg(CONFIG.MeasureTries),
		gap = w.cfg(CONFIG.MeasureGap),
		numberOf = numberOf,
		enOf = enOf,
		say = sayOf(),
	}
	arrowsOf(p)
	floorButtonsOf(p)
	local floors = w.cfg(CONFIG.Floors)
	p.waiting = floors -- the build's tries count toward the first list's
	measure(p) -- at build, outside the frame
	serve(p, floors)
	doorButtonsOf(p)
	ui.viewport.confine(gui)
	gui.Parent = w.player:WaitForChild(N.Inst.PlayerGui)
	return {
		step = function(current: string?, s: Instance?, t: number, still: boolean)
			p.current = current
			gui.Enabled = s ~= nil
			if s ~= nil then
				show(p, s, t, still)
			end
		end,
	}
end

return table.freeze(LiftHud)
