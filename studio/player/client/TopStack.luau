--!strict
-- TopStack owns the two columns of externally mounted rows. Measure their
-- horizontal union (the owners already clear open panels), then let HudHost
-- slide or hide each column. A hidden holder preserves each owner's Visible.
-- claim(slot,row) replaces that slot and returns an identity-safe release.
-- hide(held) requests both columns hidden, independently of edge panel cover.
local Players = game:GetService("Players")
local HudHost = require("./HudHost")
local HudRegions = require("./HudRegions")
local HudViewport = require("./HudViewport")
local Kit = require("../DalbitShared/Kit")
local Fusion = require("../Packages/Fusion")
local TopStackRules = require("./TopStackRules")
local Scope = require("../DalbitShared/Scope")
local D = Kit.Display
local C = TopStackRules.Column
local columns: { [string]: string } = TopStackRules.ColumnOf
local WARN = "TopStack: "
local HOLDER = "TopStackHidden"
type Claim = {
	row: GuiObject,
	connections: { RBXScriptConnection },
	holder: Frame?,
	home: Instance?,
	cleanup: (() -> ())?,
}
local claims: { [string]: Claim } = {}
local held = false
local player = Players.LocalPlayer
local TopStack = { Slot = TopStackRules.Slot }

local function tuck(claim: Claim)
	local home = claim.row.Parent
	if claim.holder ~= nil or home == nil then
		return
	end
	local scope = Fusion.scoped(Fusion)
	local holder = scope:New("Frame")({
		Name = HOLDER,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = home,
	}) :: Frame
	claim.row.Parent = holder
	claim.holder, claim.home = holder, home
	claim.cleanup = function()
		scope:doCleanup()
	end
end

local function untuck(claim: Claim)
	local holder, home = claim.holder, claim.home
	claim.holder, claim.home = nil, nil
	if holder == nil then
		return
	end
	if claim.row.Parent == holder and home ~= nil and home.Parent ~= nil then
		claim.row.Parent = home
	end
	if claim.cleanup ~= nil then
		claim.cleanup()
		claim.cleanup = nil
	end
end

local function register(column: string, region: HudRegions.Region)
	local tops: { [string]: number } = {}
	local function measure(screen: HudViewport.Snapshot): HudRegions.Claim?
		if
			TopStackRules.hidden(
				held,
				player:GetAttribute(D.EdgeOpenAttribute),
				D.EdgeDecks,
				player:GetAttribute(D.EdgeCoverAttribute)
			)
		then
			return nil
		end
		local rows: { [string]: TopStackRules.Row } = {}
		local left, right = math.huge, -math.huge
		for slot, claim in claims do
			local row = claim.row
			if columns[slot] ~= column or not row.Visible then
				continue
			end
			local size = row.AbsoluteSize
			local x = row.AbsolutePosition.X - screen.origin.X
			left, right = math.min(left, x), math.max(right, x + size.X)
			rows[slot] = { visible = true, width = size.X, height = size.Y }
		end
		if next(rows) == nil then
			return nil
		end
		tops = TopStackRules.tops(rows, { [column] = 0 }, TopStackRules.gap(D, screen.scale))
		local height = 0
		for slot, y in tops do
			height = math.max(height, y + rows[slot].height)
		end
		local minimum = if column == C.Top then screen.safe.top + TopStackRules.firstTop(D, screen.scale) else nil
		return {
			region = region,
			size = { w = right - left, h = height },
			startX = left,
			minTop = minimum,
			visible = true,
			priority = HudHost.Priority.Status,
		}
	end
	HudHost.claim("Column:" .. column, measure, function(box, screen)
		for slot, claim in claims do
			if columns[slot] ~= column then
				continue
			end
			if box == nil then
				tuck(claim)
				continue
			end
			untuck(claim)
			local row = claim.row
			local home = row.Parent
			if tops[slot] ~= nil and home ~= nil and home:IsA("GuiBase2d") then
				local p = row.Position.X
				row.Position = UDim2.new(p.Scale, p.Offset, 0, HudViewport.localPoint(screen, home, box).Y + tops[slot])
			end
		end
	end)
end

function TopStack.hide(on: boolean)
	held = on
	HudHost.invalidate()
end
local function release(slot: string, claim: Claim)
	untuck(claim)
	for _, c in claim.connections do
		c:Disconnect()
	end
	if claims[slot] == claim then
		claims[slot] = nil
		HudHost.invalidate()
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
	for _, property in { "Visible", "AbsoluteSize", "AbsolutePosition" } do
		table.insert(claim.connections, row:GetPropertyChangedSignal(property):Connect(HudHost.invalidate))
	end
	claims[slot] = claim
	HudHost.invalidate()
	return function()
		release(slot, claim)
	end
end

local life = Scope.new()
life:add(player:GetAttributeChangedSignal(D.EdgeCoverAttribute):Connect(HudHost.invalidate))
register(C.Left, HudRegions.Region.LeftStack)
register(C.Top, HudRegions.Region.TopStack)
return table.freeze(TopStack)
