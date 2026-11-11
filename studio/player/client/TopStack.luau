--!strict
-- TopStack: the one vertical stack of the HUD rows centred at the top of the screen (the ON SHIFT pill, the FIRST NIGHT
-- row, the DJ line's cards, and under them the passing work line), so none draws over another. A HUD claims a slot with its
-- row; the row's top is worked out by TopStackRules (the controls from the shown controls above them, so a passing message
-- never moves one; the messages under the controls) and re-worked when any claimed row's Visible or AbsoluteSize
-- changes. TopStack writes only the row's Position Y (X scale and offset stay as the HUD set them), sets the row's
-- AnchorPoint Y to 0 and, while the stack is hidden, holds the row in its holder (TopStack.hide).
--   TopStack.Slot                       TopStackRules.Slot
--   TopStack.claim(slot, row) -> release   put row in the slot; release ends the claim and its connections. A second
--                                       claim on a slot replaces the first (warned); an unknown slot warns and claims nothing.
--   TopStack.hide(hidden)               every claimed row hidden (true) or shown again (false), as while the MOON panel is
--                                       open over the top of the screen (brief 61 item 135). A row's Visible stays its
--                                       HUD's: a hidden row waits in a hidden holder frame (HOLDER) beside it in its
--                                       parent, as large as the parent, and goes back to the parent when shown, so
--                                       whatever its HUD set its Visible to meanwhile shows then. A row claimed while
--                                       hidden waits there too.
-- Its registry of claims and whether the rows are hidden are this module's own state, one per client.
-- Values: Kit.Display through HudLook. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStack.
local HudLook = require("./HudLook")
local SettingsRules = require("./SettingsRules")
local TopStackRules = require("./TopStackRules")

local WARN = "TopStack: "
local HEIGHT_PROPERTY = "AbsoluteSize"
local VISIBLE_PROPERTY = "Visible"
local HOLDER = "TopStackHidden" -- the hidden frame a row waits in while the stack is hidden

-- a claimed row, and while the stack is hidden the holder it waits in and the parent it goes back to
type Claim = { row: GuiObject, connections: { RBXScriptConnection }, holder: Frame?, home: Instance? }

local TopStack = {}
TopStack.Slot = TopStackRules.Slot

local claims: { [string]: Claim } = {}
local hidden = false

local function spacing(): TopStackRules.Spacing
	local N = HudLook.Name
	return {
		ScreenMargin = HudLook.number(N.ScreenMargin),
		ChipHeight = HudLook.number(N.ChipHeight),
		RowGap = HudLook.number(N.RowGap),
	}
end

local function hudScale(): number
	local N = HudLook.Name
	local camera: Camera? = workspace.CurrentCamera
	local ref = HudLook.number(N.ReferenceHeight)
	return SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else ref, {
		ReferenceHeight = ref,
		MinScale = HudLook.number(N.MinScale),
		MaxScale = HudLook.number(N.MaxScale),
		ScreenMargin = HudLook.number(N.ScreenMargin),
		ButtonGap = HudLook.number(N.ButtonGap),
	})
end

local function restack()
	local T, s = spacing(), hudScale()
	local rows: { [string]: TopStackRules.Row } = {}
	for slot, claim in claims do
		rows[slot] = { visible = claim.row.Visible, height = claim.row.AbsoluteSize.Y }
	end
	local tops = TopStackRules.tops(rows, TopStackRules.firstTop(T, s), TopStackRules.gap(T, s))
	for slot, top in tops do
		local row = (claims[slot] :: Claim).row
		local p = row.Position
		if p.Y.Scale ~= 0 or p.Y.Offset ~= top then
			row.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, top)
		end
	end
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

function TopStack.hide(on: boolean)
	if on == hidden then
		return
	end
	hidden = on
	for _, claim in claims do
		if on then
			tuck(claim)
		else
			untuck(claim)
		end
	end
	restack()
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
	if hidden then
		tuck(claim)
	end
	restack()
	return function()
		release(slot, claim)
	end
end

return table.freeze(TopStack)
