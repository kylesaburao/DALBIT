--!strict
-- The HOST tablet's panel (6c-design.md decisions 14 and 32), on each client, for every player: shown while the player's
-- State has host.open (a player host on shift, at the tablet). One black-glass panel at the screen's centre, every word
-- WorkConfig.Client's: the host chip's word and a CLOSE chip (it opens from the desk's tablet, not an edge disc), then
-- each pending party in arrival order: its name and its size (TABLE FOR 4), over its free tables as chips TableColumns
-- across (TABLE and its number where the server gives one, else the table's key; NO TABLE FREE when none is). A tap on
-- a table sends (WorkNames.Request.Assign, party, key): the party walks there itself. NO PARTIES WAITING when none is.
-- CLOSE shuts it at once and sends (Close, Panel.Host); it stays shut until the State's host.open has gone false. While
-- it shows it holds the free mouse (HudModal.shared, under WorkClientNames.Gui.Host), so first person can click it.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the shift server.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.HostHud. Mirror of
-- studio/player/client/HostHud.client.luau in the project folder.
local WorkNames = require("../DalbitWork/WorkNames")
local Scope = require("../DalbitShared/Scope")
local HudModal = require("./HudModal")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")
local WorkView = require("./WorkView")

local state = WorkState.get()
local T, rules = state.T, state.rules
local scope = Scope.new()
local ui = WorkUi.new(T, scope)
local look = ui.look
local gui = ui.gui(WorkClientNames.Gui.Host)
local modal = HudModal.shared()
scope:add(function()
	modal.hold(WorkClientNames.Gui.Host, false)
end)
local ROLE, STATE = HudText.Role, HudNames.State
local chipH: number = T.ChipHeight
local cols: number = T.TableColumns

local panel = ui.panel(gui, WorkClientNames.Panel.Host, WorkClientNames.Side.Centre)
local head = look.row(panel.header, chipH)
local title = look.label(head, Enum.TextXAlignment.Left, ROLE.Primary, "")
local drawn = look.box(panel.body, look.rowGap) -- the parties, emptied on each draw
local cellW: number? = nil -- the table chips' width: TableSample's, or a wider key's once measured
local measured: { [string]: boolean } = {}
local dismissed = false
local render: () -> ()

-- a table word wider than the chips measured so far: the chips widen to it, and the panel with them
local function measure(words: { string })
	local fresh: { string } = {}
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
		local w = ui.widest(fresh)
		local cell = cellW
		if cell ~= nil and w > cell then
			cellW = w
			panel.setWidth(rules.panelWidth(w, cols))
			render()
		end
	end)
end

local function drawParty(party: WorkView.Party, cell: number, words: { string })
	local r = look.row(drawn, look.labelH)
	look.label(r, Enum.TextXAlignment.Left, ROLE.Primary, party.party)
	look.label(r, Enum.TextXAlignment.Right, ROLE.Secondary, party.size or "")
	if #party.tables == 0 then
		look.note(drawn, ROLE.Disabled, T.NoTables)
		return
	end
	local grid = ui.grid(drawn, cell, cols)
	for _, t in party.tables do
		table.insert(words, t.word)
		local b, ring = look.chip(nil, t.word, 0)
		ui.chipState(b, ring, STATE.Rest)
		look.place(b, grid)
		look.connect(
			drawn,
			b.Activated:Connect(function()
				state.send(WorkNames.Request.Assign, party.id, t.key)
			end)
		)
	end
end

render = function()
	local view = state.view()
	local host = if view ~= nil and view.shift ~= nil then rules.host(view.host) else nil
	if host == nil or not host.open then
		dismissed = false
	end
	local cell = cellW
	panel.frame.Visible = host ~= nil and host.open and not dismissed and cell ~= nil
	modal.hold(WorkClientNames.Gui.Host, panel.frame.Visible)
	if not panel.frame.Visible or host == nil or view == nil or view.shift == nil or cell == nil then
		return
	end
	HudText.text(title, rules.chipWord(view.shift.chip) or view.shift.chip)
	look.clear(drawn)
	if #host.parties == 0 then
		look.note(drawn, ROLE.Disabled, T.NoParties)
	end
	local words: { string } = {}
	for i, party in host.parties do
		if i > 1 then
			look.rule(drawn)
		end
		drawParty(party, cell, words)
	end
	measure(words)
	panel.fit()
end

task.spawn(function()
	local cell = ui.widest({ T.TableSample })
	cellW = cell
	panel.setWidth(rules.panelWidth(cell, cols))
	local close = look.rightChip(head, T.Close, ui.widest({ T.Close }), HudText.RingRole.Rest)
	title.Size = UDim2.new(1, -close.Size.X.Offset - T.RowGap, 1, 0)
	scope:add(close.Activated:Connect(function()
		dismissed = true
		panel.frame.Visible = false
		modal.hold(WorkClientNames.Gui.Host, false)
		state.send(WorkNames.Request.Close, WorkNames.Panel.Host)
	end))
	render()
end)

scope:add(state.changed:Connect(render))
render()
