--!strict
-- MixPanelKnobAim: where the pointer aims on the DJ panel's knobs and the ghost stem that shows it (brief 61 items 227 to 230).
-- Roblox glue over MixKnobAimRules (the arithmetic): it reads each knob's dial from the view (its centre and radius) and
-- draws the ghost through view.setGhost; MixPanelInput does the pressing.
--   MixPanelKnobAim.new(deps) -> Aim
--     deps.view, deps.entries() (the laid-out elements), deps.available(name), deps.isOpen()
--   aim.at(pos) -> Hit?      the knob the pointer aims at (the nearest centre within the dial and its ring margin,
--                            MixPanelClientConfig.Look.KnobReachUnits of Kit.Display.Unit, scaled with the dial) and the value
--                            its stem would point at; nil when no knob is shown, usable and in reach
--   aim.ghost(kind, hit?, down)   shows the ghost on that knob (MixKnobAimRules.ghost: hover for a mouse, finger down for a
--                            touch) and hides it everywhere else
--   aim.hide()
-- Hit: { name, value, radius (px) }
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelKnobAim. Mirror of studio/player/client/MixPanelKnobAim.luau.
local HudLook = require("./HudLook")
local MixConfig = require("../DalbitMix/MixConfig")
local MixKnobAimRules = require("../DalbitMix/MixKnobAimRules")
local MixPanelClientConfig = require("../DalbitMix/MixPanelClientConfig")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelView = require("./MixPanelView")

export type Hit = { name: string, value: number, radius: number }
export type Deps = {
	view: MixPanelView.View,
	entries: () -> { [string]: MixPanelLayout.Entry },
	available: (string) -> boolean,
	isOpen: () -> boolean,
}
export type Aim = {
	at: (Vector2) -> Hit?,
	ghost: (string, Hit?, boolean) -> (),
	hide: () -> (),
}

local MixPanelKnobAim = {}

function MixPanelKnobAim.new(deps: Deps): Aim
	local view = deps.view
	local shown: string? = nil

	local function hide()
		if shown ~= nil then
			view.setGhost(shown :: string, nil)
			shown = nil
		end
	end

	local function at(pos: Vector2): Hit?
		if not deps.isOpen() then
			return nil
		end
		local best: Hit? = nil
		local bestDistance = math.huge
		for name, entry in deps.entries() do
			local dial = view.dial(name)
			local frame = view.frames[name] :: GuiObject?
			if entry.kind ~= MixPanelNames.Kind.Knob or not entry.interactive or dial == nil or frame == nil then
				continue
			end
			local size = dial.AbsoluteSize
			local scroll = frame.Parent
			if scroll and scroll:IsA("ScrollingFrame") then
				local point = pos - scroll.AbsolutePosition
				if
					not scroll.Visible
					or point.X < 0
					or point.Y < 0
					or point.X > scroll.AbsoluteSize.X
					or point.Y > scroll.AbsoluteSize.Y
				then
					continue
				end
			end
			if not frame.Visible or size.X <= 0 or not deps.available(name) then
				continue
			end
			local radius = math.min(size.X, size.Y) / 2
			local scale = size.X / MixConfig.Input.TouchTarget
			local margin = MixPanelClientConfig.Look.KnobReachUnits * HudLook.number(HudLook.Name.Unit) * scale
			local centre = dial.AbsolutePosition + size / 2
			local value = MixKnobAimRules.aim(centre.X, centre.Y, pos.X, pos.Y, radius, margin)
			local distance = (pos - centre).Magnitude
			if value ~= nil and distance < bestDistance then
				best, bestDistance = { name = name, value = value, radius = radius }, distance
			end
		end
		return best
	end

	local function ghost(kind: string, hit: Hit?, down: boolean)
		local value = MixKnobAimRules.ghost(kind, if hit ~= nil then hit.value else nil, down)
		if hit == nil or value == nil then
			hide()
			return
		end
		if shown ~= hit.name then
			hide()
		end
		shown = hit.name
		view.setGhost(hit.name, value)
	end

	return { at = at, ghost = ghost, hide = hide }
end

return MixPanelKnobAim
