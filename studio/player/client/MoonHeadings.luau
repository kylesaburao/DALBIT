--!strict
-- The MOON panel's section titles at its scrollers' edges (README section 30; components.md "Section titles";
-- board-check's capture run 4, "no heading cut at a scroll edge"): a title shows its words only while its row lies
-- whole inside the window of every ScrollingFrame holding it (MoonScrollRules.headingShows); a row partly past either
-- edge shows nothing until it scrolls whole into view, so no title is cut through its letters. Only the words' frame
-- hides: the row keeps its place, so no list moves and no canvas changes.
--   MoonHeadings.words(row) -> Frame   a clear frame filling `row` (a title's row, fixed in its list), named
--       MoonNames.Gui.SectionWords, for the title's words and state; a Fusion title names its own frame filling its row
--       MoonNames.Gui.SectionWords the same way
--   MoonHeadings.watch(frame) -> stop   the ScrollingFrame `frame` hides and shows the titles whose nearest scroller it
--       is, on events only: each title's row's AbsolutePosition and AbsoluteSize and the frame's own position, window
--       and scroll; a title is checked as it arrives (a MoonScroller row built as it comes near) and let go as it
--       leaves. stop() ends every connection (MoonScroller.destroy; the panel's body on its Destroying)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonHeadings. Mirror of studio/player/client/MoonHeadings.luau in the
-- project folder.
local MoonNames = require("./MoonNames")
local MoonScrollRules = require("./MoonScrollRules")

local GUI, CLASS = MoonNames.Gui, MoonNames.Class
local CLEAR = 1
-- the Roblox properties the titles follow
local PROP = table.freeze({
	AbsolutePosition = "AbsolutePosition",
	AbsoluteSize = "AbsoluteSize",
	AbsoluteWindowSize = "AbsoluteWindowSize",
	CanvasPosition = "CanvasPosition",
})

local MoonHeadings = {}

function MoonHeadings.words(row: GuiObject): Frame
	local f = Instance.new("Frame")
	f.Name = GUI.SectionWords
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = row
	return f
end

-- the nearest ScrollingFrame holding `d`, nil past its GUI
local function scrollerOf(d: Instance): ScrollingFrame?
	local a = d.Parent
	while a ~= nil and not a:IsA(CLASS.LayerCollector) do
		if a:IsA(CLASS.ScrollingFrame) then
			return a :: ScrollingFrame
		end
		a = a.Parent
	end
	return nil
end

-- the row a title's frame fills: its parent, or the frame itself when it stands alone
local function rowOf(h: GuiObject): GuiObject
	local p = h.Parent
	return if p ~= nil and p:IsA(CLASS.GuiObject) then p :: GuiObject else h
end

-- whether `row` lies whole inside the window of every ScrollingFrame holding it
local function whole(row: GuiObject): boolean
	local top, height = row.AbsolutePosition.Y, row.AbsoluteSize.Y
	local s = scrollerOf(row)
	while s ~= nil do
		if not MoonScrollRules.headingShows(top, height, s.AbsolutePosition.Y, s.AbsoluteWindowSize.Y) then
			return false
		end
		s = scrollerOf(s)
	end
	return true
end

local function apply(h: GuiObject)
	local shows = whole(rowOf(h))
	if h.Visible ~= shows then
		h.Visible = shows
	end
end

local function disconnect(list: { RBXScriptConnection })
	for _, c in list do
		c:Disconnect()
	end
	table.clear(list)
end

function MoonHeadings.watch(frame: ScrollingFrame): () -> ()
	local tracked: { [Instance]: { RBXScriptConnection } } = {}
	local function applyAll()
		for h in tracked do
			apply(h :: GuiObject)
		end
	end
	local function track(d: Instance)
		if tracked[d] ~= nil or d.Name ~= GUI.SectionWords or not d:IsA(CLASS.GuiObject) or scrollerOf(d) ~= frame then
			return
		end
		local h = d :: GuiObject
		local row = rowOf(h)
		local function check()
			apply(h)
		end
		tracked[d] = {
			row:GetPropertyChangedSignal(PROP.AbsolutePosition):Connect(check),
			row:GetPropertyChangedSignal(PROP.AbsoluteSize):Connect(check),
		}
		check()
	end
	local function untrack(d: Instance)
		local list = tracked[d]
		if list ~= nil then
			disconnect(list)
			tracked[d] = nil
		end
	end
	local held: { RBXScriptConnection } = {
		frame.DescendantAdded:Connect(track),
		frame.DescendantRemoving:Connect(untrack),
	}
	for _, prop in { PROP.AbsolutePosition, PROP.AbsoluteWindowSize, PROP.CanvasPosition } do
		table.insert(held, frame:GetPropertyChangedSignal(prop):Connect(applyAll))
	end
	for _, d in frame:GetDescendants() do
		track(d)
	end
	return function()
		disconnect(held)
		for _, list in tracked do
			disconnect(list)
		end
		table.clear(tracked)
	end
end

return table.freeze(MoonHeadings)
