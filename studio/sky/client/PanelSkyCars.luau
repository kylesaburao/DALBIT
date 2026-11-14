--!strict
-- The STAFF panel's SKY CARS category (brief 69 items 27, 47 and 48; the accepted boards
-- docs/ui-spec/player-sky-car/Staff.dc.html, sky-car-69-boards 78423e104): staff send any player's car away. Its pane
-- holds the SKY CARS group: one row per player's car out (the pilot's name in its own case, the car's plate Tag, the riders
-- aboard of the car's seats and the action: SEND AWAY, NO and YES while it asks, or SENT), or NO CARS OUT. SkyCarRowLayout
-- puts a row on one line on a desktop and stacked (the action across the full width under the line) in the panel's phone
-- mode (ui.phone, redrawn when it changes), as the boards draw them. YES carries the Danger role's ring; a row sending
-- pulses its button's outline (ui.pending, REDUCE MOTION as the panel reads it) until the car is gone from the Rows.
-- The states are SkyCarStaffFlow's (a pure machine, tested): staff send another player's car away, so SEND AWAY asks first
-- and the rail's state reads SEND AWAY? while a row asks; the rail's state is otherwise the count out (3 OUT). The rows
-- come from the server's Rows reply (SkyCarPilotRemote), asked when the category opens and answered after a send; the
-- group is drawn anew only when what it shows changes.
--   PanelSkyCars.new(ui, page, root, refresh) -> PanelUi.Section   refresh: the panel's, called when the rail's state changes
--     ui: PanelUi's kit; page: the category's page in the pane; root: ReplicatedStorage, where the sky car's folder
--     (SkyCarNames.Folder.SkyCar) and its pilot RemoteEvent (SkyCarPilotNames.Remote) are waited for on a thread of its own
--     (ui.spawn), so the panel never waits on them; its connections and its one-second clock are in ui.scope
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelSkyCars. Mirror of studio/sky/client/PanelSkyCars.luau in the project
-- folder.
local GuiService = game:GetService("GuiService")

