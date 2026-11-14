--!strict
-- The chat's box for the sky car screens that stand under it on a desktop (brief 68 R8; brief 69's pilot panel): read
-- from TextChatService's ChatWindowConfiguration and ChatInputBarConfiguration (LeftStackRules.chatBox), whether chat is
-- open or not, so a panel under it never moves when chat opens. Its deepest bottom since the GUI last changed size
-- stands.
--   SkyCarChatBox.new(gui) -> ChatBox        gui: the ScreenGui the panel stands in (the boxes are read in its px)
--   chatBox.bottom() -> number?              the chat's deepest bottom in GUI px since the last reset, nil with no chat
--   chatBox.reset()                          the GUI changed size: the deepest bottom starts again
--   chatBox.watch(onChange) -> () -> ()      onChange() when a chat configuration comes, goes, moves or resizes; the
--                                            returned function ends the watch
-- Types: ChatBox.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarChatBox. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarChatBox.luau.
local TextChatService = game:GetService("TextChatService")

local LeftStackRules = require("../DalbitPlayer/LeftStackRules")
local Scope = require("../DalbitShared/Scope")

export type ChatBox = {
	bottom: () -> number?,
	reset: () -> (),
	watch: (onChange: () -> ()) -> () -> (),
}

local NAME = table.freeze({ Window = "ChatWindowConfiguration", Bar = "ChatInputBarConfiguration" })
local PROP = table.freeze({ AbsoluteSize = "AbsoluteSize", AbsolutePosition = "AbsolutePosition" })

local SkyCarChatBox = {}

-- a chat configuration's box in px from `origin` (the GUI's AbsolutePosition)
local function boxOf(p: Vector2, s: Vector2, origin: Vector2): LeftStackRules.Box
	return { x = p.X - origin.X, y = p.Y - origin.Y, w = s.X, h = s.Y }
end

function SkyCarChatBox.new(gui: ScreenGui): ChatBox
	local deepest: number? = nil
	local chatBox = {} :: ChatBox

	function chatBox.bottom(): number?
		local window = TextChatService:FindFirstChildOfClass(NAME.Window)
		local bar = TextChatService:FindFirstChildOfClass(NAME.Bar)
		if window == nil or bar == nil or not window:IsA(NAME.Window) or not bar:IsA(NAME.Bar) then
			return deepest
		end
		local w, b = window :: ChatWindowConfiguration, bar :: ChatInputBarConfiguration
		local origin = gui.AbsolutePosition
		-- whether chat is open or not: the collapsed state is read as open
		local box = LeftStackRules.chatBox(
			boxOf(w.AbsolutePosition, w.AbsoluteSize, origin),
			boxOf(b.AbsolutePosition, b.AbsoluteSize, origin),
			w.Enabled,
			true
		)
		if box ~= nil then
			local bottom = box.y + box.h
			deepest = if deepest ~= nil then math.max(deepest, bottom) else bottom
		end
		return deepest
	end

	function chatBox.reset()
		deepest = nil
	end

	function chatBox.watch(onChange: () -> ()): () -> ()
		local life = Scope.new()
		local configs = life:add(Scope.new())
		local function watchConfigs()
			configs:clean()
			for _, name in { NAME.Window, NAME.Bar } do
				local config = TextChatService:FindFirstChildOfClass(name)
				if config ~= nil then
					configs:add(config:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(onChange))
					configs:add(config:GetPropertyChangedSignal(PROP.AbsolutePosition):Connect(onChange))
				end
			end
			onChange()
		end
		life:add(TextChatService.ChildAdded:Connect(watchConfigs))
		life:add(TextChatService.ChildRemoved:Connect(watchConfigs))
		watchConfigs()
		return function()
			life:clean()
		end
	end

	return chatBox
end

return table.freeze(SkyCarChatBox)
