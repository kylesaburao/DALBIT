--!strict
-- TopStack: the HUD's two vertical stacks, so no row draws over another of its own column (the Left column's cards keep
-- left of the screen's centre column, LeftStackRules; a wide card under a short chat window can still meet a wide top pill): the Top column of status pills centred at
-- the top of the screen (the ON SHIFT pill, the FIRST NIGHT row, and under them the passing work line) and the Left column of
-- cards with buttons at the left edge under the hall chat window (the DJ line's cards; brief 61 item 149). A HUD claims a
-- slot with its row; the row's top is worked out by TopStackRules in its slot's column (the controls from the shown controls
-- above them, so a passing message never moves one; the messages under the controls). The Top column is one block, which
-- TopStack claims in HudToastStack.shared() (HudToastStack.Name.Status: as wide as the widest shown row, as tall as the rows
-- stacked, the lowest of the top stack: it stands at TopStackRules.firstTop under the band the staff banner, the pilot's pill
-- and the MOON toast take, and below them only when they need more; it never overlaps them); its rows
-- stand from the box the stack gives it, and wait hidden in their holders while the stack has no room for it. The tops are re-worked when any claimed row's
-- Visible or AbsoluteSize changes, or the chat's boxes or the window's Enabled do, or GuiService's TopbarInset does, and once
-- CHAT_SETTLE_SECONDS after the client starts (the chat lays itself out after the HUD). The Top column starts at
-- the block's box; the Left column at LeftStackRules.firstTop under the chat, whose box is LeftStackRules.chatBox of
-- TextChatService's ChatWindowConfiguration (the message list) and ChatInputBarConfiguration (the input bar), each's
-- AbsolutePosition and AbsoluteSize made relative to the row's GUI as EdgeBox.read does, and StarterGui's ChatActive core
-- value (pcall: unread keeps the box). With no box (a missing, disabled or unsized configuration, chat collapsed) the cards
-- stand ScreenMargin under the topbar's inset; there is no fallback box. TopStack
-- writes only the row's Position Y (X scale and offset stay as the HUD set them), sets the row's AnchorPoint Y to 0 and,
-- while the stack is hidden, holds the row in its holder. The stacks hide while TopStackRules.hidden says: while a client holds
-- them hidden (TopStack.hide: the MOON panel) or while the hall DJ panel is open (the LocalPlayer's attribute
-- Kit.Display.EdgeOpenAttribute names Kit.Display.EdgeDecks, watched here; brief 61 item 155) or while a panel covers the rail
-- on a phone (Kit.Display.EdgeCoverAttribute, watched here: the DJ LINE panel), the causes apart, so one ending leaves the
-- others' hide in place.
--   TopStack.Slot                       TopStackRules.Slot
--   TopStack.claim(slot, row) -> release   put row in the slot; release ends the claim and its connections. A second
--                                       claim on a slot replaces the first (warned); an unknown slot warns and claims nothing.
--   TopStack.hide(held)                 a client holds every claimed row hidden (true) or lets go (false), as while the MOON
--                                       panel is open over the top of the screen (brief 61 item 135). A row's Visible stays its
--                                       HUD's: a hidden row waits in a hidden holder frame (HOLDER) beside it in its
--                                       parent, as large as the parent, and goes back to the parent when shown, so
--                                       whatever its HUD set its Visible to meanwhile shows then. A row claimed while
--                                       hidden waits there too.
-- Its registry of claims, the hide's hold and whether the rows are hidden, and its watches on the chat window, the chat's input
-- bar and the open edge panel are this module's own state, one per client.
-- Values: Kit.Display through HudLook. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStack.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Scope = require("../DalbitShared/Scope")
local HudLook = require("./HudLook")
local HudToastStack = require("./HudToastStack")
local HudToastStackHost = require("./HudToastStackHost")
local HudViewport = require("./HudViewport")
local LeftStackRules = require("./LeftStackRules")
local SettingsRules = require("./SettingsRules")
local TopStackRules = require("./TopStackRules")

local WARN = "TopStack: "
local HEIGHT_PROPERTY = "AbsoluteSize"
local VISIBLE_PROPERTY = "Visible"
-- the chat configurations' properties that move the Left column
local CHAT_PROPERTIES = table.freeze({ "AbsolutePosition", "AbsoluteSize", "Enabled" })
local TOPBAR_PROPERTY = "TopbarInset" -- GuiService's: the topbar's box, which moves the chat with it
local CHAT_ACTIVE = "ChatActive" -- StarterGui's core value: false while chat is collapsed
-- seconds after the client starts to read the chat's boxes once more: the chat lays itself out after the HUD, and no signal
-- of ours is sure to fire when it does
local CHAT_SETTLE_SECONDS = 2
local HOLDER = "TopStackHidden" -- the hidden frame a row waits in while the stack is hidden

-- a claimed row, and while the stack is hidden the holder it waits in and the parent it goes back to
type Claim = { row: GuiObject, connections: { RBXScriptConnection }, holder: Frame?, home: Instance? }

local TopStack = {}
TopStack.Slot = TopStackRules.Slot

local claims: { [string]: Claim } = {}
local held = false -- a client holds the stacks hidden (TopStack.hide)
local hidden = false -- the rows wait in their holders (TopStackRules.hidden)
local player = Players.LocalPlayer
local EDGE_OPEN = HudLook.text(HudLook.Name.EdgeOpenAttribute) -- the LocalPlayer attribute naming the open edge panel
local EDGE_DECKS = HudLook.text(HudLook.Name.EdgeDecks) -- the hall DJ panel's name there
local EDGE_COVER = HudLook.text(HudLook.Name.EdgeCoverAttribute) -- the LocalPlayer attribute naming the disc a cover keeps
local chatWatched: ChatWindowConfiguration? = nil -- the chat window whose changes restack
local chatConnections: { RBXScriptConnection } = {} -- its watch, ended when it leaves TextChatService
local barWatched: ChatInputBarConfiguration? = nil -- the chat's input bar whose changes restack
local barConnections: { RBXScriptConnection } = {} -- its watch, ended when it leaves TextChatService

local function spacing(): TopStackRules.Spacing
	local N = HudLook.Name
	return {
		ScreenMargin = HudLook.number(N.ScreenMargin),
		ChipHeight = HudLook.number(N.ChipHeight),
		RowGap = HudLook.number(N.RowGap),
	}
end

local statusClaim = HudToastStack.shared().claim(HudToastStack.Name.Status, { w = 0, h = 0 })
local statusBox: HudToastStack.Rect? = nil -- the stack's box for the Top column's block; nil: hidden or no room
local statusWanted = false -- the Top column has rows to show, so a nil box means no room

local function hudScale(): number
	local N = HudLook.Name
	local ref = HudLook.number(N.ReferenceHeight)
	return SettingsRules.scale(HudViewport.height(ref), {
		ReferenceHeight = ref,
		MinScale = HudLook.number(N.MinScale),
		MaxScale = HudLook.number(N.MaxScale),
		ScreenMargin = HudLook.number(N.ScreenMargin),
		ButtonGap = HudLook.number(N.ButtonGap),
	})
end

local function leftSpacing(): LeftStackRules.Spacing
	local N = HudLook.Name
	return {
		ScreenMargin = HudLook.number(N.ScreenMargin),
		RowGap = HudLook.number(N.RowGap),
		ButtonSize = HudLook.number(N.ButtonSize),
		ButtonGap = HudLook.number(N.ButtonGap),
	}
end

-- a chat configuration's box in px from `origin` (a GUI's AbsolutePosition)
local function boxOf(p: Vector2, size: Vector2, origin: Vector2): LeftStackRules.Box
	return { x = p.X - origin.X, y = p.Y - origin.Y, w = size.X, h = size.Y }
