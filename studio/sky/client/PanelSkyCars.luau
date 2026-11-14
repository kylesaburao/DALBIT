--!strict
-- The STAFF panel's SKY CARS category (brief 69 items 27, 47 and 48; the accepted boards
-- docs/ui-spec/player-sky-car/Staff.dc.html, sky-car-69-boards 78423e104): staff send any player's car away. Its pane
-- holds the SKY CARS group: one row per player's car out (the pilot's name in its own case, the car's plate Tag, the riders
-- aboard of the car's seats and, under them, the action: SEND AWAY, NO and YES while it asks, or SENT), or NO CARS OUT.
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
local N = require("./SkyNames")
local PanelControls = require("./PanelControls")
local PanelUi = require("./PanelUi")
local Kit = require("../DalbitShared/Kit")
local SkyCarNames = require("../DalbitSkyCar/SkyCarNames")
local SkyCarPilotNames = require("../DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRemote = require("../DalbitSkyCar/SkyCarPilotRemote")
local SkyCarStaffFlow = require("../DalbitSkyCar/SkyCarStaffFlow")

local PanelSkyCars = {}

local SCREEN = Kit.SkyCar.Screen
local WORDS = SCREEN.Words
local Phase, Press = SkyCarStaffFlow.Phase, SkyCarStaffFlow.Press
local VERB = SkyCarPilotNames.Verb
local TICK = 1 -- seconds between the clock's ticks while a row is pending or held
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local REMOTE_EVENT = "RemoteEvent"

-- a clear frame in `parent`
local function frame(ui: PanelUi.Ui, parent: Instance, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.Size = size
	f.LayoutOrder = ui.nextOrder()
	f.Parent = parent
	return f
end

-- one car's row: its name, plate and riders on a line, its action(s) under them
local function carRow(ui: PanelUi.Ui, holder: Frame, row: SkyCarStaffFlow.ShowRow, press: (SkyCarStaffFlow.Press) -> ())
	local v = ui.values
	local box = PanelControls.group(ui, holder)
	local line = frame(ui, box, UDim2.new(1, 0, 0, v.LabelHeight))
	local ridersW = ui.width(row.riders)
	local riders = ui.label(line, row.riders, UDim2.new(0, ridersW, 1, 0), N.Role.Secondary)
	riders.AnchorPoint = Vector2.new(1, 0)
	riders.Position = UDim2.fromScale(1, 0)
	riders.TextXAlignment = Enum.TextXAlignment.Right
	local tag = ui.hudChips.tag(line, row.plate)
	tag.root.AnchorPoint = Vector2.new(1, 0.5)
	tag.root.Position = UDim2.new(1, -(ridersW + v.RowGap), 0.5, 0)
	local tagW = ui.width(row.plate) + 2 * v.ChipPaddingX
	local nameRoom = UDim2.new(1, -(ridersW + tagW + 2 * v.RowGap), 1, 0)
	local name = ui.label(line, row.pilot, nameRoom, N.Role.Primary, ui.hud.Keep.Typed)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	if row.phase == Phase.Confirm then
		-- NO | YES: NO is chosen first (the SKIP DJ pattern); YES is the commit
		local labels = { row.no, row.yes }
		local chips = PanelControls.chips(ui, box, labels, PanelControls.Kind.Setting, function(index: number)
			press(if index == 1 then Press.No else Press.Yes)
		end)
		for i, chip in chips do
			PanelControls.setting(ui, chip, i == 1)
		end
		return
	end
	local chips = PanelControls.chips(ui, box, { row.action }, PanelControls.Kind.Action, function()
		press(Press.Send)
	end, { { WORDS.SendAway, WORDS.Sent } })
	PanelControls.action(ui, chips[1], row.phase ~= Phase.Rest)
end

function PanelSkyCars.new(ui: PanelUi.Ui, page: Frame, root: Instance, refresh: () -> ()): PanelUi.Section
	local flow = SkyCarStaffFlow.new({
		words = WORDS,
		seats = Kit.SkyCar.Seats,
		hold = SCREEN.ResultHold,
		pending = Kit.SkyCar.Hud.PendingMax,
	})
	local remote: SkyCarPilotRemote.Client? = nil -- once the pilot remote is there
	local isOpen = false
	local group = PanelControls.group(ui, page)
	-- the header: SKY CARS at the left, the count (3 OUT, or SEND AWAY? while a row asks) at the right edge
	local head = frame(ui, group, UDim2.new(1, 0, 0, ui.values.LabelHeight))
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
	list.Padding = UDim.new(0, ui.values.SectionGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder
	holder.Parent = group
	local drawn = "" -- what the group shows now
	local clock: thread? = nil
	local changed: () -> () = function() end

	local drawing = false -- building the rows yields (text measures): a change meanwhile draws once more after
	local again = false
	local function build()
		local show = SkyCarStaffFlow.show(flow)
		ui.hud.text(count, show.count)
		local key = show.count
		for _, r in show.rows do
			key ..= string.format("|%d,%s,%s,%s", r.car, r.phase, r.action, r.riders)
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
			local none = ui.label(holder, WORDS.NoCarsOut, UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Secondary)
			none.TextXAlignment = Enum.TextXAlignment.Left
			none.LayoutOrder = ui.nextOrder()
			return
		end
		for _, row in show.rows do
			carRow(ui, holder, row, function(press: SkyCarStaffFlow.Press)
				local car = SkyCarStaffFlow.press(flow, press, row.car, workspace:GetServerTimeNow())
				if car ~= nil then
					if remote ~= nil then
						remote.sendAway(car)
					end
				end
				changed()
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
