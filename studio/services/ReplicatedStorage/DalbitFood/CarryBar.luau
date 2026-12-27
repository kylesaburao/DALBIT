--!strict
-- Fusion hotbar. The tool controller binds drag, hover, taps, keys and gamepad to
-- the returned slots and supplies a single current HotbarRules layout. Keep this
-- tree until inventory/placement changes. Bite moments update only the held ring.
local HudProps = require("../DalbitPlayer/HudProps")
local HudLook = require("../DalbitPlayer/HudLook")
local HudText = require("../DalbitPlayer/HudText")
local HudTween = require("../DalbitPlayer/HudTween")
local HudIcons = require("../DalbitPlayer/HudIcons")
local Fusion = require("../Packages/Fusion")
local HudFontMetrics = require("../DalbitPlayer/HudFontMetrics")
local Kit = require("../DalbitShared/Kit")
local Art = require("./DiningArt")
local Work = require("../DalbitWork/WorkGearNames")
local Data = require("./MenuData")
local View = require("./CarryView")
local Ring = require("./HotbarRing")
local Rules = require("./HotbarRules")
local Model = require("./HotbarModel")
local Item = require("./HotbarItem")
local Path = require("./HotbarRingPath")
local Carry = {}
local V = Kit.Food.Tools.Hotbar
local D = Kit.Display
type Scope = HudProps.Scope
export type Props = {
	inventory: View.Snapshot<Tool>,
	layout: Rules.Layout,
	scroll: number,
	limit: number,
	read: (Tool) -> Ring.Item,
	bind: (Scope, Tool, ImageButton) -> (),
	model: Model.Deps,
}
export type Bar = {
	root: Frame,
	track: ScrollingFrame,
	moment: (Ring.Moment?) -> (),
	update: (View.Snapshot<Tool>) -> (),
}
local N = HudIcons.Name
local icons: Item.Icons = table.freeze({
	gear = N.gear,
	vessel = N.glass,
	food = N.bowl,
	dance = N.glow,
	chopsticks = N.chopsticks,
	bottle = N.bottle,
	tray = N.cloche,
	work = N.badge,
})
-- The service board's light baton ink remains visible inside the violet gear ring.
local BATON_INK = Color3.fromHex("c0adff")
local function outline(scope: Scope, root: ImageButton, ring: Ring.Ring): (Ring.Ring) -> ()
	local colour = if ring.tone == Ring.TONE.Dance
		then V.DanceRing
		elseif ring.tone == Ring.TONE.Work then Kit.Food.Hand.GlowColor
		else D.Led
	local pieces: { { Frame } } = {}
	for i, segment in ring.segments do
		local group: { Frame } = {}
		for _, part in Path.pieces(V.Slot, V.Corner, V.RingWidth, segment.start, segment.length) do
			table.insert(
				group,
				scope:New("Frame")({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(part.x, part.y),
					Rotation = part.rotation,
					Size = UDim2.fromOffset(part.length, V.RingWidth),
					BackgroundColor3 = colour,
					BorderSizePixel = 0,
					BackgroundTransparency = segment.transparency,
					Parent = root,
				}) :: Frame
			)
		end
		pieces[i] = group
	end
	return function(change)
		for i, segment in change.segments do
			for _, part in pieces[i] do
				part.BackgroundTransparency = segment.transparency
			end
		end
	end
end
local function word(root: Instance, text: string, bottom: boolean, m: HudLook.Screen)
	local label: TextLabel = HudText.new("TextLabel", root, { text = text, pixels = m.Meta })
	label.AnchorPoint = Vector2.new(0.5, if bottom then 1 else 0)
	label.Position = UDim2.new(0.5, 0, if bottom then 1 else 0, if bottom then -D.Unit else D.Unit)
	label.Size = UDim2.new(1, -2 * D.Unit, 0, m.Meta + D.Unit)
end
local function picture(
	scope: Scope,
	root: ImageButton,
	tool: Tool,
	item: Ring.Item,
	props: Props,
	ring: Ring.Ring
): (Scope, boolean) -> ()
	local box = scope:New("CanvasGroup")({
		Size = UDim2.new(1, -2 * D.Unit, 1, -2 * D.Unit),
		Position = UDim2.fromOffset(D.Unit, D.Unit),
		BackgroundTransparency = 1,
		GroupTransparency = 1 - ring.model,
		Parent = root,
	}) :: CanvasGroup
	local dish = if item.gear then nil else Data.find(Data.items, tool.Name)
	local fallback: GuiObject
	if dish ~= nil then
		fallback = Art.picture(scope, dish.key, V.Slot - 2 * D.Unit)
	else
		local name, glyph =
			Item.icon(item, icons, tool:GetAttribute(Kit.Food.Tools.GearAttribute), tool:GetAttribute(Work.Attr.Tool))
		local options: HudIcons.Options = { size = D.IconLarge, glyph = glyph }
		if item.dance then
			options.color = BATON_INK
			options.transparency = 0
		end
		fallback = HudIcons.new(box, name, options)
	end
	fallback.AnchorPoint = Vector2.new(0.5, 0.5)
	fallback.Position = UDim2.fromScale(0.5, 0.5)
	fallback.Parent = box
	return function(life: Scope, turn: boolean)
		local host =
			life:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = box }) :: Frame
		local deps = table.clone(props.model)
		deps.onBuilt = function(has)
			fallback.Visible = not has
			props.model.onBuilt(has)
		end
		local model = Model.new(host, deps)
		table.insert(life, function()
			model.destroy()
			fallback.Visible = true
		end)
		model.show(tool)
		model.turn(turn)
	end
