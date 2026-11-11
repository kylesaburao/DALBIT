--!strict
-- TopStack: the one vertical stack of the HUD rows centred at the top of the screen (the ON SHIFT pill, the line pill under
-- it, the FIRST NIGHT row), so none draws over another. A HUD claims a slot with its row; the row's top is worked out by
-- TopStackRules from the shown rows above it and re-worked when any claimed row's Visible or AbsoluteSize changes. TopStack
-- writes only the row's Position Y (X scale and offset stay as the HUD set them) and sets the row's AnchorPoint Y to 0.
-- Its registry of claims is this module's own state, one per client.
--   TopStack.Slot                       TopStackRules.Slot
--   TopStack.claim(slot, row) -> release   put row in the slot; release ends the claim and its connections. A second
--                                       claim on a slot replaces the first (warned); an unknown slot warns and claims nothing.
-- Values: Kit.Display through HudLook. ModuleScript at ReplicatedStorage.DalbitPlayer.TopStack.
local HudLook = require("./HudLook")
local SettingsRules = require("./SettingsRules")
local TopStackRules = require("./TopStackRules")

local WARN = "TopStack: "
local HEIGHT_PROPERTY = "AbsoluteSize"
local VISIBLE_PROPERTY = "Visible"

type Claim = { row: GuiObject, connections: { RBXScriptConnection } }

local TopStack = {}
TopStack.Slot = TopStackRules.Slot

local claims: { [string]: Claim } = {}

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

local function release(slot: string, claim: Claim)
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

return TopStack