local HudNames = require("../DalbitPlayer/HudNames")
local N = require("./SkyNames")
local PanelControls = require("./PanelControls")
local PanelUi = require("./PanelUi")
local Kit = require("../DalbitShared/Kit")
local SkyCarNames = require("../DalbitSkyCar/SkyCarNames")
local SkyCarPilotNames = require("../DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRemote = require("../DalbitSkyCar/SkyCarPilotRemote")
local SkyCarStaffFlow = require("../DalbitSkyCar/SkyCarStaffFlow")
local SkyCarRowLayout = require("./SkyCarRowLayout")
local PendingRules = require("./PendingRules")

local PanelSkyCars = {}

local SCREEN = Kit.SkyCar.Screen
local STAFF = SCREEN.Staff
local WORDS = SCREEN.Words
local Phase, Press = SkyCarStaffFlow.Phase, SkyCarStaffFlow.Press
local VERB = SkyCarPilotNames.Verb
local TICK = 1 -- seconds between the clock's ticks while a row is pending or held
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local REMOTE_EVENT = "RemoteEvent"
local HALF = 0.5
local SLOT_FORMAT = "SkyCar%d" -- a car's pending slot: one per car, steady while its row is drawn again

-- a clear frame in `parent`
local function frame(ui: PanelUi.Ui, parent: Instance, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.Size = size
	f.LayoutOrder = ui.nextOrder()
	f.Parent = parent
	return f
end

-- a label of `text` placed in `box` (a SkyCarRowLayout rect) under `line`, aligned `align`
local function placeLabel(
	ui: PanelUi.Ui,
	line: Frame,
	text: string,
	box: SkyCarRowLayout.Rect,
	role: string,
	align: Enum.TextXAlignment,
	keep: string?
): TextLabel
	local l = ui.label(line, text, UDim2.fromOffset(box.w, box.h), role, keep)
	l.Position = UDim2.fromOffset(box.x, box.y)
	l.TextXAlignment = align
	return l
end

-- a ringed chip (the Secondary look: glass face, the rest ring and words; `role` for another) in `parent`, filling `box`
local function placeChip(
	ui: PanelUi.Ui,
	parent: Frame,
	text: string,
	box: SkyCarRowLayout.Rect,
	onPress: () -> (),
	role: HudNames.ButtonRole?
): PanelUi.Chip
	local chip = ui.hudChips.chip(parent, {
		text = text,
		kind = ui.names.ChipKind.Chip,
		role = role,
		maxWidth = box.w,
		onActivated = onPress,
	})
	chip.root.AutomaticSize = Enum.AutomaticSize.None
	chip.root.Size = UDim2.fromOffset(box.w, box.h)
	chip.root.Position = UDim2.fromOffset(box.x, box.y)
	return chip
end

-- one car's row in the boxes SkyCarRowLayout gives it: its name, plate and riders, its action(s) (on the line, or under it
-- where the pane is narrow); while it asks, YES carries the danger ring; while it sends, its button's outline pulses
local function carRow(
	ui: PanelUi.Ui,
	holder: Frame,
	row: SkyCarStaffFlow.ShowRow,
	m: SkyCarRowLayout.Measure,
	press: (SkyCarStaffFlow.Press) -> (),
	pending: (PanelUi.Chip) -> ()
)
	local asking = row.phase == Phase.Confirm
	local box = SkyCarRowLayout.compute(m, asking)
	local line = frame(ui, holder, UDim2.new(1, 0, 0, box.height))
	-- the pilot's name at the Chip size (the boards' 14 px), in its own case
	local name: TextLabel = ui.hud.new(
		N.Class.TextLabel,
		line,
		{ text = row.pilot, size = N.Size.Chip, role = N.Role.Primary, keep = ui.hud.Keep.Typed }
	)
	name.Size = UDim2.fromOffset(box.name.w, box.name.h)
	name.Position = UDim2.fromOffset(box.name.x, box.name.y)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	placeLabel(ui, line, row.riders, box.riders, N.Role.Secondary, Enum.TextXAlignment.Right, nil)
	-- the plate in full Led with its ring (VIP, STAFF)
	local tag = ui.hudChips.tag(line, row.plate, { role = N.Role.Primary })
	tag.root.AnchorPoint = Vector2.new(1, 0.5)
	tag.root.Position = UDim2.fromOffset(box.plate.x + box.plate.w, box.plate.y + box.plate.h * HALF)
	if asking then
		-- NO | YES: NO is the focus (the SKIP DJ pattern, B is NO); YES, the commit, is the danger role's
		local halves = box.pair :: { SkyCarRowLayout.Rect }
		local no = placeChip(ui, line, row.no, halves[1], function()
			press(Press.No)
		end, nil)
		GuiService.SelectedObject = no.root
		placeChip(ui, line, row.yes, halves[2], function()
			press(Press.Yes)
		end, ui.names.ButtonRole.Danger)
		return
	end
	local at = box.action :: SkyCarRowLayout.Rect
	if row.phase == Phase.Sent then
		-- SENT: plain META words where the button stood, no button
		placeLabel(
			ui,
			line,
			row.action,
			{ x = at.x, y = box.riders.y, w = at.w, h = box.riders.h },
			N.Role.Secondary,
			Enum.TextXAlignment.Right,
			nil
		)
		return
	end
	local action = placeChip(ui, line, row.action, at, function()
		press(Press.Send)
	end, nil)
	if row.phase == Phase.Sending then
		pending(action)
	end
end

