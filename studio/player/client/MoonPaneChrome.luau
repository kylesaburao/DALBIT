--!strict
-- The MOON item pane's preview overlay (brief 61 items 170 and 179; the item states of the approved boards Shop,
-- PhoneItem and Tablet): what stands on the item's preview frame (MoonItemPane's preview slot), each a house component:
-- the views' track (HudTracks, through MoonLook.track) at the preview's foot, TrackPadding in, and a gift's GIFT FROM
-- Tag (HudChips.tag) at its top left. Sizes are Kit.Display's by name (draw.D).
--   MoonPaneChrome.overlay(look, draw, frame, opts) -> Overlay   on the preview `frame`: the views' track when there is
--       more than one view (opts.labels; opts.onView(index) on a pick), unless opts.extras (STORE's own track stands
--       there: MoonPaneExtras.top); the tag (opts.tag, the sender's name kept as typed). overlay.track (HudTracks.Track?)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneChrome. Mirror of studio/player/client/MoonPaneChrome.luau in
-- the project folder.
local HudChips = require("./HudChips")
local HudTracks = require("./HudTracks")
local MoonLook = require("./MoonLook")

export type OverlayOptions = {
	labels: { string },
	onView: (index: number) -> (),
	extras: boolean,
	tag: string?,
}
export type Overlay = { track: HudTracks.Track? }

local TOP_LEFT, FOOT_LEFT = Vector2.new(0, 0), Vector2.new(0, 1)

local MoonPaneChrome = {}

-- `inst` at a corner of the preview, `inset` px in from both its edges
local function corner(inst: GuiObject, at: Vector2, inset: number)
	inst.AnchorPoint = at
	inst.Position = UDim2.new(at.X, if at.X == 0 then inset else -inset, at.Y, if at.Y == 0 then inset else -inset)
end

function MoonPaneChrome.overlay(look: MoonLook.Look, draw: MoonLook.Draw, frame: Frame, opts: OverlayOptions): Overlay
	local inset = draw.D.TrackPadding
	local out: Overlay = { track = nil }
	if #opts.labels > 1 and not opts.extras then
		local track = look.track(frame, opts.labels, { selected = 1, onSelect = opts.onView })
		corner(track.root, FOOT_LEFT, inset)
		out.track = track
	end
	local tag = opts.tag
	if tag ~= nil then
		local made = HudChips.tag(frame, tag, { keep = look.nameKeep })
		corner(made.root, TOP_LEFT, draw.D.RowGap)
	end
	return out
end

return table.freeze(MoonPaneChrome)
