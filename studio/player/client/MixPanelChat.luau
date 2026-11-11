--!strict
-- MixPanelChat: moves the hall's chat window clear of the DJ panel while it is open (the Main board: the chat window top left, ending
-- 8 px over whichever of the key row and the panel is lowest above it), and puts it back when the panel closes or the scope ends.
-- Roblox glue over TextChatService.ChatWindowConfiguration. That configuration has no position or size, only WidthScale, HeightScale
-- (multipliers of the window's default size, not shares of the screen) and the two alignments. The window is anchored top left and
-- each scale is its resting scale times the layout's chat rect over the window's resting AbsoluteSize, so its size lands on the
-- rect's; the system keeps its own inset under the topbar, so the window's top is the system's, not MixPanelLayout's Chat.Top. A
-- game without the configuration (legacy chat), or a window with no size yet, is left alone, with one warning.
--   MixPanelChat.new(scope) -> Chat
--     chat.place(rect, viewport)   rect: the layout's Chat entry rect in px, or nil when the layout has none (the chat is restored)
--     chat.restore()               the window as it was before the first place
-- Types: Chat.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelChat. Mirror of studio/player/client/MixPanelChat.luau.
local TextChatService = game:GetService("TextChatService")

local Scope = require("../DalbitShared/Scope")

local MODULE = "MixPanelChat"

export type Rect = { x: number, y: number, w: number, h: number }
export type Chat = {
	place: (rect: Rect?, viewport: Vector2) -> (),
	restore: () -> (),
}
type Saved = {
	width: number,
	height: number,
	pixels: Vector2, -- the window's AbsoluteSize at rest
	horizontal: Enum.HorizontalAlignment,
	vertical: Enum.VerticalAlignment,
}

local MixPanelChat = {}

function MixPanelChat.new(scope: Scope.Scope): Chat
	local saved: Saved? = nil
	local warned = false

	local function windowConfig(): ChatWindowConfiguration?
		local config = TextChatService:FindFirstChildWhichIsA("ChatWindowConfiguration")
		if config == nil and not warned then
			warned = true
			warn(`{MODULE}: TextChatService has no ChatWindowConfiguration, so the chat window stays where it is`)
		end
		return config
	end

	local function restore()
		local before = saved
		local config = TextChatService:FindFirstChildWhichIsA("ChatWindowConfiguration")
		if before == nil or config == nil then
			return
		end
		saved = nil
		config.WidthScale, config.HeightScale = before.width, before.height
		config.HorizontalAlignment, config.VerticalAlignment = before.horizontal, before.vertical
	end

	local function place(rect: Rect?, viewport: Vector2)
		if rect == nil or viewport.X <= 0 or viewport.Y <= 0 then
			restore()
			return
		end
		local config = windowConfig()
		if config == nil then
			return
		end
		local at = saved
		if at == nil then
			local pixels = config.AbsoluteSize
			if pixels.X <= 0 or pixels.Y <= 0 then
				if not warned then
					warned = true
					warn(`{MODULE}: the chat window has no size yet, so it stays where it is`)
				end
				return
			end
			at = {
				width = config.WidthScale,
				height = config.HeightScale,
				pixels = pixels,
				horizontal = config.HorizontalAlignment,
				vertical = config.VerticalAlignment,
			}
			saved = at
		end
		local rest = at :: Saved
		config.HorizontalAlignment = Enum.HorizontalAlignment.Left
		config.VerticalAlignment = Enum.VerticalAlignment.Top
		config.WidthScale = rest.width * rect.w / rest.pixels.X
		config.HeightScale = rest.height * rect.h / rest.pixels.Y
	end

	scope:add(restore)
	return { place = place, restore = restore }
end

return table.freeze(MixPanelChat)
