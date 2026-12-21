--!strict
-- Social edge owners share the rail, focus, cover and mouse lifetimes.
-- Each owns its page and its gameplay bindings.
local Fusion = require("../Packages/Fusion")
local Props = require("./HudProps")
local Host = require("./HudHost")
local Viewport = require("./HudViewport")
local Focus = require("./HudFocus")
local Modal = require("./HudModal")
local Look = require("./HudLook")
local Slots = require("./SettingsView")
local EdgeSlot = require("./EdgeSlot")
local Sheet = require("./MoonSheet")
local View = require("./MoonSheetView")
local Edge = {}
export type Options = {
	player: Player,
	gui: ScreenGui,
	disc: TextButton,
	name: string,
	spacing: EdgeSlot.Spacing,
	page: Props.UsedAs<Sheet.Page>,
	meters: View.Meters?,
	accent: Color3?,
	ringColor: Color3?,
	art: (Props.Scope, string, Frame) -> (),
	onOpen: (boolean) -> (),
	measure: ((Viewport.Snapshot) -> ())?,
	back: (() -> boolean)?,
}
function Edge.mount(scope: Props.Scope, options: Options): (EdgeSlot.Panel, Frame)
	local player, name, disc = options.player, options.name, options.disc
	local order = Look.text(Look.Name.EdgeButtons)
	local presence = Look.text(Look.Name.EdgePresence)
	local cover = Look.text(Look.Name.EdgeCoverAttribute)
	local phone = false
	local visible = false
	local edge: EdgeSlot.Panel
	local function back()
		local parent = Fusion.peek(options.page).header.back
		if parent ~= nil then
			parent()
		elseif options.back == nil or not options.back() then
			edge.close()
		end
	end
	local function measure(screen: Viewport.Snapshot): number
		if visible and phone ~= (screen.phone == true) then
			EdgeSlot.cover(player, cover, name, screen.phone == true)
		end
		phone = screen.phone == true
		if options.measure ~= nil then
			options.measure(screen)
		end
		local shown = EdgeSlot.shown(player, presence)
		local _, right =
			Slots.rail(screen, order, name, if phone then EdgeSlot.alone(order, name) else shown, options.spacing)
		return right
	end
	local panel: Frame
	panel, edge = View.mount(scope, {
		name = name,
		key = options.gui.Name,
		player = player,
		page = options.page,
		right = measure,
		art = options.art,
		meters = options.meters,
		accent = options.accent,
		ringColor = options.ringColor,
		onOpen = options.onOpen,
		onVisible = function(frame, on)
			visible = on
			EdgeSlot.cover(player, cover, name, on and phone)
			Modal.shared().hold(name, on)
			if on then
				Focus.enter(frame, disc, back, nil)
			else
				Focus.leave(frame)
			end
		end,
	})
	panel.Parent = options.gui
	table.insert(
		scope,
		player.CharacterRemoving:Connect(function()
			edge.close()
		end)
	)
	for _, connection in EdgeSlot.watch(player, presence, Host.invalidate, nil, cover) do
		table.insert(scope, connection)
	end
	return edge, panel
end
return table.freeze(Edge)
