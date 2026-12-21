--!strict
-- Client owner of the one transit claim. The newest occupied seat takes the
-- slot. Releasing it restores any still-live car. Only a picker takes focus.
local Players = game:GetService("Players")
local Fusion = require("../Packages/Fusion")
local Focus = require("../DalbitPlayer/HudFocus")
local Host = require("../DalbitPlayer/HudHost")
local HudLayout = require("../DalbitPlayer/HudLayout")
local Look = require("../DalbitPlayer/HudLook")
local PlayerNames = require("../DalbitPlayer/PlayerNames")
local Props = require("../DalbitPlayer/HudProps")
local Rail = require("../DalbitPlayer/HudRail")
local Regions = require("../DalbitPlayer/HudRegions")
local Viewport = require("../DalbitPlayer/HudViewport")
local Kit = require("../DalbitShared/Kit")
local Layout = require("./TravelLayout")
local TravelSlot = {}
local KEY = "Travel"
TravelSlot.Root = table.freeze({ Lift = "LiftTravel", Ride = "SkyCarTravel", Flight = "PilotTravel" })
type Owner = { measure: (Viewport.Snapshot) -> Regions.Claim?, apply: (Regions.Rect?, Viewport.Snapshot) -> () }
local owners: { Owner } = {}
local release: (() -> ())? = nil
local function mount(owner: Owner, on: boolean)
	local index = table.find(owners, owner)
	if on == (index ~= nil) then
		return
	end
	if index ~= nil then
		table.remove(owners, index)
	else
		table.insert(owners, owner)
	end
	if #owners == 0 then
		if release ~= nil then
			release()
		end
		release = nil
	elseif release == nil then
		release = Host.claim(KEY, function(screen)
			return owners[#owners].measure(screen)
		end, function(box, screen)
			for i, current in owners do
				current.apply(if i == #owners then box else nil, screen)
			end
		end)
	end
	Host.invalidate()
end

export type Slot = {
	body: ScrollingFrame,
	compact: Fusion.Value<boolean>,
	visible: Fusion.Value<boolean>,
	open: (boolean) -> (),
	picker: ((() -> ())?, GuiObject?) -> (),
}

function TravelSlot.new(scope: Props.Scope, name: string, height: (Look.Screen) -> number): Slot
	local compact = scope:Value(false)
	local visible = scope:Value(false)
	local body = scope:New("ScrollingFrame")({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Active = true,
	}) :: ScrollingFrame
	local edge = scope:New("UIStroke")({ Color = Kit.Display.Led, Thickness = Kit.Display.Hairline }) :: UIStroke
	local corner = scope:New("UICorner")({}) :: UICorner
	local panel = scope:New("Frame")({
		Visible = visible,
		Active = true,
		BorderSizePixel = 0,
		[Fusion.Children] = { body :: Instance, edge, corner },
	}) :: Frame
	local gui = scope:New("ScreenGui")({
		Name = name,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = Kit.Lifts.Hud.DisplayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui),
		[Fusion.Children] = { panel },
	}) :: ScreenGui
	local anchor = HudLayout.anchor()
	local back: (() -> ())? = nil
	local first: GuiObject? = nil
	local focused = false
	local function focus()
		if back ~= nil and Fusion.peek(visible) then
			if not focused then
				focused = true
				Focus.enter(panel, nil, back, first)
			end
		elseif focused then
			focused = false
			Focus.leave(panel, true)
		end
	end
	local owner = {} :: Owner
	function owner.measure(screen)
		local phone = screen.phone == true
		compact:set(phone)
		local m = Look.screen(phone)
		local pad = Layout.padding(m, screen.phone == true)
		local fixed = if anchor.w == screen.w and anchor.h == screen.h then anchor.top else nil
		local bounds = Layout.bounds(screen, phone, m, fixed)
		local wanted = height(m) + 2 * pad
		if bounds.bottom - math.max(fixed or bounds.top, bounds.top) < m.Target + 2 * pad then
			return nil
		end
		local midpoint = if fixed == nil then Rail.midpoint(screen.origin) else nil
		local top = HudLayout.openingTop(screen, bounds.top, bounds.bottom, wanted, anchor, midpoint)
		local box = {
			x = bounds.left,
			y = top,
			w = bounds.right - bounds.left,
			h = HudLayout.expand(top, wanted, bounds.bottom),
		}
		return {
			region = Regions.Region.LeftStack,
			size = { w = box.w, h = box.h },
			at = box,
			visible = true,
			priority = Host.Priority.Rail,
		}
	end
	function owner.apply(box, screen)
		if box ~= nil then
			local m = Look.screen(screen.phone == true)
			local pad = Layout.padding(m, screen.phone == true)
			local pos = Viewport.localPoint(screen, gui, box)
			panel.Position = UDim2.fromOffset(pos.X, pos.Y)
			panel.Size = UDim2.fromOffset(box.w, box.h)
			panel.BackgroundColor3 = m.Glass
			panel.BackgroundTransparency = m.GlassTransparency
			edge.Transparency = m.EdgeTransparency
			corner.CornerRadius = UDim.new(0, m.Radius)
			body.Position = UDim2.fromOffset(pad, pad)
			body.Size = UDim2.new(1, -2 * pad, 1, -2 * pad)
			body.CanvasSize = UDim2.fromOffset(0, height(m))
		end
		visible:set(box ~= nil)
		focus()
	end
	local opened = false
	local function open(on: boolean)
		if opened == on then
			return
		end
		opened = on
		if not on then
			visible:set(false)
			focus()
			anchor = HudLayout.anchor()
			body.CanvasPosition = Vector2.zero
		end
		mount(owner, on)
	end
	table.insert(scope, function()
		open(false)
	end)
	return {
		body = body,
		compact = compact,
		visible = visible,
		open = open,
		picker = function(fn, button)
			back, first = fn, button
			focus()
		end,
	}
end
return table.freeze(TravelSlot)