end

-- StarterGui's ChatActive: false while chat is collapsed; nil when it can't be read (the core value not registered yet)
local function chatActive(): boolean?
	local ok, active = pcall(StarterGui.GetCore, StarterGui, CHAT_ACTIVE)
	if ok and type(active) == "boolean" then
		return active
	end
	return nil
end

-- the chat's box in px from `origin` (LeftStackRules.chatBox of the window and its input bar); nil with no chat to clear
local function chatBox(origin: Vector2): LeftStackRules.Box?
	local window, bar = chatWatched, barWatched
	return LeftStackRules.chatBox(
		if window ~= nil then boxOf(window.AbsolutePosition, window.AbsoluteSize, origin) else nil,
		if bar ~= nil then boxOf(bar.AbsolutePosition, bar.AbsoluteSize, origin) else nil,
		window ~= nil and window.Enabled,
		chatActive()
	)
end

-- a column's origin: the AbsolutePosition of the GUI holding its first claimed row (zero with none)
local function originOf(column: string): Vector2
	local columns: { [string]: string } = TopStackRules.ColumnOf
	for slot, claim in claims do
		local home = if claim.home ~= nil then claim.home else claim.row.Parent
		if columns[slot] == column and home ~= nil and home:IsA("GuiBase2d") then
			return home.AbsolutePosition
		end
	end
	return Vector2.zero