function PanelSkyCars.new(ui: PanelUi.Ui, page: Frame, root: Instance, refresh: () -> ()): PanelUi.Section
	local flow = SkyCarStaffFlow.new({
		words = WORDS,
		seats = Kit.SkyCar.Seats,
		hold = SCREEN.ResultHold,
		pending = Kit.SkyCar.Hud.PendingMax,
		guard = Kit.Display.ConfirmGuard,
	})
	local remote: SkyCarPilotRemote.Client? = nil -- once the pilot remote is there
	local isOpen = false
	local group = PanelControls.group(ui, page)
	-- the header: SKY CARS at the left, the count (3 OUT, or SEND AWAY? while a row asks) at the right edge
	local head = frame(ui, group, UDim2.new(1, 0, 0, STAFF.LineHeight))
	local title = ui.label(head, WORDS.SkyCars, UDim2.fromScale(0.5, 1), N.Role.Primary)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local count = ui.label(head, "", UDim2.fromScale(0.5, 1), N.Role.Secondary)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.fromScale(1, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = CLEAR
	holder.Size = UDim2.fromScale(1, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = ui.nextOrder()
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, ui.values.RowGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder
	-- SectionGap under the header: the group's RowGap and this padding
	local under = Instance.new("UIPadding")
	under.PaddingTop = UDim.new(0, ui.values.SectionGap - ui.values.RowGap)
	under.Parent = holder
	holder.Parent = group
	local drawn = "" -- what the group shows now
	local clock: thread? = nil
	local changed: () -> () = function() end

	-- the section's measures for SkyCarRowLayout: phone mode and the boards' fixed columns, in the pane's content width
	local function measure(): SkyCarRowLayout.Measure
		local v = ui.values
		return {
			phone = ui.phone(),
			width = ui.paneW,
			plate = STAFF.PlateWidth,
			riders = STAFF.RidersWidth,
			action = Kit.Display.RowActionWidth,
			gap = v.SectionGap,
			tight = v.RowGap,
			chip = v.ChipHeight,
			line = STAFF.LineHeight,
		}
	end

	local drawing = false -- building the rows yields (text measures): a change meanwhile draws once more after
	local again = false
	local function build()
		local show = SkyCarStaffFlow.show(flow)
		ui.hud.text(count, show.count)
		local key = show.count .. tostring(ui.phone())
		for _, r in show.rows do
			key ..= string.format("|%d,%s,%s,%s,%s,%s", r.car, r.phase, r.action, r.riders, r.pilot, r.plate)
		end
		if key == drawn then
			return
		end
		drawn = key
		for _, child in holder:GetChildren() do
			if child ~= list then
				child:Destroy()
			end
		end
		if show.empty then
			local none = ui.label(holder, WORDS.NoCarsOut, UDim2.new(1, 0, 0, ui.values.ChipHeight), N.Role.Secondary)
			none.TextXAlignment = Enum.TextXAlignment.Left
			none.LayoutOrder = ui.nextOrder()
			return
		end
		local m = measure()
		for _, row in show.rows do
			local function phaseOf(): string
				for _, e in flow.entries do
					if e.row.car == row.car then
						return PendingRules.token(e.phase)
					end
				end
				return PendingRules.token(nil)
			end
			carRow(ui, holder, row, m, function(press: SkyCarStaffFlow.Press)
				local car = SkyCarStaffFlow.press(flow, press, row.car, workspace:GetServerTimeNow())
				if car ~= nil then
					if remote ~= nil then
						remote.sendAway(car)
					end
				end
				changed()
			end, function(chip: PanelUi.Chip)
				-- the car's Sending ends when the server's Rows say it is gone (or the send was refused)
				ui.pending.chip(string.format(SLOT_FORMAT, row.car), chip, phaseOf)
			end)
		end
	end
	local function draw()
		if drawing then
			again = true
			return
		end
		drawing = true
		repeat
			again = false
			build()
		until not again
		drawing = false
		refresh()
	end

	-- whether a row is pending or held, which a one-second clock then ends
	local function waiting(): boolean
		for _, e in flow.entries do
			if e.endsAt > 0 then
				return true
			end
		end
		return false
	end
	local function tick()
		if clock ~= nil then
			task.cancel(clock)
		end
		clock = task.delay(TICK, function()
			clock = nil
			SkyCarStaffFlow.tick(flow, workspace:GetServerTimeNow())
			changed()
		end)
	end
	changed = function()
		draw()
		if waiting() then
			tick()
		end
	end
	ui.onPhone(function()
		changed()
	end)
	ui.scope:add(function()
		if clock ~= nil then
			task.cancel(clock)
		end
	end)
	-- the pilot remote's replies, once it is there
	local function attach(event: RemoteEvent)
		local client = SkyCarPilotRemote.connect(event)
		remote = client
		ui.scope:add(client.onRows(function(rows: { SkyCarPilotRemote.Row })
			SkyCarStaffFlow.rows(flow, rows, workspace:GetServerTimeNow())
			changed()
		end))
		ui.scope:add(client.onFailed(function(failed: SkyCarPilotRemote.Failed)
			if failed.what ~= VERB.SendAway then
				return
			end
			SkyCarStaffFlow.failed(flow, workspace:GetServerTimeNow())
			changed()
			-- the list is asked for again, so it shows what is out
			client.askRows()
		end))
		if isOpen then
			client.askRows()
		end
	end
	ui.spawn(function()
		local event = root:WaitForChild(SkyCarNames.Folder.SkyCar):WaitForChild(SkyCarPilotNames.Remote)
		if event:IsA(REMOTE_EVENT) then
			attach(event :: RemoteEvent)
		end
	end)
	draw()
	return {
		refresh = function() end,
		rail = function(): string
			local show = SkyCarStaffFlow.show(flow)
			return if show.empty then "" else show.count
		end,
		opened = function()
			isOpen = true
			if remote ~= nil then
				remote.askRows()
			end
		end,
	}
end

return table.freeze(PanelSkyCars)