end
local function noticeWidth(text: string, m: HudLook.Screen): number
	return math.min(m.Inner, math.ceil(HudFontMetrics.width(string.upper(text), m.Name)) + 2 * m.Gap)
end
function Carry.reserve(compact: boolean, slots: Rules.Slots<Tool>): (number, number)
	local m = HudLook.screen(compact)
	local width = noticeWidth(Kit.Food.Tools.HandsFullWord, m)
	for _, tool in slots do
		width = math.max(width, noticeWidth(Item.name(tool.ToolTip, tool.Name), m))
	end
	return width, m.Name + 2 * m.Gap + V.Gap
end
local function notice(
	scope: Scope,
	root: Frame,
	track: ScrollingFrame,
	props: Props,
	plan: View.Plan,
	m: HudLook.Screen
)
	local index = plan.name
	local tool = if index ~= nil then props.inventory.slots[index] else nil
	local text = if plan.full
		then Kit.Food.Tools.HandsFullWord
		elseif tool ~= nil then Item.name(tool.ToolTip, tool.Name)
		else nil
	if text == nil then
		return
	end
	local width = math.min(props.limit, noticeWidth(text, m))
	local pill = scope:New("Frame")({
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(width, m.Name + 2 * m.Gap),
		BackgroundColor3 = m.Glass,
		BackgroundTransparency = m.GlassTransparency,
		Parent = root,
	}) :: Frame
	HudLook.corner(pill, m.ControlRadius)
	local label: TextLabel = HudText.new("TextLabel", pill, { text = text, pixels = m.Name })
	label.Size = UDim2.new(1, -2 * m.Gap, 1, 0)
	label.Position = UDim2.fromOffset(m.Gap, 0)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local function position()
		local w = props.layout.width
		local x = if index ~= nil then (index - 1) * (V.Slot + V.Gap) + V.Slot / 2 - track.CanvasPosition.X else w / 2
		pill.Position = UDim2.fromOffset(if width >= w then w / 2 else math.clamp(x, width / 2, w - width / 2), -V.Gap)
	end
	table.insert(scope, track:GetPropertyChangedSignal("CanvasPosition"):Connect(position))
	position()
end
function Carry.mount(scope: Scope, props: Props): Bar
	local s, l = props.inventory, props.layout
	local plan = View.plan(V, s)
	local m = HudLook.screen(s.compact)
	local root = scope:New("Frame")({
		BackgroundTransparency = 1,
		Visible = plan.visible,
		Size = UDim2.fromOffset(l.width, l.height),
	}) :: Frame
	local track = scope:New("ScrollingFrame")({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(l.contentWidth, 0),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		ScrollingEnabled = l.scrolls,
		CanvasPosition = Vector2.new(props.scroll, 0),
		Parent = root,
	}) :: ScrollingFrame
	local moment: (Ring.Moment?) -> () = function() end
	local previews: { [number]: (Scope, boolean) -> () } = {}
	if plan.visible then
		for i, tool in s.slots do
			local glass, setGlass = HudTween.new(scope, m.Glass, m.TintSeconds)
			local slot = scope:New("ImageButton")({
				Size = UDim2.fromOffset(V.Slot, V.Slot),
				Position = UDim2.fromOffset((i - 1) * (V.Slot + V.Gap), 0),
				BackgroundColor3 = glass,
				[Fusion.OnChange("GuiState")] = function(state: Enum.GuiState)
					setGlass(
						if state == Enum.GuiState.Press
							then m.EndPress
							elseif state == Enum.GuiState.Hover then m.EndHover
							else m.Glass
					)
				end,
				BackgroundTransparency = m.GlassTransparency,
				ImageTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Parent = track,
			}) :: ImageButton
			HudLook.corner(slot, V.Corner)
			slot.Selectable = false
			local item = props.read(tool)
			local ring = View.ring(V, plan, i, item)
			previews[i] = picture(scope, slot, tool, item, props, ring)
			local update = outline(scope, slot, ring)
			if i == plan.focus then
				moment = function(value)
					update(View.ring(V, plan, i, item, value))
				end
			end
			if plan.keys[i] ~= nil then
				word(slot, plan.keys[i], false, m)
			end
			if ring.emptyText ~= nil then
				word(slot, ring.emptyText, true, m)
			end
			props.bind(scope, tool, slot)
		end
	end
	local transient: Scope? = nil
	local function clear()
		if transient ~= nil then
			Fusion.doCleanup(transient)
			transient = nil
		end
	end
	table.insert(scope, clear)
	local function update(snapshot: View.Snapshot<Tool>)
		clear()
		local life = Fusion.scoped(Fusion)
		transient = life
		local current = View.plan(V, snapshot)
		local preview = current.preview
		if preview ~= nil then
			previews[preview](life, snapshot.hovered == snapshot.slots[preview])
		end
		notice(life, root, track, props, current, m)
	end
	update(s)
	return { root = root, track = track, moment = moment, update = update }
end
return table.freeze(Carry)