end

-- the Left column's first top in its origin's GUI
local function leftFirst(s: number): number
	return LeftStackRules.firstTop(chatBox(originOf(TopStackRules.Column.Left)), leftSpacing(), s)
end

-- the row into a hidden holder beside it in its parent (nothing while it has no parent: its HUD hasn't placed it)
local function tuck(claim: Claim)
	local home = claim.row.Parent
	if claim.holder ~= nil or home == nil then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = HOLDER
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromScale(1, 1)
	holder.Visible = false
	holder.Parent = home
	claim.row.Parent = holder
	claim.holder, claim.home = holder, home
end

-- the row back in its parent from its holder (a row its HUD destroyed meanwhile went with it)
local function untuck(claim: Claim)
	local holder, home = claim.holder, claim.home
	claim.holder, claim.home = nil, nil
	if holder == nil then
		return
	end
	if claim.row.Parent == holder and home ~= nil and home.Parent ~= nil then
		claim.row.Parent = home
	end
	holder:Destroy()
end

-- whether a claim's row waits in its holder: while the stacks are hidden, and for a Top row while the status block has no room
local function tucked(slot: string): boolean
	local columns: { [string]: string } = TopStackRules.ColumnOf
	return hidden or (columns[slot] == TopStackRules.Column.Top and statusWanted and statusBox == nil)
end

-- the rows into their holders or back, as `tucked` says now
local function hold()
	for slot, claim in claims do
		if tucked(slot) then
			tuck(claim)
		else
			untuck(claim)
		end
	end
end

local function restack()
	local s = hudScale()
	local rows: { [string]: TopStackRules.Row } = {}
	for slot, claim in claims do
		local size = claim.row.AbsoluteSize
		rows[slot] = { visible = claim.row.Visible, width = size.X, height = size.Y }
	end
	local gap = TopStackRules.gap(spacing(), s)
	-- the Top column's block in the stack: its rows stand from the box it gets
	local block = if hidden then nil else TopStackRules.block(rows, gap)
	statusWanted = block ~= nil
	if block ~= nil then
		statusClaim.show({ w = block.w, h = block.h })
	else
		statusClaim.hide()
	end
	local C = TopStackRules.Column
	local box = statusBox
	local firsts = { [C.Left] = leftFirst(s) }
	if box ~= nil then
		firsts[C.Top] = box.y - originOf(C.Top).Y
	end
	local tops = TopStackRules.tops(rows, firsts, gap)
	for slot, top in tops do
		local row = (claims[slot] :: Claim).row
		local p = row.Position
		if p.Y.Scale ~= 0 or p.Y.Offset ~= top then
			row.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, top)
		end
	end
	hold()
