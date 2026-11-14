--!strict
-- The shift's pills at the top centre of the screen (6c-design.md decisions 5 and 7), WorkHud's: ON SHIFT, its work goal and
-- the line. Each is a black-glass pill of one row, fully round, in a CanvasGroup so it fades whole over Client.LineFade.
-- The ON SHIFT pill. While the player's State has a shift it shows ON SHIFT, the chip's word (with the rank word before it,
-- WorkView's shiftWord) and a CLOCK OUT chip (WorkNames.Request.ClockOut; HudChips' Danger role). It fades out when the
-- shift ends. It claims TopStack's Shift slot, a control's, under the band the MOON toast and the staff's banner take.
-- The goal pill. While the shift shows and the goals system has a work goal for the role (WorkGoal), the goal's words and
-- count show in a pill of their own that fades in and out with them. It claims TopStack's WorkGoal slot, a message's: it
-- stands under the stack's controls (the ON SHIFT pill, the FIRST NIGHT row) and never moves them (brief 61 item 155).
-- The line pill. A passing line (a job's line, or the State's own, CLOCKED OUT on the idle clock-out) shows in a pill for
-- Client.LineSeconds and fades over Client.LineFade; an older line's fade leaves a newer line be. It claims TopStack's
-- WorkLine slot, a message's, under the goal pill.
--   WorkPills.new(ui, state, gui, scope) -> Pills
--   pills.shift(word)     the shift's role word (rank included), or nil when there is no shift
--   pills.goal(words)     the goal's words after the role, or nil for none
--   pills.line(words)     a line to show now
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale; TopStack sets each pill's top. Each pill is centred on
-- the screen, or with an edge panel open (other than the hall DJ panel, which hides the stack) in the strip left of it
-- (MoonRules.toastX: ButtonGap clear of the panel, as the FIRST NIGHT pill stands), re-placed when the panel, a pill or the
-- screen changes.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkPills. Mirror of studio/player/client/WorkPills.luau in the project
-- folder.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Scope = require("../DalbitShared/Scope")
local WorkNames = require("../DalbitWork/WorkNames")
local EdgeBox = require("./EdgeBox")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local MoonRules = require("./MoonRules")
local TopStack = require("./TopStack")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")

local WorkPills = {}

export type Pills = {
	shift: (word: string?) -> (),
	goal: (words: string?) -> (),
	line: (words: string) -> (),
}

local PILL = WorkClientNames.Pill
local ROLE = HudText.Role

-- a pill that fades in and out, and whether it is on now
type Fader = { pill: CanvasGroup, on: boolean }

