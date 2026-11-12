--!strict
-- The MOON item pane's STORE extras on its preview (brief 61 S5 and item 124; BC-MOON-1; the Shop board's item state
-- M): what a STORE tile's preview offers beyond the item (MoonStoreRules.extras, carried on PaneItem.extras). The
-- moment's queue and the VIP's daily confetti are the pane's body and stack (MoonItemPaneView).
--   MoonPaneExtras.top(look, draw, preview, extras, hooks) -> boolean   the pick-one track at the preview's foot,
--       TrackPadding in (in the views' track's place): the VIP set's pieces (a pick shows that piece on the preview:
--       hooks.wear(key)) or PHOTO EXTRAS' filters FilterColumns across (a pick tints the sample shot:
--       hooks.filter(id)); true when it drew one, false for any other tile
--   MoonPaneExtras.of(item) -> MoonStoreRules.Extras?   a PaneItem's extras as STORE made them (nil: none)
-- Hooks: { wear: (key) -> (), filter: (id) -> () }, the pane's preview (MoonPane).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneExtras. Mirror of studio/player/client/MoonPaneExtras.luau in
-- the project folder.
local HudTracks = require("./HudTracks")
local MoonLook = require("./MoonLook")
local MoonPaneRules = require("./MoonPaneRules")
local MoonStoreRules = require("./MoonStoreRules")

export type Hooks = { wear: (key: string) -> (), filter: (id: string) -> () }

-- the preview's foot, left: where its track stands
local FOOT = Vector2.new(0, 1)

local MoonPaneExtras = {}

function MoonPaneExtras.of(item: MoonPaneRules.PaneItem): MoonStoreRules.Extras?
	local e = item.extras
	if type(e) ~= "table" then
		return nil
	end
	return e :: MoonStoreRules.Extras
end

-- `root` at the preview's foot, `inset` px in
local function atFoot(root: GuiObject, preview: Frame, inset: number)
	root.AnchorPoint = FOOT
	root.Position = UDim2.new(0, inset, 1, -inset)
	root.Parent = preview
end

function MoonPaneExtras.top(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	preview: Frame,
	e: MoonStoreRules.Extras,
	hooks: Hooks
): boolean
	local V, inset = draw.V, draw.D.TrackPadding
	local set, filters = e.set, e.filters
	if set ~= nil and #set > 0 then
		local words: { string } = {}
		for _, piece in set do
			table.insert(words, piece.slot)
		end
		local track = look.track(nil, words, {
			padX = V.PickPaddingX,
			onSelect = function(index: number)
				hooks.wear(set[index].key)
			end,
		})
		atFoot(track.root, preview, inset)
		return true
	elseif filters ~= nil and #filters > 0 then
		local words: { string } = {}
		for _, filter in filters do
			table.insert(words, filter.word)
		end
		local tabs = HudTracks.tabs(nil, {
			labels = words,
			columns = V.FilterColumns,
			onSelect = function(index: number)
				hooks.filter(filters[index].id)
			end,
		})
		atFoot(tabs.root, preview, inset)
		return true
	end
	return false
end

return table.freeze(MoonPaneExtras)
