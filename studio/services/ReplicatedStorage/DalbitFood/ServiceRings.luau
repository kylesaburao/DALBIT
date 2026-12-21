--!strict
-- The world order row and passive away disc share an arc. Their owners supply
-- the time and continue to own billboard range, rail placement and expiry.
local Fusion = require("../Packages/Fusion")
local HudLook = require("../DalbitPlayer/HudLook")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local Disc = require("../DalbitPlayer/EdgeDiscRules")
local HudRail = require("../DalbitPlayer/HudRail")
local Kit = require("../DalbitShared/Kit")
local Art = require("./DiningArt")
local Away = require("./AwayRing")
local Arc = require("./AwayRingGui")
local World = require("./FoodWorldText")
local Orders = require("./OrderRowRules")
local Rings = {}
type Scope = HudProps.Scope
local function group(scope: Scope, parent: Instance, side: number): CanvasGroup
	return scope:New("CanvasGroup")({
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(side, side),
		Parent = parent,
	}) :: CanvasGroup
end
local function arc(scope: Scope, parent: Instance, side: number, width: number, color: Color3): Arc.Ring
	local ring = Arc.build(parent, side, width, color)
	table.insert(scope, ring.destroy)
	return ring
end
function Rings.away(scope: Scope, cell: Frame, seat: number): (Away.Sweep) -> ()
	local p = Kit.Food.Place
	local m = HudLook.screen(false)
	local side = p.AwayScreenSize
	local root = group(scope, cell, side)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.BackgroundColor3 = m.Glass
	root.BackgroundTransparency = m.GlassTransparency
	HudLook.corner(root)
	local scale = scope:New("UIScale")({ Parent = root }) :: UIScale
	local number: TextLabel = HudText.new("TextLabel", root, { text = tostring(seat), pixels = m.Name })
	number.Size = UDim2.fromScale(1, 1)
	local ring = arc(scope, root, side, p.AwayRingWidth, p.FrameColor)
	table.insert(
		scope,
		HudRail.mount(p.EdgeName, cell, function(shown, compact)
			root.Visible = shown
			local pixels = cell.AbsoluteSize.Y
			if pixels > 0 then
				local style = HudLook.screen(compact)
				scale.Scale = Disc.artScale(cell.Size.Y.Offset, pixels, side, style.Disc)
				HudText.pixels(number, style.Name)
			end
		end)
	)
	return function(sweep)
		ring.apply(Away.halves(sweep.erased))
	end
end
function Rings.badge(scope: Scope, parent: Instance, side: number): TextLabel
	local badge = World.Label(scope, { text = "", size = HudText.Size.Control })
	badge.Size = UDim2.fromOffset(side, side)
	badge.BackgroundColor3 = Kit.Display.Glass
	badge.BackgroundTransparency = 0
	HudLook.corner(badge)
	badge.Parent = parent
	return badge
end
export type Order = { root: Frame, set: (number, number, Look, number) -> (), destroy: () -> () }
export type Look = { lit: boolean, ring: number, icon: number }
function Rings.order(parent: Instance, item: string, side: number): Order
	local scope = Fusion.scoped(Fusion)
	local r = Kit.Food.OrderRow
	local l = r.Look
	local width = r.RingFraction * side
	local root =
		scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromOffset(side, side), Parent = parent }) :: Frame
	local layer = group(scope, root, side)
	layer.BackgroundColor3 = l.Backing
	layer.BackgroundTransparency = l.BackingTransparency
	HudLook.corner(layer)
	local track = group(scope, layer, side)
	track.GroupTransparency = l.Track
	arc(scope, track, side, width, l.Colour).apply(Orders.fillHalves(1))
	local rest, lit = group(scope, layer, side), group(scope, layer, side)
	local normal, active = arc(scope, rest, side, width, l.Colour), arc(scope, lit, side, width, l.LitColour)
	local picture = group(scope, layer, side)
	local art = Art.picture(scope, item, side - 4 * width)
	art.Position = UDim2.fromOffset(2 * width, 2 * width)
	art.Parent = picture
	local badge = Rings.badge(scope, root, r.BadgeFraction * side)
	badge.AnchorPoint = Vector2.new(1, 1)
	badge.Position = UDim2.fromScale(1, 1)
	local last = 0
	local function set(fraction: number, alpha: number, look: Look, count: number)
		layer.GroupTransparency = 1 - alpha
		picture.GroupTransparency = look.icon
		rest.Visible, lit.Visible = not look.lit, look.lit
		local holder = if look.lit then lit else rest
		holder.GroupTransparency = look.ring
		local ring = if look.lit then active else normal
		ring.apply(Orders.fillHalves(fraction))
		if count ~= last then
			last = count
			HudText.text(badge, tostring(count))
		end
		badge.Visible = count > 1 and alpha >= 1
	end
	return {
		root = root,
		set = set,
		destroy = function()
			Fusion.doCleanup(scope)
		end,
	}
end
return table.freeze(Rings)
