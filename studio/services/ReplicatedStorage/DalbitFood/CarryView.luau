--!strict
-- Resolve inventory by stable tool identity, preserving holes, duplicates and the
-- existing hover, switch and refusal clocks. One non-touch preview at a time.
local Rules = require("./HotbarRules")
local Ring = require("./HotbarRing")
local View = {}
export type Snapshot<T> = {
	slots: Rules.Slots<T>,
	equipped: T?,
	hovered: T?,
	device: string,
	photo: boolean,
	decks: boolean,
	switchedAt: number?,
	now: number,
	full: boolean,
	covered: boolean,
	compact: boolean,
}
export type Plan = {
	visible: boolean,
	span: number,
	focus: number?,
	preview: number?,
	name: number?,
	full: boolean,
	keys: { [number]: string },
}
function View.plan<T>(config: Rules.Config, s: Snapshot<T>): Plan
	local slots = s.slots
	local visible = Rules.visible(Rules.count(slots), s.photo, s.decks, s.covered)
	local held = if s.equipped ~= nil then Rules.indexOf(slots, s.equipped) else nil
	local hover = if s.hovered ~= nil then Rules.indexOf(slots, s.hovered) else nil
	local active = hover or held
	local name = visible and not s.full and Rules.nameShown(config, hover ~= nil, held ~= nil, s.switchedAt, s.now)
	local keys: { [number]: string } = {}
	if visible and Rules.showKeys(s.device) then
		for index in slots do
			local key = Rules.keyLabel(config, index)
			if key ~= nil then
				keys[index] = key
			end
		end
	end
	return {
		visible = visible,
		span = Rules.span(slots),
		focus = held,
		preview = if visible and not s.compact and s.device ~= Rules.DEVICE.Touch then active else nil,
		name = if name then active else nil,
		full = visible and s.full,
		keys = keys,
	}
end
-- Track-local hit testing uses the actual solved origin, including scrolling and HUD scale.
function View.hit(
	config: Rules.Config,
	layout: Rules.Layout,
	x: number,
	y: number,
	scale: number,
	scroll: number
): number?
	if y < 0 or y > layout.height * scale then
		return nil
	end
	return Rules.slotAt(config, layout, layout.x + x / scale, scroll)
end
function View.ring(config: Ring.Config, plan: Plan, index: number, item: Ring.Item, moment: Ring.Moment?): Ring.Ring
	local active = index == plan.focus
	return Ring.ring(config, item, active, if active then moment else nil)
end
return table.freeze(View)
