--!strict
-- The shift's two pills at the top centre of the screen (6c-design.md decisions 5 and 7), WorkHud's: ON SHIFT and the
-- line under it. Each is a black-glass pill, fully round, in a CanvasGroup so it fades whole over Client.LineFade.
-- The ON SHIFT pill. While the player's State has a shift it shows ON SHIFT, the chip's word (with the rank word before it,
-- WorkView's shiftWord), the goal's words when the goals system has a work goal (WorkGoal) and a CLOCK OUT chip
-- (WorkNames.Request.ClockOut), WorkView's pillTop under the band the MOON toast and the staff's banner take. It fades
-- out when the shift ends. The goal shows after the role in the one row: nothing when it is empty.
-- The line pill. A passing line (a job's line, or the State's own, CLOCKED OUT on the idle clock-out) shows in a pill a
-- RowGap under it for Client.LineSeconds and fades over Client.LineFade; an older line's fade leaves a newer line be.
--   WorkPills.new(ui, state, gui, scope) -> Pills
--   pills.shift(word)     the shift's role word (rank included), or nil when there is no shift
--   pills.goal(words)     the goal's words after the role, or nil for none
--   pills.line(words)     a line to show now
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale, placed again on each rescale.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkPills. Mirror of studio/player/client/WorkPills.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local PADDING_CLASS = "UIPadding" -- the class of a line sheet's inset

local Scope = require("../DalbitShared/Scope")
local WorkNames = require("../DalbitWork/WorkNames")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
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
	-- chips across it RowGap apart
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
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.PanelPadding), UDim.new(0, T.RowGap)
		inset.PaddingTop, inset.PaddingBottom = UDim.new(0, T.RowGap), UDim.new(0, T.RowGap)
		inset.Parent = sheet
		local across = look.list(sheet, T.RowGap, true)
		across.VerticalAlignment = Enum.VerticalAlignment.Center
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
	local goalWord = word(shiftSheet, ROLE.Secondary)
	goalWord.Visible = false
	local clockOut, clockOutRing = look.chip(nil, T.ClockOut, ui.widest({ T.ClockOut }))
	ui.chipState(clockOut, clockOutRing, HudNames.State.Rest)
	look.place(clockOut, shiftSheet)
	scope:add(clockOut.Activated:Connect(function()
		state.send(WorkNames.Request.ClockOut)
	end))

	-- the line pill: words only, so its right inset matches its left
	local linePill, lineSheet, lineScale = shell(PILL.Line)
	local lineInset = lineSheet:FindFirstChildOfClass(PADDING_CLASS)
	if lineInset ~= nil then
		lineInset.PaddingRight = lineInset.PaddingLeft
	end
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
		goalWord.Visible = words ~= nil
		if words ~= nil then
			HudText.text(goalWord, words)
		end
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
		shiftScale.Scale, lineScale.Scale = s, s
		local top = state.rules.pillTop()
		shiftPill.Position = UDim2.new(0.5, 0, 0, top * s)
		linePill.Position = UDim2.new(0.5, 0, 0, (top + pillH + T.RowGap) * s)
	end
	scope:add(ui.rescaled:Connect(place))
	place()

	return pills
end

return WorkPills
