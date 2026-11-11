--!strict
-- The shift's two pills at the top centre of the screen (6c-design.md decisions 5 and 7), WorkHud's: ON SHIFT and the
-- line under it. Each is a black-glass pill, fully round, in a CanvasGroup so it fades whole over Client.LineFade.
-- The ON SHIFT pill. While the player's State has a shift it shows two rows: ON SHIFT, the chip's word (with the rank
-- word before it, WorkView's shiftWord) and a CLOCK OUT chip (WorkNames.Request.ClockOut; HudChips' Danger role), then
-- under them the goal's words and count when the goals system has a work goal for the role (WorkGoal). The goal row is
-- reserved (TopStackRules.reserved): shown for the whole shift and drawn empty without a goal, and the pill's height is
-- TopStackRules.stackedHeight of its two rows, so a goal appearing, completing or clearing never moves the controls under
-- it. It fades out when the shift ends. It claims TopStack's Shift slot, under the band the MOON toast and the staff's
-- banner take.
-- The line pill. A passing line (a job's line, or the State's own, CLOCKED OUT on the idle clock-out) shows in a pill for
-- Client.LineSeconds and fades over Client.LineFade; an older line's fade leaves a newer line be. It claims TopStack's
-- WorkLine slot, a message's: it stands under the stack's controls (this pill, the FIRST NIGHT row, the DJ line's cards)
-- and never moves them.
--   WorkPills.new(ui, state, gui, scope) -> Pills
--   pills.shift(word)     the shift's role word (rank included), or nil when there is no shift
--   pills.goal(words)     the goal's words after the role, or nil for none (the row stays, empty)
--   pills.line(words)     a line to show now
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale; TopStack sets each pill's top.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkPills. Mirror of studio/player/client/WorkPills.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local Scope = require("../DalbitShared/Scope")
local WorkNames = require("../DalbitWork/WorkNames")
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local TopStack = require("./TopStack")
local TopStackRules = require("./TopStackRules")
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

function WorkPills.new(ui: WorkUi.Ui, state: WorkState.State, gui: ScreenGui, scope: Scope.Scope): Pills
	local T, look = state.T, ui.look
	local chipH: number = T.ChipHeight
	local pillH = chipH + 2 * T.RowGap + 2 * T.RingWidth
	local fade = TweenInfo.new(T.LineFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- a pill: a CanvasGroup holding a fully round glass sheet inset by the edge line's width (it clips), its words and
	-- chips across it RowGap apart, PanelPadding in from its round ends on both sides, so a row reads with even margins
	local function shell(name: string, stacked: boolean): (CanvasGroup, Frame, UIScale)
		local p = Instance.new("CanvasGroup")
		p.Name = name
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.AutomaticSize = if stacked then Enum.AutomaticSize.XY else Enum.AutomaticSize.X
		p.Size = UDim2.fromOffset(0, if stacked then 0 else pillH)
		p.BackgroundTransparency = 1
		p.GroupTransparency = 1
		p.Visible = false
		look.padAll(p, T.RingWidth)
		local s = Instance.new("UIScale")
		s.Parent = p
		local sheet = Instance.new("Frame")
		sheet.AutomaticSize = if stacked then Enum.AutomaticSize.XY else Enum.AutomaticSize.X
		sheet.Size = if stacked then UDim2.fromOffset(0, 0) else UDim2.fromScale(0, 1)
		HudText.plate(sheet, HudText.PlateRole.Panel)
		look.corner(sheet, look.round)
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.PanelPadding), UDim.new(0, T.PanelPadding)
		inset.PaddingTop, inset.PaddingBottom = UDim.new(0, T.RowGap), UDim.new(0, T.RowGap)
		inset.Parent = sheet
		local flow = look.list(sheet, T.RowGap, not stacked)
		flow.VerticalAlignment = Enum.VerticalAlignment.Center
		flow.HorizontalAlignment = Enum.HorizontalAlignment.Center
		sheet.Parent = p
		p.Parent = gui
		return p, sheet, s
	end
	-- a row of the stacked pill: its words and chips across, RowGap apart
	local function across(sheet: Frame): Frame
		local r = Instance.new("Frame")
		r.BackgroundTransparency = 1
		r.AutomaticSize = Enum.AutomaticSize.XY
		r.Size = UDim2.fromOffset(0, 0)
		local l = look.list(r, T.RowGap, true)
		l.VerticalAlignment = Enum.VerticalAlignment.Center
		look.place(r, sheet)
		return r
	end
	local function word(sheet: Frame, role: string): TextLabel
		local t = HudText.new("TextLabel", nil, { text = "", role = role })
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, chipH)
		look.place(t, sheet)
		return t
	end

	local shiftPill, shiftSheet, shiftScale = shell(PILL.OnShift, true)
	local roleRow = across(shiftSheet)
	local goalRow = across(shiftSheet)
	local roleState = TopStackRules.reserved(T.OnShift)
	HudText.text(word(roleRow, ROLE.Secondary), roleState.text)
	local chipWord = word(roleRow, ROLE.Primary)
	local goalWord = word(goalRow, ROLE.Secondary)
	local clockOut = HudChips.chip(nil, {
		text = T.ClockOut,
		role = HudNames.ButtonRole.Danger,
		onActivated = function()
			state.send(WorkNames.Request.ClockOut)
		end,
	})
	look.place(clockOut.root, roleRow)
	scope:add(clockOut.activated)

	-- the line pill: words only
	local linePill, lineSheet, lineScale = shell(PILL.Line, false)
	local lineWord = word(lineSheet, ROLE.Primary)

	local function fadeTo(pill: CanvasGroup, shown: boolean, onGone: () -> ())
		local t = TweenService:Create(pill, fade, { GroupTransparency = if shown then 0 else 1 })
		if not shown then
			t.Completed:Once(onGone)
		end
		t:Play()
	end

	local pillShown = false
	local pills = {} :: Pills
	function pills.shift(chip: string?)
		if chip ~= nil then
			HudText.text(chipWord, chip)
		end
		local on = chip ~= nil
		if on == pillShown then
			return
		end
		pillShown = on
		if on then
			shiftPill.Visible = true
		end
		fadeTo(shiftPill, on, function()
			if not pillShown then
				shiftPill.Visible = false
			end
		end)
	end

	function pills.goal(words: string?)
		local goal = TopStackRules.reserved(words)
		goalRow.Visible = goal.shown
		HudText.text(goalWord, goal.text)
		shiftPill.Size = UDim2.fromOffset(0, TopStackRules.stackedHeight(T, { roleState, goal }))
	end
	pills.goal(nil)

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
		shiftScale.Scale, lineScale.Scale = s, s
	end
	scope:add(ui.rescaled:Connect(place))
	place()
	shiftPill.Position = UDim2.fromScale(0.5, 0)
	linePill.Position = UDim2.fromScale(0.5, 0)
	scope:add(TopStack.claim(TopStack.Slot.Shift, shiftPill))
	scope:add(TopStack.claim(TopStack.Slot.WorkLine, linePill))

	return pills
end

return WorkPills