function WorkPills.new(ui: WorkUi.Ui, state: WorkState.State, gui: ScreenGui, scope: Scope.Scope): Pills
	local T, look = state.T, ui.look
	local chipH: number = T.ChipHeight
	local pillH = chipH + 2 * T.RowGap + 2 * T.RingWidth
	local fade = TweenInfo.new(T.LineFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- a pill: a CanvasGroup holding a fully round glass sheet inset by the edge line's width (it clips), its words and
	-- chips across it RowGap apart, PanelPadding in from its round ends on both sides, so a row reads with even margins
	local function shell(name: string): (CanvasGroup, Frame, UIScale)
		local p = Instance.new("CanvasGroup")
		p.Name = name
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.AutomaticSize = Enum.AutomaticSize.X
		p.Size = UDim2.fromOffset(0, pillH)
		p.BackgroundTransparency = 1
		p.GroupTransparency = 1
		p.Visible = false
		look.padAll(p, T.RingWidth)
		local s = Instance.new("UIScale")
		s.Parent = p
		local sheet = Instance.new("Frame")
		sheet.AutomaticSize = Enum.AutomaticSize.X
		sheet.Size = UDim2.fromScale(0, 1)
		HudText.plate(sheet, HudText.PlateRole.Panel)
		look.corner(sheet, look.round)
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.PanelPadding), UDim.new(0, T.PanelPadding)
		inset.PaddingTop, inset.PaddingBottom = UDim.new(0, T.RowGap), UDim.new(0, T.RowGap)
		inset.Parent = sheet
		local flow = look.list(sheet, T.RowGap, true)
		flow.VerticalAlignment = Enum.VerticalAlignment.Center
		flow.HorizontalAlignment = Enum.HorizontalAlignment.Center
		sheet.Parent = p
		p.Parent = gui
		return p, sheet, s
	end
	local function word(sheet: Frame, role: string): TextLabel
		local t = HudText.new("TextLabel", nil, { text = "", role = role })
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, chipH)
		look.place(t, sheet)
		return t
	end

	local shiftPill, shiftSheet, shiftScale = shell(PILL.OnShift)
	HudText.text(word(shiftSheet, ROLE.Secondary), T.OnShift)
	local chipWord = word(shiftSheet, ROLE.Primary)
	local clockOut = HudChips.chip(nil, {
		text = T.ClockOut,
		role = HudNames.ButtonRole.Danger,
		onActivated = function()
			state.send(WorkNames.Request.ClockOut)
		end,
	})
	look.place(clockOut.root, shiftSheet)
	scope:add(clockOut.activated)

	-- the goal pill and the line pill: words only
	local goalPill, goalSheet, goalScale = shell(PILL.Goal)
	local goalWord = word(goalSheet, ROLE.Secondary)
	local linePill, lineSheet, lineScale = shell(PILL.Line)
	local lineWord = word(lineSheet, ROLE.Primary)

	local function fadeTo(pill: CanvasGroup, shown: boolean, onGone: () -> ())
		local t = TweenService:Create(pill, fade, { GroupTransparency = if shown then 0 else 1 })
		if not shown then
			t.Completed:Once(onGone)
		end
		t:Play()
	end

	-- a pill fading in or out as `on` changes; its Visible goes once its fade out ends, unless it came back meanwhile
	local function show(f: Fader, on: boolean)
		if on == f.on then
			return
		end
		f.on = on
		if on then
			f.pill.Visible = true
		end
		fadeTo(f.pill, on, function()
			if not f.on then
				f.pill.Visible = false
			end
		end)
	end

	local shiftFade: Fader = { pill = shiftPill, on = false }
	local goalFade: Fader = { pill = goalPill, on = false }
	local goalWords: string? = nil
	local function showGoal()
		if goalWords ~= nil then
			HudText.text(goalWord, goalWords)
		end
		show(goalFade, shiftFade.on and goalWords ~= nil)
	end

	local pills = {} :: Pills
	function pills.shift(chip: string?)
		if chip ~= nil then
			HudText.text(chipWord, chip)
		end
		show(shiftFade, chip ~= nil)
		showGoal()
	end

	function pills.goal(words: string?)
		goalWords = words
		showGoal()
	end

	local lineCount = 0 -- the lines shown, so an older line's fade leaves a newer one be
	function pills.line(words: string)
		lineCount += 1
		local mine = lineCount
		HudText.text(lineWord, words)
		linePill.Visible = true
		fadeTo(linePill, true, function() end)
		task.delay(T.LineSeconds, function()
			if lineCount == mine then
				fadeTo(linePill, false, function()
					if lineCount == mine then
						linePill.Visible = false
					end
				end)
			end
		end)
	end

	local function place()
		local s = ui.scale()
		shiftScale.Scale, goalScale.Scale, lineScale.Scale = s, s, s
	end
	scope:add(ui.rescaled:Connect(place))
	place()
	local N = HudLook.Name
	local EDGE_OPEN, EDGE_BOX = HudLook.text(N.EdgeOpenAttribute), HudLook.text(N.EdgeBoxAttribute)
	local EDGE_DECKS = HudLook.text(N.EdgeDecks)
	local PLACE = { ScreenMargin = HudLook.number(N.ScreenMargin), ButtonGap = HudLook.number(N.ButtonGap) }
	local player = Players.LocalPlayer
	-- each pill's centre x in the screen's middle or the strip left of the open edge panel (its Y is TopStack's)
	local function placeX()
		local s = ui.scale()
		local panelLeft = EdgeBox.openLeft(player, EDGE_OPEN, EDGE_BOX, EDGE_DECKS, gui.AbsolutePosition)
		local screenW = HudViewport.area(gui).X
		for _, pill in { shiftPill, goalPill, linePill } do
			local x = MoonRules.toastX(screenW, pill.AbsoluteSize.X, panelLeft, s, PLACE)
			pill.Position = UDim2.new(0, x, pill.Position.Y.Scale, pill.Position.Y.Offset)
		end
	end
	for _, pill in { shiftPill, goalPill, linePill } do
		scope:add(pill:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeX))
	end
	scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeX))
	scope:add(ui.rescaled:Connect(placeX))
	for _, c in HudViewport.watch(placeX) do
		scope:add(c)
	end
	scope:add(player.AttributeChanged:Connect(function(attribute: string)
		if attribute == EDGE_OPEN or EdgeBox.isName(EDGE_BOX, attribute) then
			placeX()
		end
	end))
	placeX()
	scope:add(TopStack.claim(TopStack.Slot.Shift, shiftPill))
	scope:add(TopStack.claim(TopStack.Slot.WorkGoal, goalPill))
	scope:add(TopStack.claim(TopStack.Slot.WorkLine, linePill))

	return pills
end

return WorkPills
