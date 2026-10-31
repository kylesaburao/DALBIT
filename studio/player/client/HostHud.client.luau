-- The HOST tablet's panel (phase 6c2; docs/detail-notes/6c/6c2-plan.md "The HostDesk hook" and "Slice 2 contract";
-- 6c-design.md decisions 14 and 32), on each client, for every player: shown while the player's State has host.open
-- (a player host on shift, at the tablet). One black-glass panel at the screen's centre, every word Config's
-- (Kit.Work.Client): the host chip's word and a CLOSE chip (it opens from the desk's tablet, not an edge disc), then
-- each pending party in arrival order: its name and its size (TABLE FOR 4), over its free tables as chips TableColumns
-- across (TABLE and its number where the server gives one, else the table's key; NO TABLE FREE when none is). A tap on
-- a table sends ("Assign", party, key): the party walks there itself. NO PARTIES WAITING when none is. CLOSE shuts it
-- at once and sends ("Close"); it stays shut until State's host.open has gone false.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the WORK server: the panel builds
-- itself when Config arrives.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.HostHud. Mirror of
-- studio/player/client/HostHud.client.luau in the project folder.
local folder = script.Parent
local HudText = require(folder:WaitForChild("HudText"))
local WorkView = require(folder:WaitForChild("WorkView"))
local WorkState = require(folder:WaitForChild("WorkState"))
local WorkUi = require(folder:WaitForChild("WorkUi"))

local T = WorkState.T
local send = WorkState.send

local started = false
local function start()
	if started or not WorkState.ready() then
		return
	end
	started = true
	local ui = WorkUi.new(T)
	local gui = ui.gui("DalbitHost")
	local chipH: number = T.ChipHeight
	local cols: number = T.TableColumns

	local panel = ui.panel(gui, "Host", "Centre")
	local head = ui.row(panel.header, chipH)
	local title = ui.label(head, ui.LEFT, "Primary", "")
	local cellW: number? = nil -- the table chips' width: TableSample's, or a wider key's once measured
	local measured: { [string]: boolean } = {}
	local dismissed = false
	local render: () -> ()

	-- a table key wider than the chips measured since: the chips widen to it, and the panel with them
	local function measure(words: { string })
		local fresh = {}
		for _, w in words do
			if not measured[w] then
				measured[w] = true
				table.insert(fresh, w)
			end
		end
		if #fresh == 0 then
			return
		end
		task.spawn(function()
			local w = ui.widest(fresh, "Chip")
			if cellW and w > cellW then
				cellW = w
				panel.setWidth(WorkView.panelWidth(w, cols, T))
				render()
			end
		end)
	end

	render = function()
		local view = WorkState.view()
		local host = WorkView.host(view and view.shift and view.host, T)
		if not (host and host.open) then
			dismissed = false
		end
		local shown = host ~= nil and host.open and not dismissed and cellW ~= nil
		panel.frame.Visible = shown
		if not shown then
			return
		end
		HudText.text(title, WorkView.chipWord(WorkState.chips(), view.shift.chip) or view.shift.chip)
		ui.clear(panel.body)
		if #host.parties == 0 then
			ui.note(panel.body, "Disabled", T.NoParties)
		end
		local words = {}
		for i, party in host.parties do
			if i > 1 then
				ui.rule(panel.body)
			end
			local r = ui.row(panel.body, T.LabelHeight)
			ui.label(r, ui.LEFT, "Primary", party.party)
			ui.label(r, ui.RIGHT, "Secondary", party.size or "")
			if #party.tables == 0 then
				ui.note(panel.body, "Disabled", T.NoTables)
			else
				local grid = ui.grid(panel.body, cellW :: number, cols)
				for _, t in party.tables do
					table.insert(words, t.word)
					local b, ring = ui.chip(nil, t.word, 0)
					ui.chipState(b, ring, "Rest")
					ui.place(b, grid)
					b.Activated:Connect(function()
						send("Assign", party.id, t.key)
					end)
				end
			end
		end
		measure(words)
		panel.fit()
	end

	task.spawn(function()
		cellW = ui.widest({ T.TableSample }, "Chip")
		panel.setWidth(WorkView.panelWidth(cellW :: number, cols, T))
		local close = ui.rightChip(head, T.Close, ui.widest({ T.Close }, "Chip"), "Rest")
		title.Size = UDim2.new(1, -close.Size.X.Offset - T.RowGap, 1, 0)
		close.Activated:Connect(function()
			dismissed = true
			panel.frame.Visible = false
			send("Close")
		end)
		render()
	end)

	WorkState.changed:Connect(function()
		render()
	end)
	render()
end

WorkState.configChanged:Connect(start)
start()