end

-- the stacks hidden or shown, as TopStackRules.hidden says now
local function apply()
	local on = TopStackRules.hidden(held, player:GetAttribute(EDGE_OPEN), EDGE_DECKS, player:GetAttribute(EDGE_COVER))
	if on == hidden then
		return
	end
	hidden = on
	restack()
end

function TopStack.hide(on: boolean)
	held = on
	apply()
end

local function release(slot: string, claim: Claim)
	untuck(claim)
	for _, c in claim.connections do
		c:Disconnect()
	end
	if claims[slot] == claim then
		claims[slot] = nil
		restack()
	end
end

function TopStack.claim(slot: string, row: GuiObject): () -> ()
	if table.find(TopStackRules.Order, slot) == nil then
		warn(WARN .. "unknown slot " .. tostring(slot) .. ": the row is not stacked")
		return function() end
	end
	local old = claims[slot]
	if old ~= nil then
		warn(WARN .. "slot " .. slot .. " was claimed twice: the first claim is replaced")
		release(slot, old)
	end
	row.AnchorPoint = Vector2.new(row.AnchorPoint.X, 0)
	local claim: Claim = { row = row, connections = {} }
	table.insert(claim.connections, row:GetPropertyChangedSignal(VISIBLE_PROPERTY):Connect(restack))
	table.insert(claim.connections, row:GetPropertyChangedSignal(HEIGHT_PROPERTY):Connect(restack))
	claims[slot] = claim
	restack()
	return function()
		release(slot, claim)
	end
end

-- the chat window's and input bar's moves and resizes (MixPanelChat resizes the window while the DJ panel is open) restack the
-- Left column
local function watchChat(child: Instance)
	local connections: { RBXScriptConnection }
	if chatWatched == nil and child:IsA("ChatWindowConfiguration") then
		chatWatched, connections = child, chatConnections
	elseif barWatched == nil and child:IsA("ChatInputBarConfiguration") then
		barWatched, connections = child, barConnections
	else
		return
	end
	for _, property in CHAT_PROPERTIES do
		table.insert(connections, child:GetPropertyChangedSignal(property):Connect(restack))
	end
	restack()
end

-- a watched configuration gone: its watch ends, and the Left column stands under the topbar until another comes
local function unwatchChat(child: Instance)
	local connections: { RBXScriptConnection }
	if child == chatWatched then
		connections, chatConnections, chatWatched = chatConnections, {}, nil
	elseif child == barWatched then
		connections, barConnections, barWatched = barConnections, {}, nil
	else
		return
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	restack()
end

for _, child in TextChatService:GetChildren() do
	watchChat(child)
end
-- TextChatService's own signals, in a scope for the client's lifetime (TopStack is one per client and never ends)
local serviceScope = Scope.new()
serviceScope:add(TextChatService.ChildAdded:Connect(watchChat))
serviceScope:add(TextChatService.ChildRemoved:Connect(unwatchChat))
serviceScope:add(GuiService:GetPropertyChangedSignal(TOPBAR_PROPERTY):Connect(restack))
local settled = false -- the settle read has run
local settle = task.delay(CHAT_SETTLE_SECONDS, function()
	settled = true
	restack()
end)
serviceScope:add(function()
	if not settled then
		task.cancel(settle)
	end
end)
-- the status block's box from the stack: the Top rows stand from it, or wait hidden while it has none
serviceScope:add(statusClaim.onBox(function(box: HudToastStack.Rect?)
	statusBox = box
	restack()
end))
HudToastStackHost.start()
-- the open edge panel: the hall DJ panel's opening hides the stacks, its closing shows them unless a client holds them
serviceScope:add(player:GetAttributeChangedSignal(EDGE_OPEN):Connect(apply))
serviceScope:add(player:GetAttributeChangedSignal(EDGE_COVER):Connect(apply))
apply()

return table.freeze(TopStack)
