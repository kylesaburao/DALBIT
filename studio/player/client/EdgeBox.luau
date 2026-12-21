--!strict
-- An open edge panel's box on the screen, published for the HUD that keeps clear of it (the tools' hotbar,
-- ReplicatedStorage.DalbitFood.Hotbar, sits beside or above it): the one owner of that contract. Offline tests:
-- studio/player/tests/edge_box.luau.
-- The contract. Each edge panel (EdgeSlot.panel, one open at a time by Kit.Display.EdgeOpenAttribute) publishes its own
-- box in its own LocalPlayer attribute, named Kit.Display.EdgeBoxAttribute followed by its EdgeSlot.panel name
-- (EdgeBox.name: EdgeBoxMenu, EdgeBoxMoon). The value is a Rect of the panel's plate frame in Roblox's absolute GUI px
-- (its AbsolutePosition to AbsolutePosition + AbsoluteSize), set locally by the panel's client and never by the server,
-- while the frame is Visible, again whenever its AbsolutePosition or AbsoluteSize changes, and cleared (nil) when the
-- frame hides. Each panel writes only its own attribute, so one opening as another closes never clears the other's.
-- A panel shows its frame inside its EdgeSlot.panel apply callback, which runs before EdgeSlot names it in the
-- EdgeOpenAttribute, so its box is there when a reader looks for it.
-- A reader takes the box of the panel the EdgeOpenAttribute names (EdgeBox.read), relative to its own GUI's
-- AbsolutePosition, so each side's IgnoreGuiInset doesn't matter. A panel opts in with one call where its client makes
-- the panel, keeping the connections it returns for the panel's lifetime:
--   EdgeBox.publish(player, frame, EdgeBox.name(prefix, panelName)) -> { RBXScriptConnection }
-- Every edge panel publishes: MENU (ReplicatedStorage.DalbitFood.MenuPanel), MOON (MoonHud), DANCE
-- (ReplicatedStorage.DalbitClub.DanceHud), settings (Settings), emote wheel (EmoteWheel: the wheel's disc), STAFF
-- (ReplicatedStorage.DalbitSky.SkyPanel), DESK (ReplicatedStorage.DalbitNpcs.DeskPanel), DJ LINE (DjLine) and the hall DJ
-- panel (Decks: ReplicatedStorage.DalbitPlayer.MixPanel's Panel frame; the hotbar hides under it rather than moving
-- clear); a new edge panel does the same with its own frame and name. The hotbar warns, once per panel, when an open panel publishes no box.
--   EdgeBox.name(prefix, panel) -> string          the attribute a panel's box is in
--   EdgeBox.isName(prefix, attribute) -> boolean   an attribute is some panel's box (a reader's change filter)
--   EdgeBox.box(minX, minY, maxX, maxY, originX, originY) -> Box?   a published box in a reader's px (nil when empty)
--   EdgeBox.publish(player, frame, attribute) -> { RBXScriptConnection }   publishes `frame`'s box as above
--   EdgeBox.read(player, attribute, origin) -> Box?   the box in `attribute` relative to `origin` (a GUI's
--                                                     AbsolutePosition); nil when none is published
--   EdgeBox.openLeft(player, openAttribute, boxPrefix, decks, origin) -> number?   the left edge, relative to `origin`, of
--                                                     the open panel the `openAttribute` names, nil while none is open, the
--                                                     open panel is `decks` (it hides the HUD rather than being cleared) or it
--                                                     published no box
--   EdgeBox.meets(a, b) -> boolean                  two boxes in the same px overlap (touching edges don't)
--   EdgeBox.clearOf(control, box?) -> boolean       a control off the rail (the touch RUN disc) shows: no open panel's
--                                                     box, or one that doesn't meet it (board-check R3-7: the compact
--                                                     MOON panel on a phone covers the RUN disc, which hides)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeBox. Mirror of studio/player/client/EdgeBox.luau in the project
-- folder.
local EdgeBox = {}

-- a box in a reader's px: x and y from its GUI's top left, w and h across and down
export type Box = { x: number, y: number, w: number, h: number }

-- the frame's properties that move or size its box, and the one that shows it
local PROPS = table.freeze({ "AbsolutePosition", "AbsoluteSize", "Visible" })
local RECT = "Rect" -- the attribute's value type (typeof)

function EdgeBox.name(prefix: string, panel: string): string
	return prefix .. panel
end

function EdgeBox.isName(prefix: string, attribute: string): boolean
	return #attribute > #prefix and string.sub(attribute, 1, #prefix) == prefix
end

function EdgeBox.box(minX: number, minY: number, maxX: number, maxY: number, originX: number, originY: number): Box?
	local w, h = maxX - minX, maxY - minY
	if w <= 0 or h <= 0 then
		return nil
	end
	return { x = minX - originX, y = minY - originY, w = w, h = h }
end

-- Flush a mounted frame synchronously before EdgeSlot signals open, including with deferred signals.
function EdgeBox.write(player: Player, frame: GuiObject, attribute: string)
	if frame.Visible then
		local at, size = frame.AbsolutePosition, frame.AbsoluteSize
		player:SetAttribute(attribute, Rect.new(at.X, at.Y, at.X + size.X, at.Y + size.Y))
	else
		player:SetAttribute(attribute, nil)
	end
end

function EdgeBox.publish(player: Player, frame: GuiObject, attribute: string): { RBXScriptConnection }
	local function write()
		EdgeBox.write(player, frame, attribute)
	end
	local connections: { RBXScriptConnection } = {}
	for _, prop in PROPS do
		table.insert(connections, frame:GetPropertyChangedSignal(prop):Connect(write))
	end
	write()
	return connections
end

function EdgeBox.read(player: Player, attribute: string, origin: Vector2): Box?
	local value = player:GetAttribute(attribute)
	if typeof(value) ~= RECT then
		return nil
	end
	local r = value :: Rect
	return EdgeBox.box(r.Min.X, r.Min.Y, r.Max.X, r.Max.Y, origin.X, origin.Y)
end

function EdgeBox.openLeft(
	player: Player,
	openAttribute: string,
	boxPrefix: string,
	decks: string,
	origin: Vector2
): number?
	local open = player:GetAttribute(openAttribute)
	if type(open) ~= "string" or open == decks then
		return nil
	end
	local box = EdgeBox.read(player, EdgeBox.name(boxPrefix, open), origin)
	return if box ~= nil then box.x else nil
end

function EdgeBox.meets(a: Box, b: Box): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

function EdgeBox.clearOf(control: Box, box: Box?): boolean
	return box == nil or not EdgeBox.meets(control, box)
end

return EdgeBox
